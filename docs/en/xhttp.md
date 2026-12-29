<div align="right">

**English** | **[فارسی](../fa/xhttp.md)** | **[Home](../../README.md)**

</div>

# xHTTP / xHTTPS & Cloudflare CDN Guide

`xhttp` and `xhttps` are the only DaggerConnect transports that speak **genuine HTTP/HTTPS requests for the entire session**. Because CDNs relay HTTP requests rather than raw sockets, `xhttp` / `xhttps` work seamlessly behind **Cloudflare** and standard HTTP reverse proxies (such as Nginx or Caddy).

> **Tip:** On routes where plain `xhttp` experiences resets or interruptions, use **`xhttps`** (TLS-encrypted).

---

## 1. Connection Direction in Cloudflare CDN Mode

In **Cloudflare CDN mode** (`cdn.enabled: true`), the dial direction flips while the logical tunnel roles stay the same:

| Role | Direct Mode (`cdn.enabled: false`) | Cloudflare Mode (`cdn.enabled: true`) |
|---|---|---|
| **Server** (Entry node — users connect here) | Listens | **Dials out** → Cloudflare Edge IP |
| **Client** (Exit node — internet egress) | Dials out | **Listens** ← acts as Cloudflare Origin |

- **Server** still hosts your `maps` / `ports` and `socks5` proxy.
- **Client** still forwards outbound traffic to target destinations.
- Only *which machine initiates the HTTP connection* changes.

### Which Field Goes on Which Side?

| Field | Server | Client | Notes |
|---|:---:|:---:|---|
| `xhttp.path` | Required | Required | **Must match identically** on both sides |
| `xhttp.mode` | Dialing side | Dialing side | Active on the side that initiates connections (`auto` recommended) |
| `xhttp.allow_insecure_tls` | CDN only | — | Only read on the dialing side in CDN mode (set `false` for Cloudflare) |
| `xhttp.cdn.enabled` | Required | Required | **Must match** (`true` on both or `false` on both) |
| `xhttp.cdn.origin_bind` | — | Required (CDN) | Bind address on Client (e.g. `"0.0.0.0:2087"`) |
| `xhttp.cdn.host` | Required (CDN) | — | Cloudflare-proxied domain pointing to the Client |
| `xhttp.cdn.port` | Required (CDN) | — | Must match the Client's `origin_bind` port and be a Cloudflare-supported port |
| `xhttp.cdn.edge_ips` | Required (CDN) | — | Ordered list of Cloudflare Edge IPv4 addresses |

---

## 2. Core `xhttp` Settings

### `path`
- **Type:** `string` | **Default:** `"/"` (installer default: `"/api/v2"`)
- URL prefix shared by both ends. Session IDs are appended automatically (e.g. `/api/v2/<session_id>`). Useful for routing multiple services behind Nginx on the same domain.
- **Must match character-for-character on both ends.**

### `mode`
Controls how upload data is transmitted:

| Value | Behavior |
|---|---|
| `auto` | Tries streaming upload first; automatically switches to sequenced uploads if an intermediary buffers the stream (**recommended**) |
| `stream-up` | Uses a single long-lived streaming HTTP `POST` request |
| `packet-up` | Sends numbered HTTP `POST` chunks sequentially/concurrently |

> Behind Cloudflare, `auto` typically settles on `packet-up` because Cloudflare buffers streaming request bodies — this is normal and expected.

### `allow_insecure_tls`
- **Type:** `bool` | **Default:** `false`
- Disables TLS certificate verification in CDN mode. Behind Cloudflare, edge certificates are valid public certificates, so keep this **`false`**.

---

## 3. Cloudflare CDN Fields (`xhttp.cdn`)

### `cdn.enabled`
- **Type:** `bool` | **Default:** `false`
- Enables Cloudflare mode. **Must be identical on both Server and Client.**

### `cdn.origin_bind` *(Client only)*
- **Type:** `string` (`ip:port`) | **Default:** `"0.0.0.0:8443"`
- The address and port the Client listens on for incoming connections from Cloudflare.
- Kept separate from `paths[0].addr` so `paths[0].addr` always preserves the Server's licensed IPv4 identity.

### `cdn.host` *(Server only)*
- **Type:** `string` (e.g. `"cdn.example.com"`)
- Your Cloudflare-proxied domain whose DNS `A` record points to the **Client's IP** with the **orange cloud (Proxied) enabled**.
- Cloudflare is anycast: `edge_ips` selects *which edge node* you connect to, while `cdn.host` tells Cloudflare *which origin* to route to.

