# Security hardening

This platform is, by design, an internet-facing service that holds credentials and gives
browsers access to devices' own operating systems. The threat model that matters:

| Attacker | Wants | Barrier |
|---|---|---|
| Anyone on the internet | The login page, the API | Authentication, and the exposure discipline below |
| Someone who can reach 5915 | To impersonate a device | Factory certificate (mTLS) |
| Someone who can reach 5912 | The platform's device channel | A shared token — the weakest link on the box |
| Someone on the path to the directory | LDAP service credentials | TLS verification |
| Someone who can read the database backup | Device control | File permissions and where backups live |

## What this fork changes

Four defects were found and fixed here; they are offered upstream as
[gl-inet/glkvm-cloud#54](https://github.com/gl-inet/glkvm-cloud/pull/54). On a stock upstream
build, all four are present.

### 1. Email header injection

Notification e-mail wrote display name, subject and recipients into the message headers
unmodified. A value containing CR/LF could append headers — `Bcc:` being the useful one for
an attacker — and the recipient list reached `net/smtp` unparsed, so one field could carry
several addresses.

Now: header values are stripped of CR/LF and trimmed, sender and recipients must parse as
bare addr-specs, and `SendMail` refuses to connect with an invalid address and names it.
Every value interpolated into the HTML body is escaped.

### 2. Unbounded reverse-proxy port

The device-access redirect parsed its port and cast it to `uint16` without a range check:
`:65536` became 0, `:70000` became 4464, negatives wrapped high. A typo redirected browsers
to a different service rather than failing.

Now: bounds-checked to 1–65535 at parse time.

### 3. LDAP TLS verification disabled

`InsecureSkipVerify: true` was unconditional, so anyone able to sit between the platform and
the directory could present any certificate and collect the bind credentials.

Now: verification is on. `GLKVM_LDAP_INSECURE_SKIP_VERIFY=1` is the explicit opt-out for
self-signed directories — visible in configuration, not buried in code.

### 4. Cookies marked Secure over plain HTTP

Session cookies were unconditionally `Secure`. Behind a TLS-terminating proxy that forwards
HTTP, the browser silently discards them: "remember this device" does nothing and logout
cannot clear the cookie.

Now: `Secure` is set when the request itself is TLS or `X-Forwarded-Proto: https`.

### The image

Runs as uid/gid **65532** with `CAP_NET_BIND_SERVICE` (so `:443` still binds unprivileged),
owns only `/home` and `/var/log`, ships its own entrypoint, template and schema, and declares
a `HEALTHCHECK` that reads the listen address from the rendered configuration.

## Checklist, in priority order

1. **Close 5912 when you can.** Set `RTTYS_LEGACY_TOKEN_ACCESS=false`, remove `RTTYS_TOKEN`,
   restart, close the port. This removes the only shared secret on the box.
2. **Set an allow-list on every sign-in route.** LDAP: `LDAP_ALLOWED_GROUPS`. OIDC: at least
   one of the four lists. Without them, any account the directory or IdP will authenticate
   gets in.
3. **Use a real certificate** — a self-signed one trains everyone to click through warnings,
   which is exactly the habit phishing needs.
4. **Do not expose the internal HTTP ports.** In proxy mode, `1443` and `10443` must not be
   reachable from the internet; Docker publishes past `ufw`, so control it at the security
   group or by binding to loopback.
5. **Back up `database/pki/` off-box** and restrict who can read the backup. Device control
   is the asset.
6. **Shorten `RTTYS_SESSION_TTL`** to something honest for the environment (e.g. `8h`).
7. **Keep the local admin account** as break-glass, with a long generated password, stored
   where you keep such things.
8. **Review who is `admin`.** The role can add devices and reach every one of them;
   operators see only their groups.
9. **Patch.** Watch the repository's Dependabot and code-scanning tabs — this fork runs both,
   plus `govulncheck`, Trivy, OSV and secret scanning in CI. See [CI and Releases](CI-and-Releases.md).

## What this platform does *not* give you

- **No MFA of its own.** OIDC inherits the provider's; LDAP and local do not have it.
- **No per-device authorisation beyond groups.** An operator with a device in their group can
  reach its terminal.
- **No audit trail export.** Sign-ins and device events are logged; there is no SIEM feed or
  immutable log.
- **No at-rest encryption of the database.** It is SQLite on disk — protect it with file
  permissions and full-disk encryption if the host warrants it.

Say these out loud when someone asks "is it secure": it is as secure as its exposure
discipline and its directory, because those are what actually gate access.

## Verifying the posture quickly

```bash
# what is actually listening and exposed
nmap -Pn -p 443,10443,5912,5915,3478 <server>

# is the legacy path still open?
docker compose exec rttys grep -E 'legacy-token-access|addr-dev' /home/rttys.conf

# do the cookies carry Secure over HTTPS?
curl -sI https://<server>/login | grep -i set-cookie
```
