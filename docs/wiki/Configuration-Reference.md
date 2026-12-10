# Configuration reference

The platform has two configuration layers, and knowing which one owns a value prevents most
of the confusion this page exists to remove:

1. **The rendered configuration file.** The container entrypoint reads
   `templates/rttys.conf.tmpl`, substitutes every `{{VARIABLE}}` placeholder from the
   environment, and writes `/home/rttys.conf`. The application reads that file. The path can
   be changed with `RTTYS_CONF`.
2. **Direct environment overrides.** A smaller set of variables is read straight from the
   process environment by the application itself, after the file is parsed. These win over
   the file, and several of them exist precisely because they must not sit in a file.

If you edit `rttys.conf` by hand inside the container, the next `docker compose up` re-renders
it. Change `.env` instead.

## Listen addresses

| Key (YAML) | Environment | Default in bundle | Meaning |
|---|---|---|---|
| `addr-user` | `RTTYS_WEBUI_PORT` | `:443` | Web UI and API. TLS with the platform certificate |
| `addr-http-proxy` | `RTTYS_HTTP_PROXY_PORT` | `:10443` | Device access service — the browser's path to a device's own UI |
| `addr-dev` | `RTTYS_DEVICE_PORT` | `:5912` | Devices on firmware below v1.11.0, added by script, authenticated by shared token |
| `addr-dev-mtls` | `RTTYS_DEVICE_MTLS_PORT` | `:5915` | Devices added with an access code, authenticated by factory certificate |

## Identity and sign-in

| Key | Environment | Default | Meaning |
|---|---|---|---|
| `password` | `RTTYS_PASS` | none — required | Password of the local admin account |
| `admin-name` | `RTTYS_ADMIN_NAME` | `admin` | Local admin username. Must match `^[a-zA-Z0-9]+$`; anything else aborts startup |
| `local-auth` | — | `true` | Keep the username/password form available. With OIDC, turning it off is a separate decision from enabling OIDC |
| `auth-session-ttl` | `RTTYS_SESSION_TTL` | `24h` | Session lifetime as a Go duration (`30m`, `12h`). A malformed value aborts startup |
| `allow-origins` | — | `false` | Permit cross-origin requests. Leave off unless something specific needs it |

**Secrets never belong in the YAML.** `LDAP_BIND_PASSWORD` and `OIDC_CLIENT_SECRET` are read
only from the environment: the file parser deliberately does not read them, so they cannot
leak into a config file, a backup of one, or a log line that prints the parsed structure.

## LDAP

| Key | Environment | Meaning |
|---|---|---|
| `ldap-enabled` | `LDAP_ENABLED` | Turn directory sign-in on |
| `ldap-server` | `LDAP_SERVER` | Hostname or IP of the directory |
| `ldap-port` | `LDAP_PORT` | 389, or 636 with `ldap-use-tls` |
| `ldap-use-tls` | `LDAP_USE_TLS` | Wrap the connection in TLS. Certificates are **verified** in this fork; `GLKVM_LDAP_INSECURE_SKIP_VERIFY=1` is the explicit opt-out for self-signed directories |
| `ldap-bind-dn` | `LDAP_BIND_DN` | Service account used to search |
| — | `LDAP_BIND_PASSWORD` | Its password. Environment only |
| `ldap-base-dn` | `LDAP_BASE_DN` | Where the search starts |
| `ldap-user-filter` | `LDAP_USER_FILTER` | Search filter containing `%s` for the username |
| `ldap-allowed-groups` | `LDAP_ALLOWED_GROUPS` | Comma-separated group CNs allowed to sign in; empty allows every LDAP user |
| `ldap-allowed-users` | `LDAP_ALLOWED_USERS` | Comma-separated usernames allowed in |
| `ldap-admin-group` | `LDAP_ADMIN_GROUP` | Members of these groups get the `admin` role; everyone else is an operator |
| `ldap-admin-users` | `LDAP_ADMIN_USERS` | Usernames promoted to `admin` regardless of group |

Working filters, per directory:

| Directory | `ldap-user-filter` |
|---|---|
| Active Directory | `(&(objectClass=person)(sAMAccountName=%s))` |
| OpenLDAP | `(&(objectClass=inetOrgPerson)(uid=%s))` |
| FreeIPA | `(&(objectClass=person)(uid=%s))` |
| Generic | `(uid=%s)` |

## OIDC

Any standards-compliant provider works; the client is generic, not provider-specific.

