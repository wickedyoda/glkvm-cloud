# Wiki source

These files are the source of truth for the GLKVM Cloud wiki. The rendered wiki lives at
<https://github.com/wickedyoda/glkvm-cloud/wiki>.

Edit the Markdown here, in a pull request, and then publish it — do not edit the wiki in the
browser, or the two copies diverge and nobody knows which one is current.

## Page order

| File | Purpose |
|---|---|
| `Home.md` | Landing page and index |
| `Installation.md` | Requirements, installer, manual Docker path |
| `Configuration-Reference.md` | Every configuration key and environment variable |
| `Ports-and-Firewall.md` | The five ports, exposure rules, the Docker publishing trap |
| `TLS-and-Certificates.md` | Web certificate versus deployment CA |
| `Reverse-Proxy.md` | Nginx, required headers, path-based device access |
| `Device-Onboarding.md` | Access codes, the legacy script, the handshake |
| `Authentication.md` | Local, LDAP, OIDC, roles, sessions |
| `Architecture.md` | Components, data flow, storage, startup sequence |
| `Security-Hardening.md` | Threat model, the four fixes, the checklist |
| `Operations.md` | Upgrade, backup, restore, logs, capacity |
| `Troubleshooting.md` | Symptom, cause, action |
| `Development.md` | Building, tests, layout |
| `CI-and-Releases.md` | Gates, image tags, nightly sync |
| `FAQ.md` | Short answers |
| `_Sidebar.md`, `_Footer.md` | Wiki chrome |

## Publishing

GitHub creates a wiki's git repository only when the first page is saved in the web UI. That
is a one-time manual step per repository:

1. Open <https://github.com/wickedyoda/glkvm-cloud/wiki> and click **Create the first page**.
2. Save it with any content — it is about to be overwritten.
3. Then publish this directory:

```bash
git clone https://github.com/wickedyoda/glkvm-cloud.wiki.git
cp docs/wiki/*.md glkvm-cloud.wiki/
rm glkvm-cloud.wiki/README.md        # this file is repository documentation, not a page
cd glkvm-cloud.wiki
git add . && git commit -m "docs: publish the wiki from docs/wiki" && git push
```

`_Sidebar.md` and `_Footer.md` are picked up automatically and render on every page.

## House rules

- Every claim must be checkable against the code or a real deployment. Where a behaviour is a
  change made in this fork rather than upstream, say so on the page.
- Never put a secret, token, password or connection string in a page. Render it `[REDACTED]`.
- Keep the page name and the `_Sidebar.md` link in step when adding a page.