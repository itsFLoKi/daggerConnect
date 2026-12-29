<div align="right">

**English** | **[فارسی](../fa/transports.md)** | **[Home](../../README.md)**

</div>

# Complete Transports Guide

**DaggerConnect v5.2** includes **14 transports** covering TCP, WebSocket, HTTP/HTTPS, TLS 1.3, CDN-compatible xHTTP, FEC-protected packet carriers (Quantum), high-speed UDP (Nova), Layer-3 IP tunnels (TUN), and native IPv6 (DC6).

> **Important Rule:** Both endpoints (Server and Client) must use the **same transport** and matching transport-specific settings. Use the built-in **[LinkTest](linktest.md)** to measure which transport performs best on your actual route.

---

## Comparison Matrix

| # | Transport | Protocol Base | Cert Needed | Multi-Path Ready | Recommended Use Case |
|---:|---|---|:---:|:---:|---|
| 1 | `tcp` | TCP | No | Yes | Clean routes, lowest CPU overhead, maximum speed |
| 2 | `ws` | WebSocket (HTTP) | No | Yes | Standard WebSocket forwarding |
| 3 | `wss` | WebSocket over TLS | Yes | Yes | Encrypted WebSocket over port 443 or custom port |
| 4 | `http` | HTTP/1.1 | No | Yes | Plain HTTP-structured connections |
| 5 | `https` | HTTPS (TLS) | Yes | Yes | Standard TLS-encrypted HTTP transport |
| 6 | `quantum` | Custom Packet + FEC | No | Yes | Lossy / high-jitter routes, automatic recovery (`auto`/`btr`/`drc`) |
| 7 | `quantum+` | Multi-Carrier Quantum | No | Yes | Heavy concurrent traffic on lossy paths |
| 8 | `tun` | Layer-3 TUN Device | No | Standalone | Full IP routing (`tcp`/`udp`/`icmp`/`gre`/`ipip`/`bip`) |
| 9 | `xhttp` | Full HTTP | No | Yes | Full HTTP transport & HTTP CDN relays ([xHTTP Guide](xhttp.md)) |
| 10 | `xhttps` | Full HTTPS | Yes | Yes | **Cloudflare CDN** & HTTPS reverse proxies ([xHTTP Guide](xhttp.md)) |
| 11 | `dc6` | Native IPv6 | No | Standalone | Carrying tunnel traffic over IPv6 on dual-stack servers |
| 12 | `quantum-gaming` | Quantum (`profile: gaming`) | No | Yes | Real-time UDP gaming & voice with low jitter |
| 13 | `nova` | High-Speed UDP | No | Yes | High-throughput UDP routes with minimal latency |
| 14 | `tlsx` | TLS 1.3 | **No** | Yes | Encrypted TLS 1.3 without buying a domain or SSL cert |

---

## 1. `tcp` — Raw TCP Transport

Direct TCP carrier multiplexing with zero extra protocol framing. Delivers the lowest CPU usage and highest raw speed on clean, low-loss networks.

### Server (`tcp`)
```json
{
  "mode": "server",
  "transport": "tcp",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:8443",
      "transport": "tcp",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "socks5": { "enabled": false, "bind": "" }
}
```

### Client (`tcp`)
```json
{
  "mode": "client",
  "transport": "tcp",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "paths": [
    {
      "transport": "tcp",
      "addr": "SERVER_PUBLIC_IP:8443",
      "connection_pool": 6,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ]
}
```

---

## 2. `ws` & `wss` — WebSocket Transports

