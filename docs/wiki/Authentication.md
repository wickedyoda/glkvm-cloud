# Authentication

Three sign-in methods can be active at once: local accounts, LDAP, and OIDC. Two roles
exist — `admin` and operator — and the directory decides who gets which.

## Local sign-in

| Setting | Value |
|---|---|
| Username | `admin`, or `RTTYS_ADMIN_NAME` (letters and digits only) |
| Password | `RTTYS_PASS` |
| Session | `RTTYS_SESSION_TTL`, default `24h` |

There is exactly one local account. It is the break-glass path: if LDAP or OIDC breaks, it
still works, so do not disable it (`local-auth: false`) without another way in.

## LDAP

```env
LDAP_ENABLED=true
LDAP_SERVER=dc01.example.com
LDAP_PORT=636
LDAP_USE_TLS=true
LDAP_BIND_DN=cn=svc-glkvm,ou=service,dc=example,dc=com
LDAP_BIND_PASSWORD=[REDACTED]
LDAP_BASE_DN=ou=people,dc=example,dc=com
LDAP_USER_FILTER=(&(objectClass=person)(sAMAccountName=%s))
LDAP_ALLOWED_GROUPS=KVM-Users
LDAP_ADMIN_GROUP=KVM-Admins
```

How it resolves a login:

1. Bind as the service account.
2. Search `LDAP_BASE_DN` with `LDAP_USER_FILTER`, substituting the username for `%s`.
3. Bind as the found DN with the supplied password — this is the actual authentication.
4. Apply the allow-list: `LDAP_ALLOWED_GROUPS` / `LDAP_ALLOWED_USERS`. Empty group list means
   every authenticated directory user is allowed in.
5. Assign the role: `admin` for members of `LDAP_ADMIN_GROUP` or names in
   `LDAP_ADMIN_USERS`; operator otherwise.

Notes that save an afternoon:

- The password is read from the environment, never the YAML, so it cannot leak through a
  config backup.
- Certificates are verified in this fork. A self-signed directory needs
  `GLKVM_LDAP_INSECURE_SKIP_VERIFY=1`.
- Group membership is resolved at login. A user moved out of `KVM-Admins` loses admin on
  next sign-in, not instantly.
- `LDAP_USE_TLS` wraps the connection (StartTLS-style); port 636 with TLS is the common pair.

## OIDC

Any provider that speaks OIDC discovery: Keycloak, Authentik, Entra ID, Google, Okta,
Pocket ID.

```env
OIDC_ENABLED=true
OIDC_PRIMARY_LOGIN=true
OIDC_ISSUER=https://auth.example.com/realms/home
OIDC_CLIENT_ID=glkvm-cloud
OIDC_CLIENT_SECRET=[REDACTED]
OIDC_AUTH_URL=https://auth.example.com/realms/home/protocol/openid-connect/auth
OIDC_TOKEN_URL=https://auth.example.com/realms/home/protocol/openid-connect/token
OIDC_REDIRECT_URL=https://kvm.example.com/auth/oidc/callback
OIDC_SCOPES="openid profile email"
OIDC_ALLOWED_USERS=alice@example.com
OIDC_ALLOWED_GROUPS=glkvm-admins,glkvm-operators
OIDC_ADMIN_GROUP=glkvm-admins
```

Register `https://<platform>/auth/oidc/callback` as the redirect URI at the provider. The
path is fixed by the application; changing it breaks the flow.

`OIDC_PRIMARY_LOGIN` only changes the *presentation* of the login page — OIDC first, with
the password form one click behind a link. It has no effect unless OIDC is enabled, and it
does not disable local sign-in.

Four independent allow-lists exist (`…ALLOWED_USERS`, `…ALLOWED_SUBS`,
`…ALLOWED_USERNAMES`, `…ALLOWED_GROUPS`). At least one should be set on an
internet-facing deployment; with none set, **any** account the provider will authenticate
can sign in.

Whitelist matching:

| List | Matches |
|---|---|
| `OIDC_ALLOWED_USERS` | Exact e-mail address, or a domain written `@example.com` |
| `OIDC_ALLOWED_SUBS` | The stable `sub` claim |
| `OIDC_ALLOWED_USERNAMES` | `preferred_username`, falling back to `name` |
| `OIDC_ALLOWED_GROUPS` | Group claim values |

Role assignment mirrors LDAP: `OIDC_ADMIN_GROUP` / `OIDC_ADMIN_USERS` grant `admin`;
everyone else gets operator.

## Sessions and cookies

- Session lifetime is fixed by `RTTYS_SESSION_TTL`; there is no sliding renewal to configure.
- Session cookies are marked `Secure` **only when the request is secure** — real TLS, or
  `X-Forwarded-Proto: https` behind a proxy. Before this fork's fix they were unconditionally
  `Secure`, which silently broke "remember this device" on plain-HTTP proxied deployments.
- Sign-out clears the session cookie.

## Choosing between them

| Situation | Use |
|---|---|
| One or two operators, no directory | Local account only |
| Corporate directory, groups already exist | LDAP; map `KVM-Admins` to admin |
| SSO across services, MFA handled centrally | OIDC; the platform inherits the provider's MFA |
| Regulated environment | OIDC with group-based admin and a short `RTTYS_SESSION_TTL` |

LDAP and OIDC can be enabled together, though a directory plus an IdP usually means one of
them is redundant. The local account is worth keeping either way.
