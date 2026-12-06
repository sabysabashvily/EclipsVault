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
expected_machine=$1
shift
if [[ "$(hostname)" != "$expected_machine" ]]; then
  printf 'Expected the Docker host %s, reached %s.\n' "$expected_machine" "$(hostname)" >&2
  exit 1
fi

source "$HOME/.config/omarchy-agent-docker/test-env.sh"
unset DOCKER_CONTEXT
export TESTCONTAINERS_RYUK_DISABLED=false
if [[ "${DOCKER_HOST:-}" != unix:///run/user/1000/docker.sock ||
      "${TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE:-}" != /run/user/1000/docker.sock ]] ||
    ! docker info --format '{{range .SecurityOptions}}{{println .}}{{end}}' | grep -Fxq name=rootless ||
    [[ "$(docker network inspect bridge --format '{{index .Options "com.docker.network.bridge.host_binding_ipv4"}}')" != 127.0.0.1 ]]; then
  printf 'Expected rootless Docker, the Acer Ryuk socket, and loopback port publishing.\n' >&2
  exit 1
fi

printf '%s: Docker %s (rootless) on %s, loopback publishing\n' \
  "$(hostname)" "$(docker version --format '{{.Server.Version}}')" "$DOCKER_HOST" >&2
if [[ "$1" == --probe ]]; then
  exit 0
fi

set -u
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/eclipsvault-acer.XXXXXXXX")
trap 'rm -rf -- "$sandbox"' EXIT
mkdir "$sandbox/source"
cd "$sandbox/source"
tar -xf -

tools="$HOME/Projects/agent-docker-verification/.tools"
export DOTNET_ROOT="$tools/dotnet-10.0.404"
export DOTNET_CLI_HOME="$tools/dotnet-cli-home"
export NUGET_PACKAGES="$tools/nuget-packages"
export NUGET_HTTP_CACHE_PATH="$tools/nuget-http-cache"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_GENERATE_ASPNET_CERTIFICATE=false
node_version=$(<EclipsVault.AngularUi/.nvmrc)
node_root="$tools/node-v$node_version-linux-x64"
if [[ ! -x "$DOTNET_ROOT/dotnet" || ! -x "$node_root/bin/node" ]]; then
  printf 'The Acer verification tools need .NET 10.0.404 and Node %s.\n' "$node_version" >&2
  exit 1
fi

export PATH="$DOTNET_ROOT:$node_root/bin:$PATH"
export NPM_CONFIG_CACHE="$tools/npm-cache" NG_CLI_ANALYTICS=false NG_BUILD_MAX_WORKERS=2
export NPM_CONFIG_USERCONFIG="$sandbox/user.npmrc" NPM_CONFIG_GLOBALCONFIG="$sandbox/global.npmrc"
touch "$NPM_CONFIG_USERCONFIG" "$NPM_CONFIG_GLOBALCONFIG"

if [[ "${1#./}" == scripts/check.sh && "${2:-}" == e2e ]]; then
  Seed__AdminPassword="E2e-$(openssl rand -hex 24)"
  ECLIPSVAULT_KEK=$(openssl rand -base64 32)
  export Seed__AdminPassword ECLIPSVAULT_KEK
fi

"$@"
BASH
)

ssh_args=(-T -o BatchMode=yes -o ConnectTimeout=8 -o ForwardAgent=no)
printf -v remote_command 'bash -c %q -- %q' "$acer_script" "$acer_machine"
for argument in "$@"; do
  printf -v quoted_argument ' %q' "$argument"
  remote_command+="$quoted_argument"
done

if [[ "$1" == --probe ]]; then
  "$tailscale_cli" ssh "$acer" "${ssh_args[@]}" "$remote_command" </dev/null
  exit
fi

cd "$(git rev-parse --show-toplevel)"
printf 'Sending EclipsVault checkout at %s (with tracked edits) to the Acer.\n' "$(git rev-parse HEAD)" >&2

# Use working-tree bytes for indexed files, including files marked with git add -N.
# macOS metadata can create AppleDouble files that Linux builds mistake for source.
git ls-files -z --cached --deduplicate |
  while IFS= read -r -d '' path; do
    case "$path" in
      appsettings.Development.json|*/appsettings.Development.json|docs/internal/*) continue ;;
    esac
    if [[ -f "$path" || -L "$path" ]]; then
      printf '%s\0' "$path"
    fi
  done |
  COPYFILE_DISABLE=1 tar --no-xattrs --no-acls -cf - --null -T - |
  "$tailscale_cli" ssh "$acer" "${ssh_args[@]}" "$remote_command"
