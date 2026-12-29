<div align="right">

**English** | **[فارسی](../fa/multipath.md)** | **[Home](../../README.md)**

</div>

# Multi-Path, Automatic Failover & Bonding Guide

**DaggerConnect v5.2** includes a unified **Smart Multi-Path Engine** that coordinates two or more transports inside a single tunnel service — giving you automatic failover, active/active redundancy, quality-aware load balancing, or aggregated bonding without running separate tunnel processes.

---

## 1. Supported Multi-Path Modes

| Mode (`multipath.mode`) | Installer Option | How It Works | Best For |
|---|---|---|---|
| **`single`** | `1) Single path` | Uses one transport only (default) | Simple setups |
| **`active_backup`** | `2) Failover` | Primary path carries traffic; if it drops or degrades past thresholds, traffic switches automatically to the backup path, and fails back once the primary recovers cleanly | Maximum uptime across protocol families (e.g. `quantum` + `tlsx`) |
| **`active_active`** | `3) Active / Active` | Runs both paths simultaneously and shares connections across them | High concurrency & instant zero-delay failover |
| **`load_balance`** | `4) Load Balance` | Dynamically weights traffic across paths based on live RTT, loss, and capacity | Getting the best balance across two uneven routes |
| **`bonding`** | `5) Bonding` | Combines multiple paths into a single aggregated capacity pool (bounded by `bond_max_rtt_delta_ms`) | Combining bandwidth across two low-delta paths |

> **Recommended Pairing:** Mix transports from **different protocol families** (for example, `quantum` as Primary + `tlsx` or `nova` as Backup) so a route issue affecting one protocol does not affect the backup.

---

## 2. Setting Up via Installer or Telegram Bot

During **Install Server** and **Install Client** in `setup.sh` (or when creating a tunnel in `@DaggerConnectBot`):
1. Choose your primary transport and port (e.g. `quantum` on port `2087`).
2. At the **Multi-Path / Failover** prompt, pick options `2`–`5` (`Failover`, `Active / Active`, `Load Balance`, or `Bonding`).
3. Choose the **Backup transport** (`tlsx`, `quantum`, `nova`, `tcp`, `ws`, `http`, or `xhttp`).
4. Enter a **Backup transport port** different from the primary port (e.g. `3087`).
5. Make sure you select the **same Multi-Path mode, backup transport, and backup port** on **both** Server and Client, and open both ports in your firewall.

---

## 3. Configuration Reference (`multipath` Block)

| Field | Type | Default | Description |
|---|---|---|---|
| `enabled` | `bool` | `false` | Enables the Multi-Path engine |
| `mode` | `string` | `"single"` | `"single"`, `"active_backup"`, `"active_active"`, `"load_balance"`, or `"bonding"` |
| `failover_loss_pct` | `float` | `8.0` | Packet loss percentage threshold that triggers failover |
| `failover_rtt_ms` | `int` | `350` | Latency threshold (ms) that triggers failover |
| `failback_hold_sec` | `int` | `30` | Seconds the primary path must remain healthy before failing back (prevents flapping) |
| `probe_interval_sec` | `int` | `5` | Health check interval per path (seconds) |
| `bond_max_rtt_delta_ms` | `int` | `25` | Maximum RTT difference (ms) allowed between bonded paths |
| `direct` / `reverse` | object | — | Optional direction-specific profiles (`name`, `direction`, `mode`, `entries[]`) |
| `profiles` / `active_profile` | map / string | — | Optional named custom profiles |
| `monitor_listen` | `string` | `""` | Optional local HTTP address (e.g. `"127.0.0.1:9099"`) exposing per-path metrics |

### `entries[]` Fields
| Field | Type | Description |
|---|---|---|
| `id` | `string` | Matches the listener/path `id` (e.g. `"path1"`, `"path2"`) |
| `transport` | `string` | Transport name |
| `addr` | `string` | Endpoint address (`0.0.0.0:PORT` on Server, `SERVER_IP:PORT` on Client) |
| `priority` | `int` | Lower number = higher priority (`1` = primary, `2` = first backup) |
| `weight` | `int` | Relative traffic weight for `load_balance` / `active_active` (default `100`) |
| `enabled` | `bool` | Enable or temporarily disable this path without deleting it |
| `role` | `string` | `"primary"` or `"backup"` |

---

## 4. Complete Multi-Path Example (`quantum` + `tlsx` Failover)

### Server
```json
{
  "mode": "server",
  "transport": "quantum",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "id": "path1",
      "addr": "0.0.0.0:2087",
      "transport": "quantum",
      "priority": 1,
      "weight": 100,
      "failover_group": "mp1",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    },
    {
      "id": "path2",
      "addr": "0.0.0.0:3087",
      "transport": "tlsx",
      "priority": 2,
      "weight": 100,
      "failover_group": "mp1"
    }
  ],
  "quantum": { "mode": "auto", "mtu": 1350, "block": "aes" },
  "http_settings": { "fake_domain": "www.microsoft.com" },
  "multipath": {
    "enabled": true,
    "mode": "active_backup",
    "failover_loss_pct": 8.0,
    "failover_rtt_ms": 350,
    "failback_hold_sec": 30,
    "probe_interval_sec": 5,
    "direct": {
      "name": "mp1",
      "direction": "both",
      "mode": "active_backup",
      "entries": [
        { "id": "path1", "transport": "quantum", "addr": "0.0.0.0:2087", "priority": 1, "weight": 100, "enabled": true, "role": "primary" },
        { "id": "path2", "transport": "tlsx", "addr": "0.0.0.0:3087", "priority": 2, "weight": 100, "enabled": true, "role": "backup" }
      ]
    }
  },
  "socks5": { "enabled": false, "bind": "" }
}
```

### Client
```json
{
  "mode": "client",
  "transport": "quantum",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "paths": [
    {
      "id": "path1",
      "transport": "quantum",
      "addr": "SERVER_PUBLIC_IP:2087",
      "priority": 1,
      "weight": 100,
      "role": "primary",
      "connection_pool": 6,
      "retry_interval": 3,
      "dial_timeout": 10
    },
    {
      "id": "path2",
      "transport": "tlsx",
      "addr": "SERVER_PUBLIC_IP:3087",
      "priority": 2,
      "weight": 100,
      "role": "backup",
      "connection_pool": 6,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "quantum": { "mode": "auto", "mtu": 1350, "block": "aes" },
  "http_settings": { "fake_domain": "www.microsoft.com" },
  "multipath": {
    "enabled": true,
    "mode": "active_backup",
    "failover_loss_pct": 8.0,
    "failover_rtt_ms": 350,
    "failback_hold_sec": 30,
    "probe_interval_sec": 5,
    "direct": {
      "name": "mp1",
      "direction": "both",
      "mode": "active_backup",
      "entries": [
        { "id": "path1", "transport": "quantum", "addr": "SERVER_PUBLIC_IP:2087", "priority": 1, "weight": 100, "enabled": true, "role": "primary" },
        { "id": "path2", "transport": "tlsx", "addr": "SERVER_PUBLIC_IP:3087", "priority": 2, "weight": 100, "enabled": true, "role": "backup" }
      ]
    }
  }
}
```
