#!/bin/bash
set -euo pipefail

fail() { echo "Error: $*" >&2; exit 1; }
trap 'echo "Setup failed at line $LINENO. Fix the reported problem and rerun setup.sh." >&2' ERR

check_only=false
target_user=${SUDO_USER:-${USER:-}}
while [[ $# -gt 0 ]]; do
    case "$1" in
        --user)
            [[ $# -ge 2 && -n $2 ]] || fail '--user requires a username.'
            target_user=$2; shift 2 ;;
        --check) check_only=true; shift ;;
        -h|--help)
            echo 'Usage: sudo ./setup.sh [--user USER] [--check]'
            echo 'Installs Docker, Compose and Buildx for the invoking user.'
            echo '--check verifies the local installation without changing it.'
            exit 0 ;;
        *) fail "Unknown argument: $1" ;;
    esac
done

[[ $EUID -eq 0 ]] || fail 'Run with sudo: sudo ./setup.sh'
[[ -n $target_user && $target_user != root ]] || fail 'Use --user USER when running directly as root.'
id "$target_user" >/dev/null 2>&1 || fail "User does not exist: $target_user"

# shellcheck source=/dev/null
source /etc/os-release
case "${ID:-}" in
    ubuntu|debian) docker_distro=$ID ;;
    *) fail "Unsupported OS: ${PRETTY_NAME:-unknown}. Use Ubuntu or 64-bit Raspberry Pi OS / Debian." ;;
esac
codename=${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}
architecture=$(dpkg --print-architecture)
case "$architecture" in
    amd64|arm64) ;;
    *) fail "Unsupported architecture: $architecture. Install a 64-bit OS (amd64 or arm64)." ;;
esac
[[ -d /run/systemd/system ]] || fail 'Run on the booted host with systemd, not inside a build container.'

toolchain_present() {
    command -v docker >/dev/null && command -v dockerd >/dev/null && docker compose version >/dev/null 2>&1 &&
        docker buildx version >/dev/null 2>&1
}

