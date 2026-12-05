#!/usr/bin/env bash
# Run on a machine with the vault CLI, logged in as admin (vault login).
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/config.sh"
need vault jq

vault token lookup >/dev/null 2>&1 || die "not logged in. Run: vault login"

log "KV v2 at ${KV_MOUNT}/"
vault secrets list -format=json | jq -e --arg m "${KV_MOUNT}/" 'has($m)' >/dev/null \
  || vault secrets enable -path="$KV_MOUNT" kv-v2

log "Sample secret at ${KV_MOUNT}/${SECRET_PATH} (skipped if it exists)"
if ! vault kv get "${KV_MOUNT}/${SECRET_PATH}" >/dev/null 2>&1; then
  vault kv put "${KV_MOUNT}/${SECRET_PATH}" \
    DB_HOST=10.0.0.5 DB_USER=appuser DB_PASSWORD='S3cr3t!' API_KEY=abc123 >/dev/null
fi

log "Policy: ${APP_NAME} (read only)"
vault policy write "$APP_NAME" - >/dev/null <<EOF
path "${KV_MOUNT}/data/${SECRET_PATH}" {
  capabilities = ["read"]
}
EOF

log "AppRole: ${APP_NAME}"
vault auth list -format=json | jq -e 'has("approle/")' >/dev/null \
  || vault auth enable approle

extra=()
if [[ -n "$BOUND_CIDRS" ]]; then
  extra+=("token_bound_cidrs=$BOUND_CIDRS" "secret_id_bound_cidrs=$BOUND_CIDRS")
fi
vault write "auth/approle/role/${APP_NAME}" \
  token_policies="$APP_NAME" \
  token_ttl="$TOKEN_TTL" \
  token_max_ttl="$TOKEN_MAX_TTL" \
  secret_id_ttl=0 \
  secret_id_num_uses=0 \
  ${extra[@]+"${extra[@]}"} >/dev/null

log "Saving role_id and secret_id to 01-vault/out/"
OUT="$ROOT/01-vault/out"
umask 077
mkdir -p "$OUT"
vault read  -field=role_id      "auth/approle/role/${APP_NAME}/role-id"    > "$OUT/role_id"
vault write -f -field=secret_id "auth/approle/role/${APP_NAME}/secret-id"  > "$OUT/secret_id"

log "Done. Copy 01-vault/out/ to the app VM (or pass ROLE_ID / SECRET_ID), then delete it."
