# ⚡ Tondarcraft - پنل نصب و مدیریت خودکار سرور ماینکرفت

با اسکریپت **Tondarcraft** دیگه نیازی به زدن ده‌ها دستور پیچیده لینوکسی نیست! فقط با یک دستور، سرور اختصاصی ماینکرفت (**PaperMC**) رو روی سرور مجازی (VPS) خودت نصب و مدیریت کن.

> ساخته شده برای کانال یوتیوب **[Nimatondar](https://youtube.com/@nimatondar?si=Oh_5JZe64ClmVd4D)**

---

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

#### 📸 تصاویر محیط پنل

| منوی اصلی پنل | منوی پلاگین‌ها | نصب کاستوم پلاگین |
| :---: | :---: | :---: |
| ![منوی اصلی Tondarcraft](<img width="630" height="409" alt="Screenshot 2026-12-25 122328" src="https://github.com/user-attachments/assets/561d99e9-11ee-44ab-98a1-36cb90846abe" />) | ![منوی پلاگین‌ها](<img width="617" height="446" alt="Screenshot 2026-12-25 122721" src="https://github.com/user-attachments/assets/159cf42a-0cda-48c1-82fc-138f2790dbe7" />) | ![نصب کاستوم پلاگین](<img width="629" height="243" alt="Screenshot 2026-12-25 122818" src="https://github.com/user-attachments/assets/ec675dcc-c960-43b8-9330-37174a8311b7" />) |

---
## 🚀 نصب و اجرا (فقط با یک دستور)

توی ترمینال اوبونتو، این دستور رو کپی و اجرا کن:

```bash
curl -sSL [https://raw.githubusercontent.com/Nimatondar/Tondarcraft/main/mc-panel.sh](https://raw.githubusercontent.com/Nimatondar/Tondarcraft/main/mc-panel.sh) -o mc-panel.sh && chmod +x mc-panel.sh && ./mc-panel.sh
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
