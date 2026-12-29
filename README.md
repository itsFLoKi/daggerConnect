<div align="center">

# DaggerConnect

**High-Performance Multi-Transport Reverse & Direct Tunnel Engine**

[![Version](https://img.shields.io/badge/Core-v5.2.0%20Stable-2ea44f?style=for-the-badge)](https://github.com/itsFLoKi/daggerConnect/releases)
[![Launcher](https://img.shields.io/badge/Launcher-v1.4.1-blue?style=for-the-badge)](https://github.com/itsFLoKi/daggerConnect/releases/latest)
[![Platform](https://img.shields.io/badge/Linux-amd64%20%7C%20arm64-informational?style=for-the-badge)](#requirements)
[![Telegram Channel](https://img.shields.io/badge/Channel-@DaggerConnect-26A5E4?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/DaggerConnect)
[![Telegram Bot](https://img.shields.io/badge/Bot%20%26%20Panel-@DaggerConnectBot-0088cc?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/DaggerConnectBot)

**English** | **[فارسی (Persian)](README.fa.md)**

[Quick Install](#quick-install) • [Features](#key-features) • [Transports](#transports-overview) • [Documentation](#documentation-index) • [Telegram Control Panel](#telegram-control-panel) • [Support](#support)

</div>

---

## Overview

**DaggerConnect** is a production-grade Linux tunneling engine designed to connect two servers reliably and at high throughput over a wide range of network protocols. It supports **TCP/UDP port forwarding**, an optional **standalone SOCKS5 proxy**, **Layer-3 Virtual IP** peering, **Multi-Path failover & bonding**, **Reverse & Direct connection modes**, and a built-in **LinkTest** benchmark tool — all managed through an interactive CLI installer (`setup.sh`) or the official Telegram Control Panel (`@DaggerConnectBot`).

```mermaid
flowchart LR
    User["Clients / Applications"] -->|"Port Maps / SOCKS5 / Virtual IP"| S["DaggerConnect Server\n(Entry Node)"]
    S <-->|"Encrypted Multi-Transport Tunnel\n(Single or Multi-Path)"| C["DaggerConnect Client\n(Exit Node)"]
    C -->|"TCP / UDP Outbound"| Net["Target Services / Internet"]
```

---

## Quick Install

Run the official installer as `root` on **both** servers:

```bash
curl -O https://raw.githubusercontent.com/itsFLoKi/daggerConnect/main/setup.sh
chmod +x setup.sh
sudo ./setup.sh
```

The installer automatically:
- Detects CPU architecture (`amd64` / `arm64`) and downloads the matching **DaggerLauncher** binary
- Installs required system packages (`curl`, `python3`, `iptables`, `iproute2`, `libpcap`)
- Fetches the latest stable Core automatically (`release / latest`)
- Generates clean JSON configurations and systemd services

> You can also install, configure, monitor, and run LinkTest directly from Telegram via [@DaggerConnectBot](https://t.me/DaggerConnectBot).

---

## Key Features

- **14 Built-in Transports** — `tcp`, `ws`, `wss`, `http`, `https`, `tlsx`, `xhttp`, `xhttps`, `quantum`, `quantum+`, `quantum-gaming`, `nova`, `tun`, and `dc6` (native IPv6 data plane).
- **Reverse & Direct Modes** — Default `reverse` mode (`Client → Server`) or `direct` mode (`Server → Client`) to match your network topology and directional throughput.
- **Smart Multi-Path Engine** — Combine multiple transports in **Failover (`active_backup`)**, **Active / Active**, **Load Balance**, or **Bonding** mode with automatic health probing and failback.
- **Zero Head-of-Line Blocking Core** — Multi-carrier multiplexing (`dc.streams_per_carrier`, `dc.max_carriers`, adaptive stream windows) keeps latency flat under heavy concurrent load.
- **TCP & UDP Port Forwarding** — Forward any number of TCP/UDP ports with short (`"8080"`, `"2222=22"`) or full mapping syntax.
- **Standalone SOCKS5 Proxy** — Optional server-side SOCKS5 proxy with RFC 1929 username/password authentication, IP allowlisting (`allow_ips`), private-destination blocking (`block_private`), and connection limits.
- **Virtual IP (`/30` Private Link)** — Built-in point-to-point private interface (`dcvip0`, e.g. `10.88.0.1/30` ↔ `10.88.0.2/30`) for direct server-to-server reachability without opening public ports.
- **Built-in LinkTest (Option 11)** — Measures live latency, throughput, and stability across transports between your two servers and recommends the best transport by use case (Overall Best, Streaming, Gaming, Web Browsing, Download, Heavy Load, Backup).
- **JSON & YAML Configuration** — Both formats are supported natively; all services run cleanly under `systemd` with automatic restart and structured logging.
- **Low Idle Footprint** — Idle connections consume minimal CPU and RAM; resources scale proportionally to active traffic.

---

## Transports Overview

| Transport | Layer / Base | TLS / Cert Required | Best For |
|---|---|:-:|---|
| **`tcp`** | Raw TCP | No | Clean, low-latency links & maximum raw speed |
| **`ws` / `wss`** | WebSocket | `wss`: Yes | Standard WebSocket paths & reverse-proxy setups |
| **`http` / `https`** | HTTP / HTTPS | `https`: Yes | HTTP/HTTPS-friendly routes with custom domain/path |
| **`tlsx`** | TLS 1.3 | **No** | Encrypted TLS 1.3 links without domain or certificate setup |
| **`xhttp` / `xhttps`** | Full HTTP / HTTPS | CDN / `xhttps`: Yes | **Cloudflare CDN** & full HTTP reverse proxies ([Dedicated Guide](docs/en/xhttp.md)) |
| **`quantum`** | Custom Packet + FEC | No | Lossy or jittery links — modes: `auto`, `btr`, `drc` |
| **`quantum+`** | Multi-Carrier Quantum | No | High concurrent load on lossy links |
| **`quantum-gaming`** | Quantum (`profile: gaming`) | No | Real-time UDP gaming & voice with minimal jitter |
| **`nova`** | High-Speed UDP | No | Fast UDP paths with low overhead |
| **`tun`** | Layer-3 TUN Interface | No | Full IP routing with 6 profiles: `tcp`, `udp`, `icmp`, `gre`, `ipip`, `bip` |
| **`dc6`** | Native IPv6 Data Plane | No | Dual-stack servers carrying tunnel traffic over IPv6 |

See the complete **[Transports Guide](docs/en/transports.md)** for full details and ready-to-use Server + Client examples for every transport.

---

## Documentation Index

Every section and setting is documented in both **English** and **Persian**:

| Guide | English (Default) | فارسی (Persian) |
|---|---|---|
| **Installation, Menu & Telegram Panel** | [docs/en/installation.md](docs/en/installation.md) | [docs/fa/installation.md](docs/fa/installation.md) |
| **All Transports & Modes** | [docs/en/transports.md](docs/en/transports.md) | [docs/fa/transports.md](docs/fa/transports.md) |
| **xHTTP / xHTTPS & Cloudflare CDN** | [docs/en/xhttp.md](docs/en/xhttp.md) | [docs/fa/xhttp.md](docs/fa/xhttp.md) |
| **Complete Configuration Reference** | [docs/en/configuration.md](docs/en/configuration.md) | [docs/fa/configuration.md](docs/fa/configuration.md) |
| **Multi-Path, Failover & Bonding** | [docs/en/multipath.md](docs/en/multipath.md) | [docs/fa/multipath.md](docs/fa/multipath.md) |
| **Virtual IP (`/30` Private Link)** | [docs/en/virtual-ip.md](docs/en/virtual-ip.md) | [docs/fa/virtual-ip.md](docs/fa/virtual-ip.md) |
| **Built-in LinkTest Guide** | [docs/en/linktest.md](docs/en/linktest.md) | [docs/fa/linktest.md](docs/fa/linktest.md) |
| **Troubleshooting & Tuning** | [docs/en/troubleshooting.md](docs/en/troubleshooting.md) | [docs/fa/troubleshooting.md](docs/fa/troubleshooting.md) |

---

## Requirements

- **OS:** Linux (Ubuntu 20.04+, Debian 11+, CentOS / Rocky / AlmaLinux 8+, Alpine, Arch) with `systemd`
- **Architecture:** `x86_64` (`amd64`) or `aarch64` (`arm64`)
- **Privileges:** `root` access (`sudo`)
- **License / PSK:** Active license key registered to your Server's public IPv4 (via [@DaggerConnectBot](https://t.me/DaggerConnectBot))

---

## Telegram Control Panel

Prefer managing your servers without SSH? Connect your servers to **[@DaggerConnectBot](https://t.me/DaggerConnectBot)** to:
- Add and monitor multiple servers with live online/offline status
- Create, edit, restart, and remove tunnels (including Multi-Path & Virtual IP)
- Run automated **LinkTest** between any two enrolled servers
- Manage licenses, change server IPs, and view live logs directly from Telegram

---

## Support

- **Telegram Channel:** [@DaggerConnect](https://t.me/DaggerConnect)
- **Bot & License Management:** [@DaggerConnectBot](https://t.me/DaggerConnectBot)
- **Bug Reports & Feedback:** [GitHub Issues](https://github.com/itsFLoKi/daggerConnect/issues)

---

<div align="center">

If you find DaggerConnect useful, please consider starring the repository.

Made by **[itsFLoKi](https://github.com/itsFLoKi)** — **DaggerConnect v5.2.0 Stable**

</div>
