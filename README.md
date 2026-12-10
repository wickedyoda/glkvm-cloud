# Self-Deployed Lightweight Cloud KVM Remote Management Platform

[中文文档](./README.zh-CN.md) | English

Self-Deployed Lightweight Cloud (GLKVM Cloud) lets individuals and small businesses manage GL.iNet KVMs remotely from a server of their own, so their data and bandwidth stay with them. It is based on [rttys](https://github.com/zhaojh329/rttys).

## Main Features

- **User and Device Groups** - Assign device groups to user groups, so that different users manage different devices
- **Access Code Onboarding** - Add a KVM by pasting an access code into its local web UI; the device proves itself with its factory certificate
- **KVM Terminal** - A web terminal on the KVM's own system
- **Remote Control** - Control the KVM's remote desktop in the browser
- **LDAP and OIDC Sign-in** - Sign in with your company directory or identity provider
- **Deployment** - On an internal network or the internet, on x86_64 or arm64

## Documentation

Detailed guides live in [`docs/wiki/`](docs/wiki/README.md): the configuration reference, the
two certificate chains, reverse proxy and path-based device access, device onboarding,
authentication, architecture, security hardening, operations, and a troubleshooting table that
quotes the actual error strings.

## Self-Hosting Guide

The following operating systems have been tested:

### Debian Family

- Ubuntu 22.04 / 24.04
- Debian 12

### Red Hat Family

- AlmaLinux 8 / 9
- Rocky Linux 8 / 9
- CentOS Stream 9

Older systems such as Ubuntu 20.04 and Debian 11 ship a Docker Compose that cannot read the deployment files. On them, use the manual Docker install with Docker Compose 1.27 or later, or with the `docker compose` plugin.

### Requirements

|      Component      | Minimum Requirement |
| :-----------------: | :-----------------: |
|         CPU         |   1 core or above   |
|       Memory        |       ≥ 1 GB        |
|       Storage       |       ≥ 40 GB       |
|  Network Bandwidth  |      ≥ 3 Mbps       |
| KVM Device Firmware | ≥ v1.11.0 (older: see [Devices on Old Firmware](#devices-on-old-firmware)) |

### Cloud Security Group Settings

If your server provider uses a cloud security group (e.g. AWS, Alibaba Cloud), make sure the following ports are open:

| Port  | Protocol | Purpose                                     |
| ----- | -------- | ------------------------------------------- |
| 443   | TCP      | Web UI                                      |
| 10443 | TCP      | Remote access to devices (Remote Control)   |
| 5912  | TCP      | Devices on firmware below v1.11.0, added with the script (see [Devices on Old Firmware](#devices-on-old-firmware)); not needed if all devices use access codes |
| 5915  | TCP      | Devices added with an access code           |
| 3478  | TCP/UDP  | TURN server for WebRTC                      |

No other application on the server may use these ports, or the platform may fail to start.

### Installation

There are three ways to install GLKVM Cloud.

#### A) One-line installer (recommended, x86_64/amd64)

The installer sets up Docker and Docker Compose, downloads the images and starts the services. Run it as root:

```bash
( command -v curl >/dev/null 2>&1 && curl -fsSL https://kvm-cloud.gl-inet.com/selfhost/install.sh || wget -qO- https://kvm-cloud.gl-inet.com/selfhost/install.sh ) | sudo bash
```

If the system has no `sudo`, drop it from the end of the command.

The installer puts everything in `glkvm_cloud` under the current directory, for example `/root/glkvm_cloud`. This guide calls it `~/glkvm_cloud`.

#### B) Docker manual install

For x86_64 (amd64) and arm64 (AArch64). The full guide is
[`docker-compose/README.md`](docker-compose/README.md); this is the short form. The files in
that directory belong together — the compose file mounts the template, the entrypoint and the
certificate directory from it:

| File | Purpose |
| --- | --- |
| `docker-compose.yml` | The `rttys` and `coturn` services, their ports and volumes |
| `.env.example` | Every setting, for x86_64 — copy to `.env` |
| `.env.arm64.example` | Kept for the vendor's per-architecture layout; this fork publishes one multi-arch manifest, so it names the same image |
| `templates/` | `rttys.conf.template` and `turnserver.conf.template`, rendered at every start |
| `scripts/docker-entrypoint.sh` | Resolves `GLKVM_ACCESS_IP` and renders the template |
| `database/schema.sql` | Seed schema for an empty database |
| `certificate/` | Mount point for `glkvm.cer` and `glkvm.key` |
| `nginx-reverse-proxy-example.conf` | Proxy configuration, if TLS terminates in front |

```bash
git clone https://github.com/gl-inet/glkvm-cloud.git
cd glkvm-cloud/docker-compose

cp .env.example .env            # arm64: cp .env.arm64.example .env
$EDITOR .env                    # see the required values below

sudo mkdir -p database
sudo chown -R 65532:65532 database   # the container runs unprivileged
docker compose up -d
```

These settings have no default, and an empty one stops the platform or coturn:

| Setting | Needed |
| --- | --- |
| `RTTYS_PASS` | Admin password. Without it the platform exits with `password is not set` |
| `TURN_USER`, `TURN_PASS` | coturn credentials. Without them devices get no TURN server, and remote control depends on a direct connection that symmetric NAT will not allow |
| `RTTYS_TOKEN` | Only while `RTTYS_LEGACY_TOKEN_ACCESS=true`; the platform refuses to start with legacy access on and no token |

Generate them rather than inventing them: `openssl rand -hex 16`. The platform warns at startup
while `.env` still holds a value an older bundle published as an example — `StrongP@ssw0rd`,
`DeviceTokenYouCanChangeMe`, `AnotherS3cret`.

The image runs as the unprivileged user `65532:65532` and carries `CAP_NET_BIND_SERVICE` so it
can still listen on `:443`. The database directory is the only host path the container writes,
so it must belong to that user — that is the `chown` in the block above. Without it the
container starts but cannot write its database or the generated certificate, and the platform
stays unreachable.

#### C) Minimal bundle

[`examples/`](examples/README.md) is a two-file deployment that needs nothing else from the
repository: the image carries the entrypoint, the configuration template and the schema, and
renders its configuration from the environment at every start. It uses the image built from
this fork (`ghcr.io/wickedyoda/glkvm-cloud`) rather than the vendor image.

```bash
mkdir -p glkvm && cd glkvm
cp <this repo>/examples/docker-compose.yml <this repo>/examples/.env.example .
mv .env.example .env            # then set RTTYS_PASS
mkdir -p database && sudo chown -R 65532:65532 database
docker compose up -d
```

The image is one multi-arch manifest, published publicly on GHCR, so the same reference serves
amd64 and arm64 and pulls without authenticating. It carries
no LDAP or OIDC settings; the full bundle's compose file and `.env.example` are the
reference for those, and the TURN relay starts only with `docker compose --profile turn up -d`.

The commands above use the `docker compose` plugin. Installations that have the standalone
binary run `docker-compose` instead, with identical arguments.

The image runs as the unprivileged user `65532:65532` and carries `CAP_NET_BIND_SERVICE` so it can still listen on `:443`. The database directory is the only host path the container writes, so it must belong to that user:

```bash
sudo chown -R 65532:65532 ~/glkvm_cloud/database
```

Without that step the container starts but cannot write its database or the generated certificate, and the platform stays unreachable.

### Platform Access

The one-line installer prints the platform URL and the admin username and password at the end,
for example:

```text
   🌐 You can now access the GLKVM Cloud platform at:
       https://<your_server_public_ip>

   👤 Admin username:
       admin

   🔑 Admin password:
       <auto-generated-password>
```

Opening the platform by IP address triggers a browser certificate warning. To remove it, use your own domain and certificate, see [Use Your Own Domain and SSL Certificate](#use-your-own-domain-and-ssl-certificate-optional).

The manual installs in B and C print no credentials: you set `RTTYS_PASS` in `.env`, and that
is the admin password. A container that exits instead of starting says why in
`docker compose logs rttys` — most often a required setting left empty, a port already in use,
or a database directory not owned by 65532.

If the page does not open, check that both services are running with
`cd ~/glkvm_cloud && docker compose ps`. If one keeps restarting, `docker compose logs rttys
coturn` shows why.

On an internal network, set `GLKVM_ACCESS_IP` in `~/glkvm_cloud/.env` to the server's internal IP address and [restart the services](#restart-the-services). Otherwise the platform uses its public IP, which devices on the internal network may not reach.

### Upgrade

Upgrade the deployment files together with the image. Changing only the image tag is not enough: the `docker-compose.yml` of releases before v3.0 does not publish port 5915, so devices cannot join with access codes (the Add Device dialog warns about it).

**Installed with the one-line installer:**

1. Back up the database:

   ```bash
   cp -a ~/glkvm_cloud/database ~/glkvm_cloud-database-backup
   ```

2. Run the installer again as root, from the directory that holds `glkvm_cloud`, not from inside it. It downloads the new image and deployment files, keeps `.env` and the database, and restarts the services.
3. Allow 5915/TCP in the cloud security group.

**Installed by hand:** run these in the directory that holds your `docker-compose.yml`.

1. Back up `database`, as above.
2. Update the deployment files: `git pull` if you cloned this repository, or download and extract the package. Neither touches `.env` or the database:

   ```bash
   curl -fsSLO https://kvm-cloud.gl-inet.com/selfhost/docker-compose.tar.gz
   tar -xzf docker-compose.tar.gz
   ```

3. Check `.env`. Since v3.0 these settings have no defaults, and the platform or coturn does not start while one of them is empty: `RTTYS_PASS`, `TURN_USER`, `TURN_PASS`, and `RTTYS_TOKEN` while `RTTYS_LEGACY_TOKEN_ACCESS` is on. If they were empty before, devices on old firmware use the former defaults, so set these to keep them working until they move to access codes:

   ```env
   RTTYS_TOKEN=DeviceTokenYouCanChangeMe
   TURN_USER=glkvmcloudwebrtcuser
   TURN_PASS=AnotherS3cret
   ```

4. Allow 5915/TCP in the cloud security group and firewall.
5. Get the new image and restart:

   ```bash
   docker compose pull    # or: curl -fsSLO https://kvm-cloud.gl-inet.com/selfhost/glkvmcloud.tar && docker load -i glkvmcloud.tar
   docker compose down && docker compose up -d
   ```

   On installations that have the standalone binary, use `docker-compose` instead; the
   arguments are identical.

The `.env` kept from an older release doesn't get the settings added in v3.0: `DEVICE_ACCESS_HOST`, `RTTYS_DEVICE_MTLS_PORT`, `RTTYS_LEGACY_TOKEN_ACCESS` and `OIDC_PRIMARY_LOGIN`. They take their defaults. To change one, add its line to `.env`.

## Using GLKVM Cloud

### Add KVM Devices

The device needs firmware v1.11.0 or later; for older firmware see [Devices on Old Firmware](#devices-on-old-firmware). If you will use your own domain, set it up first (see [below](#use-your-own-domain-and-ssl-certificate-optional)), so that access codes point devices at the domain.

1. On the platform's Devices page, click **Add Device**, generate an access code and copy it. Each code works once, on any device, within 24 hours.

   ![Add Device](img/adddevice.png)

2. Open the device's local web UI (`https://<device IP>`), go to the **Self-hosted Cloud** page, paste the access code and save. A device already on another self-hosted platform has to disconnect from it on that page first.
3. The device joins and shows up in the device list:

   ![Device list](img/devicelist.png)

The device checks the cloud with the CA in the access code, and the cloud checks the device by its factory certificate.

### Devices on Old Firmware

Firmware below v1.11.0 cannot use access codes. Add such GL KVM devices with a script instead. They connect on port 5912, which is open while `RTTYS_LEGACY_TOKEN_ACCESS` is `true` — the default in the full bundle's `.env.example`; the minimal bundle in `examples/` ships it off.

1. Turn GL.iNet Cloud off on the device. A device added this way cannot use both.
2. On the platform's Devices page, click **Add Device**, switch to the **Script** tab and copy the script.
3. Run the script in the device's terminal (SSH, or the terminal in its local web UI). The device shows up in the device list within a few seconds.

The script contains the platform's device token, so keep it private. It also carries the platform's CA, which the device uses to check the cloud; the script prints the CA's fingerprint, so you can compare it with the one in the dialog. A device that joined this cloud with an access code before is refused until you delete it on the Devices page; it then joins on its own within seconds.

Run the new script once on every device added with an older script, including ones patched by hand. Older scripts don't check the cloud's certificate and stop working after firmware security updates such as 1.10.3.

To move a device to access codes, upgrade it to v1.11.0 or later and paste an access code on its **Self-hosted Cloud** page. It keeps its ID and groups, switches over without going offline, and the script is removed.

When no device uses a script any more, set `RTTYS_LEGACY_TOKEN_ACCESS=false` in `.env` (add the line if it isn't there) and [restart the services](#restart-the-services) to close port 5912. The Script tab then goes away.

### KVM Terminal

![KVM Terminal Screenshot](img/ssh.png)

### Remote Control

![Remote Control Screenshot](img/web.png)

## Use Your Own Domain and SSL Certificate (Optional)

If you just want to try GLKVM Cloud and don't mind the browser's certificate warning, skip this section and keep opening the platform by the server's public IP.

For production use, open the platform on your own domain with a valid certificate. Devices are then opened on subdomains such as `https://<deviceId>.your-domain.com:10443`, which needs a wildcard DNS record and a wildcard certificate. Behind Nginx you can open devices by path under the platform's domain instead, with a single-domain certificate: see [Path-Based Device Access](docker-compose/README.md#path-based-device-access-optional).

### Add DNS Records

| Hostname | Type | Value                   | Purpose                  |
| -------- | ---- | ----------------------- | ------------------------ |
| `www`    | A    | Your server's public IP | Platform web UI          |
| `*`      | A    | Your server's public IP | Remote access to devices |

Open the platform on a subdomain such as `www`, not on the bare domain: a device's address is the platform's with the first label replaced by the device ID, so `www.your-domain.com` gives `<deviceId>.your-domain.com`.

### Use a Custom SSL Certificate

Get a wildcard certificate for `*.your-domain.com`, which covers both `www.your-domain.com` and the device subdomains. Let's Encrypt issues wildcard certificates with DNS validation only.

Put the certificate (full chain) and its private key, both in PEM format, in `~/glkvm_cloud/certificate` under these names:

- `glkvm.cer` (Let's Encrypt's `fullchain.pem`)
- `glkvm.key` (Let's Encrypt's `privkey.pem`)

Without them, GLKVM Cloud generates a certificate on first start, which browsers do not trust. After renewing the certificate, copy the new files in and restart the services.

The ports devices connect to (5912 and 5915) don't use this certificate. They use one from the platform's own CA in `~/glkvm_cloud/database/pki`. Keep that directory and back it up: devices that joined with an access code trust that CA and lose access if it is replaced.

### Put the Domain in Access Codes (Optional)

Access codes point devices at `GLKVM_ACCESS_IP` by default. To have devices connect by the domain instead, so they keep working if the server's IP changes, set this in `~/glkvm_cloud/.env`, adding the line if it isn't there:

```env
DEVICE_ACCESS_HOST=www.your-domain.com
```

It applies to codes generated after the restart. Devices that already joined keep working.

### Restart the Services

After changing the certificate or `.env`, restart GLKVM Cloud:

```bash
cd ~/glkvm_cloud
docker compose down && docker compose up -d
```

Then open the platform at `https://www.your-domain.com`.
