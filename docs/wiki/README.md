# GLKVM Cloud — documentation

Long-form documentation for this repository, beyond the README's installation walk-through.
These pages are read here in the repository; the GitHub wiki is not used.

| Page | What it covers |
|---|---|
| [Home](Home.md) | Overview, feature map, requirements, licence — the entry point |
| [Installation](Installation.md) | Requirements, one-line installer, manual Docker path, first sign-in, post-install checklist |
| [Configuration Reference](Configuration-Reference.md) | Every configuration key and environment variable, with defaults |
| [Ports and Firewall](Ports-and-Firewall.md) | The five ports, exposure rules, the Docker publishing trap |
| [Certificates and TLS](TLS-and-Certificates.md) | The two independent certificate chains, wildcards, renewal |
| [Reverse Proxy](Reverse-Proxy.md) | Nginx in front, required headers, subdomain versus path-based device access |
| [Device Onboarding](Device-Onboarding.md) | Access codes versus the legacy script, the mTLS handshake, migration |
| [Authentication](Authentication.md) | Local sign-in, LDAP, OIDC, roles, session lifetime |
| [Architecture](Architecture.md) | Components, data flow, storage layout, startup sequence |
| [Security Hardening](Security-Hardening.md) | Threat model, the four fixes carried here, the priority checklist |
| [Operations](Operations.md) | Upgrade, backup and restore, restart, logs, capacity, moving hosts |
| [Troubleshooting](Troubleshooting.md) | Symptom, cause, action — quoting the real error strings |
| [Development](Development.md) | Building from source, the embedded UI, tests, repository layout |
| [CI and Releases](CI-and-Releases.md) | The gates that must pass, image tags, the nightly upstream sync |
| [FAQ](FAQ.md) | Short answers to the questions the other pages raise |

## House rules

- Every claim must be checkable against the code or a real deployment. Where a behaviour is a
  change made in this fork rather than upstream, the page says so — the four security fixes are
  described as fork changes and linked to
  [gl-inet/glkvm-cloud#54](https://github.com/gl-inet/glkvm-cloud/pull/54).
- Never put a secret, token, password or connection string on a page. Render it `[REDACTED]`.
- Links between pages use relative paths (`Installation.md`), so the pages render correctly in
  the repository's file view. Keep the filenames in PascalCase and this index in step when
  adding a page.