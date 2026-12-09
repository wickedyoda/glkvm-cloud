# Ports and firewall

Five ports. Two blocks of them, with different exposure rules — getting this wrong is the
most common way an installation is either unreachable or needlessly exposed.

| Port | Proto | Service | Public? | Purpose |
|---|---|---|---|---|
| 443 | TCP | `addr-user` | **yes** | Web UI and API |
| 10443 | TCP | `addr-http-proxy` | **yes** | Browser to device: remote control, terminal, virtual media |
| 5912 | TCP | `addr-dev` | only while legacy access is on | Devices below firmware v1.11.0, added by script, shared token |
| 5915 | TCP | `addr-dev-mtls` | **yes** | Devices added with an access code; each device presents its factory certificate |
| 3478 | TCP + UDP | coturn | **yes** | WebRTC relay when a direct path between browser and device fails |

No other application on the host may hold any of these ports. A conflict shows up as a bind
error in `docker compose logs` and a container that restarts.

## What "public" means here

Devices live anywhere on the internet, so 5915 and 3478 must be reachable from them.
10443 is reached by the operator's browser. 443 by everyone. 5912 only exists for old
firmware; when every device has moved to access codes, set
`RTTYS_LEGACY_TOKEN_ACCESS=false` and the port is closed by configuration — the listener
is not started, and the Script tab disappears from the UI.

## The Docker publishing trap

The compose file publishes ports on **all interfaces**, and Docker inserts its own
`iptables` rules ahead of the host's. A `ufw deny 1443` therefore does **not** stop a
container port from being reachable if the compose file published it.

That matters specifically in reverse-proxy mode, where the web UI and the device-access
service move to plain HTTP on internal ports (`1443`, `10443`). The rule is: do not publish
those ports to the internet at all — restrict them by not opening them in the cloud security
group, and by binding them to loopback in the compose file if the proxy runs on the same
host.

## Cloud security group

On AWS, Alibaba Cloud and similar, the instance's security group is the outer gate. Open
exactly:

```
443/tcp   0.0.0.0/0
10443/tcp 0.0.0.0/0
5915/tcp  0.0.0.0/0
3478/tcp  0.0.0.0/0
3478/udp  0.0.0.0/0
5912/tcp  0.0.0.0/0   # only while legacy devices remain
```

If you restrict 443 to an office range, remember that devices still need 5915 and 3478 from
wherever they are.

## Reverse-proxy mode changes the picture

| Port | Becomes |
|---|---|
| 443 | Nginx (or another proxy), not the platform |
| `RTTYS_WEBUI_PORT` (e.g. 1443) | plain HTTP, internal only |
| `RTTYS_HTTP_PROXY_PORT` (10443) | still needed — the proxy forwards device traffic to it |
| 5915, 3478 | unchanged: devices connect directly, never through the proxy |

The device port checks each device's certificate itself, so proxying it would remove the
guarantee without adding anything.

## Verifying exposure from outside

```bash
nmap -Pn -p 443,10443,5912,5915,3478 <server>
```

Anything `open` that you did not intend is either a compose publishing decision or a
security-group rule; check both, in that order.
