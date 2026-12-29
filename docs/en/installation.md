<div align="right">

**English** | **[فارسی](../fa/installation.md)** | **[Home](../../README.md)**

</div>

# Installation, Installer Menu & Telegram Control Panel

This guide walks through installing **DaggerConnect v5.2**, understanding every menu option in `setup.sh`, managing services, and using the Telegram Control Panel.

---

## 1. Prerequisites

- Two Linux servers with `root` (`sudo`) access and `systemd`:
  - **Server** (Entry node — where users/applications connect to forwarded ports or SOCKS5)
  - **Client** (Exit node — forwards traffic to target destinations / the internet)
- Supported architectures: **`x86_64` (`amd64`)** and **`aarch64` (`arm64`)**
- An active **PSK / License Key** bound to the **Server's public IPv4 address** (obtain or manage via [@DaggerConnectBot](https://t.me/DaggerConnectBot))

---

## 2. Quick Installation

Run these three commands on **both** servers:

```bash
curl -O https://raw.githubusercontent.com/itsFLoKi/daggerConnect/main/setup.sh
chmod +x setup.sh
sudo ./setup.sh
```

On first launch, `setup.sh` checks and automatically installs any missing system dependencies:
- `ca-certificates`, `curl`, `coreutils`, `python3`, `iptables`, `iproute2`, and `libpcap` (`libpcap0.8` / `libpcap0.8t64` / `libpcap`).

---

## 3. Step-by-Step Setup (Server & Client)

### Step A — Install Server (Entry Node)

1. Run `sudo ./setup.sh` and select **`1) Install Server`**.
2. Enter a **Service name** (letters, digits, `-`, `_`, e.g. `tunnel1`). This creates:
   - Config: `/etc/DaggerConnect/tunnel1.json`
   - Service: `/etc/systemd/system/tunnel1.service`
3. Confirm or enter the **Server public IPv4** (`DC_SERVER_PUBLIC_IP`).
   - On multi-IP or NAT servers, make sure this matches the exact public IPv4 registered on your license.
4. Select a **Transport** (`1`–`14`) — must match on both servers.
5. Select **Direction** (`1) reverse` or `2) direct`) — must match on both servers.
6. Enter your **PSK / License Key** and **Profile ID** (`default` for a single tunnel, or a unique ID such as `t1`, `t2` when running multiple tunnels on the same server).
7. Configure transport-specific prompts (port, SSL certificate for TLS transports, Quantum mode/MTU/cipher, TUN profile/IPs, or xHTTP path/CDN).
8. Configure **Port Forwarding** (e.g. `8080` or `2222=22`), optional **SOCKS5 Proxy**, optional **Virtual IP**, and optional **Multi-Path / Failover**.
9. The installer automatically downloads the latest `DaggerLauncher`, sets the Core to `release / latest`, enables the `systemd` service, and starts it.

### Step B — Install Client (Exit Node)

1. Run `sudo ./setup.sh` on the second server and select **`2) Install Client`**.
2. Choose a **Service name** (e.g. `tunnel1`).
3. Pick the **same Transport**, **same Direction**, **same PSK**, and **same Profile ID** as the Server.
4. Enter the **Server IPv4:port** (in `reverse` mode) or local listen port (in `direct` mode).
5. Set **Connection Pool** minimum connections (default `6`, range `1–64`; the core dynamically scales carriers up under load and releases idle ones automatically).
6. Match any optional features enabled on the Server (**Virtual IP** with swapped local/peer addresses, **Multi-Path** with the same mode/backup transport/port).
7. The service starts and connects automatically.

---

## 4. Complete Installer Menu Reference

| Option | Name | What It Does |
|---:|---|---|
| **1** | **Install Server** | Interactive wizard to create and start a Server-side tunnel service |
| **2** | **Install Client** | Interactive wizard to create and start a Client-side tunnel service |
| **3** | **Service Status** | Lists all installed DaggerConnect services with live `active` / `inactive` status, transport, and core version |
| **4** | **Service Control** | Start, Stop, Restart, Enable, or Disable any installed DaggerConnect service |
| **5** | **Edit Config** | Opens a service's config file (`/etc/DaggerConnect/<name>.json` or `.yaml`) in your editor and offers to restart the service |
| **6** | **Recent Logs** | Prints the most recent journal log lines for a chosen service |
| **7** | **Live Logs** | Streams real-time logs (`journalctl -u <name> -f`) — press `Ctrl+C` to return to the menu |
| **8** | **Remove** | Cleanly stops, disables, and removes a single service (and its config) or uninstalls DaggerConnect completely |
| **9** | **Core Version** | Switch a service's release channel or pin/unpin a specific core version (`latest` is recommended) |
| **10** | **Update Launcher** | Downloads the latest `DaggerLauncher` binary from GitHub Releases and restarts running services if updated |
| **11** | **Tester (LinkTest)** | Runs an automated link benchmark between your two servers ([LinkTest Guide](linktest.md)) |
| **0** | **Exit** | Exits the installer |

---

## 5. Multi-Tunnel Isolation (`profile_id`)

You can run **multiple independent tunnels** on the same pair of servers (or connect several exit servers to one entry server):
- Give each tunnel a unique **Service name** (e.g. `eu1`, `eu2`).
- Use a unique **tunnel listen port** (e.g. `2087`, `2088`) and distinct forwarded ports.
- Set a unique **`profile_id`** (e.g. `"eu1"`, `"eu2"`) matching on both sides of each tunnel pair so sessions remain completely isolated.

---

## 6. Managing via Telegram Control Panel

Instead of running commands over SSH, you can enroll your servers in **[@DaggerConnectBot](https://t.me/DaggerConnectBot)**:
1. Open [@DaggerConnectBot](https://t.me/DaggerConnectBot) and tap **Control Panel** → **Connect New Server**.
2. Run the one-line enrollment command on your server to install `dc-agent`.
3. Once online, you can create Server/Client tunnels (including Multi-Path and Virtual IP), run LinkTest, inspect live logs, restart services, and update `DaggerLauncher` directly from Telegram.

---

## 7. File Locations & Systemd Commands

| Path | Purpose |
|---|---|
| `/usr/local/bin/DaggerLauncher` | Launcher binary (downloads & verifies the active Core in memory) |
| `/etc/DaggerConnect/<name>.json` | Tunnel configuration file (`.json` or `.yaml`) |
| `/etc/DaggerConnect/certs/` | SSL/TLS certificates for `wss`, `https`, `xhttps` |
| `/etc/systemd/system/<name>.service` | Systemd service unit |
| `/var/tmp/dc-beta432-linktest-last.txt` | Most recent LinkTest report |

Useful manual commands:

```bash
# Check service status
systemctl status <name>.service

# Restart a tunnel
systemctl restart <name>.service

# Follow live logs
journalctl -u <name>.service -f
```