| Key | Environment | Meaning |
|---|---|---|
| `oidc-enabled` | `OIDC_ENABLED` | Turn OIDC on |
| `oidc-primary-login` | `OIDC_PRIMARY_LOGIN` | Offer OIDC first on the login page; the password form stays one click away. Has no effect unless OIDC is enabled |
| `oidc-generic-issuer` | `OIDC_ISSUER` | Issuer URL, used for discovery and token validation |
| `oidc-generic-client-id` | `OIDC_CLIENT_ID` | Client ID |
| — | `OIDC_CLIENT_SECRET` | Client secret. Environment only |
| `oidc-generic-auth-url` | `OIDC_AUTH_URL` | Authorisation endpoint |
| `oidc-generic-token-url` | `OIDC_TOKEN_URL` | Token endpoint |
| `oidc-generic-redirect-url` | `OIDC_REDIRECT_URL` | Must be `https://<platform>/auth/oidc/callback`. The path is fixed by the application |
| `oidc-generic-scopes` | `OIDC_SCOPES` | Space- or comma-separated. Default `openid profile email` when enabled |
| `oidc-generic-allowed-users` | `OIDC_ALLOWED_USERS` | Exact e-mail addresses, or a domain as `@example.com` |
| `oidc-generic-allowed-subs` | `OIDC_ALLOWED_SUBS` | Stable subject identifiers |
| `oidc-generic-allowed-usernames` | `OIDC_ALLOWED_USERNAMES` | `preferred_username` or `name` values |
| `oidc-generic-allowed-groups` | `OIDC_ALLOWED_GROUPS` | Group claims |
| `oidc-admin-group` | `OIDC_ADMIN_GROUP` | Groups granting the `admin` role |
| `oidc-admin-users` | `OIDC_ADMIN_USERS` | Users granted `admin` by username or e-mail |

All whitelists are optional. With none set, any account the provider will authenticate can
sign in — which is rarely what you want on an internet-facing install; set at least
`OIDC_ALLOWED_USERS` or `OIDC_ALLOWED_GROUPS`.

## WebRTC and TURN

| Key | Environment | Meaning |
|---|---|---|
| `webrtc-ip` | `GLKVM_ACCESS_IP` | Address handed to browsers as the TURN endpoint. Empty triggers detection at container start (ipify, ifconfig.me, then OpenDNS), falling back to `127.0.0.1` — the fallback is why an unreachable video path is usually a wrong or undetectable access IP |
| `webrtc-port` | `TURN_PORT` | 3478 |
| `webrtc-username` | `TURN_USER` | coturn credential |
| `webrtc-password` | `TURN_PASS` | coturn credential |

## Device addressing and proxy mode

| Key | Environment | Meaning |
|---|---|---|
| `device-access-host` | `DEVICE_ACCESS_HOST` | Host devices dial for the mTLS port. Goes into access codes and the device-port certificate. Empty = `GLKVM_ACCESS_IP` |
| `selfhost-webui-url` | `SELFHOST_WEBUI_URL` | Public URL written to the device so its local page can link back. Empty = derived from `WEB_UI_HOST`, `DEVICE_ACCESS_HOST` or `GLKVM_ACCESS_IP` |
| — | `REVERSE_PROXY_ENABLED` | `true` when TLS is terminated in front. Read from the environment only |
| — | `DEVICE_ENDPOINT_HOST` | Proxied deployments: the domain under which devices are opened. Only effective with the flag above |
| — | `WEB_UI_HOST` | Restrict which domain may reach the UI. Requests on other names are refused |
| `legacy-token-access` | `RTTYS_LEGACY_TOKEN_ACCESS` | Keep `addr-dev` open for old firmware. Default `true` in the bundle |
| `token` | `RTTYS_TOKEN` | The shared token those devices present. Required while legacy access is on |

## Logging and diagnostics

| Key | Environment | Meaning |
|---|---|---|
| `log` | `RTTYS_LOG` | Log file path. Default `/var/log/rttys.log` in the image |
| `log-level` | `RTTYS_LOG_LEVEL` | `debug`, `info`, `warn`, `error` |
| `verbose` | `RTTYS_VERBOSE` | Boolean; more detail than `log-level` alone |
| `pprof-addr` | — | Expose Go profiling endpoints on this address. Development only — it is unauthenticated |

## Webhooks, proxy redirects

| Key | Meaning |
|---|---|
| `dev-hook-url` | POST a JSON body to this URL when a device connects or disconnects |
| `user-hook-url` | POST when a user signs in |
| `http-proxy-redir-url`, `http-proxy-redir-domain` | Redirect device-access requests to another origin. In this fork the port component is bounds-checked before use, so a typo fails instead of silently redirecting elsewhere |

## HTTP proxy port validation

`addr-http-proxy` accepts `:443`, `:1`, `:65535`, or a bare IP. Values outside 1–65535, and
non-numeric ports, are rejected at parse time. Before this fork's fix, `:65536` wrapped to 0
and `:70000` to 4464 through an unchecked `uint16` cast.

## Precedence, in one line

Environment override (the direct-read set: admin name, log, TTL, secrets, proxy and host
settings) → rendered YAML (everything the template substitutes) → built-in defaults.
