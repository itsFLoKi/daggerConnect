<div align="right">

**[English](../en/transports.md)** | **فارسی** | **[صفحه اصلی](../../README.fa.md)**

</div>

# راهنمای کامل ترنسپورت‌ها

**DaggerConnect v5.2** دارای **۱۴ ترنسپورت** داخلی است که پروتکل‌های TCP، WebSocket، HTTP/HTTPS، TLS 1.3، xHTTP سازگار با CDN، کوانتوم با تصحیح خطا (FEC)، UDP پرسرعت (Nova)، تونل لایه ۳ (TUN) و ترافیک نیتیو IPv6 (DC6) را پوشش می‌دهد.

> **قانون مهم:** هر دو طرف (سرور و کلاینت) باید **ترنسپورت یکسان** و تنظیمات متناظر داشته باشند. برای انتخاب بهترین ترنسپورت روی مسیر خود، از **[تستر داخلی LinkTest](linktest.md)** استفاده کنید.

---

## جدول مقایسه سریع ترنسپورت‌ها

| # | ترنسپورت | پایه پروتکل | نیاز به گواهی | پشتیبانی Multi-Path | بهترین کاربرد |
|---:|---|---|:---:|:---:|---|
| 1 | `tcp` | TCP | خیر | بله | مسیرهای تمیز، کمترین مصرف CPU، حداکثر سرعت |
| 2 | `ws` | WebSocket (HTTP) | خیر | بله | فورواردینگ استاندارد WebSocket |
| 3 | `wss` | WebSocket روی TLS | بله | بله | WebSocket رمزنگاری‌شده روی پورت 443 یا دلخواه |
| 4 | `http` | HTTP/1.1 | خیر | بله | اتصال با ساختار HTTP ساده |
| 5 | `https` | HTTPS (TLS) | بله | بله | ترافیک HTTP رمزنگاری‌شده با گواهی TLS |
| 6 | `quantum` | پکت اختصاصی + FEC | خیر | بله | مسیرهای دارای پکت‌لاس یا نوسان (`auto`/`btr`/`drc`) |
| 7 | `quantum+` | کوانتوم چندحامله | خیر | بله | ترافیک سنگین هم‌زمان روی مسیرهای پرتلاطم |
| 8 | `tun` | اینترفیس لایه ۳ (TUN) | خیر | مستقل | مسیریابی کامل IP با ۶ پروفایل (`tcp`/`udp`/`icmp`/`gre`/`ipip`/`bip`) |
| 9 | `xhttp` | HTTP واقعی | خیر | بله | HTTP کامل و رله از طریق CDN ([راهنمای xHTTP](xhttp.md)) |
| 10 | `xhttps` | HTTPS واقعی | بله | بله | **Cloudflare CDN** و ریورس‌پروکسی‌های HTTPS ([راهنمای xHTTP](xhttp.md)) |
| 11 | `dc6` | IPv6 نیتیو | خیر | مستقل | انتقال دیتای تانل روی IPv6 در سرورهای Dual-Stack |
| 12 | `quantum-gaming` | کوانتوم (`profile: gaming`) | خیر | بله | بازی آنلاین و تماس صوتی UDP با کمترین جیتر |
| 13 | `nova` | UDP پرسرعت | خیر | بله | مسیرهای UDP باز با سرعت بالا و سربار کم |
| 14 | `tlsx` | TLS 1.3 | **خیر** | بله | اتصال رمزنگاری‌شده TLS 1.3 بدون نیاز به دامنه یا گواهی SSL |

---

## ۱. ترنسپورت `tcp`

سریع‌ترین و سبک‌ترین گزینه روی مسیرهای سالم و بدون افت بسته؛ کمترین مصرف پردازنده و بدون سربار اضافی.

### سرور (`tcp`)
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

### کلاینت (`tcp`)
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

## ۲. ترنسپورت‌های `ws` و `wss` (WebSocket)

