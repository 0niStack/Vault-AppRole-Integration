#!/usr/bin/env bash
# Usage: test.sh [vault|client|negative|reboot-sim|all]
# Prints KEY NAMES only, never values.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/config.sh"

FAILED=0
pass() { printf '  \033[32mPASS\033[0m %s\n' "$*"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$*"; FAILED=1; }

t_vault() {   # admin machine, after: vault login
  need vault jq
  log "Keys stored in Vault"
  vault kv get -format=json "$KV_MOUNT/$SECRET_PATH" | jq -r '.data.data | keys[]'
}

t_client() {  # app VM, root
  need_root; need curl jq findmnt
  local resp ok fstype perms keys_file app_keys missing pid

  log "1. AppRole login"
  resp=$(jq -n --arg r "$(tr -d '[:space:]' < "$CONF_DIR/role_id")" \
               --arg s "$(tr -d '[:space:]' < "$CONF_DIR/secret_id")" \
               '{role_id:$r,secret_id:$s}' \
         | curl -s -X POST -d @- "$VAULT_ADDR/v1/auth/approle/login")
  jq '{ok: (.auth.client_token != null), policies: .auth.policies}' <<<"$resp"
  ok=$(jq -r '.auth.client_token != null' <<<"$resp")
  [[ "$ok" == "true" ]] && pass "login ok" || fail "login failed"

  log "2. Secret file is in RAM"
  fstype=$(findmnt -n -o FSTYPE -T "$RUN_DIR" 2>/dev/null || true)
  [[ "$fstype" == "tmpfs" ]] && pass "$RUN_DIR is tmpfs" || fail "$RUN_DIR is '$fstype' (want tmpfs)"

  log "3. Keys retrieved (names only)"
  if [[ -s "$SECRETS_FILE" ]]; then
    cut -d= -f1 "$SECRETS_FILE"
    pass "$SECRETS_FILE exists"
  else
    fail "$SECRETS_FILE missing or empty"; return
  fi

  log "4. File permissions"
  perms=$(stat -c '%a %U:%G' "$SECRETS_FILE")
  [[ "$perms" == "640 root:${APP_USER}" ]] && pass "$perms" || fail "$perms (want 640 root:${APP_USER})"

  log "5. Running app has the keys"
  pid=$(systemctl show -p MainPID --value "$APP_NAME" 2>/dev/null || echo 0)
  if [[ "${pid:-0}" -gt 0 ]]; then
    keys_file=$(cut -d= -f1 "$SECRETS_FILE" | sort)
    app_keys=$(tr '\0' '\n' < "/proc/$pid/environ" | cut -d= -f1 | sort)
    missing=$(comm -23 <(echo "$keys_file") <(echo "$app_keys"))
    if [[ -z "$missing" ]]; then
      pass "app (pid $pid) has all keys"
    else
      fail "app is missing keys: $(echo "$missing" | tr '\n' ' ')"
    fi
  else
    fail "$APP_NAME.service is not running"
  fi
}

t_negative() {
  need curl
  log "Wrong credentials must be rejected"
  local code
  code=$(printf '{"role_id":"x","secret_id":"y"}' \
    | curl -s -o /dev/null -w '%{http_code}' -X POST -d @- "$VAULT_ADDR/v1/auth/approle/login")
  [[ "$code" == "400" || "$code" == "403" ]] && pass "rejected (HTTP $code)" || fail "got HTTP $code"
}

t_reboot_sim() {
  need_root
  log "Simulate reboot: wipe the RAM file, re-run services"
  rm -f "$SECRETS_FILE"
  [[ ! -e "$SECRETS_FILE" ]] && pass "RAM file wiped"
  systemctl restart "${APP_NAME}-secrets.service" "${APP_NAME}.service"
  sleep 1
  if [[ -s "$SECRETS_FILE" ]]; then
    cut -d= -f1 "$SECRETS_FILE"
    pass "keys are back"
  else
    fail "keys did not come back"
  fi
  systemctl status "${APP_NAME}-secrets.service" --no-pager | head -n 5
}

case "${1:-all}" in
  vault)      t_vault ;;
  client)     t_client ;;
  negative)   t_negative ;;
  reboot-sim) t_reboot_sim ;;
  all)        t_client; t_negative ;;
  *)          echo "usage: $0 [vault|client|negative|reboot-sim|all]"; exit 2 ;;
esac
echo
if [[ $FAILED -eq 0 ]]; then log "All checks passed"; else echo "Some checks failed" >&2; exit 1; fi
