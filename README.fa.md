<div align="center">

# DaggerConnect

**موتور حرفه‌ای تانل معکوس و مستقیم با پشتیبانی از چندین ترنسپورت**

[![Version](https://img.shields.io/badge/Core-v5.2.0%20Stable-2ea44f?style=for-the-badge)](https://github.com/itsFLoKi/daggerConnect/releases)
[![Launcher](https://img.shields.io/badge/Launcher-v1.4.1-blue?style=for-the-badge)](https://github.com/itsFLoKi/daggerConnect/releases/latest)
[![Platform](https://img.shields.io/badge/Linux-amd64%20%7C%20arm64-informational?style=for-the-badge)](#پیشنیازها)
[![Telegram Channel](https://img.shields.io/badge/Channel-@DaggerConnect-26A5E4?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/DaggerConnect)
[![Telegram Bot](https://img.shields.io/badge/Bot%20%26%20Panel-@DaggerConnectBot-0088cc?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/DaggerConnectBot)

**[English](README.md)** | **فارسی (Persian)**

[نصب سریع](#نصب-سریع) • [ویژگی‌ها](#ویژگیهای-کلیدی) • [ترنسپورت‌ها](#مرور-ترنسپورتها) • [فهرست راهنماها](#فهرست-کامل-راهنماها) • [کنترل پنل تلگرام](#کنترل-پنل-تلگرام) • [پشتیبانی](#پشتیبانی)

</div>

---

## معرفی

**DaggerConnect** یک موتور تانل پرسرعت و پایدار برای لینوکس است که دو سرور را روی طیف گسترده‌ای از پروتکل‌های شبکه به هم متصل می‌کند. این ابزار از **پورت‌فورواردینگ TCP و UDP**، **پروکسی مستقل SOCKS5**، **آی‌پی مجازی لایه ۳ (Virtual IP)**، **چندمسیره هوشمند (Multi-Path / Failover / Bonding)**، **حالت اتصال معکوس و مستقیم (`reverse` / `direct`)** و **تستر داخلی (LinkTest)** پشتیبانی می‌کند و هم از طریق اسکریپت نصب تعاملی (`setup.sh`) و هم از طریق کنترل پنل ربات تلگرام (`@DaggerConnectBot`) قابل مدیریت است.

```mermaid
flowchart LR
    User["کاربران / سرویس‌ها"] -->|"Port Maps / SOCKS5 / Virtual IP"| S["سرور DaggerConnect\n(سمت ورودی)"]
    S <-->|"تانل رمزنگاری‌شده چندترنسپورته\n(تک‌مسیره یا چندمسیره)"| C["کلاینت DaggerConnect\n(سمت خروجی)"]
    C -->|"خروجی TCP / UDP"| Net["سرویس‌های مقصد / اینترنت"]
```

---

## نصب سریع

اسکریپت رسمی نصب را با دسترسی `root` روی **هر دو سرور** اجرا کنید:

```bash
curl -O https://raw.githubusercontent.com/itsFLoKi/daggerConnect/main/setup.sh
chmod +x setup.sh
sudo ./setup.sh
```

اینستالر به‌صورت خودکار:
- معماری سرور (`amd64` / `arm64`) را تشخیص می‌دهد و نسخه مناسب **DaggerLauncher** را دانلود می‌کند
- پیش‌نیازهای سیستمی (`curl`، `python3`، `iptables`، `iproute2`، `libpcap`) را نصب می‌کند
- آخرین نسخه پایدار هسته (`release / latest`) را به‌صورت خودکار دریافت می‌کند
- فایل کانفیگ JSON و سرویس `systemd` را می‌سازد و راه‌اندازی می‌کند

> همچنین می‌توانید بدون نیاز به SSH، از طریق کنترل پنل ربات [@DaggerConnectBot](https://t.me/DaggerConnectBot) سرورها و تانل‌ها را مدیریت و تست کنید.

---

## ویژگی‌های کلیدی

- **۱۴ ترنسپورت داخلی** — `tcp`، `ws`، `wss`، `http`، `https`، `tlsx`، `xhttp`، `xhttps`، `quantum`، `quantum+`، `quantum-gaming`، `nova`، `tun` و `dc6` (انتقال دیتا روی IPv6 نیتیو).
- **حالت معکوس و مستقیم (`reverse` / `direct`)** — پشتیبانی از اتصال پیش‌فرض `reverse` (کلاینت به سرور) و حالت `direct` (سرور به کلاینت) متناسب با وضعیت مسیر و جهت پهنای باند.
- **موتور هوشمند چندمسیره (Multi-Path)** — ترکیب چند ترنسپورت در حالت‌های **Failover (`active_backup`)**، **Active / Active**، **Load Balance** و **Bonding** با پایش خودکار کیفیت مسیر و بازگشت خودکار (Failback).
- **معماری بدون Head-of-Line Blocking** — مدیریت چندحامل (Multi-Carrier) و پنجره‌های تطبیقی برای حفظ پینگ پایدار زیر بار سنگین کاربران.
- **پورت‌فورواردینگ کامل TCP و UDP** — تعریف ساده (`"8080"` یا `"2222=22"`) یا پیشرفته با `maps` و تعیین دقیق آدرس bind و target.
- **پروکسی مستقل SOCKS5** — قابل فعال‌سازی سمت سرور همراه با احراز هویت نام‌کاربری/رمزعبور، محدودسازی آی‌پی مجاز (`allow_ips`)، مسدودسازی مقصدهای خصوصی (`block_private`) و سقف اتصال هم‌زمان.
- **آی‌پی مجازی (Virtual IP `/30`)** — ایجاد یک اینترفیس خصوصی نقطه‌به‌نقطه (`dcvip0` مثلاً `10.88.0.1/30` ↔ `10.88.0.2/30`) برای ارتباط مستقیم دو سرور بدون نیاز به باز کردن پورت عمومی.
- **تستر داخلی لینک (LinkTest — گزینه ۱۱)** — تست واقعی پینگ، سرعت و پایداری ترنسپورت‌ها بین دو سرور و پیشنهاد بهترین گزینه برای هر کاربرد (بهترین کلی، استریم، گیم، وب‌گردی، دانلود، فشار سنگین و پشتیبان).
- **پشتیبانی از JSON و YAML** — سازگاری کامل با هر دو فرمت و اجرای استاندارد تحت `systemd` با ری‌استارت خودکار.
- **مصرف بهینه منابع** — کانکشن‌های بیکار کمترین مصرف CPU و RAM را دارند و مصرف منابع متناسب با ترافیک واقعی مقیاس می‌شود.

---

## مرور ترنسپورت‌ها

| ترنسپورت | پایه / لایه | نیاز به گواهی TLS | بهترین کاربرد |
|---|---|:-:|---|
| **`tcp`** | TCP مستقیم | خیر | مسیرهای تمیز با کمترین سربار و حداکثر سرعت |
| **`ws` / `wss`** | WebSocket | در `wss`: بله | مسیرهای استاندارد WebSocket و پشت ریورس‌پروکسی |
| **`http` / `https`** | HTTP / HTTPS | در `https`: بله | مسیرهای مبتنی بر HTTP/HTTPS با دامنه و مسیر دلخواه |
| **`tlsx`** | TLS 1.3 | **خیر** | اتصال رمزنگاری‌شده TLS 1.3 بدون نیاز به دامنه یا گواهی SSL |
| **`xhttp` / `xhttps`** | HTTP / HTTPS واقعی | در CDN / `xhttps`: بله | **Cloudflare CDN** و ریورس‌پروکسی‌های HTTP ([راهنمای کامل](docs/fa/xhttp.md)) |
| **`quantum`** | پکت اختصاصی + FEC | خیر | مسیرهای دارای پکت‌لاس یا نوسان — حالت‌های `auto`، `btr`، `drc` |
| **`quantum+`** | کوانتوم چندحامله | خیر | ترافیک هم‌زمان سنگین روی مسیرهای دارای افت بسته |
| **`quantum-gaming`** | کوانتوم (`profile: gaming`) | خیر | ترافیک UDP بازی آنلاین و تماس صوتی با کمترین جیتر |
| **`nova`** | UDP پرسرعت | خیر | مسیرهای UDP سریع با سربار بسیار پایین |
| **`tun`** | اینترفیس لایه ۳ (TUN) | خیر | مسیریابی کامل IP با ۶ پروفایل: `tcp`، `udp`، `icmp`، `gre`، `ipip`، `bip` |
| **`dc6`** | ترافیک روی IPv6 نیتیو | خیر | سرورهای Dual-Stack برای انتقال دیتای تانل روی IPv6 |

برای توضیحات کامل و نمونه کانفیگ سرور و کلاینت هر ترنسپورت، **[راهنمای کامل ترنسپورت‌ها](docs/fa/transports.md)** را ببینید.

---

## فهرست کامل راهنماها

تمام بخش‌ها و تنظیمات به هر دو زبان **انگلیسی** و **فارسی** مستند شده‌اند:

| موضوع راهنما | فارسی (Persian) | English |
|---|---|---|
| **نصب، منوی اینستالر و پنل تلگرام** | [docs/fa/installation.md](docs/fa/installation.md) | [docs/en/installation.md](docs/en/installation.md) |
| **راهنمای کامل همه ترنسپورت‌ها** | [docs/fa/transports.md](docs/fa/transports.md) | [docs/en/transports.md](docs/en/transports.md) |
| **راهنمای xHTTP / xHTTPS و کلادفلیر** | [docs/fa/xhttp.md](docs/fa/xhttp.md) | [docs/en/xhttp.md](docs/en/xhttp.md) |
| **مرجع کامل تنظیمات و کانفیگ** | [docs/fa/configuration.md](docs/fa/configuration.md) | [docs/en/configuration.md](docs/en/configuration.md) |
| **چندمسیره، Failover و Bonding** | [docs/fa/multipath.md](docs/fa/multipath.md) | [docs/en/multipath.md](docs/en/multipath.md) |
| **آی‌پی مجازی (Virtual IP)** | [docs/fa/virtual-ip.md](docs/fa/virtual-ip.md) | [docs/en/virtual-ip.md](docs/en/virtual-ip.md) |
| **راهنمای تستر لینک (LinkTest)** | [docs/fa/linktest.md](docs/fa/linktest.md) | [docs/en/linktest.md](docs/en/linktest.md) |
| **عیب‌یابی و بهینه‌سازی** | [docs/fa/troubleshooting.md](docs/fa/troubleshooting.md) | [docs/en/troubleshooting.md](docs/en/troubleshooting.md) |

---

## پیش‌نیازها

- **سیستم‌عامل:** لینوکس (Ubuntu 20.04+، Debian 11+، CentOS/Rocky/Alma 8+، Alpine، Arch) همراه با `systemd`
- **معماری پردازنده:** `x86_64` (`amd64`) یا `aarch64` (`arm64`)
- **دسترسی:** کاربر `root` (`sudo`)
- **کلید لایسنس (`psk`):** لایسنس فعال ثبت‌شده روی آی‌پی عمومی IPv4 سرور (قابل تهیه و مدیریت از طریق [@DaggerConnectBot](https://t.me/DaggerConnectBot))

---

## کنترل پنل تلگرام

اگر ترجیح می‌دهید بدون ورود به SSH سرورها را مدیریت کنید، سرورهایتان را به **[@DaggerConnectBot](https://t.me/DaggerConnectBot)** متصل کنید:
- مشاهده وضعیت آنلاین/آفلاین تمام سرورها
- ساخت، ویرایش، ری‌استارت و حذف تانل‌ها (از جمله چندمسیره و آی‌پی مجازی)
- اجرای خودکار **تستر لینک (LinkTest)** بین هر دو سرور متصل‌شده
- مدیریت لایسنس‌ها، تغییر آی‌پی و مشاهده لاگ زنده مستقیم از تلگرام

---

## پشتیبانی

- **کانال تلگرام:** [@DaggerConnect](https://t.me/DaggerConnect)
- **ربات و کنترل پنل:** [@DaggerConnectBot](https://t.me/DaggerConnectBot)
- **گزارش باگ و پیشنهادها:** [GitHub Issues](https://github.com/itsFLoKi/daggerConnect/issues)

---

<div align="center">

اگر این پروژه برایتان مفید بود، با ثبت ستاره (Star) از توسعه آن حمایت کنید.

توسعه‌یافته توسط **[itsFLoKi](https://github.com/itsFLoKi)** — **DaggerConnect v5.2.0 Stable**

</div>
