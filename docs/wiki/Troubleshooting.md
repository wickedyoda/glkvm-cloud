# Troubleshooting

Symptom first, cause second, action third. Everything below has been observed on real
installs; the error strings are quoted exactly so they can be searched.

## The platform will not start

| Log line | Cause | Action |
|---|---|---|
| `token is not set: set 'token' (RTTYS_TOKEN), or turn off legacy token access with 'legacy-token-access: false'` | `RTTYS_LEGACY_TOKEN_ACCESS=true` with an empty `RTTYS_TOKEN` | Set a token, or set legacy access to false |
| `permission denied` writing `/home/database/...` | The directory is not owned by uid 65532 | `sudo chown -R 65532:65532 ~/glkvm_cloud/database` |
| `open /home/database/schema.sql: no such file or directory` | Old image, or a volume created by hand | Use a current image; it seeds the schema itself |
| `open /var/log/rttys.log: permission denied` | Log directory not writable | Current images own `/var/log`; otherwise mount a writable path via `RTTYS_LOG` |
| `invalid RTTYS_ADMIN_NAME "..."` | Username has non-alphanumeric characters | Letters and digits only |
| `bind: address already in use` | Another process holds one of the five ports | `ss -lntp` and free it |
| `invalid RTTYS_SESSION_TTL value "..."` | Not a Go duration | `24h`, `12h`, `30m` |
| Container restarting loop, log empty | A required variable missing — coturn needs `TURN_USER`/`TURN_PASS`, the platform needs `RTTYS_PASS` | `docker compose config` shows the resolved environment |

## The UI does not load

| Observation | Cause | Action |
|---|---|---|
| `docker compose ps` shows `restarting` | See the table above; almost always a missing required variable | `docker compose logs rttys` |
| Browser warns about the certificate | Self-generated certificate | Expected; install a real one ([Certificates and TLS](TLS-and-Certificates.md)) |
| Reachable on the LAN, not from the internet | 443 not open in the cloud security group, or the DNS record is wrong | `nmap -Pn -p 443 <server>` from outside |
| Login page loops back to `/login` | Cookies rejected — proxy terminates TLS but `X-Forwarded-Proto` is missing, or the browser is on HTTP | Add the header; check for a `Secure` cookie on an HTTPS page |
| 502 from the proxy | Proxy points at the wrong port, or the platform is on 1443 and `SELFHOST_WEBUI_URL` is unset | `curl -I http://127.0.0.1:1443` on the host |

## Devices will not join

| Observation | Cause | Action |
|---|---|---|
| "Invalid or expired code" on the device | Code already used, older than 24 h, or the CA changed since it was issued | Generate a fresh code |
| Device never appears; `rttys` logs a TLS error | 5915 not reachable from the device, or `DEVICE_ACCESS_HOST` names an address the device cannot resolve | `nmap -Pn -p 5915 <server>` from the device's network |
| Device appears, then vanishes | Device still joined to another platform, or its clock is far off | Disconnect it from the other platform first |
| Device refuses the script | It joined before by access code | Delete the device on the Devices page, then run the script |
| Script stops working after a firmware update | An old script that does not verify the platform certificate (pre-1.10.3 bundles) | Run the current script once on the device |
| Works on the LAN only | `GLKVM_ACCESS_IP` is the internal address, so codes carry an address the outside device cannot reach | Set it to the public address, or set `DEVICE_ACCESS_HOST` |

## Remote control misbehaves

| Observation | Cause | Action |
|---|---|---|
| Terminal works, video is black or spins | WebRTC cannot reach the TURN server on 3478/UDP | Open 3478 TCP **and** UDP; confirm `GLKVM_ACCESS_IP` is correct |
| Device URL contains `:10443` | Forwarded headers missing behind a proxy, or `SELFHOST_WEBUI_URL` unset | See [Reverse Proxy](Reverse-Proxy.md) |
| Video quality collapses on mobile networks | Relay path, limited uplink | Expected on symmetric NAT; bandwidth is the constraint |
| Virtual media upload fails with 413 | Proxy body-size limit and buffering | `client_max_body_size 8g`, `proxy_request_buffering off` |

## Directory sign-in breaks

| Observation | Cause | Action |
|---|---|---|
| LDAP login fails with a certificate error | This fork verifies the directory certificate; the directory is self-signed | Install a proper certificate, or set `GLKVM_LDAP_INSECURE_SKIP_VERIFY=1` deliberately |
| LDAP binds but the user is refused | Allow-list | Check `LDAP_ALLOWED_GROUPS` / `LDAP_ALLOWED_USERS`; empty groups list means "any authenticated user" |
| User signs in but has no admin rights | Not in the admin group | `LDAP_ADMIN_GROUP` / `OIDC_ADMIN_GROUP` |
| OIDC returns `redirect_uri mismatch` | The provider has a different callback registered | It must be `https://<platform>/auth/oidc/callback` exactly |
| OIDC signs in but lands on an error page | No allow-list matched, or the provider returns no `email` claim while `OIDC_ALLOWED_USERS` is set | Check the claims; widen the list or the scopes |
| Everyone can sign in | No allow-list configured | Set at least one |

## "Outdated deployment bundle"

The platform detects a bundle older than v3.0 — its template has no `addr-dev-mtls`, so the
compose file cannot publish 5915. Devices on access codes cannot join. Update the deployment
files, not just the image.

## Health check reports unhealthy

The `HEALTHCHECK` reads `addr-user` from the rendered configuration and probes that port.

```bash
docker compose exec rttys cat /home/rttys.conf | grep addr-user
docker compose exec rttys wget -qO- http://127.0.0.1:<port>/ >/dev/null && echo serving
```

If the port is right and nothing is serving, the process failed after binding to the log —
read the log.

## Collecting evidence for a bug report

```bash
docker compose ps
docker compose logs --tail=200 rttys coturn > /tmp/glkvm-logs.txt
docker compose exec rttys cat /home/rttys.conf | sed -E 's/(password|token):.*/\1: [REDACTED]/'
```

**Redact before pasting anywhere**: `.env` holds the admin password, the device token, TURN
credentials and the LDAP/OIDC secrets; `rttys.conf` holds the same, rendered.
