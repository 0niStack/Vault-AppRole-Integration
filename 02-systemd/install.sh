#!/usr/bin/env bash
# Run on the app VM as root. Installs user, credentials, fetch script and systemd units.
# Credentials come from ROLE_ID / SECRET_ID env vars, or from 01-vault/out/.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/config.sh"
need_root
need curl jq systemctl sed
FILES="$ROOT/02-systemd/files"

ROLE_ID="${ROLE_ID:-}"
SECRET_ID="${SECRET_ID:-}"
if [[ -z "$ROLE_ID" && -f "$ROOT/01-vault/out/role_id" ]]; then
  ROLE_ID="$(tr -d '[:space:]' < "$ROOT/01-vault/out/role_id")"
fi
if [[ -z "$SECRET_ID" && -f "$ROOT/01-vault/out/secret_id" ]]; then
  SECRET_ID="$(tr -d '[:space:]' < "$ROOT/01-vault/out/secret_id")"
fi
[[ -n "$ROLE_ID" && -n "$SECRET_ID" ]] || die "no credentials. Set ROLE_ID and SECRET_ID or copy 01-vault/out/"

render() {
  sed -e "s|@APP@|$APP_NAME|g" \
      -e "s|@APP_USER@|$APP_USER|g" \
      -e "s|@APP_BIN@|$APP_BIN|g" \
      -e "s|@VAULT_ADDR@|$VAULT_ADDR|g" \
      -e "s|@KV_MOUNT@|$KV_MOUNT|g" \
      -e "s|@SECRET_PATH@|$SECRET_PATH|g" \
      -e "s|@REFRESH_EVERY@|$REFRESH_EVERY|g" \
      -e "s|@FETCH_BIN@|$FETCH_BIN|g" \
      "$1" > "$2"
}

log "App user: $APP_USER"
id "$APP_USER" >/dev/null 2>&1 \
  || useradd --system --no-create-home --shell /usr/sbin/nologin "$APP_USER"

log "AppRole credentials in $CONF_DIR (root only)"
install -d -m 0700 -o root -g root "$CONF_DIR"
printf '%s' "$ROLE_ID"   > "$CONF_DIR/role_id"
printf '%s' "$SECRET_ID" > "$CONF_DIR/secret_id"
chmod 0400 "$CONF_DIR"/role_id "$CONF_DIR"/secret_id

log "RAM directory $RUN_DIR (recreated every boot)"
render "$FILES/tmpfiles.conf" "/etc/tmpfiles.d/${APP_NAME}.conf"
systemd-tmpfiles --create "/etc/tmpfiles.d/${APP_NAME}.conf"

log "Fetch script $FETCH_BIN"
render "$FILES/fetch-secrets.sh" "$FETCH_BIN"
chmod 0750 "$FETCH_BIN"

if [[ ! -e "$APP_BIN" ]]; then
  log "$APP_BIN not found, installing demo app (replace it later)"
  install -m 0755 "$FILES/demo-app.sh" "$APP_BIN"
fi

log "systemd units"
render "$FILES/app-secrets.service"         "/etc/systemd/system/${APP_NAME}-secrets.service"
render "$FILES/app.service"                 "/etc/systemd/system/${APP_NAME}.service"
render "$FILES/app-secrets-refresh.service" "/etc/systemd/system/${APP_NAME}-secrets-refresh.service"
render "$FILES/app-secrets.timer"           "/etc/systemd/system/${APP_NAME}-secrets.timer"
systemctl daemon-reload

log "Installed. Next: sudo ./03-persist/enable.sh"
