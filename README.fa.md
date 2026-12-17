<div dir="rtl">

<div align="center">

# داشبورد مانیتورینگ Power BI Report Server

**داشبورد Power BI و کوئری‌های T-SQL برای اینکه بدانید چه کسانی از Power BI Report Server استفاده می‌کنند، چطور از آن استفاده می‌کنند، چه کسی به چه چیزی دسترسی دارد و کدام Refreshهای زمان‌بندی‌شده خطا می‌دهند.**

[![Power BI](https://img.shields.io/badge/Power%20BI-Report%20Server-F2C811?logo=powerbi&logoColor=black)](https://learn.microsoft.com/power-bi/report-server/)
[![SQL Server](https://img.shields.io/badge/T--SQL-SQL%20Server-CC2927?logo=microsoftsqlserver&logoColor=white)](https://github.com/MostafaTabiefar/Report-Server-Monitoring/tree/main/queries)
[![Version](https://img.shields.io/badge/version-2.13-1E88E5)](https://github.com/MostafaTabiefar/Report-Server-Monitoring/tree/main/dashboard)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

[English](README.md) · **فارسی**

<img src="assets/screenshots/03-usage-overview.png" alt="داشبورد مانیتورینگ Power BI Report Server: روند بازدیدها، Heat Map روز و ساعت و ۱۰ داشبورد پربازدید" width="900">

</div>

---

## چرا این داشبورد؟

Power BI Report Server همه‌ی بازدیدها، اجرای Subscriptionها و دسترسی‌ها را در دیتابیس خودش ثبت می‌کند، ولی ابزاری برای دیدن و تحلیل این داده‌ها ندارد. این داشبورد آن داده‌ها را به جواب سؤال‌های مدیران سرور و تیم‌های BI تبدیل می‌کند:

- **میزان استفاده:** کدام داشبوردها واقعاً استفاده می‌شوند، توسط چند نفر و در چه ساعت‌هایی؟
- **پاک‌سازی:** کدام داشبوردها ماه‌هاست که باز نشده‌اند؟
- **امنیت:** چه کسی به چه چیزی دسترسی دارد و کدام آیتم‌ها برای `Everyone` باز هستند؟
- **پایداری:** کدام Refreshهای زمان‌بندی‌شده خطا می‌دهند یا بیش از حد طول می‌کشند؟

## امکانات

| | امکان | توضیح |
|---|---|---|
| 📊 | **تحلیل استفاده** | تعداد بازدید، کاربران فعال و داشبوردهای فعال، روند روزانه و Heat Map روز هفته × ساعت |
| 👥 | **رفتار کاربران** | بازدید هر کاربر، تعداد کاربران یکتا در هر ساعت و آخرین بازدید هر کاربر از هر داشبورد |
| 🔐 | **بررسی دسترسی‌ها** | کاربران دارای دسترسی به هر داشبورد، کاربران فعال در مقابل غیرفعال، و داشبوردهای قابل دسترس برای `Everyone` |
| 🔄 | **مانیتورینگ Refresh** | وضعیت، زمان آخرین اجرا و میانگین مدت اجرای هر Subscription و Scheduled Refresh |
| 🗂️ | **فهرست داشبوردها** | سازنده، تاریخ ساخت و ویرایش، حجم و آخرین بازدید هر داشبورد |
| 📅 | **بازه‌ی زمانی منعطف** | فیلتر یک‌کلیکی برای امروز، ۷، ۳۰ و ۹۰ روز، ۶ ماه اخیر و از ابتدای سال |
| 🌐 | **دو زبانه** | نسخه‌ی فارسی و انگلیسی گزارش |

## تصاویر

> همه‌ی تصاویر با داده‌ی تستی تهیه شده‌اند. توضیح هر تصویر در [README انگلیسی](README.md#screenshots) آمده است.

<table>
  <tr>
    <td width="50%"><img src="assets/screenshots/01-home.png" alt="صفحه‌ی اصلی"><p align="center"><b>صفحه‌ی اصلی</b></p></td>
    <td width="50%"><img src="assets/screenshots/02-kpi-overview.png" alt="شاخص‌های کلیدی"><p align="center"><b>شاخص‌های کلیدی</b></p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/03-usage-overview.png" alt="نمای کلی استفاده"><p align="center"><b>نمای کلی استفاده</b></p></td>
    <td><img src="assets/screenshots/04-users-and-access.png" alt="کاربران و دسترسی‌ها"><p align="center"><b>کاربران و دسترسی‌ها</b></p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/05-dashboards-detail.png" alt="جزئیات داشبوردها"><p align="center"><b>جزئیات داشبوردها</b></p></td>
    <td><img src="assets/screenshots/06-schedule-refresh-monitoring.png" alt="مانیتورینگ Refresh"><p align="center"><b>مانیتورینگ Refreshهای زمان‌بندی‌شده</b></p></td>
  </tr>
</table>

## شروع سریع

۱. یکی از فایل‌های `.pbix` را از پوشه‌ی [`dashboard/`](https://github.com/MostafaTabiefar/Report-Server-Monitoring/tree/main/dashboard) دانلود کنید (نسخه‌ی `FA` فارسی است) و با Power BI Desktop مخصوص Report Server باز کنید.

۲. از مسیر *Home ← Transform data ← Edit parameters* مقدار **Server** و **Database** (مثلاً `PBIReportServer`) را وارد کنید.

۳. روی **Refresh** بزنید تا داده‌های سرور شما بارگذاری شود.

راهنمای کامل، شامل پیش‌نیازها و رفع اشکال: **[How to use the dashboard](docs/how-to-use.md)** (انگلیسی)

> **نکته:** سرور به‌طور پیش‌فرض فقط **۶۰ روز** از تاریخچه‌ی اجرا را نگه می‌دارد. برای اینکه نمای ۶ ماهه و سالانه کامل باشد، این مقدار را به ۳۶۶ روز افزایش دهید. توضیحات در [Execution log retention](docs/execution-log-retention.md).

## تعریف شاخص‌ها

| شاخص | تعریف |
|---|---|
| **بازدید (Visit)** | هر بار اجرای یک داشبورد توسط کاربر، یعنی باز کردن یا Refresh کردن آن در مرورگر. سرور این دو را یکسان ثبت می‌کند و قابل تفکیک نیستند. |
| **تعداد بازدید** | مجموع بازدیدها در بازه‌ی انتخابی |
| **کاربران فعال** | تعداد کاربران یکتایی که در بازه‌ی انتخابی دست‌کم یک داشبورد را باز کرده‌اند |
| **داشبوردهای فعال** | تعداد داشبوردهای یکتایی که در بازه‌ی انتخابی دست‌کم یک بار باز شده‌اند |
| **کاربران دارای دسترسی** | تعداد کاربران یکتایی که روی داشبورد نقش (Role) دارند |
| **درصد بازدید موفق** | سهم بازدیدهایی که بدون خطا انجام شده‌اند |
| **میانگین بازدید روزانه** | تعداد بازدید تقسیم بر تعداد روزهای بازه |
| **داشبوردهای با دسترسی Everyone** | داشبوردهایی که گروه `Everyone` روی آن‌ها دسترسی دارد. این موارد را از نظر اشتراک‌گذاری بیش از حد بررسی کنید. |
| **خطا در Refresh** | Subscriptionها و Refreshهای زمان‌بندی‌شده‌ای که آخرین اجرای آن‌ها ناموفق بوده است |

## مدل داده

<img src="assets/data-model.png" alt="مدل داده‌ی ستاره‌ای داشبورد مانیتورینگ Power BI Report Server" width="850">

## کوئری‌های SQL

اگر داده‌ها را بدون Power BI لازم دارید، پوشه‌ی [`queries/`](queries/README.md) شامل کوئری‌های T-SQL مستقلی است که می‌توانید در SSMS اجرا کنید:

| کوئری | پاسخ به |
|---|---|
| [Subscription monitoring](queries/subscription-monitoring.sql) | کدام Refreshها خطا می‌دهند و چقدر طول می‌کشند؟ |
| [User access](queries/user-access.sql) | چه کسی به هر آیتم دسترسی دارد و آخرین بار کی آن را باز کرده؟ |
| [Unused dashboards](queries/unused-dashboards.sql) | کدام داشبوردها در *N* روز اخیر باز نشده‌اند؟ |
| [Execution log retention](queries/execution-log-retention.sql) | سرور چند روز تاریخچه نگه می‌دارد؟ |

**برای DBA** (از بررسی سلامت سرور شروع کنید):

| کوئری | پاسخ به |
|---|---|
| [Server health check](queries/server-health-check.sql) | الان چه مشکلی روی سرور گزارش وجود دارد؟ |
| [Running now](queries/running-now.sql) | کدام Refreshها در حال اجرا هستند و آیا صف زمان‌بندی گیر کرده؟ |
| [Failed executions](queries/failed-executions.sql) | چه چیزی، برای چه کسی و چرا خطا می‌دهد؟ |
| [E-mail failed jobs](queries/email-failed-jobs.sql) | چطور Jobهای خطاخورده‌ی SQL Agent و Refreshهای ناموفق را در یک ایمیل دریافت کنم؟ |
| [Create the e-mail job](queries/create-email-job.sql) | چطور این ایمیل هر ساعت به‌صورت خودکار ارسال شود؟ |
| [Subscriptions and Agent jobs](queries/subscription-schedules.sql) | هر Job در SQL Agent مربوط به کدام گزارش است و چرا اجرا نشده؟ |
| [Orphaned Agent jobs](queries/orphaned-agent-jobs.sql) | کدام Jobهای Report Server در SQL Agent بی‌صاحب مانده‌اند و قابل حذف‌اند؟ |
| [Peak load](queries/peak-load.sql) | سرور چه ساعت‌هایی شلوغ‌تر است و بهترین زمان نگهداری کی است؟ |
| [Catalog storage](queries/catalog-storage.sql) | چرا دیتابیس Report Server بزرگ شده؟ |
| [Permission audit](queries/permission-audit.sql) | چه کسانی ادمین‌اند و چه چیزهایی برای `Everyone` باز است؟ |
| [Recent changes](queries/recent-changes.sql) | قبل از شروع مشکل چه چیزی تغییر کرده؟ |
| [Slow dashboards](queries/slow-dashboards.sql) | کدام داشبوردها کاربر را معطل می‌کنند و کدام بیشترین بار را روی سرور دارند؟ |
| [Refresh performance](queries/refresh-performance.sql) | کدام Refreshها خطا می‌دهند، کندتر شده‌اند یا به Timeout نزدیک‌اند؟ |
| [Data sources](queries/data-sources.sql) | با جابه‌جایی یک منبع یا تغییر رمز آن، کدام گزارش‌ها درگیر می‌شوند؟ |

## پرسش‌های متداول

**آیا چیزی روی سرور گزارش تغییر می‌کند؟**

خیر. همه‌چیز فقط خواندنی است، به‌جز دستور اختیاری `UPDATE` در [`execution-log-retention.sql`](queries/execution-log-retention.sql) که خودتان اجرا می‌کنید.

**برای گزارش‌های Paginated (SSRS) چه کنم؟**

از پروژه‌ی **[SSRS Monitoring](https://github.com/MostafaTabiefar/Reporting-Service-SSRS-Monitoring)** استفاده کنید که مخصوص SQL Server Reporting Services است: اجرای گزارش‌ها، مشاهده در مقابل خروجی، گزارش‌های کند و خطای Subscriptionها.

**چرا باز کردن و Refresh کردن داشبورد از هم جدا نمی‌شوند؟**

سرور هر دو را در لاگ اجرا یکسان ثبت می‌کند، بنابراین داشبورد هر دو را یک **بازدید** حساب می‌کند.

## پیش‌نیازها

- Power BI Report Server و Power BI Desktop مخصوص Report Server
- دسترسی خواندن (`db_datareader`) روی دیتابیس Report Server

## پروژه‌های مرتبط

- **[SSRS Monitoring](https://github.com/MostafaTabiefar/Reporting-Service-SSRS-Monitoring)**: داشبورد مانیتورینگ برای SQL Server Reporting Services (SSRS)
- **[تقویم شمسی در Power Query](https://github.com/MostafaTabiefar/Shamsi-Persian-Calendar-in-Power-Query)**: جدول تاریخ شمسی برای Power BI و Excel
- **[DAX Best Practices](https://github.com/MostafaTabiefar/DAX-Best-Practices)**: الگوهای آماده‌ی DAX برای Power BI

## مشارکت

پیشنهاد، گزارش باگ و بهبود با کمال میل پذیرفته می‌شود. یک [Issue](https://github.com/MostafaTabiefar/Report-Server-Monitoring/issues) باز کنید یا Pull Request بفرستید.

## سازنده

**Mostafa Tabiefar**

[![LinkedIn](https://img.shields.io/badge/LinkedIn-Mostafa%20Tabiefar-0A66C2?logo=linkedin&logoColor=white)](https://linkedin.com/in/mostafa-tabiefar)
[![GitHub](https://img.shields.io/badge/GitHub-MostafaTabiefar-181717?logo=github)](https://github.com/MostafaTabiefar)

## مجوز

این پروژه تحت [مجوز MIT](LICENSE) منتشر شده است.

</div>
