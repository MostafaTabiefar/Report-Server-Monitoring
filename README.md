<div align="center">

# Power BI Report Server Monitoring Dashboard

**A Power BI dashboard and T-SQL queries that show who uses your Power BI Report Server, how they use it, who can access what and which scheduled refreshes fail.**

[![Power BI](https://img.shields.io/badge/Power%20BI-Report%20Server-F2C811?logo=powerbi&logoColor=black)](https://learn.microsoft.com/power-bi/report-server/)
[![SQL Server](https://img.shields.io/badge/T--SQL-SQL%20Server-CC2927?logo=microsoftsqlserver&logoColor=white)](https://github.com/MostafaTabiefar/Report-Server-Monitoring/tree/main/queries)
[![Version](https://img.shields.io/badge/version-2.13-1E88E5)](https://github.com/MostafaTabiefar/Report-Server-Monitoring/tree/main/dashboard)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

**English** · [فارسی](README.fa.md)

<img src="assets/screenshots/03-usage-overview.png" alt="Power BI Report Server monitoring dashboard: visits by date, visits heat map by weekday and hour, and the top 10 dashboards" width="900">

</div>

---

## Why this dashboard?

Power BI Report Server (PBIRS) records every report view, subscription run and
permission in its `ReportServer` catalog database and execution log, but it has no
built-in way to look at that data. This Power BI Report Server monitoring dashboard
turns it into answers for administrators and BI teams:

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
    <td width="50%"><img src="assets/screenshots/01-home.png" alt="Power BI Report Server monitoring dashboard home page with goals, metric definitions and navigation buttons"><p align="center"><b>Home:</b> goals, metric definitions and navigation</p></td>
    <td width="50%"><img src="assets/screenshots/02-kpi-overview.png" alt="Power BI Report Server KPI tiles: active users, active dashboards, visits, successful visit rate, Everyone access and refresh errors"><p align="center"><b>KPI overview:</b> health of the server at a glance</p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/03-usage-overview.png" alt="Power BI Report Server usage overview with visits trend, heat map and top 10 dashboards"><p align="center"><b>Usage overview:</b> visits trend, heat map and top dashboards</p></td>
    <td><img src="assets/screenshots/04-users-and-access.png" alt="Power BI Report Server users by visits and users with access vs. active users per dashboard"><p align="center"><b>Users &amp; access:</b> users by visits, access vs. activity</p></td>
  </tr>
  <tr>
    <td><img src="assets/screenshots/05-dashboards-detail.png" alt="Power BI Report Server dashboard inventory with owner, dates, size, users and last visit"><p align="center"><b>Dashboards detail:</b> inventory with usage and size</p></td>
    <td><img src="assets/screenshots/06-schedule-refresh-monitoring.png" alt="Power BI Report Server scheduled refresh monitoring with status, last run and average duration"><p align="center"><b>Schedule refresh monitoring:</b> failures and slow refreshes</p></td>
  </tr>
</table>

## Quick start

1. **Download** a `.pbix` file from [`dashboard/`](https://github.com/MostafaTabiefar/Report-Server-Monitoring/tree/main/dashboard) (English or Persian) and open it in Power BI Desktop for Report Server.
2. **Set the parameters:** *Home → Transform data → Edit parameters* → enter your **Server** and **Database** (e.g. `PBIReportServer`).
3. **Refresh** to load your data.

Full guide, including prerequisites and troubleshooting: **[How to use the dashboard](docs/how-to-use.md)**

> **Tip:** The server keeps only **60 days** of execution history by default. To make the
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

<img src="assets/data-model.png" alt="Power BI Report Server monitoring star schema: Fact_Execution, Fact_User_Access and Fact_Subscription linked to Date, Time, User, Report, Folder, Event Type and Error Status dimensions" width="850">

| Fact table | Grain | Source |
|---|---|---|
| `Fact_Execution` | One row per visit | `ExecutionLogStorage` |
| `Fact_User_Access` | One row per user and dashboard, with the last visit | `PolicyUserRole`, `ExecutionLogStorage` |
| `Fact_Subscription` | One row per subscription / scheduled refresh | `Subscriptions`, `SubscriptionHistory` |

## SQL queries

Need the data without Power BI? The [`queries/`](queries/README.md) folder contains
stand-alone T-SQL you can run in SSMS against the Report Server catalog database:

| Query | Answers |
|---|---|
| [Subscription monitoring](queries/subscription-monitoring.sql) | Which refreshes fail, and how long do they take? |
| [User access](queries/user-access.sql) | Who can open each item, and when did they last open it? |
| [Unused dashboards](queries/unused-dashboards.sql) | Which dashboards has nobody opened in *N* days? |
| [Execution log retention](queries/execution-log-retention.sql) | How much history does the server keep? |

**For the DBA** (start with the health check):

| Query | Answers |
|---|---|
| [Server health check](queries/server-health-check.sql) | Is anything wrong on the report server right now? |
| [Running now](queries/running-now.sql) | Which refreshes are running, and is the schedule queue stuck? |
| [Failed executions](queries/failed-executions.sql) | What fails, for whom, and why? |
| [E-mail failed jobs](queries/email-failed-jobs.sql) | Can I get one e-mail with every failed SQL Agent job, and with the failed refreshes and subscriptions? |
| [Create the e-mail job](queries/create-email-job.sql) | How do I get that e-mail automatically every hour? |
| [Subscriptions and Agent jobs](queries/subscription-schedules.sql) | Which SQL Agent job belongs to which report, and why did it not run? |
| [Orphaned Agent jobs](queries/orphaned-agent-jobs.sql) | Which Report Server jobs can be removed from SQL Agent? |
| [Peak load](queries/peak-load.sql) | When is the server busiest, and when is the best maintenance window? |
| [Catalog storage](queries/catalog-storage.sql) | Why is the catalog database so large? |
| [Permission audit](queries/permission-audit.sql) | Who is an administrator, and what is open to `Everyone`? |
| [Recent changes](queries/recent-changes.sql) | What was changed before the problem started? |
| [Slow dashboards](queries/slow-dashboards.sql) | Which dashboards make users wait, and which cost the server the most? |
| [Refresh performance](queries/refresh-performance.sql) | Which refreshes fail, get slower or come close to the timeout? |
| [Data sources](queries/data-sources.sql) | Which reports are affected when a source moves or a password changes? |

## FAQ

### Which Power BI Report Server versions are supported?

The dashboard and queries read the standard catalog tables (`Catalog`,
`ExecutionLogStorage`, `Subscriptions`, `SubscriptionHistory`, `PolicyUserRole`, `Users`)
of Power BI Report Server. Open the `.pbix` with the Power BI Desktop build that matches
your server release.

### Does it change anything on the report server?

No. Everything is read-only, except the optional `UPDATE` in
[`execution-log-retention.sql`](queries/execution-log-retention.sql) that you run yourself.

### Can I monitor paginated (SSRS) reports?

Use the sibling project **[SSRS Monitoring](https://github.com/MostafaTabiefar/Reporting-Service-SSRS-Monitoring)**,
which is built for SQL Server Reporting Services: report executions, views vs. exports,
slow reports and subscription errors.

### Why can't I separate opening a dashboard from refreshing it?

The server logs both actions the same way in the execution log, so the dashboard counts
both as a **visit**.

### Why do I see only the last two months?

The server deletes execution log entries older than 60 days by default. See
[Execution log retention](docs/execution-log-retention.md).

## Repository structure

```text
├── dashboard/      Power BI files (English and Persian), without data
├── queries/        Stand-alone T-SQL queries on the Report Server catalog
├── docs/           Setup guide and execution log retention notes
├── assets/         Screenshots, data model diagram and social preview
├── README.md       This file (English)
└── README.fa.md    Persian README
```

## Requirements

- Power BI Report Server and Power BI Desktop (optimized for Report Server)
- Read access (`db_datareader`) to the Report Server catalog database

## Related projects

- **[SSRS Monitoring](https://github.com/MostafaTabiefar/Reporting-Service-SSRS-Monitoring)**: the same idea for SQL Server Reporting Services (SSRS)
- **[Shamsi (Persian) Calendar for Power Query](https://github.com/MostafaTabiefar/Shamsi-Persian-Calendar-in-Power-Query)**: Persian / Jalali date table for Power BI and Excel
- **[DAX Best Practices](https://github.com/MostafaTabiefar/DAX-Best-Practices)**: copy-paste DAX patterns for Power BI

## Contributing

Ideas, bug reports and improvements are welcome. Open an
[issue](https://github.com/MostafaTabiefar/Report-Server-Monitoring/issues) or send a pull request.

## Author

**Mostafa Tabiefar**

[![LinkedIn](https://img.shields.io/badge/LinkedIn-Mostafa%20Tabiefar-0A66C2?logo=linkedin&logoColor=white)](https://linkedin.com/in/mostafa-tabiefar)
[![GitHub](https://img.shields.io/badge/GitHub-MostafaTabiefar-181717?logo=github)](https://github.com/MostafaTabiefar)

## Install the agent skill

```bash
npx skills add MostafaTabiefar/Report-Server-Monitoring
```

This adds the skill to Claude Code, Codex, Cursor, Gemini CLI or another agent through the open [skills CLI](https://skills.sh). The skill uses this repository's tools and docs, so also clone the repository (`git clone https://github.com/MostafaTabiefar/Report-Server-Monitoring`) and open your agent in that folder.

## License

Released under the [MIT License](LICENSE).

## Use with AI agents

Use the repository skill [$pbirs-monitoring](.agents/skills/pbirs-monitoring/SKILL.md) from this checkout with ChatGPT/Codex tools. For a chat without filesystem access, attach the selected instructions and task files instead.

See [AI usage and an example request](docs/using-with-ai.md) for setup, scope and validation limits.
