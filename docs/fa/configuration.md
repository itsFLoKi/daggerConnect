<div align="right">

**[English](../en/configuration.md)** | **فارسی** | **[صفحه اصلی](../../README.fa.md)**

</div>

# مرجع کامل تنظیمات و کانفیگ

**DaggerConnect** هر دو فرمت **JSON** (`.json`، پیش‌فرض `setup.sh`) و **YAML** (`.yaml`) را در مسیر `/etc/DaggerConnect/` پشتیبانی می‌کند. نام تمامی فیلدها در هر دو فرمت یکسان است.

---

## ۱. فیلدهای سطح بالا (Top-Level)

| فیلد | نوع | پیش‌فرض | توضیح |
|---|---|---|---|
| `mode` | `string` | *(الزامی)* | `"server"` (سمت ورودی) یا `"client"` (سمت خروجی) |
| `transport` | `string` | *(الزامی)* | ترنسپورت اصلی: `tcp`، `ws`، `wss`، `http`، `https`، `tlsx`، `xhttp`، `xhttps`، `quantum`، `quantum+`، `nova`، `tun`، `dc6` |
| `direction` | `string` | `"reverse"` | `"reverse"` (کلاینت به سرور — پیش‌فرض) یا `"direct"` (سرور به کلاینت) |
| `psk` | `string` | *(الزامی)* | کلید لایسنس / Pre-Shared Key (در دو طرف یکسان؛ بدون `"` و `\`) |
| `profile_id` | `string` | `"default"` | شناسه پروفایل منطقی (در دو طرف یکسان؛ برای چند تانل هم‌زمان روی یک سرور، شناسه یکتا بگذارید) |
| `log_level` | `string` | `"info"` | سطح لاگ: `"error"`، `"warn"`، `"info"` یا `"debug"` |
| `profile` | `string` | `""` | پروفایل تیونینگ اختیاری: `balanced`، `aggressive`، `latency`، `gaming` یا `cpu-efficient` |
| `cert_file` / `key_file` | `string` | `""` | مسیر اختیاری گواهی و کلید TLS در سطح بالا (در صورت خالی بودن در listener/path به ارث می‌رسد) |

---

## ۲. حالت معکوس در برابر مستقیم (`direction`)

هر دو جهت برقراری اتصال پشتیبانی می‌شوند و نقش سرور (ورودی کاربران) و کلاینت (خروجی اینترنت) تغییری نمی‌کند:

| حالت | چه کسی وصل می‌شود؟ | تنظیم سمت سرور | تنظیم سمت کلاینت | کاربرد |
|---|---|---|---|---|
| **`reverse`** *(پیش‌فرض)* | کلاینت به سرور وصل می‌شود | `listeners[].addr`: `"0.0.0.0:PORT"` | `paths[].addr`: `"SERVER_IP:PORT"` | حالت استاندارد؛ مناسب وقتی کلاینت پشت NAT یا آی‌پی متغیر است |
| **`direct`** | سرور به کلاینت وصل می‌شود | `direction: "direct"` و `listeners[].target_addr`: `"CLIENT_IP:PORT"` | `direction: "direct"` و `paths[].listen_addr`: `"0.0.0.0:PORT"` (فیلد `addr` همچنان `SERVER_IP:PORT` می‌ماند) | مناسب وقتی سرعت دانلود/آپلود در جهت مستقیم بهتر است (با [LinkTest](linktest.md) بسنجید) |

---

## ۳. پورت‌فورواردینگ (`ports` و `maps`)

در بخش `listeners[]` سمت **سرور** تعریف می‌شود و هر دو پروتکل **TCP** و **UDP** را پشتیبانی می‌کند.

### فرمت کوتاه (`ports`)
به‌صورت خودکار **هم TCP و هم UDP** را به `127.0.0.1` فوروارد می‌کند:
```json
"ports": [
  "8080",
  "2222=22",
  "443=8443"
]
```
- `"8080"` ← پورت `8080` سرور به `127.0.0.1:8080` کلاینت فوروارد می‌شود.
- `"2222=22"` ← پورت `2222` سرور به `127.0.0.1:22` کلاینت فوروارد می‌شود.

### فرمت کامل (`maps`)
زمانی که نیاز به تفکیک `tcp`/`udp`، آی‌پی bind خاص یا مقصد غیر از `127.0.0.1` دارید:
```json
"maps": [
  { "type": "tcp", "bind": "0.0.0.0:8080", "target": "127.0.0.1:8080" },
  { "type": "udp", "bind": "0.0.0.0:5000", "target": "127.0.0.1:5000" },
  { "type": "tcp", "bind": "0.0.0.0:2222", "target": "192.168.1.10:22" }
]
```
> اگر `"type"` نوشته نشود، هم TCP و هم UDP روی آن مپ فعال می‌شوند.

---

## ۴. فیلدهای `listeners[]` (سرور) و `paths[]` (کلاینت)

### فیلدهای `listeners[]` (سرور)
| فیلد | نوع | توضیح |
|---|---|---|
| `id` | `string` | شناسه اختیاری (برای Multi-Path، مثلاً `"path1"`) |
| `addr` | `string` | آدرس و پورت گوش‌دادن (مثلاً `"0.0.0.0:8443"` یا `"[::]:8443"` برای `dc6`) |
| `transport` | `string` | نام ترنسپورت این لیسنر |
| `direction` | `string` | `"reverse"` یا `"direct"` |
| `target_addr` | `string` | آدرس `IP:Port` کلاینت در حالت `direct` |
| `cert_file` / `key_file` | `string` | مسیر گواهی و کلید خصوصی TLS (برای `wss`، `https`، `xhttps`) |
| `maps` / `ports` | آرایه | قوانین پورت‌فورواردینگ |
| `peer_ips` | `[]string` | لیست مجاز IPv4/CIDR کلاینت‌ها (مثلاً `["203.0.113.20"]`؛ خالی = باز) |
| `public_ip` | `string` | آی‌پی عمومی اعلانی سرور (اختیاری) |
| `connection_pool` | `int` | تعداد حامل‌های خروجی در حالت Cloudflare CDN یا حالت `direct` |
| `priority` / `weight` / `failover_group` | int / string | تنظیمات اولویت و گروه برای [Multi-Path](multipath.md) |

### فیلدهای `paths[]` (کلاینت)
| فیلد | نوع | توضیح |
|---|---|---|
| `id` | `string` | شناسه مسیر (مثلاً `"path1"`) |
| `transport` | `string` | ترنسپورت مسیر (در صورت خالی بودن از سطح بالا به ارث می‌رسد) |
| `addr` | `string` | آدرس `IPv4:Port` سرور (همیشه آی‌پی لایسنس سرور را نگه می‌دارد) |
| `ipv6_addr` | `string` | آدرس `[IPv6]:Port` سرور (مخصوص `dc6`) |
| `direction` | `string` | `"reverse"` یا `"direct"` |
| `listen_addr` | `string` | آدرس گوش‌دادن محلی در حالت `direct` (مثلاً `"0.0.0.0:8443"`) |
| `connection_pool` | `int` | حداقل تعداد اتصال در هر مسیر (پیش‌فرض `6`، بازه `1–64`؛ زیر بار خودکار افزایش می‌یابد) |
| `aggressive_pool` | `bool` | نگه داشتن اتصال‌های اضافی به‌صورت دائمی (پیش‌فرض `false`) |
| `retry_interval` | `int` | فاصله زمانی تلاش مجدد اتصال به ثانیه (پیش‌فرض `3`) |
| `dial_timeout` | `int` | مهلت برقراری اتصال به ثانیه (پیش‌فرض `10`) |
| `peer_ips` | `[]string` | لیست مجاز آی‌پی سرورهای قابل قبول |
| `public_ip` | `string` | آی‌پی عمومی خود کلاینت (لازم در حالت CDN زمانی که سرور `peer_ips` دارد) |
| `priority` / `weight` / `role` | int / string | تنظیمات [Multi-Path](multipath.md) (`role`: `"primary"` یا `"backup"`) |

---

## ۵. پروکسی مستقل SOCKS5 (`socks5`)

به‌صورت مستقل روی سمت **سرور** اجرا می‌شود و ترافیک متصل به خود را از تانل عبور داده و از سمت **کلاینت** خارج می‌کند.

| فیلد | نوع | پیش‌فرض | توضیح |
|---|---|---|---|
| `enabled` | `bool` | `false` | فعال یا غیرفعال کردن SOCKS5 |
| `bind` | `string` | `"127.0.0.1:6060"` | آدرس گوش‌دادن (برای مصرف محلی `127.0.0.1` و در صورت نیاز به `0.0.0.0` حتماً با احراز هویت) |
| `username` | `string` | `""` | نام کاربری RFC 1929 (۱ تا ۲۵۵ کاراکتر) |
| `password` | `string` | `""` | رمز عبور RFC 1929 (۱ تا ۲۵۵ کاراکتر) |
| `allow_ips` | `[]string` | `[]` | محدودسازی آی‌پی/رنج‌های مجاز برای اتصال به SOCKS5 |
| `block_private` | `bool` | `false` | مسدودسازی درخواست به آدرس‌های خصوصی/لوکال (`127.0.0.1`، RFC1918، `169.254.169.254`) |
| `max_connections` | `int` | `4096` | حداکثر تعداد اتصال هم‌زمان |
| `confirm_connect` | `bool` | `false` | انتظار برای تأیید اتصال نهایی در سمت کلاینت پیش از ارسال پاسخ `CONNECT` |

نمونه کانفیگ:
```json
"socks5": {
  "enabled": true,
  "bind": "0.0.0.0:6060",
  "username": "dagger",
  "password": "STRONG_PASSWORD",
  "allow_ips": ["127.0.0.1", "203.0.113.0/24"],
  "block_private": true,
  "max_connections": 4096
}
```

تست روی سرور:
```bash
curl -x socks5h://dagger:STRONG_PASSWORD@127.0.0.1:6060 https://ifconfig.me
```

---

## ۶. تنظیمات هسته حامل‌ها (`dc`)

توزیع استریم‌های کاربران بین حامل‌های زیرلایه را مدیریت می‌کند تا افت یک بسته باعث توقف بقیه کاربران نشود (جلوگیری از Head-of-Line Blocking):

| فیلد | نوع | پیش‌فرض | توضیح |
|---|---|---|---|
| `streams_per_carrier` | `int` | `8` | سقف تعداد اتصال‌های مشترک روی یک حامل. عدد کمتر ایزوله‌سازی بهتر در مسیرهای دارای پکت‌لاس می‌دهد |
| `max_carriers` | `int` | `32` | سقف تعداد حامل‌هایی که زیر بار به‌صورت خودکار باز می‌شوند |
| `window_bytes` | `int` | خودکار (`512 KB–2 MB`) | پنجره جریان هر استریم (`window / RTT` تعیین‌کننده سقف سرعت تک‌کانکشن است؛ مثلاً `2097152` برای دانلود تک‌رشته‌ای سریع‌تر) |

```json
"dc": {
  "streams_per_carrier": 8,
  "max_carriers": 32,
  "window_bytes": 2097152
}
```

---

## ۷. تنظیمات پیشرفته و پایش سلامت (`advanced`)

تمام ترنسپورت‌ها از یک بودجه یکپارچه و تطبیقی با RTT برای تشخیص قطعی و ریکاوری سریع استفاده می‌کنند:

| فیلد | نوع | پیش‌فرض | توضیح |
|---|---|---|---|
| `auto_tune` | `bool` | `true` | تنظیم خودکار بافرهای سوکت و پارامترهای اجرایی |
| `health_probe_sec` | `int` | `10` | فاصله ارسال پالس سلامت (ثانیه) |
| `health_probe_timeout_ms` | `int` | `3000`–`4000` | مهلت پاسخ هر پالس به میلی‌ثانیه (به‌طور خودکار با RTT مسیر تطبیق می‌یابد) |
| `health_max_missed` | `int` | `4`–`5` | تعداد پالس بی‌پاسخ متوالی پیش از اعلام قطعی و اتصال مجدد |
| `handshake_timeout_sec` | `int` | `30` | مهلت انجام Handshake اولیه |
| `tcp_keepalive` | `int` | `30` | بازه TCP Keepalive سیستم‌عامل (ثانیه) |
| `connection_timeout` | `int` | `30` | مهلت اتصال به سرویس مقصد فورواردشده (ثانیه) |
| `cleanup_interval` | `int` | `3` | بازه پاک‌سازی کانکشن‌های منقضی (ثانیه) |
| `max_udp_flows` | `int` | `2000` | حداکثر تعداد نشست هم‌زمان UDP فورواردشده |
| `udp_flow_timeout` | `int` | `300` | زمان بیکاری پیش از بستن نشست UDP (ثانیه) |
| `udp_buffer_size` | `int` | خودکار | اندازه بافر ارسال/دریافت UDP |
| `tcp_read_buffer` / `tcp_write_buffer` | `int` | خودکار | اندازه بافر خواندن/نوشتن TCP |

```json
"advanced": {
  "auto_tune": true,
  "tcp_keepalive": 30,
  "connection_timeout": 30,
  "cleanup_interval": 3,
  "health_probe_sec": 10,
  "health_probe_timeout_ms": 4000,
  "health_max_missed": 5,
  "handshake_timeout_sec": 30
}
```

---

## ۸. پروفایل‌های آماده تیونینگ (`profile`)

| پروفایل | کاربرد |
|---|---|
| `balanced` | تعادل میان سرعت، پینگ و مصرف منابع (حالت استاندارد) |
| `aggressive` | پنجره‌های بزرگ‌تر و ارسال مجدد سریع‌تر برای حداکثر سرعت |
| `latency` | زمان‌بندی فشرده‌تر برای ترافیک تعاملی و پینگ پایین |
| `gaming` | MTU پایین‌تر (`1200`) و حداقل جیتر برای بازی آنلاین |
| `cpu-efficient` | مصرف کمتر رم و پردازنده برای سرورهای ضعیف‌تر |

---

## ۹. نمونه معادل YAML

همان کانفیگ سرور `tlsx` به فرمت YAML:

```yaml
mode: server
transport: tlsx
psk: "YOUR_LICENSE_KEY"
profile_id: "default"
log_level: info

listeners:
  - addr: "0.0.0.0:8443"
    transport: tlsx
    ports:
      - "8080"
      - "2222=22"

http_settings:
  fake_domain: "www.microsoft.com"

socks5:
  enabled: true
  bind: "127.0.0.1:6060"

advanced:
  auto_tune: true
  health_probe_sec: 10
  health_probe_timeout_ms: 4000
  health_max_missed: 5
```
