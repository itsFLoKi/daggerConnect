<div align="right">

**English** | **[فارسی](../fa/troubleshooting.md)** | **[Home](../../README.md)**

</div>

# Troubleshooting & Tuning Guide

Quick diagnostics and fixes for the most common DaggerConnect issues.

---

## 1. Checking Logs First

Always start by checking the live service logs on **both** Server and Client:

```bash
# Via systemd
systemctl status <service>.service
journalctl -u <service>.service -n 50 --no-pager

# Follow live logs
journalctl -u <service>.service -f
```

Or use **`setup.sh` → Option `6` (Recent Logs) / Option `7` (Live Logs)**.

A healthy tunnel logs:
```text
[INFO]  Tunnel Started . DC v5.2.0-stable
[INFO]  Transport : quantum
[INFO]  Ready , Waiting For Client ...   (Server) / Ready , Connecting To Server ... (Client)
[INFO]  Connected !
```

---

## 2. Common Issues & Solutions

### Launcher Fails to Start (`#D80B415F`)
- **Cause:** Outdated `DaggerLauncher` binary, unreachable license authority, or mismatched server IP / PSK.
- **Fix:**
  1. Run **`setup.sh` → Option `10` (Update Launcher)** (make sure `/usr/local/bin/DaggerLauncher --version` reports `1.4.1` or newer).
  2. Verify the Server's public IPv4 matches your registered license IP in [@DaggerConnectBot](https://t.me/DaggerConnectBot).
  3. On multi-IP or NAT servers, confirm `Environment=DC_SERVER_PUBLIC_IP=<YOUR_PUBLIC_IP>` is set accurately in `/etc/systemd/system/<service>.service`, then run `systemctl daemon-reload && systemctl restart <service>.service`.

### Tunnel Starts but Never Prints `Connected !` (`handshake failed: timeout`)
- **Check Firewall:** Ensure the tunnel listen port (TCP and/or UDP depending on transport) is open on the listening server (`ufw status`, `iptables -S`).
- **Check Mismatched Settings:** Verify **both** sides have the exact same:
  - `transport` (and `quantum.mode` / `quantum.block` / `quantum.profile` or `ipx.profile`)
  - `psk` and `profile_id`
  - `direction` (`reverse` vs `direct`)
  - `ws_settings.path` (for `ws`/`wss`) or `xhttp.path` + `xhttp.cdn.enabled` (for `xhttp`/`xhttps`)
- **Check Direct Connectivity:** Run **[LinkTest](linktest.md)** to verify which protocols actually pass between your two servers.

### Multi-IP Server Uses the Wrong Public IP
When a server has multiple IPv4 addresses on `eth0`, confirm which IP is set in `/etc/systemd/system/<service>.service`:
```ini
Environment=DC_SERVER_PUBLIC_IP=203.0.113.10
```
After editing a `.service` file, always reload systemd:
```bash
systemctl daemon-reload
systemctl restart <service>.service
```

### Multiple Tunnels Interfere With Each Other
- Assign a distinct **`profile_id`** (e.g. `"t1"`, `"t2"`) to each Server+Client pair.
- Use separate tunnel listen ports and non-overlapping forwarded `bind` ports.
- If using **Virtual IP**, ensure every tunnel uses its own `/30` subnet and unique `virtual_ip.name` (`dcvip0`, `dcvip1`, ...).

### `xhttp` / `xhttps` Behind Cloudflare Does Not Connect
- Verify `cdn.port` equals `cdn.origin_bind` port and is one of Cloudflare's supported ports (`443, 2053, 2083, 2087, 2096, 8443` for HTTPS; `80, 8080, 8880, 2052, 2082, 2086, 2095` for HTTP).
- Verify DNS `A` record points to the **Client** with **Proxied (orange cloud)** enabled.
- If you see `Refused a peer: client says it is ""`, set `"public_ip": "CLIENT_PUBLIC_IP"` inside `paths[0]` on the Client.
- See the full checklist in **[xHTTP Guide](xhttp.md)**.

### `tun` Interface Fails to Create
- Ensure `iproute2` (`ip` command) is installed and `/dev/net/tun` exists (`ls -l /dev/net/tun`).
- Ensure `tun.name` is unique (1–15 chars) and `tun.local_addr` / `tun.remote_addr` are mirrored on the peer.

---

## 3. Performance Tuning Tips

- **Benchmark first:** Always run **LinkTest (Option `11`)** before guessing a transport — link quality varies significantly between providers and directions (`reverse` vs `direct`).
- **Quantum MTU:** Default `1350` works on most 1500-MTU links. If applications stall on large pages/media, lower `quantum.mtu` to `1280` or `1300` on both sides.
- **Single-Stream Speed on High-RTT Links:** Increase `dc.window_bytes` (e.g. `2097152` = 2 MB) to raise the single-connection throughput ceiling (`window / RTT`).
- **High Concurrency Isolation:** Keep `dc.streams_per_carrier` at `8` (or lower to `4–6` on lossy links) so packet loss on one carrier affects fewer concurrent streams.
- **Add a Backup Path:** Enable **[Multi-Path Failover](multipath.md)** with a second transport family (e.g. `quantum` + `tlsx`) so brief route disruptions recover seamlessly.