### `cdn.port` *(Server only)*
- **Type:** `int` | **Default:** `443`
- Must match the Client's `origin_bind` port **and** be one of Cloudflare's supported proxy ports:

| Transport | Cloudflare-Supported Ports |
|---|---|
| **`xhttps` (HTTPS)** | `443`, `2053`, `2083`, `2087`, `2096`, `8443` |
| **`xhttp` (HTTP)** | `80`, `8080`, `8880`, `2052`, `2082`, `2086`, `2095` |

### `cdn.edge_ips` *(Server only)*
- **Type:** `[]string` (e.g. `["104.17.12.5", "162.159.36.7", "172.67.180.44"]`)
- Tried in order; if an edge IP fails, the core temporarily cools it down and moves to the next address. Provide at least 2–3 reachable edge IPs for resilience.

---

## 4. Optional Tuning Parameters

If omitted, balanced defaults apply automatically:

| Field | Type | Default | Description |
|---|---|---|---|
| `host` | `string` | `""` | Overrides `Host` header and TLS SNI in direct mode (`cdn.host` takes priority in CDN mode) |
| `user_agent` | `string` | Standard browser UA | Custom `User-Agent` header |
| `buffer_bytes` | `int` | `32768` (installer CDN: `131072`) | Per-direction pipe buffer size; lower reduces latency, higher aids bulk throughput |
| `up_max_bytes` | `int` | `65536` (64 KB) | Maximum chunk size per `packet-up` request |
| `up_concurrency` | `int` | `8` | Parallel in-flight upload chunks in `packet-up` mode (hides RTT on long paths) |
| `separate_conns` | `bool` | `true` | Keeps upload and download on separate TCP connections to prevent upload queuing from stalling downloads |
| `pad_min` / `pad_max` | `int` | `8` / `48` | Query parameter length range |
| `probe_ms` | `int` | `8000` | Timeout before switching upload mode in `auto` |
| `socket_buf_bytes` | `int` | `131072` (128 KB) | Kernel send/receive socket buffer cap |

---

## 5. Complete Cloudflare CDN Example (`xhttps`)

### Server (Entry Node — Dials Cloudflare Edge)
```json
{
  "mode": "server",
  "transport": "xhttps",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "listeners": [
    {
      "addr": "0.0.0.0:2087",
      "transport": "xhttps",
      "connection_pool": 6,
      "peer_ips": ["CLIENT_PUBLIC_IP"],
      "maps": [
        { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" }
      ]
    }
  ],
  "xhttp": {
    "path": "/api/v2",
    "mode": "auto",
    "allow_insecure_tls": false,
    "cdn": {
      "enabled": true,
      "host": "cdn.example.com",
      "port": 2087,
      "edge_ips": ["104.17.12.5", "162.159.36.7", "172.67.180.44"]
    }
  },
  "socks5": { "enabled": false, "bind": "" }
}
```

### Client (Exit Node — Listens as Cloudflare Origin)
```json
{
  "mode": "client",
  "transport": "xhttps",
  "psk": "YOUR_LICENSE_KEY",
  "profile_id": "default",
  "log_level": "info",
  "paths": [
    {
      "transport": "xhttps",
      "addr": "SERVER_PUBLIC_IP:2087",
      "public_ip": "CLIENT_PUBLIC_IP",
      "cert_file": "/etc/DaggerConnect/certs/cert.pem",
      "key_file": "/etc/DaggerConnect/certs/key.pem",
      "retry_interval": 3,
      "dial_timeout": 10
    }
  ],
  "xhttp": {
    "path": "/api/v2",
    "mode": "auto",
    "cdn": {
      "enabled": true,
      "origin_bind": "0.0.0.0:2087"
    }
  }
}
```

---

## 6. Deployment Checklist

- [ ] `xhttp.path` is **identical** on both Server and Client
- [ ] `xhttp.cdn.enabled` is `true` on **both** ends
- [ ] Server `cdn.port` equals Client `cdn.origin_bind` port and is on Cloudflare's allowed port list
- [ ] DNS `A` record for `cdn.host` points to the **Client** with **Proxied (Orange Cloud)** enabled
- [ ] Origin port is open in the **Client** firewall
- [ ] TLS certificate (`cert_file` / `key_file`) is installed on the **Client** (a self-signed certificate works when Cloudflare SSL/TLS mode is set to **Full**)
- [ ] If using `peer_ips` on the Server, set `public_ip` to the Client's own IPv4 on the Client path
