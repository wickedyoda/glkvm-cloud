# Reverse proxy

Running GLKVM Cloud behind Nginx (or any proxy that forwards headers and WebSocket upgrades)
terminates TLS at the proxy and lets the UI share one HTTPS port with device access. The
platform then serves plain HTTP internally.

## What changes

| Setting | Value | Why |
|---|---|---|
| `REVERSE_PROXY_ENABLED` | `true` | Tells the platform it is behind TLS termination, so it builds external URLs from forwarded headers and marks cookies `Secure` accordingly |
| `RTTYS_WEBUI_PORT` | `1443` | Frees 443 for the proxy |
| `SELFHOST_WEBUI_URL` | `https://www.example.com` | The public URL; without it devices are given the internal port |
| `DEVICE_ENDPOINT_HOST` | `kvm.example.com` (optional) | Domain under which devices are opened when you want it distinct from the UI domain |

Two things do **not** move: devices still connect directly to `RTTYS_DEVICE_MTLS_PORT` and
`TURN_PORT`.

## Required headers

The platform reconstructs external URLs from these; omit one and you get redirects carrying
internal ports such as `:10443`.

```nginx
proxy_set_header Host                $host;
proxy_set_header X-Forwarded-Host    $host;
proxy_set_header X-Forwarded-Proto   $scheme;
proxy_set_header X-Forwarded-Port    $server_port;
proxy_set_header X-Real-IP           $remote_addr;
proxy_set_header X-Forwarded-For     $proxy_add_x_forwarded_for;
proxy_set_header Upgrade             $http_upgrade;
proxy_set_header Connection          $connection_upgrade;
```

`$connection_upgrade` comes from the `map` block at the top of the example:

```nginx
map $http_upgrade $connection_upgrade {
    default upgrade;
    ''      close;
}
```

## Two ways to reach a device

### Subdomain mode (default)

```
https://www.example.com          → platform UI      → proxy_pass 127.0.0.1:1443
https://<deviceId>.example.com   → device UI        → proxy_pass 127.0.0.1:10443
```

Needs `*.example.com` DNS and a wildcard certificate. Set `DEVICE_ENDPOINT_HOST` if the
device domain differs from the UI domain.

### Path mode

```
https://www.example.com/access/<deviceId>/  → device UI → proxy_pass 127.0.0.1:10443
```

One certificate, one DNS record. It takes the `/access/<id>` location block from
`docker-compose/nginx-reverse-proxy-example.conf` plus one change in the UI block:

```nginx
proxy_set_header X-KVM-Access-Style "path";
```

Caveats, from the example configuration's own comments:

- Only devices added with an **access code** are opened by path. Devices added with the
  legacy script keep their own hostname and still need the wildcard server block.
- Several devices can be open in one browser at once.
- It requires a proxy; it is not available when you open the platform by IP.

## Large uploads

Virtual media images are streamed to the device, not buffered by the proxy. The example sets:

```nginx
client_max_body_size 8g;
proxy_request_buffering off;
proxy_buffering off;
```

and long timeouts for the device block (`proxy_read_timeout 3600s`). Without them, an ISO
upload fails with 413 or times out mid-stream.

## Close the internal ports

`RTTYS_WEBUI_PORT` and `RTTYS_HTTP_PROXY_PORT` serve **plain HTTP**, and Docker publishes them
past host firewalls. In proxy mode they must not be reachable from the internet: not in the
cloud security group, and ideally bound to `127.0.0.1` in the compose file. See
[Ports and Firewall](Ports-and-Firewall.md).

## Order of operations when switching

1. Stop the stack; note that 443 is about to be taken by the proxy.
2. Set `REVERSE_PROXY_ENABLED=true`, `RTTYS_WEBUI_PORT=1443`, `SELFHOST_WEBUI_URL=...` in `.env`.
3. Start the stack; confirm `docker compose ps` shows the UI on 1443 locally:
   `curl -I http://127.0.0.1:1443`.
4. Install the proxy configuration, reload Nginx.
5. Verify: UI loads on the public domain, cookies are `Secure`, and opening a device produces
   a URL on the public domain with **no internal port**.
6. Only then close 443 on the platform side and lock down 1443.

## What a misconfiguration looks like

| Symptom | Cause |
|---|---|
| Device URL contains `:10443` | `X-Forwarded-Host`/`-Port`/`-Proto` missing, or `SELFHOST_WEBUI_URL` unset |
| Login loop | cookies not `Secure` while the browser is on HTTPS, or the proxy strips `X-Forwarded-Proto` |
| Remote control shows a spinner, terminal works | `X-KVM-Access-Style` and the `/access/` block disagree, or WebRTC cannot reach 3478 |
| 413 on ISO upload | `client_max_body_size` and buffering not configured |
