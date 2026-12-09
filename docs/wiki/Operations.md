# Operations

Day-two work: upgrading, backing up, restarting, watching it.

## Upgrade

Upgrade the **deployment files and the image together**. Changing only the image tag is the
classic mistake: the compose file of releases before v3.0 does not publish 5915, so devices
cannot join with access codes afterwards — and the UI warns about exactly that.

```bash
# 1. back up first — always
cp -a ~/glkvm_cloud/database ~/glkvm_cloud-database-backup-$(date +%F)

# 2. update the deployment files (does not touch .env or database)
cd ~/glkvm_cloud
curl -fsSLO https://kvm-cloud.gl-inet.com/selfhost/docker-compose.tar.gz
tar -xzf docker-compose.tar.gz

# 3. check .env for settings introduced since your last version
$EDITOR .env

# 4. new image, then restart
docker compose pull
docker compose down && docker compose up -d
```

An `.env` kept from an older release will not have the newer keys — `DEVICE_ACCESS_HOST`,
`RTTYS_DEVICE_MTLS_PORT`, `RTTYS_LEGACY_TOKEN_ACCESS`, `OIDC_PRIMARY_LOGIN`. They take their
defaults; add a line to change one.

After upgrading from anything below v3.0: allow 5915/TCP in the security group and firewall.

## Backup

Two things, of different kinds:

| What | Where | Restoring it |
|---|---|---|
| The database | `database/glkvm.db` | Straightforward — stop, replace, start |
| The deployment CA | `database/pki/` | Only into the *same* install. A different CA means every device must re-onboard |

`cp -a database` captures both, plus uploads. For an off-box copy:

```bash
tar -czf /tmp/glkvm-$(date +%F).tar.gz -C ~/glkvm_cloud database certificate .env
```

That archive contains secrets (`.env`, the CA private key, device credentials). Treat it as
one: encrypted at rest, not in a shared folder.

### Restore

```bash
cd ~/glkvm_cloud
docker compose down
sudo rm -rf database && sudo tar -xzf /path/to/glkvm-backup.tar.gz -C .
sudo chown -R 65532:65532 database
docker compose up -d
```

The `chown` is the step everyone forgets after a restore, and its symptom — container up,
UI unreachable, `permission denied` in the log — looks like a much worse problem than it is.

## Restart

```bash
cd ~/glkvm_cloud && docker compose down && docker compose up -d
```

`docker compose restart` is enough for a certificate change; `down && up -d` is the reliable
form when `.env` changed, because the environment is baked into the container at creation.

Active remote-control sessions drop on restart. Devices reconnect on their own.

## Watching it

```bash
docker compose ps                      # both services Up
docker compose logs -f --tail=100 rttys
docker compose logs -f --tail=50 coturn
```

The image declares a `HEALTHCHECK` that reads the listen address from the rendered
configuration, so `docker ps` reports `(healthy)` only when the UI port is actually serving.

| Signal | Meaning |
|---|---|
| `token is not set: set 'token' (RTTYS_TOKEN)` | Legacy access is on with no token — set one, or turn legacy off |
| `invalid RTTYS_ADMIN_NAME` | Username contains anything but letters and digits |
| `bind: address already in use` | Another process holds 443/10443/5912/5915/3478 |
| `permission denied` on `/home/database` | Directory not owned by 65532 |
| `open /home/database/schema.sql: no such file` | Very old image or a hand-made volume; current images seed the schema themselves |
| Repeated device TLS errors | A device trying to join that cannot verify the CA, or a stale access code |

## Capacity

| Resource | What grows |
|---|---|
| Disk | Virtual media uploads (`database/uploads`) — the reason for the 40 GB recommendation |
| Bandwidth | Per active remote-control session |
| CPU | Modest; the video path is relayed by coturn, not transcoded |
| Memory | Tens of MB per session, plus the Go heap |

Prune old uploads periodically if you boot ISOs often; nothing expires them automatically.

## Moving to a new host

1. Back up as above (database + certificate + `.env`).
2. Install the same version on the new host, but **do not onboard devices**.
3. Stop the new stack, replace `database/`, `chown` it to 65532, start.
4. Copy `.env` across, and check `GLKVM_ACCESS_IP` / `DEVICE_ACCESS_HOST` for the new address.
5. Repoint DNS. Devices reconnect on their own because the CA they trust moved with the
   database.

If the public IP changes and `DEVICE_ACCESS_HOST` is unset, new access codes carry the new IP
while already-joined devices keep working — the address in an old code only matters while
that code is still unspent.
