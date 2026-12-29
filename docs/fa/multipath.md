<div align="right">

**[English](../en/multipath.md)** | **فارسی** | **[صفحه اصلی](../../README.fa.md)**

</div>

# راهنمای چندمسیره (Multi-Path)، Failover خودکار و Bonding

**DaggerConnect v5.2** دارای یک **موتور یکپارچه چندمسیره** است که دو یا چند ترنسپورت را در قالب یک سرویس تانل مدیریت می‌کند — بدون نیاز به اجرای چند تانل مستقل، می‌توانید از **Failover خودکار**، **Active/Active**، **Load Balance** یا **Bonding** استفاده کنید.

---

## ۱. حالت‌های چندمسیره

| حالت (`multipath.mode`) | گزینه در اینستالر | نحوه عملکرد | بهترین کاربرد |
|---|---|---|---|
| **`single`** | `1) Single path` | استفاده از یک ترنسپورت (پیش‌فرض) | راه‌اندازی ساده |
| **`active_backup`** | `2) Failover` | مسیر اصلی فعال است؛ اگر قطع شود یا کیفیتش افت شدید کند، ترافیک خودکار روی مسیر پشتیبان می‌رود و پس از پایداری مجدد مسیر اصلی دوباره برمی‌گردد (Failback) | حداکثر پایداری با ترکیب دو خانواده متفاوت (مثلاً `quantum` + `tlsx`) |
| **`active_active`** | `3) Active / Active` | هر دو مسیر به‌صورت هم‌زمان فعال هستند و اتصال‌ها بین آن‌ها پخش می‌شوند | ترافیک هم‌زمان بالا و سوئیچ بدون تأخیر |
| **`load_balance`** | `4) Load Balance` | تقسیم هوشمند ترافیک بر اساس پینگ، افت بسته و ظرفیت زنده هر مسیر | توزیع بهینه روی دو مسیر با کیفیت متفاوت |
| **`bonding`** | `5) Bonding` | تجمیع ظرفیت چند مسیر در یک استخر مشترک (کنترل‌شده با `bond_max_rtt_delta_ms`) | ترکیب پهنای باند دو مسیر با پینگ نزدیک به هم |

> **پیشنهاد حرفه‌ای:** ترنسپورت اصلی و پشتیبان را از **دو خانواده مختلف** انتخاب کنید (مثلاً `quantum` به‌عنوان اصلی و `tlsx` یا `nova` به‌عنوان پشتیبان) تا اختلال روی یک پروتکل باعث قطع شدن هر دو مسیر نشود.

---

## ۲. راه‌اندازی از طریق اینستالر یا ربات تلگرام

در حین اجرای **Install Server** و **Install Client** در `setup.sh` (یا هنگام ساخت تانل در `@DaggerConnectBot`):
1. ترنسپورت اصلی و پورت آن را انتخاب کنید (مثلاً `quantum` روی پورت `2087`).
2. در مرحله **Multi-Path / Failover** یکی از گزینه‌های `2` تا `5` را انتخاب کنید.
3. **ترنسپورت پشتیبان** (`tlsx`، `quantum`، `nova`، `tcp`، `ws`، `http` یا `xhttp`) را مشخص کنید.
4. یک **پورت جداگانه** برای مسیر پشتیبان وارد کنید (مثلاً `3087`).
5. دقت کنید در هر دو سرور، **حالت Multi-Path، ترنسپورت پشتیبان و پورت پشتیبان یکسان** باشند و هر دو پورت در فایروال باز باشند.

---

## ۳. مرجع فیلدهای بخش `multipath`

| فیلد | نوع | پیش‌فرض | توضیح |
|---|---|---|---|
| `enabled` | `bool` | `false` | فعال‌سازی موتور چندمسیره |
| `mode` | `string` | `"single"` | `"single"`، `"active_backup"`، `"active_active"`، `"load_balance"` یا `"bonding"` |
| `failover_loss_pct` | `float` | `8.0` | آستانه درصد پکت‌لاس برای فعال شدن Failover |
| `failover_rtt_ms` | `int` | `350` | آستانه پینگ (میلی‌ثانیه) برای فعال شدن Failover |
| `failback_hold_sec` | `int` | `30` | مدت‌زمان پایدار ماندن مسیر اصلی (ثانیه) پیش از بازگشت خودکار (جلوگیری از نوسان پی‌درپی) |
| `probe_interval_sec` | `int` | `5` | فاصله تست سلامت هر مسیر (ثانیه) |
| `bond_max_rtt_delta_ms` | `int` | `25` | حداکثر اختلاف پینگ مجاز (میلی‌ثانیه) بین مسیرها در حالت `bonding` |
| `direct` / `reverse` | object | — | امکان تعریف پروفایل مجزا برای جهت `direct` و `reverse` |
| `profiles` / `active_profile` | map / string | — | ذخیره و انتخاب پروفایل‌های سفارشی نام‌گذاری‌شده |
| `monitor_listen` | `string` | `""` | آدرس HTTP محلی اختیاری (مثلاً `"127.0.0.1:9099"`) برای مشاهده آمار هر مسیر |

### فیلدهای `entries[]`
| فیلد | نوع | توضیح |
|---|---|---|
| `id` | `string` | منطبق با `id` در `listeners` یا `paths` (مثلاً `"path1"`، `"path2"`) |
| `transport` | `string` | نام ترنسپورت |
| `addr` | `string` | آدرس مقصد/گوش‌دادن |
| `priority` | `int` | عدد کوچک‌تر = اولویت بالاتر (`1` اصلی، `2` پشتیبان اول) |
| `weight` | `int` | وزن نسبی در `load_balance` و `active_active` (پیش‌فرض `100`) |
| `enabled` | `bool` | فعال یا غیرفعال موقت مسیر بدون حذف از کانفیگ |
| `role` | `string` | `"primary"` یا `"backup"` |

---

## ۴. نمونه کامل کانفیگ چندمسیره (`quantum` + `tlsx` با Failover)

### سرور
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

### کلاینت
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