if ! toolchain_present; then
    $check_only && fail 'Docker Engine, Compose plugin and Buildx must be installed first.'
    case "$docker_distro:$codename" in
        ubuntu:jammy|ubuntu:noble|ubuntu:resolute|debian:bookworm|debian:trixie) ;;
        *) fail "New Docker installation is unsupported on ${PRETTY_NAME:-$ID}. Existing complete installations can be checked with --check." ;;
    esac
    for package in docker.io podman-docker containerd runc; do
        if [[ $(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true) == installed ]]; then
            fail "Conflicting package: $package. Review the Docker installation instructions before replacing an existing installation."
        fi
    done

    export DEBIAN_FRONTEND=noninteractive
    apt-get update
    apt-get install -y --no-install-recommends ca-certificates curl python3 iproute2
    mapfile -t docker_sources < <(grep -l 'download\.docker\.com/linux/' \
        /etc/apt/sources.list /etc/apt/sources.list.d/*.list \
        /etc/apt/sources.list.d/*.sources 2>/dev/null || true)
    if [[ ${#docker_sources[@]} -gt 0 ]]; then
        for source_file in "${docker_sources[@]}"; do
            if ! grep -Fq "download.docker.com/linux/$docker_distro" "$source_file" ||
                ! grep -qw "$codename" "$source_file"; then
                fail "Docker repository in $source_file does not match $docker_distro/$codename. Review it before rerunning."
            fi
        done
        echo 'Keeping the existing Docker APT repository configuration.'
    else
        install -d -m 0755 /etc/apt/keyrings
        key_file=$(mktemp)
        trap 'rm -f "$key_file"' EXIT
        curl -fsSL "https://download.docker.com/linux/$docker_distro/gpg" -o "$key_file"
        install -m 0644 "$key_file" /etc/apt/keyrings/docker.asc
        cat > /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/$docker_distro
Suites: $codename
Components: stable
Architectures: $architecture
Signed-By: /etc/apt/keyrings/docker.asc
EOF
    fi
    apt-get update
    packages=()
    for package in docker-ce docker-ce-cli containerd.io docker-compose-plugin docker-buildx-plugin; do
        if [[ $(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true) != installed ]]; then
            packages+=("$package")
        fi
    done
    if [[ ${#packages[@]} -gt 0 ]]; then
        apt-get install -y --no-install-recommends "${packages[@]}"
    fi
else
    echo 'Docker, Compose and Buildx are already installed; keeping their versions.'
fi

command -v python3 >/dev/null || fail 'python3 is required to inspect existing Docker settings.'
command -v ss >/dev/null || fail 'iproute2 is required to check the Docker TCP listener.'
unit=$(systemctl cat docker.service)
if grep -Eq '^[[:space:]]*ExecStart=.*tcp://[^[:space:]]*:2375' <<< "$unit"; then
    fail 'A custom systemd unit enables Docker TCP 2375. Review it and migrate to SSH before rerunning.'
fi

# Migrate only the exact TCP configuration written by the old CatixBot setup.
# Other daemon settings are retained; unfamiliar listener setups require review.
migration=$(python3 - "$check_only" <<'PY'
import json
from pathlib import Path
import shutil
import sys

check_only = sys.argv[1] == "true"
daemon = Path("/etc/docker/daemon.json")
override = Path("/etc/systemd/system/docker.service.d/docker.conf")
expected = ["[Service]", "ExecStart=", "ExecStart=/usr/bin/dockerd"]
legacy_override = override.exists() and [s.strip() for s in override.read_text().splitlines() if s.strip()] == expected
try:
    data = json.loads(daemon.read_text()) if daemon.exists() else {}
except (OSError, ValueError) as error:
    sys.exit("Cannot read Docker daemon.json; no settings changed: " + str(error))
if not isinstance(data, dict):
    sys.exit("Docker daemon.json must contain a JSON object; no settings changed.")
hosts = data.get("hosts", [])
if not isinstance(hosts, list) or not all(isinstance(h, str) for h in hosts):
    sys.exit("Review the hosts field in daemon.json; no settings changed.")
tcp = [h for h in hosts if h.startswith("tcp://") and h.endswith(":2375")]
known_unix = {"unix:///var/run/docker.sock", "unix:///run/docker.sock"}
if tcp or legacy_override:
    if any(h not in known_unix and h not in tcp for h in hosts):
        sys.exit("Custom Docker listeners found. Migrate TCP 2375 to SSH manually; no settings changed.")
    if check_only:
        sys.exit("Legacy Docker TCP configuration found. Run setup.sh without --check to migrate it to SSH.")
    def backup(path):
        saved = Path(str(path) + ".before-catixbot")
        if saved.exists():
            sys.exit("Backup already exists: " + str(saved) + ". Review it before retrying.")
        shutil.copy2(path, saved)
        print("Saved " + str(saved))
    # Validate backup destinations before changing either file.
    files = ([daemon] if "hosts" in data else []) + ([override] if legacy_override else [])
    for path in files:
        if Path(str(path) + ".before-catixbot").exists():
            sys.exit("Existing migration backup for " + str(path) + "; no settings changed.")
    for path in files:
        backup(path)
    if "hosts" in data:
        del data["hosts"]
        daemon.write_text(json.dumps(data, indent=2) + "\n")
    if legacy_override:
        override.unlink()
    print("Migrated the old CatixBot Docker listener configuration to the local socket.")
PY
)

if ! $check_only; then
    if [[ -n $migration ]]; then
        echo "$migration"
        systemctl daemon-reload
        # The old daemon owned the Unix socket. Recreate it for socket activation.
        systemctl restart docker.socket docker.service
    fi
    systemctl enable --now docker.service
    getent group docker >/dev/null || groupadd docker
    if ! id -nG "$target_user" | tr ' ' '\n' | grep -Fxq docker; then
        usermod -aG docker "$target_user"
        echo "Added $target_user to the docker group. Log out and back in before using Docker."
    fi
fi

systemctl is-active --quiet docker.service || fail 'Docker is not running. Inspect journalctl -u docker.service.'
[[ -z $(ss -H -ltn 'sport = :2375') ]] || fail 'TCP port 2375 is still listening. Review its owner before continuing.'
id -nG "$target_user" | tr ' ' '\n' | grep -Fxq docker || fail "$target_user is not a member of the docker group."
env -u DOCKER_HOST -u DOCKER_CONTEXT docker --host unix:///var/run/docker.sock info --format 'Docker Engine {{.ServerVersion}}'
docker compose version
docker buildx version
echo "Docker is ready for $target_user. Remote access uses SSH; no Docker TCP port is required."
