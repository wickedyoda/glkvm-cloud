# GLKVM Cloud — self-hosted KVM management

GLKVM Cloud lets an individual or a small organisation manage GL.iNet KVM devices from a
server they control. The devices dial out to the platform; nothing needs to be forwarded
to the devices, and no traffic passes through a third party.

It is built on [rttys](https://github.com/zhaojh329/rttys), with a Vue 3 web interface, a
device-facing TLS service, a WebRTC path through a bundled coturn, and optional LDAP or
OIDC sign-in.

This documentation set goes beyond the README: the full configuration reference, the
certificate model, the onboarding handshake, the hardening this fork carries, and the failure
modes with their causes. It lives in `docs/wiki/` and is read in the repository; start at the
[documentation index](README.md) if you are looking for a page not listed below.

> **Scope.** This is the `wickedyoda/glkvm-cloud` fork, tracking `gl-inet/glkvm-cloud` at
> v3.1.0. Four security fixes and a hardened image live here and have been offered upstream
> as [gl-inet/glkvm-cloud#54](https://github.com/gl-inet/glkvm-cloud/pull/54). Where this
> wiki describes a behaviour that is a fork change rather than upstream, it says so.

## What the platform does

| Capability | How it works |
|---|---|
| Remote KVM control | The browser reaches the device's own remote desktop through the platform's device-access service; WebRTC carries the video path, TURN relays it when direct connection fails |
| KVM terminal | A shell on the device's operating system, in the browser |
| Virtual media | Boot images uploaded through the browser and streamed to the device |
| Device and user groups | Device groups are assigned to user groups, so different people see different devices |
| Access-code onboarding | A one-shot code pasted into the device's own web UI; both sides prove identity with certificates |
| Directory sign-in | LDAP (Active Directory, OpenLDAP, FreeIPA) or any generic OIDC provider |
| Roles | `admin` and operator, assigned from the directory group or explicitly |

## Choosing how to read this wiki

**If you are installing it for the first time:** [Installation](Installation.md) → [Ports and firewall](Ports-and-Firewall.md) → [Certificates and TLS](TLS-and-Certificates.md) → [Device onboarding](Device-Onboarding.md).

**If you are hardening an existing install:** [Security hardening](Security-Hardening.md) → [Ports and firewall](Ports-and-Firewall.md) → [Reverse proxy](Reverse-Proxy.md).

**If something is broken:** [Troubleshooting](Troubleshooting.md) has a symptom-to-cause table; it is the fastest page here.

**If you are changing the code:** [Architecture](Architecture.md) → [Development](Development.md) → [CI and releases](CI-and-Releases.md).

## Pages

| Page | What it covers |
|---|---|
| [Installation](Installation.md) | Requirements, the one-line installer, the manual Docker path, first sign-in, post-install checklist |
| [Configuration Reference](Configuration-Reference.md) | Every configuration key and environment variable, with defaults and the reason each exists |
| [Ports and Firewall](Ports-and-Firewall.md) | The five ports, which must be public, which must not, and the Docker publishing trap |
| [Certificates and TLS](TLS-and-Certificates.md) | The two independent certificate chains, wildcard requirements, renewal |
| [Reverse Proxy](Reverse-Proxy.md) | Nginx in front, the required headers, subdomain versus path-based device access |
| [Device Onboarding](Device-Onboarding.md) | Access codes versus the legacy script, the mTLS handshake, migration, closing port 5912 |
| [Authentication](Authentication.md) | Local sign-in, LDAP, OIDC, roles, session lifetime |
| [Architecture](Architecture.md) | Components, data flow, storage layout, what is embedded in the binary |
| [Security Hardening](Security-Hardening.md) | The threat model, the four fixes in this fork, the checklist that matters |
| [Operations](Operations.md) | Upgrade, backup and restore, restart, logs, health, capacity |
| [Troubleshooting](Troubleshooting.md) | Symptom, cause, action — including every failure seen in the field |
| [Development](Development.md) | Building from source, the UI build, tests, repository layout |
| [CI and Releases](CI-and-Releases.md) | Nightly upstream sync, the gates that must pass, image tags |
| [FAQ](FAQ.md) | Short answers to the questions the other pages raise |

## Requirements at a glance

| Component | Minimum |
|---|---|
| CPU | 1 core |
| Memory | 1 GB |
| Storage | 40 GB (virtual media images dominate this) |
| Bandwidth | 3 Mbps |
| Device firmware | v1.11.0 or later for access codes; older firmware needs the legacy script |

Tested hosts: Ubuntu 22.04 and 24.04, Debian 12, AlmaLinux 8 and 9, Rocky Linux 8 and 9,
CentOS Stream 9. Ubuntu 20.04 and Debian 11 ship a Docker Compose too old to read the
deployment files; use the manual install with Compose 1.27+ or the `docker compose` plugin.

## Licence

GLKVM Cloud is offered under the **Business Source License 1.1**: free for non-production
use (development, testing, personal, academic) until the change date **2030-01-01**, after
which it becomes GPLv3. Commercial, production or SaaS hosting requires a commercial
licence from GL.iNet. See `LICENSE` in the repository for the binding text.