Carries tunnel carriers inside standard WebSocket connections.
- **`ws`**: Plain WebSocket (no certificate required).
- **`wss`**: WebSocket over TLS (requires `cert_file` and `key_file` on the Server — the installer can generate a self-signed certificate, issue a Let's Encrypt certificate, or use your own).
- **Specific setting:** `ws_settings.path` (default `"/ws"`, must match on both ends).

### Server (`wss`)
```json
{
  "mode": "server",
  "transport": "wss",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:443",
      "transport": "wss",
      "cert_file": "/etc/DaggerConnect/certs/cert.pem",
      "key_file": "/etc/DaggerConnect/certs/key.pem",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "ws_settings": {
    "path": "/ws"
  },
  "socks5": { "enabled": false, "bind": "" }
}
```

### Client (`wss`)
```json
{
  "mode": "client",
  "transport": "wss",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "paths": [
    {
      "transport": "wss",
      "addr": "SERVER_PUBLIC_IP:443",
      "connection_pool": 6,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "ws_settings": {
    "path": "/ws"
  }
}
```

---

## 3. `http` & `https` — HTTP / HTTPS Transports

Uses HTTP/1.1 framing (`http`) or TLS-encrypted HTTP (`https`) with customizable Host/URL headers.
- **`http_settings` fields:**
  - `fake_domain` (string, default `"www.google.com"`): Host header value.
  - `path` (string, default `"/search"`): Request URL path.
  - `fake_ua` (string, optional): Custom User-Agent header.
  - `chunked_encoding` (bool, optional): Enable HTTP chunked framing.
  - `session_cookie` (bool, optional): Include session cookie header.
  - `custom_headers` (string array, optional): Extra `"Key: Value"` headers.
- For `https`, provide `cert_file` and `key_file` on the Server listener.

### Server (`https`)
```json
{
  "mode": "server",
  "transport": "https",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:443",
      "transport": "https",
      "cert_file": "/etc/DaggerConnect/certs/cert.pem",
      "key_file": "/etc/DaggerConnect/certs/key.pem",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "http_settings": {
    "fake_domain": "www.example.com",
    "path": "/api/v1"
  },
  "socks5": { "enabled": false, "bind": "" }
}
```

---

## 4. `tlsx` — Zero-Certificate TLS 1.3 Transport

A modern **TLS 1.3** transport that requires **no domain name and no SSL certificate files**.
- Configure the TLS Server Name (SNI) via `http_settings.fake_domain` (default `"www.microsoft.com"`).
- Works out of the box on port `443` or any custom port, and pairs well as a backup transport in Multi-Path mode.

### Server (`tlsx`)
```json
{
  "mode": "server",
  "transport": "tlsx",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:8443",
      "transport": "tlsx",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "http_settings": {
    "fake_domain": "www.microsoft.com"
  },
  "socks5": { "enabled": false, "bind": "" }
}
```

### Client (`tlsx`)
```json
{
  "mode": "client",
  "transport": "tlsx",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "paths": [
    {
      "transport": "tlsx",
      "addr": "SERVER_PUBLIC_IP:8443",
      "connection_pool": 6,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "http_settings": {
    "fake_domain": "www.microsoft.com"
  }
}
```

---

## 5. `xhttp` & `xhttps` — Full HTTP & Cloudflare CDN Transport

Unlike `http`/`https`, `xhttp` and `xhttps` speak real HTTP requests for the entire session — making them compatible with **Cloudflare CDN** and standard HTTP reverse proxies.
- Supports direct mode and Cloudflare CDN mode (`cdn.enabled: true`) with edge IP rotation and separate upload/download connections.
- See the complete dedicated guide: **[xHTTP / xHTTPS & Cloudflare Guide](xhttp.md)**.

---

## 6. `quantum`, `quantum+` & `quantum-gaming`

**Quantum** is DaggerConnect's high-reliability packet transport featuring adaptive **FEC (Forward Error Correction)**, rapid packet-loss recovery, and stable throughput on routes where standard TCP stalls.

### Quantum Settings (`quantum` block)

| Field | Type | Default | Values / Description |
|---|---|---|---|
| `mode` | string | `"auto"` | **`auto`** (recommended: automatic engine selection & fallback), **`btr`** (higher burst speed on high-BDP paths), **`drc`** (high-resilience carrier mode) |
| `mtu` | int | `1350` | Maximum packet size (`512`–`9000`). Lower to `1280`–`1320` on PPPoE/encapsulated links |
| `block` | string | `"aes"` | Packet cipher: **`aes`** (recommended), **`salsa20`**, or **`none`**. Must match on both ends |
| `profile` | string | `""` | Set to **`"gaming"`** (option 12: `quantum-gaming`) for ultra-low-jitter UDP gaming/voice on both ends |

### Variants
- **`quantum`**: Standard single-engine Quantum transport with `mode`, `mtu`, and `block`.
- **`quantum+`**: Multi-carrier high-throughput Quantum variant designed for heavy concurrent workloads.
- **`quantum-gaming`**: Quantum with `"profile": "gaming"` enabled on both endpoints for latency-sensitive real-time UDP traffic.

### Server (`quantum`)
```json
{
  "mode": "server",
  "transport": "quantum",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:2087",
      "transport": "quantum",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "quantum": {
    "mode": "auto",
    "mtu": 1350,
    "block": "aes"
  },
  "socks5": { "enabled": false, "bind": "" }
}
```

### Client (`quantum`)
```json
{
  "mode": "client",
  "transport": "quantum",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "paths": [
    {
      "transport": "quantum",
      "addr": "SERVER_PUBLIC_IP:2087",
      "connection_pool": 6,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "quantum": {
    "mode": "auto",
    "mtu": 1350,
    "block": "aes"
  }
}
```

---

## 7. `nova` — High-Speed UDP Transport

A lightweight, high-throughput UDP transport with very low framing overhead. Ideal when UDP passes cleanly between your two servers and you want fast download/upload speeds without TCP head-of-line stalls.

### Server (`nova`)
```json
{
  "mode": "server",
  "transport": "nova",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:8443",
      "transport": "nova",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "socks5": { "enabled": false, "bind": "" }
}
```

---

## 8. `tun` — Layer-3 Virtual Network Interface Tunnel

Creates a full Linux **Layer-3 TUN interface** (e.g. `dc...` / `dagger0`) between your two servers, routing encrypted IP packets over one of **6 encapsulation profiles**:

| Profile (`ipx.profile`) | Underlying Carrier | Port Required? | Notes |
|---|---|:---:|---|
| **`tcp`** | Layer-4 TCP | Yes (`l4_port`) | Widely compatible across firewalls |
| **`udp`** | Layer-4 UDP | Yes (`l4_port`) | Fast and low latency on open UDP routes |
| **`icmp`** | IP Protocol 1 (ICMP) | No | Works on routes where ICMP passes cleanly |
| **`gre`** | IP Protocol 47 (GRE) | No | Low overhead where providers allow GRE |
| **`ipip`** | IP Protocol 4 (IPIP) | No | Minimal IP-in-IP encapsulation (check with LinkTest first) |
| **`bip`** | Dual / Hybrid IP | No | Alternate raw IP encapsulation profile |

### `tun` & `ipx` Fields

| Block & Field | Type | Default | Description |
|---|---|---|---|
| `tun.encapsulation` | string | `"ipx"` | Encapsulation backend |
| `tun.name` | string | auto (`dc...`) | Unique Linux TUN device name (1–15 chars) |
| `tun.local_addr` | string | e.g. `10.10.10.1/24` | Local tunnel IP/CIDR (must be mirrored on peer) |
| `tun.remote_addr` | string | e.g. `10.10.10.2` | Peer tunnel IP |
| `tun.encrypt` | bool | `true` | Encrypt tunnel payloads |
| `tun.heartbeat_sec` | int | `10` | Liveness heartbeat interval in seconds (`1`–`60`) |
| `tun.idle_timeout_sec` | int | `90` | Silence duration before peer confirmation (`>= 3 * heartbeat_sec`) |
| `ipx.mode` | string | `"server"` / `"client"` | Endpoint role |
| `ipx.profile` | string | `"tcp"` | `tcp`, `udp`, `icmp`, `gre`, `ipip`, or `bip` (must match both ends) |
| `ipx.l4_port` | int | `443` | Service port (used for `tcp` and `udp` profiles) |
| `ipx.listen_ip` | string | server/client IP | Local public IP to bind |
| `ipx.dst_ip` | string | peer IP | Remote peer public IP |
| `ipx.interface` | string | auto | Network interface name (e.g. `eth0`) |
| `ipx.sock_buf` | int | `0` (auto) | Kernel socket buffer override (`0` = automatic) |

### Server (`tun` / `udp`)
```json
{
  "mode": "server",
  "transport": "tun",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:443",
      "transport": "tun",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "tun": {
    "encapsulation": "ipx",
    "name": "dctun0",
    "local_addr": "10.10.10.1/24",
    "remote_addr": "10.10.10.2",
    "encrypt": true,
    "heartbeat_sec": 10,
    "idle_timeout_sec": 90
  },
  "ipx": {
    "mode": "server",
    "profile": "udp",
    "l4_port": 443,
    "listen_ip": "SERVER_PUBLIC_IP",
    "dst_ip": "CLIENT_PUBLIC_IP",
    "sock_buf": 0
  },
  "socks5": { "enabled": false, "bind": "" }
}
```

---

## 9. `dc6` — Native IPv6 Data-Plane Transport

Carries all tunnel data natively over **IPv6** while keeping **IPv4** for licensing and peer identity. Ideal when both servers have public global unicast IPv6 connectivity.
- Server listens on an IPv6 address (e.g. `[::]:8443` or `[2001:db8::1]:8443`).
- Client keeps `paths[0].addr` set to the Server's licensed `IPv4:port` and sets `paths[0].ipv6_addr` to `[SERVER_IPV6]:port`.

### Server (`dc6`)
```json
{
  "mode": "server",
  "transport": "dc6",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "[::]:8443",
      "transport": "dc6",
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "socks5": { "enabled": false, "bind": "" }
}
```

### Client (`dc6`)
```json
{
  "mode": "client",
  "transport": "dc6",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "paths": [
    {
      "transport": "dc6",
      "addr": "SERVER_PUBLIC_IPV4:8443",
      "ipv6_addr": "[SERVER_PUBLIC_IPV6]:8443",
      "connection_pool": 6,
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ]
}
```