انتقال حامل‌های تانل در بستر استاندارد WebSocket:
- **`ws`:** بدون TLS و بدون نیاز به گواهی.
- **`wss`:** روی TLS (نیازمند `cert_file` و `key_file` در سمت سرور؛ اینستالر می‌تواند گواهی Self-Signed یا Let's Encrypt بسازد یا فایل گواهی شما را استفاده کند).
- **تنظیم اختصاصی:** `ws_settings.path` (پیش‌فرض `"/ws"`؛ باید روی هر دو طرف دقیقاً یکی باشد).

### سرور (`wss`)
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

### کلاینت (`wss`)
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

## ۳. ترنسپورت‌های `http` و `https`

استفاده از ساختار HTTP/1.1 (`http`) یا نسخه رمزنگاری‌شده با TLS (`https`) با امکان تنظیم Host و مسیر URL:
- **فیلدهای `http_settings`:**
  - `fake_domain` (رشته، پیش‌فرض `"www.google.com"`): مقدار هدر Host.
  - `path` (رشته، پیش‌فرض `"/search"`): مسیر URL.
  - `fake_ua` (رشته، اختیاری): مقدار User-Agent دلخواه.
  - `chunked_encoding` (بولین، اختیاری): فعال‌سازی ارسال Chunked.
  - `session_cookie` (بولین، اختیاری): ارسال هدر Cookie نشست.
  - `custom_headers` (آرایه رشته، اختیاری): هدرهای اضافه به شکل `"Key: Value"`.
- در حالت `https` فایل‌های `cert_file` و `key_file` در سمت سرور لازم هستند.

### سرور (`https`)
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

## ۴. ترنسپورت `tlsx` (TLS 1.3 بدون نیاز به دامنه و گواهی)

یک ترنسپورت مدرن بر پایه **TLS 1.3** که **هیچ نیازی به خرید دامنه یا نصب گواهی SSL ندارد**.
- نام سرور TLS (SNI) از طریق `http_settings.fake_domain` تنظیم می‌شود (پیش‌فرض `"www.microsoft.com"`).
- روی پورت `443` یا هر پورت دلخواه اجرا می‌شود و یکی از بهترین انتخاب‌ها به‌عنوان مسیر پشتیبان در حالت Multi-Path است.

### سرور (`tlsx`)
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

### کلاینت (`tlsx`)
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

## ۵. ترنسپورت‌های `xhttp` و `xhttps` (سازگار با Cloudflare CDN)

برخلاف `http`/`https`، این دو ترنسپورت کل نشست را در قالب درخواست‌های واقعی HTTP/HTTPS منتقل می‌کنند و کاملاً با **Cloudflare CDN** و ریورس‌پروکسی‌های استاندارد سازگارند.
- از هر دو حالت مستقیم و حالت CDN (`cdn.enabled: true`) با پشتیبانی از لیست Edge IPها پشتیبانی می‌کنند.
- برای راهنمای کامل و چک‌لیست کلادفلیر، **[راهنمای کامل xHTTP / xHTTPS](xhttp.md)** را ببینید.

---

## ۶. خانواده `quantum`، `quantum+` و `quantum-gaming`

**Quantum** ترنسپورت پکتی پایدار با **تصحیح خطای تطبیقی (FEC)** و ریکاوری سریع افت بسته است که روی مسیرهای دارای پکت‌لاس و نوسان عملکرد بسیار پایداری ارائه می‌دهد.

### تنظیمات بخش `quantum`

| فیلد | نوع | پیش‌فرض | مقادیر و توضیح |
|---|---|---|---|
| `mode` | string | `"auto"` | **`auto`** (پیشنهادی: انتخاب خودکار و فالبک هوشمند)، **`btr`** (سرعت بالاتر روی مسیرهای پرپهنای‌باند)، **`drc`** (حالت پایداری بالا) |
| `mtu` | int | `1350` | حداکثر اندازه بسته (`512` تا `9000`). در مسیرهای با MTU پایین‌تر مقدار `1280` تا `1320` مناسب‌تر است |
| `block` | string | `"aes"` | الگوریتم رمزنگاری هدر/بسته: **`aes`** (پیشنهادی)، **`salsa20`** یا **`none`** (در دو طرف یکسان باشد) |
| `profile` | string | `""` | مقدار **`"gaming"`** (گزینه ۱۲ اینستالر: `quantum-gaming`) برای کمترین جیتر در بازی و تماس صوتی |

### زیرمجموعه‌ها
- **`quantum`:** حالت استاندارد با انتخاب `mode`، `mtu` و `block`.
- **`quantum+`:** نسخه چندحامله (Multi-Carrier) برای بار هم‌زمان سنگین و پهنای باند بیشتر.
- **`quantum-gaming`:** همان کوانتوم با `"profile": "gaming"` روی هر دو سمت، بهینه‌شده برای ترافیک زنده UDP.

### سرور (`quantum`)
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

### کلاینت (`quantum`)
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

## ۷. ترنسپورت `nova` (UDP پرسرعت)

یک ترنسپورت سبک و پرسرعت بر پایه **UDP** با سربار بسیار کم. زمانی که مسیر UDP بین دو سرور باز و باکیفیت است، `nova` سرعت دانلود و آپلود بالا همراه با تأخیر پایین ارائه می‌دهد.

### سرور (`nova`)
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

## ۸. ترنسپورت `tun` (تونل لایه ۳ لینوکس)

یک اینترفیس شبکه **لایه ۳ (TUN)** بین دو سرور ایجاد می‌کند و بسته‌های IP رمزنگاری‌شده را روی یکی از **۶ پروفایل کپسوله‌سازی** منتقل می‌کند:

| پروفایل (`ipx.profile`) | حامل زیرلایه | نیاز به پورت؟ | توضیح |
|---|---|:---:|---|
| **`tcp`** | TCP لایه ۴ | بله (`l4_port`) | بیشترین سازگاری با فایروال‌ها |
| **`udp`** | UDP لایه ۴ | بله (`l4_port`) | سریع و کم‌تأخیر روی مسیرهای UDP باز |
| **`icmp`** | پروتکل IP 1 (ICMP) | خیر | مناسب مسیرهایی که ICMP بدون محدودیت رد می‌شود |
| **`gre`** | پروتکل IP 47 (GRE) | خیر | سربار کم در دیتاسنترهای پشتیبان GRE |
| **`ipip`** | پروتکل IP 4 (IPIP) | خیر | کپسوله‌سازی مستقیم IP-in-IP (قبل از انتخاب با LinkTest چک کنید) |
| **`bip`** | حالت IP دوگانه | خیر | پروفایل جایگزین لایه ۳ |

### فیلدهای بخش `tun` و `ipx`

| بخش و فیلد | نوع | پیش‌فرض | توضیح |
|---|---|---|---|
| `tun.encapsulation` | string | `"ipx"` | موتور کپسوله‌سازی |
| `tun.name` | string | خودکار (`dc...`) | نام یکتای اینترفیس TUN در لینوکس (۱ تا ۱۵ کاراکتر) |
| `tun.local_addr` | string | مثلاً `10.10.10.1/24` | آی‌پی داخلی این سمت (در سمت مقابل برعکس می‌شود) |
| `tun.remote_addr` | string | مثلاً `10.10.10.2` | آی‌پی داخلی سمت مقابل |
| `tun.encrypt` | bool | `true` | رمزنگاری بسته‌های تونل |
| `tun.heartbeat_sec` | int | `10` | بازه ارسال پالس سلامت به ثانیه (`1` تا `60`) |
| `tun.idle_timeout_sec` | int | `90` | زمان سکوت قبل از تأیید زنده بودن سمت مقابل (`>= 3 * heartbeat_sec`) |
| `ipx.mode` | string | `"server"` / `"client"` | نقش این سمت |
| `ipx.profile` | string | `"tcp"` | `tcp`، `udp`، `icmp`، `gre`، `ipip` یا `bip` (در دو سمت یکسان باشد) |
| `ipx.l4_port` | int | `443` | پورت سرویس (برای `tcp` و `udp`) |
| `ipx.listen_ip` | string | آی‌پی محلی | آی‌پی عمومی همین سرور |
| `ipx.dst_ip` | string | آی‌پی مقابل | آی‌پی عمومی سرور مقابل |
| `ipx.interface` | string | خودکار | نام کارت شبکه (مثلاً `eth0`) |
| `ipx.sock_buf` | int | `0` (خودکار) | اندازه بافر سوکت کرنل (`0` = خودکار) |

### سرور (`tun` / `udp`)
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

## ۹. ترنسپورت `dc6` (انتقال دیتا روی IPv6 نیتیو)

تمام دیتای تونل را به‌صورت مستقیم روی **IPv6** منتقل می‌کند و از **IPv4** صرفاً برای هویت لایسنس استفاده می‌کند. مناسب سرورهایی که هر دو دارای آدرس IPv6 عمومی هستند.
- سرور روی آدرس IPv6 گوش می‌دهد (مثلاً `[::]:8443`).
- کلاینت در `paths[0].addr` آدرس `IPv4:Port` سرور را نگه می‌دارد و در `paths[0].ipv6_addr` آدرس `[IPv6]:Port` سرور را وارد می‌کند.

### سرور (`dc6`)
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

### کلاینت (`dc6`)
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
