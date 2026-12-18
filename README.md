# ⚡ Tondarcraft - پنل نصب و مدیریت خودکار سرور ماینکرفت

با اسکریپت **Tondarcraft** دیگه نیازی به زدن ده‌ها دستور پیچیده لینوکسی نیست! فقط با یک دستور، سرور اختصاصی ماینکرفت (**PaperMC**) رو روی سرور مجازی (VPS) خودت نصب و مدیریت کن.

> ساخته شده برای کانال یوتیوب **[Nimatondar](https://youtube.com/@nimatondar?si=Oh_5JZe64ClmVd4D)**

---


<img width="618" height="393" alt="image" src="https://github.com/user-attachments/assets/fc67917c-3d51-4da1-9210-2f2a0aed7b15" />


## ✨ امکانات
- **نصب خودکار آخرین نسخه PaperMC** به همراه Java 21
- **فعال‌سازی خودکار حالت تی‌لانچر (کرکی)** (`online-mode=false`)
- **تنظیم فایروال و پورت** به صورت خودکار
- **اجرا در پس‌زمینه (Systemd)**؛ با بستن SSH سرور خاموش نمی‌شه
- **منوی نصب پلاگین‌ها** (دانلود مستقیم آخرین نسخه از Modrinth):
  - AuthMeReloaded (امنیت و لاگین)
  - EssentialsX (دستورات پایه)
  - ViaVersion (ورود با نسخه‌های مختلف)
  - LuckPerms (مدیریت رنک)
  - SkinsRestorer (نمایش اسکین)
  - **پکیج پیشنهادی** (نصب همه‌ی پلاگین‌ها با یک کلیک)

---

## 🚀 نصب و اجرا (فقط با یک دستور)

توی ترمینال اوبونتو، این دستور رو کپی و اجرا کن:

```bash
curl -sSL https://raw.githubusercontent.com/Nimatondar/Tondarcraft/main/mc-panel.sh -o mc-panel.sh && chmod +x mc-panel.sh && ./mc-panel.sh
```

### 🔄 باز کردن دوباره پنل
برای باز کردن دوباره‌ی پنل در آینده (مثلاً برای دیدن کنسول یا نصب پلاگین جدید)، دیگه نیازی به دانلود مجدد نیست؛ فقط کافیه بزنی:

```bash
./mc-panel.sh
```

---

## 📺 آموزش ویدیویی
آموزش کامل، نحوه استفاده و نکات امنیتی این اسکریپت در کانال یوتیوب **Nimatondar**:
👉 [ورود به کانال یوتیوب](https://youtube.com/@nimatondar?si=Oh_5JZe64ClmVd4D)
