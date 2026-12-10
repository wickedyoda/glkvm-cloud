# Installation

Three paths: the one-line installer (x86_64, recommended), a manual Docker Compose deployment
from the full bundle in `docker-compose/` (x86_64 and arm64), and a two-file minimal bundle in
`examples/` for the image built from this fork. All three end in the same place — a web UI on
`:443`, a coturn for WebRTC, and a database directory holding both the SQLite database and the
platform's own certificate authority.

## Before you start

| Component | Minimum | Note |
|---|---|---|
| CPU | 1 core | Two cores are comfortable once several sessions are open at once |
| Memory | 1 GB | Each active remote-control session costs tens of megabytes |
| Storage | 40 GB | Virtual media images are the reason; a 20 GB ISO lives on the server too |
| Bandwidth | 3 Mbps | Per active session, at the quality the device offers |
| OS | Ubuntu 22.04/24.04, Debian 12, Alma/Rocky 8–9, CentOS Stream 9 | Older releases ship a Compose that cannot read the deployment files |

Nothing else on the server may use ports 443, 10443, 5912, 5915 or 3478, or the platform
will fail to start — the failure is a bind error in the logs, not a warning.

## Path A — the one-line installer

Run as root, from the directory that should hold the installation:

```bash
( command -v curl >/dev/null 2>&1 && curl -fsSL https://kvm-cloud.gl-inet.com/selfhost/install.sh || wget -qO- https://kvm-cloud.gl-inet.com/selfhost/install.sh ) | sudo bash
```

It installs Docker and Compose if missing, pulls the images, writes `.env` with generated
secrets, starts both services, and prints the URL plus the admin username and password.
Everything lands in `./glkvm_cloud`.

Record the generated password. It is written to `~/glkvm_cloud/.env` as `RTTYS_PASS`, and
changing it later means editing that file and recreating the container.

## Path B — manual Docker Compose

```bash
git clone https://github.com/gl-inet/glkvm-cloud.git
cd glkvm-cloud/docker-compose/
cp .env.example .env          # x86_64; use .env.arm64.example on arm64
```

The two templates differ only in the image names. Edit `.env`:

| Variable | Required | Why |
|---|---|---|
| `RTTYS_PASS` | yes | Admin password; the platform refuses to start without it |
| `TURN_USER`, `TURN_PASS` | yes | coturn credentials; coturn refuses to start without them |
| `RTTYS_TOKEN` | while `RTTYS_LEGACY_TOKEN_ACCESS=true` | Token for devices on firmware below v1.11.0 added by script |
| `GLKVM_ACCESS_IP` | no | Public address of the server. Empty = detected at startup; set it explicitly on an internal network |

None of them has a default. Generate each with `openssl rand -hex 16`. The platform warns at
startup while a value is still one of the example values from older bundles.

Then:

```bash
sudo mkdir -p database
sudo chown -R 65532:65532 database     # the container runs unprivileged
docker compose up -d
```

That `chown` is not optional. The image runs as uid/gid **65532** with
`CAP_NET_BIND_SERVICE` so it can still bind `:443`; the database directory is the only host
path it writes. If it belongs to root, the container starts and then cannot write the
database or generate its certificate — the platform stays unreachable and the log says
`permission denied`.

Open `https://<server-ip>`. The certificate is self-generated at first start, so the
browser warns; that is expected until you install a real certificate
([Certificates and TLS](TLS-and-Certificates.md)).

## First sign-in

Username: `admin`, or whatever `RTTYS_ADMIN_NAME` holds (letters and digits only — the
platform rejects anything else at startup). Password: `RTTYS_PASS`.

## Post-install checklist

1. **Open only the five ports** — 443/TCP, 10443/TCP, 5912/TCP, 5915/TCP, 3478/TCP+UDP. See
   [Ports and Firewall](Ports-and-Firewall.md).
2. **Back up `database/`** before adding devices. It holds `pki/`, the CA that every
   access-code device trusts; losing it means every device must re-join.
3. **Set `GLKVM_ACCESS_IP` explicitly** on an internal network, or access codes will carry
   the public address the device cannot reach.
4. **Decide on the legacy port.** If no device is on firmware below v1.11.0, set
   `RTTYS_LEGACY_TOKEN_ACCESS=false`, drop `RTTYS_TOKEN`, and close 5912.
5. **Plan the domain** before onboarding devices: devices are opened on
   `<deviceId>.<domain>`, so the domain in the access code is the one they will use.
6. **Put it behind a real certificate** if it is reachable from the internet.

## Restart and verify

```bash
cd ~/glkvm_cloud
docker compose down && docker compose up -d
docker compose ps
docker compose logs --tail=50 rttys coturn
```

Both services should show `Up`. `docker compose ps` reporting `restarting` is almost always
a missing required variable, a port already bound, or a database directory that is not
writable by 65532.

## Path C — minimal bundle

`examples/` is a two-file deployment for the image built from this fork. The image carries the
entrypoint, the configuration template and the schema, so nothing else from the repository is
needed and nothing is mounted from the host except the database directory.

```bash
mkdir -p glkvm && cd glkvm
cp <repo>/examples/docker-compose.yml <repo>/examples/.env.example .
mv .env.example .env            # then set RTTYS_PASS
mkdir -p database && sudo chown -R 65532:65532 database
docker compose up -d
```

It passes only the variables listed in `examples/.env.example` — LDAP and OIDC are not among
them, so take the environment block from `docker-compose/docker-compose.yml` if you need
directory sign-in. The TURN relay is a compose profile: `docker compose --profile turn up -d`.

## Where things live

| Path | Contents |
|---|---|
| `~/glkvm_cloud/.env` | Secrets and deployment settings |
| `~/glkvm_cloud/docker-compose.yml` | Service definitions, ports, volumes |
| `~/glkvm_cloud/database/` | SQLite database, uploads, and `pki/` (the deployment CA) |
| `~/glkvm_cloud/certificate/` | Optional `glkvm.cer` and `glkvm.key` for the web UI |
| `~/glkvm_cloud/templates/` | `rttys.conf.tmpl`, rendered at container start |

The rendered configuration is `/home/rttys.conf` inside the container, produced from the
template by substituting `{{VARIABLE}}` placeholders from the environment.
