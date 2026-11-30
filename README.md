<div align="center">

# Report Server Monitoring

**A Power BI dashboard that shows who uses your Power BI Report Server, how they use it, and what needs attention.**

[![Power BI](https://img.shields.io/badge/Power%20BI-Report%20Server-F2C811?logo=powerbi&logoColor=black)](https://learn.microsoft.com/power-bi/report-server/)
[![SQL Server](https://img.shields.io/badge/T--SQL-SQL%20Server-CC2927?logo=microsoftsqlserver&logoColor=white)](queries)
[![Version](https://img.shields.io/badge/version-2.13-1E88E5)](dashboard)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**English** · [فارسی](README.fa.md)

<img src="assets/screenshots/03-usage-overview.png" alt="Usage overview page: visits by date, visits heat map by weekday and hour, and top 10 dashboards" width="900">

</div>

---

## Why this dashboard?

Power BI Report Server records every report view, subscription run and permission
in its catalog database, but it has no built-in way to look at that data. This
dashboard turns it into answers for administrators and BI teams:

- **Adoption:** Which dashboards are actually used, by how many people, and when?
- **Clean-up:** Which dashboards has nobody opened in months?
- **Security:** Who has access to what, and which items are open to `Everyone`?
- **Reliability:** Which scheduled refreshes fail or take too long?

## Features

| | Feature | Description |
|---|---|---|
| 📊 | **Usage analytics** | Visits, active users and active dashboards, with trends by date and a weekday × hour heat map |
| 👥 | **User behaviour** | Visits per user, distinct users per hour, and each user's last visit per dashboard |
| 🔐 | **Access audit** | Users with access per dashboard, active vs. inactive users, and dashboards shared with `Everyone` |
| 🔄 | **Refresh monitoring** | Status, last run time and average duration of every subscription and scheduled refresh |
| 🗂️ | **Dashboard inventory** | Owner, creation and modification date, size and last visit of every dashboard |
| 📅 | **Flexible periods** | One-click filters for Today, 7, 30 and 90 days, last 6 months and year-to-date |
| 🌐 | **Two languages** | English and Persian versions of the report |

## Screenshots

> All screenshots use generated test data.

<table>
  <tr>
    <td width="50%"><img src="assets/screenshots/01-home.png" alt="Home page"><p align="center"><b>Home:</b> goals, metric definitions and navigation</p></td>
    <td width="50%"><img src="assets/screenshots/02-kpi-overview.png" alt="KPI overview"><p align="center"><b>KPI overview:</b> health of the server at a glance</p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/03-usage-overview.png" alt="Usage overview"><p align="center"><b>Usage overview:</b> visits trend, heat map and top dashboards</p></td>
    <td><img src="assets/screenshots/04-users-and-access.png" alt="Users and access"><p align="center"><b>Users &amp; access:</b> users by visits, access vs. activity</p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/05-dashboards-detail.png" alt="Dashboards detail"><p align="center"><b>Dashboards detail:</b> inventory with usage and size</p></td>
    <td><img src="assets/screenshots/06-schedule-refresh-monitoring.png" alt="Schedule refresh monitoring"><p align="center"><b>Schedule refresh monitoring:</b> failures and slow refreshes</p></td>
  </tr>
</table>

## Quick start

1. **Download** a `.pbix` file from [`dashboard/`](dashboard) (English or Persian) and open it in Power BI Desktop for Report Server.
2. **Set the parameters:** *Home → Transform data → Edit parameters* → enter your **Server** and **Database** (e.g. `PBIReportServer`).
3. **Refresh** to load your data.

Full guide, including prerequisites and troubleshooting: **[How to use the dashboard](docs/how-to-use.md)**

> [!TIP]
> The server keeps only **60 days** of execution history by default. To make the
> 6-month and year-to-date views useful, raise it to 366 days. See
> [Execution log retention](docs/execution-log-retention.md).

## Metrics

| Metric | Definition |
|---|---|
| **Visit** | One execution of a dashboard by a user: opening it or refreshing it in the browser. The server logs both the same way, so they cannot be separated. |
| **Visit Count** | Total number of visits in the selected period |
| **Active Users** | Distinct users who opened at least one dashboard in the selected period |
| **Active Dashboards** | Distinct dashboards opened at least once in the selected period |
| **Total Users With Access** | Distinct users with a role assignment on the dashboard |
| **% Successful Visit** | Share of visits that finished without an error |
| **Average Visit Per Day** | Visit count ÷ number of days in the period |
| **Dashboards With Everyone Access** | Dashboards whose permissions include the `Everyone` group. Review these for over-sharing. |
| **Errors in Refresh** | Subscriptions and scheduled refreshes whose last run failed |

## Data model

The report uses a star schema built on top of the Report Server catalog tables.

<img src="assets/data-model.png" alt="Star schema: Fact_Execution, Fact_User_Access and Fact_Subscription linked to Date, Time, User, Report, Folder, Event Type and Error Status dimensions" width="850">

| Fact table | Grain | Source |
|---|---|---|
| `Fact_Execution` | One row per visit | `ExecutionLogStorage` |
| `Fact_User_Access` | One row per user and dashboard, with the last visit | `PolicyUserRole`, `ExecutionLogStorage` |
| `Fact_Subscription` | One row per subscription / scheduled refresh | `Subscriptions`, `SubscriptionHistory` |

## SQL queries

Need the data without Power BI? The [`queries/`](queries) folder contains
stand-alone T-SQL you can run in SSMS:

| Query | Answers |
|---|---|
| [Subscription monitoring](queries/subscription-monitoring.sql) | Which refreshes fail, and how long do they take? |
| [User access](queries/user-access.sql) | Who can open each item, and when did they last open it? |
| [Unused dashboards](queries/unused-dashboards.sql) | Which dashboards has nobody opened in *N* days? |
| [Execution log retention](queries/execution-log-retention.sql) | How much history does the server keep? |

## Repository structure

```text
├── dashboard/      Power BI files (English and Persian), without data
├── queries/        Stand-alone T-SQL queries on the Report Server catalog
├── docs/           Setup guide and execution log retention notes
├── assets/         Screenshots and data model diagram
├── README.md       This file (English)
└── README.fa.md    Persian README
```

## Requirements

- Power BI Report Server and Power BI Desktop (optimized for Report Server)
- Read access (`db_datareader`) to the Report Server catalog database

## Contributing

Ideas, bug reports and improvements are welcome. Open an
[issue](https://github.com/MostafaTabiefar/Report-Server-Monitoring/issues) or send a pull request.

## Author

**Mostafa Tabiefar**

[![LinkedIn](https://img.shields.io/badge/LinkedIn-Mostafa%20Tabiefar-0A66C2?logo=linkedin&logoColor=white)](https://linkedin.com/in/mostafa-tabiefar)
[![GitHub](https://img.shields.io/badge/GitHub-MostafaTabiefar-181717?logo=github)](https://github.com/MostafaTabiefar)

## License

Released under the [MIT License](LICENSE).
