# Device onboarding

A GL.iNet KVM joins the platform by one of two routes, decided entirely by its firmware:

| Firmware | Route | Port | Authentication |
|---|---|---|---|
| v1.11.0 or later | **Access code**, pasted into the device's own web UI | 5915 | Mutual TLS: the device checks the platform's CA, the platform checks the device's factory certificate |
| below v1.11.0 | **Script**, run in the device's terminal | 5912 | A shared token in the script, plus the platform's CA |

The access-code route is the one to use. The script route exists for devices that cannot be
upgraded, and it carries a platform-wide token, which makes it the weak link in the setup.

## Access codes

1. **Devices → Add Device → generate a code**, copy it.
2. On the device: open its local web UI (`https://<device-ip>`), go to **Self-hosted Cloud**,
   paste the code, save.
3. The device appears in the list within seconds.

Properties of a code:

- **One use.** Once a device consumes it, it is spent.
- **Twenty-four hours.** Expired codes are refused.
- **Any device.** A code is not bound to a serial number.
- **Contains the platform's CA and the address to dial** — `DEVICE_ACCESS_HOST` if set,
  otherwise `GLKVM_ACCESS_IP`.

A device already connected to a *different* self-hosted platform must be disconnected there
first; two platforms at once is refused.

Because the code carries the CA, generating codes after changing the platform's `pki/` gives
devices that trust the new CA while older devices trust the old one. Keep `pki/`.

## The legacy script

1. On the device, turn **GL.iNet Cloud** off. A device cannot be on both.
2. **Devices → Add Device → Script** tab, copy the script.
3. Run it in the device's terminal (SSH, or the terminal in its local web UI).
4. The device connects to `RTTYS_DEVICE_PORT` (5912) with `RTTYS_TOKEN`.

Operational facts that matter more than the steps:

- **The script contains the platform token.** Anyone holding it can add a device. Treat it
  like a password; do not paste it into tickets or chats.
- **It prints the CA fingerprint.** Compare it with the one shown in the dialog to be sure
  you are joining the platform you think you are.
- **Re-run the script after firmware security updates.** Scripts from older bundles do not
  verify the platform's certificate and stop working after firmware updates such as 1.10.3.
  Run the current script once on every script-added device.
- **A device previously added by access code is refused** until you delete it on the Devices
  page; then it rejoins by script within seconds.

## Migrating a device to access codes

Upgrade the device to v1.11.0+, then paste an access code on its **Self-hosted Cloud** page.
It keeps its ID and its group assignments, switches without going offline, and the script is
removed from the device.

When the last script-added device has moved:

```env
RTTYS_LEGACY_TOKEN_ACCESS=false
# RTTYS_TOKEN can then be removed
```

Restart. The 5912 listener no longer starts, the Script tab disappears, and port 5912 can be
closed at the firewall.

## The handshake, for when it does not work

Access-code join:

1. Device reads the code: platform host, device-port number, CA certificate.
2. Device connects to `:5915`, presents the CA-signed client certificate derived from the
   code and its own factory certificate.
3. Platform verifies the factory certificate against the device model's issuer, binds the
   serial to the account, and records the device.
4. Platform writes the device's record; the UI shows it.

Failure modes map to those steps:

| Symptom | Step | Cause |
|---|---|---|
| "Invalid or expired code" | 1 | Code used, older than 24h, or generated before a restart that changed the CA |
| Device never appears, platform logs a TLS error | 2–3 | Device cannot reach 5915 (security group, NAT), or `DEVICE_ACCESS_HOST` points somewhere unreachable |
| Device appears then disappears | 4 | Clock skew, or the device is still joined to another platform |
| Works on the LAN, not from outside | 2 | `GLKVM_ACCESS_IP` is the internal address, or a firewall drops 5915 |

Note the asymmetry in failure reporting: the device's own web UI reports almost nothing —
the actionable errors are in `docker compose logs rttys`.
