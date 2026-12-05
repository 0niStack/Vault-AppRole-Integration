# vault-approle-systemd

App secrets from HashiCorp Vault into RAM. No `.env` on disk.

```
config.sh            all settings (edit this first)
01-vault/setup.sh    Vault: KV secret, policy, AppRole  -> 01-vault/out/
02-systemd/          fetch script + systemd units       (app VM)
03-persist/enable.sh enable at boot
04-test/test.sh      tests, key names only
```

## Requirements

- Vault running and unsealed, KV v2
- Admin machine: `vault`, `jq`
- App VM: `curl`, `jq`, `systemd`

## Use

Edit `config.sh` (`VAULT_ADDR`, `APP_NAME`, `APP_USER`, `APP_BIN`, `SECRET_PATH`).

**01. Admin machine**

```bash
vault login
make vault
scp -r 01-vault/out  user@app-vm:~/vault-approle-systemd/01-vault/
```

**02 + 03. App VM**

```bash
make install     # or: sudo ROLE_ID=... SECRET_ID=... ./02-systemd/install.sh
make enable
rm -rf 01-vault/out
```

**04. Test**

```bash
make test           # app VM: login, tmpfs, key names, perms, app env, bad creds
make test-vault     # admin: keys in Vault
make test-reboot    # wipe RAM file, re-fetch
sudo reboot         # real reboot, then: make test
```

## Where things live

| What | Where | After reboot |
|---|---|---|
| role_id / secret_id | `/etc/<app>/approle/` (disk, 0400 root) | kept |
| secret values | `/run/<app>/secrets.env` (RAM) | wiped, re-fetched by `<app>-secrets.service` |

## Notes

- If Vault is down at boot, the fetch retries for ~5 minutes. Use auto-unseal.
- The timer refreshes every `REFRESH_EVERY` and restarts the app only if secrets changed.
- `APP_BIN` missing? A demo app is installed so you can test. Replace it with yours.
- `make uninstall` removes everything from the app VM. Vault is untouched.
