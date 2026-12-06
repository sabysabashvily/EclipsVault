"""Signs a vault account in to the local vault through the real sign-in (password, then a real
TOTP code, through the UI API the Angular sign-in page calls) and writes a Netscape cookie jar that
`curl -b` accepts. An account that has never signed in is enrolled on the way, with the
authenticator secret the enrollment step returns.

Usage:  python3 -I signin.py <username> <cookie-jar-path>
Env:    EV_PASSWORD      the account's password
        EV_DB_ENGINE     where the vault keeps its accounts: postgres (default) or sqlserver, any case
        EV_PG_CONTAINER  the PostgreSQL container (default: eclipsvault-postgres)
        EV_PG_USER       its user (default: eclipsvault, as in docker-compose.yml)
        EV_PG_PASSWORD   its password (default: dev-postgres-password, as in docker-compose.yml)
        EV_SQL_CONTAINER the SQL Server container (default: eclipsvault-db)
        EV_SQL_PASSWORD  the SQL Server sa password
        EV_BASE_URL      the vault (default: https://localhost:7443)

Exits non-zero, saying why, when the sign-in does not end in a session.
"""
import base64, hashlib, hmac, http.client, http.cookiejar, json, os, re, ssl, struct, subprocess, sys, time
import warnings
import urllib.error, urllib.parse, urllib.request

BASE = os.environ.get("EV_BASE_URL", "https://localhost:7443")
ENGINE = os.environ.get("EV_DB_ENGINE", "postgres").lower()
DATABASE = "EclipsVaultUmbraDb"


def run_secret_query(command, sql=None, env=None):
    # Exits with the tool's own error, not a traceback that would print the whole command.
    try:
        result = subprocess.run(command, input=sql, env={**os.environ, **(env or {})}, capture_output=True, text=True)
    except OSError as error:
        sys.exit(f"Could not run {command[0]} to read the TOTP secret ({type(error).__name__}).")
    if result.returncode != 0:
        sys.exit(f"Could not read the TOTP secret: {result.stderr.strip()}")
    return result.stdout.strip()


def postgres_totp_secret(username):
    # psql quotes :'username' as a string literal, so the name stays data and never becomes SQL.
    return run_secret_query(
        ["docker", "exec", "-i", "-e", "PGPASSWORD", os.environ.get("EV_PG_CONTAINER", "eclipsvault-postgres"),
         "psql", "-X", "-q", "-A", "-t", "-v", "ON_ERROR_STOP=1", "-h", "127.0.0.1",
         "-U", os.environ.get("EV_PG_USER", "eclipsvault"), "-d", DATABASE, "-v", f"username={username}"],
        sql="SELECT \"TotpSecret\" FROM \"Users\" WHERE \"Username\" = :'username';\n",
        env={"PGPASSWORD": os.environ.get("EV_PG_PASSWORD", "dev-postgres-password")})


def sql_server_totp_secret(username):
    # sqlcmd variables are textual substitution, so this relies on main() having checked the name.
    # -b and -r1 make a failed query exit non-zero with its error on stderr, where it gets reported.
    return run_secret_query(
        ["docker", "exec", "-e", "SQLCMDPASSWORD", os.environ.get("EV_SQL_CONTAINER", "eclipsvault-db"),
         "/opt/mssql-tools18/bin/sqlcmd", "-S", "localhost", "-U", "sa", "-C", "-b", "-r1",
         "-d", DATABASE, "-h", "-1", "-W", "-v", f"user={username}",
         "-Q", "SET NOCOUNT ON; SELECT TotpSecret FROM Users WHERE Username = '$(user)'"],
        env={"SQLCMDPASSWORD": os.environ["EV_SQL_PASSWORD"]})


def totp_secret(username):
    read = postgres_totp_secret if ENGINE == "postgres" else sql_server_totp_secret
    secret = read(username)
    if not re.fullmatch(r"[A-Z2-7]+=*", secret):
        sys.exit(f"No TOTP secret found for {username!r}.")
    return secret


