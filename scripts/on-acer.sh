#!/usr/bin/env bash
set -euo pipefail

if [[ $# -eq 0 ]]; then
  printf 'Usage: %s --probe | command [argument ...]\n' "$0" >&2
  exit 2
fi

# The owner sets this locally, as user@machine for Tailscale SSH; host details stay out of the repo.
acer=${ECLIPSVAULT_DOCKER_SSH_TARGET:-}
if [[ -z "$acer" ]]; then
  printf 'Set ECLIPSVAULT_DOCKER_SSH_TARGET to the Docker host as user@machine.\n' >&2
  exit 1
fi
acer_machine=${acer#*@}
acer_machine=${acer_machine%%.*}
tailscale_cli=tailscale
if ! command -v "$tailscale_cli" >/dev/null; then
  tailscale_cli=/Applications/Tailscale.app/Contents/MacOS/Tailscale
  if [[ ! -x "$tailscale_cli" ]]; then
    printf 'Tailscale is required to reach the Acer.\n' >&2
    exit 1
  fi
fi

acer_script=$(cat <<'BASH'
set -eo pipefail
expected_machine=$1 mode=$2 run_id=$3
shift 3
if [[ "$(hostname)" != "$expected_machine" ]]; then
  printf 'Expected the Docker host %s, reached %s.\n' "$expected_machine" "$(hostname)" >&2
  exit 1
fi
if [[ ! "$run_id" =~ ^[0-9]{8}T[0-9]{6}Z-[0-9]+$ ]]; then
  printf 'Malformed run id: %s\n' "$run_id" >&2
  exit 2
fi
runs="${XDG_STATE_HOME:-$HOME/.local/state}/eclipsvault-runs"
if [[ "$mode" == fetch ]]; then
  [[ -d "$runs/$run_id" ]] || exit 3
  exec tar -C "$runs/$run_id" -cf - .
fi

config="${XDG_CONFIG_HOME:-$HOME/.config}/eclipsvault/docker-host.sh"
if [[ ! -r "$config" ]]; then
  printf 'The Docker host has no %s (see AGENTS.md).\n' "$config" >&2
  exit 1
fi
source "$config"
unset DOCKER_CONTEXT
export TESTCONTAINERS_RYUK_DISABLED=false
socket=${DOCKER_HOST#unix://}
if [[ "${DOCKER_HOST:-}" != unix://* || "${TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE:-}" != "$socket" ]] ||
    ! docker info --format '{{range .SecurityOptions}}{{println .}}{{end}}' | grep -Fxq name=rootless ||
    [[ "$(docker network inspect bridge --format '{{index .Options "com.docker.network.bridge.host_binding_ipv4"}}')" != 127.0.0.1 ]]; then
  printf 'Expected rootless Docker on a unix socket shared with Ryuk, and loopback port publishing.\n' >&2
  exit 1
fi
if ! command -v dotnet >/dev/null || ! command -v node >/dev/null; then
  printf '%s must put the .NET SDK and Node on PATH.\n' "$config" >&2
  exit 1
fi

printf '%s: Docker %s (rootless) on %s, loopback publishing\n' \
  "$(hostname)" "$(docker version --format '{{.Server.Version}}')" "$DOCKER_HOST" >&2
if [[ "$mode" == probe ]]; then
  exit 0
fi

set -u
mkdir -p -m 700 "$runs"
retention_minutes=$((7 * 24 * 60))
find "$runs" -mindepth 1 -maxdepth 1 -mmin "+$retention_minutes" -exec rm -rf -- {} +
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/eclipsvault-acer.XXXXXXXX")
trap 'rm -rf -- "$sandbox"' EXIT
mkdir "$sandbox/source"
cd "$sandbox/source"
tar -xf -

node_version=$(<EclipsVault.AngularUi/.nvmrc)
if [[ "$(node --version)" != "v$node_version" ]]; then
  printf 'The Docker host runs Node %s; .nvmrc asks for %s.\n' "$(node --version)" "$node_version" >&2
  exit 1
fi
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_GENERATE_ASPNET_CERTIFICATE=false NG_CLI_ANALYTICS=false
export NPM_CONFIG_USERCONFIG="$sandbox/user.npmrc" NPM_CONFIG_GLOBALCONFIG="$sandbox/global.npmrc"
touch "$NPM_CONFIG_USERCONFIG" "$NPM_CONFIG_GLOBALCONFIG"

if [[ "${1#./}" == scripts/check.sh && "${2:-}" == e2e ]] || [[ "$*" == *e2e:verify-guards* ]]; then
  Seed__AdminPassword="E2e-$(openssl rand -hex 24)"
  ECLIPSVAULT_KEK=$(openssl rand -base64 32)
  E2E_EVIDENCE_DIR="$PWD/logs/e2e"
  export Seed__AdminPassword ECLIPSVAULT_KEK E2E_EVIDENCE_DIR
fi

status=0
"$@" || status=$?
if (( status != 0 )); then
  # Keep the logs and browser evidence the sandbox cleanup would delete, for the Mac to fetch.
  for evidence in logs EclipsVault.AngularUi/test-results EclipsVault.AngularUi/playwright-report \
      EclipsVault.AngularUi/guard-results; do
    if [[ -e "$evidence" ]]; then
      mkdir -p -m 700 "$runs/$run_id"
      cp -a --parents "$evidence" "$runs/$run_id/"
    fi
  done
fi
exit "$status"
BASH
)

run_id="$(date -u +%Y%m%dT%H%M%SZ)-$$"
on_acer() {
  local mode=$1 remote_command quoted_argument argument
  shift
  printf -v remote_command 'bash -c %q -- %q %q %q' "$acer_script" "$acer_machine" "$mode" "$run_id"
  for argument in "$@"; do
    printf -v quoted_argument ' %q' "$argument"
    remote_command+="$quoted_argument"
  done
  "$tailscale_cli" ssh "$acer" -T -o BatchMode=yes -o ConnectTimeout=8 -o ForwardAgent=no "$remote_command"
}

# Prove the host is the expected one before sending it any of the checkout.
on_acer probe </dev/null
if [[ "$1" == --probe ]]; then
  exit 0
fi

cd "$(git rev-parse --show-toplevel)"
printf 'Sending EclipsVault checkout at %s (with tracked edits) to the Acer.\n' "$(git rev-parse HEAD)" >&2

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
indexed="$work/indexed" file_list="$work/file-list" upload="$work/upload.tar"
evidence_archive="$work/evidence.tar"
: >"$file_list"
git ls-files -z --cached --deduplicate >"$indexed"

# Use working-tree bytes for indexed files, including files marked with git add -N. A file under a
# symlinked folder is refused: tar would follow the link and send whatever it points at.
while IFS= read -r -d '' path; do
  case "$path" in
    appsettings.Development.json|*/appsettings.Development.json|docs/internal/*) continue ;;
  esac
  folder=$path
  while [[ "$folder" == */* ]]; do
    folder=${folder%/*}
    if [[ -L "$folder" ]]; then
      printf 'Refusing to send %s: its folder %s is a symbolic link.\n' "$path" "$folder" >&2
      exit 1
    fi
  done
  if [[ -f "$path" || -L "$path" ]]; then
    printf '%s\0' "$path" >>"$file_list"
  fi
done <"$indexed"

# The archive is finished locally, so a failed listing or tar never starts a run on partial source.
# macOS metadata can create AppleDouble files that Linux builds mistake for source.
COPYFILE_DISABLE=1 tar --no-xattrs --no-acls -cf "$upload" --null -T "$file_list"
status=0
on_acer run "$@" <"$upload" || status=$?
if (( status == 0 )); then
  exit 0
fi

# Browser evidence can hold disposable passwords and session cookies, so only the owner reads it.
evidence="logs/acer/$run_id"
fetch_status=0
on_acer fetch </dev/null >"$evidence_archive" || fetch_status=$?
if (( fetch_status == 0 )) && (umask 077 && mkdir -p "$evidence" && tar -xf "$evidence_archive" -C "$evidence"); then
  printf 'Logs and browser evidence from the failed run are in %s.\n' "$evidence" >&2
elif (( fetch_status != 3 )); then
  printf 'Could not fetch the evidence; the host keeps it 7 days under ~/.local/state/eclipsvault-runs/%s.\n' \
    "$run_id" >&2
fi
exit "$status"
