#!/usr/bin/env bash
# Enable at boot and start now. Run as root on the app VM.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/config.sh"
need_root

log "Enable + start ${APP_NAME}-secrets and ${APP_NAME}"
systemctl enable --now "${APP_NAME}-secrets.service"
systemctl enable --now "${APP_NAME}.service"

if [[ "$REFRESH_TIMER" == "yes" ]]; then
  log "Enable refresh timer (every $REFRESH_EVERY)"
  systemctl enable --now "${APP_NAME}-secrets.timer"
fi

log "Status"
printf '%-34s %s\n' "UNIT" "ENABLED / ACTIVE"
for u in "${APP_NAME}-secrets.service" "${APP_NAME}.service" "${APP_NAME}-secrets.timer"; do
  printf '%-34s %s / %s\n' "$u" "$(systemctl is-enabled "$u" 2>/dev/null || true)" "$(systemctl is-active "$u" 2>/dev/null || true)"
done
