<div align="right">

**[English](../en/troubleshooting.md)** | **فارسی** | **[صفحه اصلی](../../README.fa.md)**

</div>

# راهنمای عیب‌یابی و بهینه‌سازی

راه‌حل سریع رایج‌ترین مشکلات و نکات کلیدی برای گرفتن بهترین سرعت و پایداری در DaggerConnect.

---

## ۱. بررسی اولیه لاگ‌ها

همیشه ابتدا لاگ سرویس را روی **هر دو سرور (سرور و کلاینت)** بررسی کنید:

```bash
# بررسی وضعیت و ۵۰ خط آخر لاگ
systemctl status <service>.service
journalctl -u <service>.service -n 50 --no-pager

# مشاهده زنده لاگ‌ها
journalctl -u <service>.service -f
```

یا از منوی **`setup.sh` ← گزینه `6` (Recent Logs) / گزینه `7` (Live Logs)** استفاده کنید.

خروجی یک تانل سالم به این شکل است:
```text
[INFO]  Tunnel Started . DC v5.2.0-stable
[INFO]  Transport : quantum
[INFO]  Ready , Waiting For Client ...   (سرور) / Ready , Connecting To Server ... (کلاینت)
[INFO]  Connected !
```

---

## ۲. مشکلات رایج و راه‌حل‌ها

### خطای شروع لانچر (`#D80B415F`)
- **دلیل:** قدیمی بودن `DaggerLauncher`، عدم دسترسی به سرور لایسنس یا مغایرت آی‌پی سرور / کلید لایسنس.
- **راه‌حل:**
  1. از منوی **`setup.sh` ← گزینه `10` (Update Launcher)** را اجرا کنید (مطمئن شوید `/usr/local/bin/DaggerLauncher --version` نسخه `1.4.1` یا جدیدتر است).
  2. در [@DaggerConnectBot](https://t.me/DaggerConnectBot) مطمئن شوید آی‌پی عمومی ثبت‌شده روی لایسنس دقیقاً با آی‌پی سرور یکی است.
  3. روی سرورهای چندآی‌پی یا پشت NAT، خط `Environment=DC_SERVER_PUBLIC_IP=<YOUR_PUBLIC_IP>` را در `/etc/systemd/system/<service>.service` چک کنید و سپس `systemctl daemon-reload && systemctl restart <service>.service` را بزنید.

### سرویس بالا می‌آید ولی `Connected !` نمی‌شود (`handshake failed: timeout`)
- **فایروال را چک کنید:** پورت تانل (TCP یا UDP متناسب با ترنسپورت) باید روی سمت گوش‌دهنده باز باشد (`ufw status`، `iptables -S`).
- **تطابق تنظیمات دو طرف را چک کنید:**
  - `transport` (و تنظیمات اختصاصی مثل `quantum.mode`/`block`/`profile` یا `ipx.profile`)
  - `psk` و `profile_id`
  - `direction` (`reverse` در برابر `direct`)
  - `ws_settings.path` (برای `ws`/`wss`) یا `xhttp.path` و `xhttp.cdn.enabled` (برای `xhttp`/`xhttps`)
- **تست مسیر:** با **[LinkTest](linktest.md)** چک کنید کدام پروتکل‌ها روی مسیر شما واقعاً عبور می‌کنند.

### سرور دارای چند آی‌پی است و آی‌پی اشتباه ارسال می‌شود
در فایل `/etc/systemd/system/<service>.service` مقدار `DC_SERVER_PUBLIC_IP` را دقیقاً روی آی‌پی لایسنس تنظیم کنید:
```ini
Environment=DC_SERVER_PUBLIC_IP=203.0.113.10
```
پس از ویرایش، همیشه سرویس را ری‌لود و ری‌استارت کنید:
```bash
systemctl daemon-reload
systemctl restart <service>.service
```

### تداخل چند تانل هم‌زمان روی یک سرور
- برای هر جفت سرور+کلاینت یک **`profile_id`** جداگانه (مثلاً `"t1"` و `"t2"`) تعیین کنید.
- پورت گوش‌دادن تانل و پورت‌های فورواردشده (`bind`) را بدون هم‌پوشانی انتخاب کنید.
- در صورت استفاده از **Virtual IP**، برای هر تانل رنج `/30` و نام اینترفیس جدا (`dcvip0`، `dcvip1` و ...) بگذارید.

### عدم اتصال `xhttp` / `xhttps` پشت کلادفلیر
- پورت `cdn.port` باید برابر با پورت `cdn.origin_bind` و جزو پورت‌های مجاز کلادفلیر باشد (`443, 2053, 2083, 2087, 2096, 8443` برای HTTPS و `80, 8080, 8880, 2052, 2082, 2086, 2095` برای HTTP).
- رکورد `A` دامنه باید با **ابر نارنجی روشن** به **آی‌پی کلاینت** اشاره کند.
- اگر خطای `Refused a peer: client says it is ""` دیدید، در کلاینت فیلد `"public_ip"` را برابر با آی‌پی عمومی خود کلاینت قرار دهید.
- چک‌لیست کامل را در **[راهنمای xHTTP](xhttp.md)** ببینید.

### ساخته نشدن اینترفیس `tun`
- مطمئن شوید `iproute2` نصب است و `/dev/net/tun` در سیستم وجود دارد (`ls -l /dev/net/tun`).
- نام `tun.name` یکتا (۱ تا ۱۵ کاراکتر) باشد و آدرس‌های `local_addr` / `remote_addr` در دو طرف آینه‌ای باشند.

---

## ۳. نکات بهینه‌سازی سرعت و پایداری

- **ابتدا تست بگیرید:** پیش از انتخاب ترنسپورت، همیشه **[LinkTest (گزینه `11`)](linktest.md)** را اجرا کنید تا بهترین ترنسپورت و بهترین جهت (`reverse` یا `direct`) بر اساس مسیر واقعی انتخاب شود.
- **مقدار MTU در کوانتوم:** پیش‌فرض `1350` برای بیشتر مسیرها ایده‌آل است؛ اگر روی صفحات یا مدیاهای سنگین مکث دیدید، `quantum.mtu` را روی هر دو طرف به `1280` یا `1300` کاهش دهید.
- **سرعت تک‌کانکشن در پینگ بالا:** افزایش `dc.window_bytes` (مثلاً به `2097152` معادل ۲ مگابایت) سقف سرعت دانلود تک‌رشته‌ای را بالا می‌برد.
- **ایزوله‌سازی کاربران زیر بار بالا:** نگه داشتن `dc.streams_per_carrier` روی `8` (یا کاهش آن به `4–6` روی مسیرهای پرتلفات) مانع تأثیر افت یک بسته روی بقیه کاربران می‌شود.
- **فعال کردن مسیر پشتیبان:** با فعال‌سازی **[Multi-Path Failover](multipath.md)** (مثلاً `quantum` + `tlsx`) در زمان اختلال موقت یک پروتکل، ترافیک بدون قطعی روی مسیر پشتیبان می‌ماند.
