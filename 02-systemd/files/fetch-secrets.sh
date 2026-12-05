#!/usr/bin/env bash
# Logs in with AppRole, writes secrets to RAM (/run). Retries until Vault is reachable.
set -uo pipefail
umask 077

VAULT_ADDR="${VAULT_ADDR:-@VAULT_ADDR@}"
SECRET_URL="$VAULT_ADDR/v1/@KV_MOUNT@/data/@SECRET_PATH@"
OUT="/run/@APP@/secrets.env"
CONF="/etc/@APP@/approle"
CHANGED=0

fetch() {
  local role secret token
  role=$(tr -d '[:space:]' < "$CONF/role_id")
  secret=$(tr -d '[:space:]' < "$CONF/secret_id")

  token=$(jq -n --arg r "$role" --arg s "$secret" '{role_id:$r,secret_id:$s}' \
    | curl -sf -X POST -d @- "$VAULT_ADDR/v1/auth/approle/login" \
    | jq -er '.auth.client_token') || return 1

  printf 'X-Vault-Token: %s\n' "$token" \
    | curl -sf -H @- "$SECRET_URL" \
    | jq -er '.data.data | to_entries[] | "\(.key)=\(.value|tojson)"' > "$OUT.tmp" \
    || { rm -f "$OUT.tmp"; return 1; }

  chown root:@APP_USER@ "$OUT.tmp"
  chmod 0640 "$OUT.tmp"
  if [[ -f "$OUT" ]] && cmp -s "$OUT.tmp" "$OUT"; then
    rm -f "$OUT.tmp"; CHANGED=0
  else
    mv -f "$OUT.tmp" "$OUT"; CHANGED=1
  fi

  printf 'X-Vault-Token: %s\n' "$token" \
    | curl -sf -X POST -H @- "$VAULT_ADDR/v1/auth/token/revoke-self" >/dev/null || true
}

for i in $(seq 1 30); do
  if fetch; then
    echo "secrets ready: $OUT (changed=$CHANGED)"
    if [[ "${1:-}" == "--restart-if-changed" && $CHANGED -eq 1 ]]; then
      systemctl try-restart @APP@.service
    fi
    exit 0
  fi
  echo "attempt $i failed, retry in 10s" >&2
  sleep 10
done
exit 1
