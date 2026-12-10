# Architecture

GLKVM Cloud is a single Go binary that serves an embedded web UI, plus a coturn container.
Everything else — database, certificate authority, uploads, logs — is files on disk.

```
                       ┌─────────────────────────────┐
  operator's browser ──┤ :443   web UI + API (TLS)   │
                       │                             │
                       ├───────── :10443 ────────────┤   device access service
                       │  (proxied device UI:        │   remote control, terminal,
                       │   remote control, terminal, │   virtual media
                       │   virtual media)            │
                       └───────────┬─────────────────┘
                                   │
                   ┌───────────────┴──────────────┐
                   │      rttys server (Go)       │
                   │  SQLite · deployment CA ·    │
                   │  session store · embedded UI │
                   └───┬──────────────────────┬───┘
                       │ :5915 (mTLS)         │ :5912 (token, legacy)
                 ┌─────┴─────┐          ┌─────┴─────┐
                 │ KVM (new  │          │ KVM (old  │
                 │ firmware) │          │ firmware) │
                 └───────────┘          └───────────┘

  browser ◄──────── WebRTC ────────►  device   (relayed by coturn on :3478 when direct fails)
```

## Components

| Component | Technology | Role |
|---|---|---|
| Platform server | Go 1.26, gin, zerolog | Web UI and API, device connections, sessions, database |
| Web UI | Vue 3 + Ant Design Vue, embedded in the binary | Everything the operator sees |
| Database | SQLite (pure-Go driver) | Devices, users, groups, sessions, settings |
| Deployment CA | Generated at first start, `database/pki/` | Signs the device-port certificate; pinned by devices |
| coturn | `coturn/coturn` | TURN relay for the WebRTC video path |
| rttys protocol | Derived from [rttys](https://github.com/zhaojh329/rttys) | Device ↔ platform channel: control, terminal, file transfer |

## Why the video path needs a relay at all

The remote desktop is WebRTC. Browsers and devices try a direct path first (ICE); when both
sit behind symmetric NAT — the normal case on corporate networks and mobile — the media is
relayed by coturn on 3478. So 3478 is not optional tuning: without it, certain networks get a
black screen while the terminal, which uses the ordinary device channel, keeps working. That
asymmetry ("terminal fine, video stuck") is the signature of a TURN reachability problem.

## Port-to-function map

| Port | Function | Authentication |
|---|---|---|
| 443 | Operator UI and API | Session cookie, local/LDAP/OIDC |
| 10443 | Operator's browser to a device's own UI | Platform session |
| 5915 | Device to platform | Mutual TLS: factory device certificate + deployment CA |
| 5912 | Legacy device to platform | Shared token (and the CA, for newer scripts) |
| 3478 | WebRTC relay | TURN long-term credentials (`TURN_USER`/`TURN_PASS`) |

## Storage layout

| Path (container) | Contents | Back up? |
|---|---|---|
| `/home/database/glkvm.db` (SQLite) | All state | **Yes** |
| `/home/database/pki/` | Deployment CA and device-port certificate | **Yes — irreplaceable** |
| `/home/database/uploads/` | Virtual media and firmware images | Optional; large |
| `/home/rttys.conf` | Rendered configuration | No; regenerated at start |
| `/var/log/rttys.log` | Application log | No |
| `/home/certificate/` | `glkvm.cer`, `glkvm.key` | Yes, if you supplied them |

## The binary embeds the UI

`ui/embed.go` declares `//go:embed all:dist`, so a Go build fails unless `ui/dist` exists.
That is why `make build-*` depends on `make ui` in practice, and why CI builds the frontend
before the backend. A binary without the embedded assets starts and serves 404s.

## Startup sequence

1. Entrypoint resolves `GLKVM_ACCESS_IP` if empty — ipify, then ifconfig.me, then OpenDNS,
   falling back to `127.0.0.1`.
2. It renders `/home/rttys.conf` from `/tpl/rttys.conf.tmpl`, substituting `{{VAR}}`
   placeholders, and seeds `/home/database/schema.sql` on a fresh volume.
3. The Go process loads the file, applies environment overrides, opens SQLite, creates or
   loads the CA in `pki/`, then binds its listeners.
4. It issues (or reloads) the web certificate and starts serving.

Anything that fails in steps 1–3 appears in the log before any listener binds — which is why
`docker compose logs rttys` is the first place to look, not the browser.

## Scale and limits

| Dimension | Practical limit |
|---|---|
| Concurrent remote-control sessions | Bounded by bandwidth and coturn, not by the process |
| Devices | Hundreds on one 1-core host; SQLite is not the constraint at that size |
| Storage | Virtual media dominates; each uploaded image is kept |
| HA | None. One instance, one database. Backups are the recovery story |

There is no clustering, no shared session store, and no horizontal scaling path inside the
product. A second instance is a second independent platform.
