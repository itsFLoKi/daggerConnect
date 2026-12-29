<div align="right">

**English** | **[فارسی](../fa/linktest.md)** | **[Home](../../README.md)**

</div>

# Built-in LinkTest Guide

**LinkTest** (Installer Menu **Option `11`** or **Tester** in `@DaggerConnectBot`) benchmarks the real network path between your two servers across every transport family — measuring live **latency (ms)**, **real throughput (Mbps)**, **TCP retransmits / stability**, and **Direct vs. Reverse** speed — then recommends the exact transport best suited to each workload.

---

## 1. How to Run LinkTest via `setup.sh`

You run **Server** on one machine first, then **Client** on the other machine using the **same PSK and Profile ID**:

### Step 1 — On the Server (Entry Node)
1. Run `sudo ./setup.sh` and select **`11) Tester`**.
2. Choose **`1) Server (waits for test)`**.
3. Pick an existing profile (or enter your PSK & Profile ID). The Server starts listening and waits for the Client probe.

### Step 2 — On the Client (Exit Node)
1. Run `sudo ./setup.sh` and select **`11) Tester`**.
2. Choose **`2) Client (runs test against Server)`**.
3. Enter the **Server public IPv4**.
4. Choose test depth:
   - **`1) Quick test (~1 min)`** — fast check of reachability, latency, and throughput.
   - **`2) Full test (~2–3 min, more accurate)`** — deeper sustained throughput, stability, and directional testing (**recommended**).

### Step 3 — Review the Saved Report Anytime
Select **`11) Tester` → `3) Last report`** (or read `/var/tmp/dc-beta432-linktest-last.txt`).

> **Even Easier:** If both servers are connected to **[@DaggerConnectBot](https://t.me/DaggerConnectBot)**, tap **Tester** in the bot and pick the two servers — the bot orchestrates both sides automatically and sends you the formatted report directly in Telegram.

---

## 2. Understanding the LinkTest Report

### Transport Table
Each transport row reports:
- **Latency (`ms`)** — measured round-trip time on that protocol.
- **Speed (`Mbps`)** — real measured throughput (values prefixed with `~` are realistic estimates derived from the measured carrier speed for transports that use specialized packet framing).
- **Status:**
  - `OK` — clean, steady path
  - `WARN` — works, but observed elevated retransmits or speed variance
  - `FAIL` — protocol/port did not pass on this link (e.g. `tun / ipip` when a provider drops IP protocol 4)

### Recommended By Use Case
Instead of giving you only one generic guess, LinkTest v5.2 breaks down the best transport for every scenario:

| Category | What It Optimizes For |
|---|---|
| **Overall Best** | Best balanced transport & direction (`reverse` vs `direct`) for general use |
| **Streaming** | Smooth, low-variance sustained bandwidth |
| **Gaming** | Lowest latency and jitter (`quantum-gaming` or lowest-jitter UDP/TLS route) |
| **Web Browsing** | Fastest connection setup and responsive small transfers |
| **Download** | Highest peak throughput |
| **Heavy Load** | Best stability-to-throughput ratio under sustained concurrent load |
| **Backup** | Best cross-family failover transport for [Multi-Path](multipath.md) |

---

## 3. Tips for Accurate Results

- Run LinkTest when the link is not already saturated by a large file transfer.
- Make sure your firewall does not block the temporary test ports between the two servers (LinkTest automatically skips ports already in use on the Server).
- After picking a transport from **Recommended By Use Case**, configure the **same transport, direction, and profile** on both Server and Client.