def totp(secret):
    # A code is accepted once per 30-second step (replay protection), so never use one about to expire.
    if 30 - time.time() % 30 < 5:
        time.sleep(6)
    digest = hmac.new(base64.b32decode(secret), struct.pack(">Q", int(time.time()) // 30), hashlib.sha1).digest()
    offset = digest[-1] & 15
    return f"{(struct.unpack('>I', digest[offset:offset + 4])[0] & 0x7fffffff) % 1000000:06d}"


# The sign-in API's own problem codes (SignInProblems). Nothing else from a response is printed,
# since any other field, even a code-shaped one, could quote the password or a code.
KNOWN_PROBLEMS = ("code_invalid", "sign_in_expired", "sign_in_failed", "sign_in_restarted")


LOOPBACK = ("localhost", "127.0.0.1", "::1")


class LoopbackRedirects(urllib.request.HTTPRedirectHandler):
    # The sign-in API never redirects, and a redirect off loopback would carry the request token
    # away, so only a GET may follow one, and only to loopback.
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if req.get_method() != "GET" or urllib.parse.urlsplit(newurl).hostname not in LOOPBACK:
            raise urllib.error.HTTPError(req.full_url, code, "redirect refused", headers, fp)
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def is_base32(value):
    try:
        return bool(base64.b32decode(value, casefold=False))
    except ValueError:
        return False


def problem_code(body):
    try:
        code = json.loads(body).get("code")
    except (ValueError, AttributeError, RecursionError):
        return ""
    return f" ({code})" if code in KNOWN_PROBLEMS else ""


def main():
    username, jar_path = sys.argv[1:3]
    # These checks come before the sign-in, so a mistake spends none of its throttle budget.
    if ENGINE not in ("postgres", "sqlserver"):
        sys.exit(f"EV_DB_ENGINE must be postgres or sqlserver, not {ENGINE!r}.")
    if ENGINE == "sqlserver" and "EV_SQL_PASSWORD" not in os.environ:
        sys.exit("EV_DB_ENGINE=sqlserver needs EV_SQL_PASSWORD, the sa password.")
    # Also checked before any query sees the name.
    if not re.fullmatch(r"[A-Za-z0-9._@-]+", username):
        sys.exit(f"Refusing an unusual username: {username!r}")
    # Certificate checks are off only for a loopback vault, whose dev certificate is self-signed.
    if urllib.parse.urlsplit(BASE).hostname not in LOOPBACK:
        sys.exit(f"Refusing {BASE}: this script is for a local vault only.")
    jar = http.cookiejar.CookieJar()
    opener = urllib.request.build_opener(
        urllib.request.HTTPCookieProcessor(jar), LoopbackRedirects(),
        urllib.request.HTTPSHandler(context=ssl._create_unverified_context()))

    def post(path, body, field, valid):
        # XSRF-TOKEN carries the request token the vault expects in this header; the password step
        # issues a new one for the pending sign-in, so it is read again for every POST.
        token = next((c.value for c in jar if c.name == "XSRF-TOKEN"), "")
        request = urllib.request.Request(BASE + path, data=json.dumps(body).encode(), method="POST",
                                         headers={"Content-Type": "application/json", "RequestVerificationToken": token})
        try:
            with opener.open(request) as response:
                value = json.load(response).get(field)
        except urllib.error.HTTPError as error:
            try:
                code = problem_code(error.read())
            except (OSError, http.client.HTTPException):
                code = ""
            sys.exit(f"{path} answered {error.code}{code}"
                     + (": the sign-in throttle; wait 2 minutes" if error.code == 429 else ""))
        except (OSError, ValueError, AttributeError, http.client.HTTPException) as error:
            sys.exit(f"{path} failed or answered unexpectedly ({type(error).__name__}).")
        # Checked before the next step, so an odd answer spends no more of the throttle budget.
        if not (isinstance(value, str) and valid(value)):
            sys.exit(f"{path} answered without a valid {field}.")
        return value

    try:
        opener.open(BASE + "/Account/Login").read()  # the sign-in page issues the first XSRF-TOKEN
    except (OSError, http.client.HTTPException) as error:
        sys.exit(f"Could not open the sign-in page at {BASE} ({type(error).__name__}).")
    stage = post("/api/ui/auth/password", {"username": username, "password": os.environ["EV_PASSWORD"]},
                 "next", lambda v: v in ("totp", "enroll"))
    if stage == "enroll":
        secret = post("/api/ui/auth/enrollment", {}, "secretBase32", is_base32)
        post("/api/ui/auth/enrollment/confirm", {"code": totp(secret)}, "redirect", lambda v: True)
    else:
        post("/api/ui/auth/totp", {"code": totp(totp_secret(username))}, "redirect", lambda v: True)
    if not any(c.name == "EclipsVault.Session" for c in jar):
        sys.exit("The code step did not create a session.")

    # Written by hand: Python's MozillaCookieJar saves `localhost` as `localhost.local`, which curl never sends.
    with open(jar_path, "w") as f:
        f.write("# Netscape HTTP Cookie File\n")
        for c in jar:
            f.write(f"{c.domain.removesuffix('.local')}\tFALSE\t{c.path}\t{'TRUE' if c.secure else 'FALSE'}\t0\t{c.name}\t{c.value}\n")
    print(f"Signed in as {username}; cookies in {jar_path}")


# Whatever else goes wrong ends in one line naming the exception's type: its message or a traceback
# could quote a response. http.cookiejar reports a cookie it cannot parse as a warning that holds a
# traceback, so that warning is off.
warnings.filterwarnings("ignore", message="http.cookiejar bug")
try:
    main()
except KeyboardInterrupt:
    sys.exit(130)
except Exception as error:
    sys.exit(f"Sign-in failed unexpectedly ({type(error).__name__}).")
