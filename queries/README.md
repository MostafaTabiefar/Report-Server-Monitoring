# SQL Queries

Stand-alone T-SQL queries against the Report Server catalog database. You can run
them in SSMS or Azure Data Studio without the dashboard, for ad-hoc checks or for
building your own reports.

| Query | What it returns |
|---|---|
| [`subscription-monitoring.sql`](subscription-monitoring.sql) | Every subscription and scheduled refresh: owner, report, last status, last run, average duration and report size |
| [`user-access.sql`](user-access.sql) | Who can access each item (directly or indirectly) and when they last opened it |
| [`unused-dashboards.sql`](unused-dashboards.sql) | Power BI reports not opened for more than *N* days, including never-opened ones |
| [`execution-log-retention.sql`](execution-log-retention.sql) | Check and change how many days of execution history the server keeps |

## Before you run them

- Connect to the **catalog database** (default `ReportServer`, or `PBIReportServer`), not to `master`.
- A login with `db_datareader` is enough for everything except the `UPDATE` in `execution-log-retention.sql`.
- The catalog schema is not a documented public API. These queries were written for
  **Power BI Report Server** and may need small changes on other versions.
- Queries read `ExecutionLogStorage` with `NOLOCK` to avoid blocking the server; results can be slightly out of date while new rows are being written.

## Tables used

| Table | Holds |
|---|---|
| `Catalog` | Reports, folders, data sources and other items, with their path, type and owner |
| `ExecutionLogStorage` | One row per report execution (who, what, when, status) |
| `Users` | User and group names referenced by the other tables |
| `PolicyUserRole` | Role assignments: which user has which role on which security policy |
| `Subscriptions` / `SubscriptionHistory` | Subscriptions, scheduled refresh plans and their run history |
| `ConfigurationInfo` | Server settings such as `ExecutionLogDaysKept` |
