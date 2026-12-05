#!/usr/bin/env bash
# Shared settings. Edit this file only.

APP_NAME="myapp"
APP_USER="myappuser"
APP_BIN="/usr/local/bin/myapp"          # your real app binary

VAULT_ADDR="${VAULT_ADDR:-https://vault.example.com:8200}"
export VAULT_ADDR
KV_MOUNT="secret"                       # KV v2 mount
SECRET_PATH="myapp/config"              # path under the mount

TOKEN_TTL="5m"
TOKEN_MAX_TTL="15m"
BOUND_CIDRS=""                          # optional, e.g. "10.0.0.0/24"

REFRESH_TIMER="yes"                     # yes = re-fetch on a timer
REFRESH_EVERY="30min"

# --- derived (do not edit) ---
RUN_DIR="/run/${APP_NAME}"
SECRETS_FILE="${RUN_DIR}/secrets.env"
CONF_DIR="/etc/${APP_NAME}/approle"
FETCH_BIN="/usr/local/bin/${APP_NAME}-fetch-secrets.sh"

log()       { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
die()       { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }
need()      { for c in "$@"; do command -v "$c" >/dev/null || die "missing command: $c"; done; }
need_root() { [[ $EUID -eq 0 ]] || die "run as root (sudo)"; }
