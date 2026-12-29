<div align="right">

**English** | **[فارسی](../fa/virtual-ip.md)** | **[Home](../../README.md)**

</div>

# Virtual IP (`/30` Private Link) Guide

**Virtual IP** creates a private, encrypted point-to-point `/30` network interface (`dcvip0`, `dcvip1`, ...) between the two servers of any DaggerConnect tunnel (available on all non-`tun` transports).

Once enabled, services on both servers can reach each other directly over private IPv4 addresses (for example `10.88.0.1` ↔ `10.88.0.2`) **without configuring individual port maps or exposing ports on public interfaces**.

---

## 1. Common Use Cases

- **Private SSH / Management:** SSH from Server to Client via `ssh root@10.88.0.2` through the encrypted tunnel.
- **Direct Backend Services:** Connect reverse proxies, databases, monitoring agents, or internal APIs directly across both servers.
- **Multi-Port Flexibility:** Reach any local port on the remote machine without adding each port manually to `maps` or `ports`.
- **Clean Isolation:** Each tunnel on the same host gets its own non-overlapping `/30` subnet (`10.88.0.0/30`, `10.88.1.0/30`, ...) and interface name (`dcvip0`, `dcvip1`, ...).

---

## 2. Addressing Rule (Mirrored Pair)

Both sides must use the **same `/30` private subnet** with `local` and `peer` **swapped**:

| Side | `local` | `peer` | Interface Name |
|---|---|---|---|
| **Server** | `10.88.0.1/30` | `10.88.0.2/30` | `dcvip0` |
| **Client** | `10.88.0.2/30` | `10.88.0.1/30` | `dcvip0` |

> `setup.sh` and `@DaggerConnectBot` automatically pick a free `/30` range and device name (`dcvip0`, `dcvip1`, ...) that does not conflict with existing tunnels on your server.

---

## 3. Configuration Reference (`virtual_ip`)

| Field | Type | Default | Description |
|---|---|---|---|
| `enabled` | `bool` | `false` | Enables the Virtual IP device |
| `name` | `string` | `"dcvip0"` | Linux interface name (unique per tunnel on each host) |
| `local` | `string` | `"10.88.0.1/30"` | Private IPv4/30 assigned to **this** server |
| `peer` | `string` | `"10.88.0.2/30"` | Private IPv4/30 assigned to the **other** server |
| `mtu` | `int` | `1280` | Interface MTU (default `1280` for maximum compatibility across all transports) |

### Server Snippet
```json
"virtual_ip": {
  "enabled": true,
  "name": "dcvip0",
  "local": "10.88.0.1/30",
  "peer": "10.88.0.2/30",
  "mtu": 1280
}
```

### Client Snippet (Swapped)
```json
"virtual_ip": {
  "enabled": true,
  "name": "dcvip0",
  "local": "10.88.0.2/30",
  "peer": "10.88.0.1/30",
  "mtu": 1280
}
```

---

## 4. Verifying Virtual IP

After starting both services:

```bash
# Check the interface on either server
ip addr show dcvip0

# From Server -> ping Client's virtual IP
ping -c 4 10.88.0.2

# From Client -> ping Server's virtual IP
ping -c 4 10.88.0.1
```

If pings succeed, any TCP, UDP, or ICMP application can immediately communicate directly across `10.88.0.1` ↔ `10.88.0.2`.
