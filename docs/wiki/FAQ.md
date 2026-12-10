# FAQ

**Does traffic pass through GL.iNet?**
No. The platform runs on your server; devices dial out to it. WebRTC media goes
browser ↔ device, relayed by your own coturn when a direct path fails.

**Do I need a public IP?**
Yes. Devices connect inbound to 5915 and to 3478, so the server must be reachable. A dynamic
DNS name plus `DEVICE_ACCESS_HOST` handles a changing address for new access codes.

**Can it run on a Raspberry Pi?**
arm64 images exist, so technically yes. 40 GB of storage and the TURN relay make it a poor
fit for an SD card; an SSD and 2 GB of RAM are the realistic floor.

**Do I need a wildcard certificate?**
Only if you want devices on your own domain by subdomain (`<deviceId>.example.com`). Path mode
behind a proxy needs one certificate and one DNS record. Opening devices by IP needs neither,
only the self-signed warning.

**Can two platforms manage the same device?**
No. A device must be disconnected from one before joining another.

**What happens to my devices if I lose the server?**
They keep their trust anchored to the deployment CA. Restore `database/` — including `pki/` —
and they reconnect. Restore without `pki/`, or rebuild from scratch, and every device must be
removed and re-onboarded.

**Is the database encrypted?**
No. It is SQLite on disk. File permissions and full-disk encryption are the controls.

**Can I have more than one admin?**
Yes, through LDAP or OIDC groups (`LDAP_ADMIN_GROUP`, `OIDC_ADMIN_GROUP`) or explicit user
lists. The local account is a single break-glass login; it cannot be duplicated.

**Does it support MFA?**
Only what the identity provider gives you. OIDC inherits the provider's MFA; LDAP and local
sign-in have none of their own.

**Why do my device URLs include `:10443`?**
The platform is behind a proxy without the forwarded headers it needs, or `SELFHOST_WEBUI_URL`
is unset. See [Reverse Proxy](Reverse-Proxy.md).

**Why is video black while the terminal works?**
WebRTC cannot reach the TURN server. 3478 must be open for **both** TCP and UDP, and
`GLKVM_ACCESS_IP` must be the address browsers can reach.

**Can I move the platform to another host without touching devices?**
Yes — move `database/`, `certificate/` and `.env`, then repoint DNS. The CA moves with the
database, so device trust survives.

**Does the platform phone home?**
The entrypoint resolves the public IP through `api.ipify.org` / `ifconfig.me` when
`GLKVM_ACCESS_IP` is empty, and falls back to OpenDNS. Set `GLKVM_ACCESS_IP` explicitly to
avoid the lookup entirely.

**Is it free?**
Business Source License 1.1: free for development, testing, personal and academic use.
Production, commercial and SaaS hosting need a commercial licence from GL.iNet until
2030-01-01, when it becomes GPLv3.

**Why does `go build` fail with `pattern all:dist`?**
The UI is not built. Run `make ui` first — the binary embeds `ui/dist`.

**Why is the deeper documentation not in the README?**
The README answers "how do I install this". These pages in `docs/wiki/` answer "why does it
behave this way, and what do I do when it does not" — configuration reference, certificate
model, onboarding handshake, failure modes. Keeping them separate stops the README becoming a
manual nobody reads to the end.
