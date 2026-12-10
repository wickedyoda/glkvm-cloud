# Certificates and TLS

There are **two independent certificate chains** in GLKVM Cloud. Confusing them is the
single most common source of "the platform works but devices refuse to join" reports.

| Chain | Protects | Where it lives | Who trusts it |
|---|---|---|---|
| **Web certificate** | The UI on 443, and the proxied device UI on 10443 | `certificate/glkvm.cer` + `glkvm.key`, or generated at first start | The operator's browser |
| **Deployment CA** | The device port on 5915, and the identity of each device | `database/pki/`, created at first start | Every device that joined with an access code |

Replacing one has nothing to do with the other. Replacing the web certificate is routine.
Replacing the CA invalidates every access-code device at once.

## The web certificate

Without files in `certificate/`, the platform generates a self-signed certificate on first
start. Browsers do not trust it, so you get a warning — acceptable for a first look, not for
production.

To use your own, put both files in `~/glkvm_cloud/certificate/` in PEM form:

| File | Contents |
|---|---|
| `glkvm.cer` | The full chain (Let's Encrypt's `fullchain.pem`) |
| `glkvm.key` | The private key (`privkey.pem`) |

Then restart the services. Older bundles mounted the two files individually as
`/home/certificate/glkvm_cer` and `glkvm_key`; the current bundles mount the directory and
the platform looks for `glkvm.cer` / `glkvm.key` first, falling back to the older names.

### Wildcard is about device addresses, not vanity

Devices are opened at `https://<deviceId>.<platform-domain>:10443`, so if you want them on
your own domain you need `*.your-domain.com` — both a wildcard DNS record and a wildcard
certificate. Let's Encrypt issues wildcards only with DNS-01 validation.

Two ways to avoid a wildcard:

- Put a reverse proxy in front and switch device access to **path mode**:
  `https://www.example.com/access/<deviceId>/`. One certificate, one DNS record.
  See [Reverse Proxy](Reverse-Proxy.md).
- Keep opening devices by IP. Works, warns, and cannot be proxied by path.

## The deployment CA

At first start the platform creates a CA in `database/pki/` and issues itself a certificate
for the device port. Devices that join with an access code receive the CA in the access code
and verify the platform against it; the platform verifies each device by its **factory
certificate**, which is why the device port never needs a private key from the operator.

Consequences worth internalising:

- **Back up `database/pki/`.** Losing it does not break the platform — it breaks every
  device's trust. Each device has to be removed and re-onboarded.
- **Do not restore `pki/` from an old backup into a running install** that already issued
  device certificates: half the fleet will trust one CA and half the other.
- **Changing `DEVICE_ACCESS_HOST` is safe.** It changes the name in new access codes and in
  the port certificate's subject; the CA — the thing devices actually pin — stays the same,
  and already-joined devices keep working.

## Renewal

| Certificate | Renewal |
|---|---|
| Web certificate | Replace the two files in `certificate/`, restart. A `certbot renew` hook that copies `fullchain.pem` and `privkey.pem` into place and restarts the stack is the tidy version |
| Deployment CA | No expiry practice needed; the certificates it issues are long-lived. If you must rotate it, plan a full re-onboarding |

Because the platform reads the certificate only at start, a renewed certificate that is
copied into place has no effect until the container restarts. That is the usual cause of
"renewed, still expired in the browser".

## TLS between the platform and a directory

LDAP over TLS verifies the directory's certificate by default in this fork. A self-signed
directory needs `GLKVM_LDAP_INSECURE_SKIP_VERIFY=1` — an explicit, auditable decision
rather than the upstream default of skipping verification unconditionally.

## Quick checks

```bash
# what the platform serves on 443
openssl s_client -connect <server>:443 -servername <domain> </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -dates

# the CA devices pin (inside the container)
docker compose exec rttys ls -l /home/database/pki
```
