#!/usr/bin/env bash
# Removes everything installed on the app VM. Does not touch Vault.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ROOT/config.sh"
need_root

systemctl disable --now "${APP_NAME}-secrets.timer" "${APP_NAME}.service" "${APP_NAME}-secrets.service" 2>/dev/null || true
rm -f "/etc/systemd/system/${APP_NAME}.service" "/etc/systemd/system/${APP_NAME}-secrets.service" \
      "/etc/systemd/system/${APP_NAME}-secrets-refresh.service" "/etc/systemd/system/${APP_NAME}-secrets.timer"
rm -f "/etc/tmpfiles.d/${APP_NAME}.conf" "$FETCH_BIN"
rm -rf "/etc/${APP_NAME}" "$RUN_DIR"
systemctl daemon-reload
log "Removed. (User $APP_USER and $APP_BIN were left in place.)"
