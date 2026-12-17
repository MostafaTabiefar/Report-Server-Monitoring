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

### For the DBA

Start with the health check; its *Next Step* column names the query that shows the details.

| Query | What it returns |
|---|---|
| [`server-health-check.sql`](server-health-check.sql) | One row per check with OK / WARNING / CRITICAL: log retention and size, failures, stuck events, SQL Agent jobs, last backup, open permissions |
| [`running-now.sql`](running-now.sql) | Scheduled refreshes in progress and the queue of waiting events |
| [`failed-executions.sql`](failed-executions.sql) | Failures per report and error with the usual cause, plus the latest failures with their parameters |
| [`email-failed-jobs.sql`](email-failed-jobs.sql) | One HTML e-mail with the failed SQL Agent jobs, refreshes and subscriptions: error text, number of failures and whether it has recovered. Shows a preview until you set `@SendMail = 1` |
| [`create-email-job.sql`](create-email-job.sql) | Creates an hourly SQL Agent job that sends the e-mail above. **This one changes the server**: set `@Recipients` first |
| [`subscription-schedules.sql`](subscription-schedules.sql) | Refresh plan → schedule → SQL Agent job, the next run, the reason why one does not run, and the command to run it again |
| [`orphaned-agent-jobs.sql`](orphaned-agent-jobs.sql) | SQL Agent jobs left behind by deleted schedules or old catalog databases |
| [`peak-load.sql`](peak-load.sql) | Executions, users and concurrent requests per weekday and hour |
| [`catalog-storage.sql`](catalog-storage.sql) | Files, largest tables, growth of the execution log and largest items |
| [`permission-audit.sql`](permission-audit.sql) | Server administrators, items open to `Everyone`, and every role above Browser |
| [`recent-changes.sql`](recent-changes.sql) | Who created or changed which item or subscription in the last *N* days |
| [`slow-dashboards.sql`](slow-dashboards.sql) | Median and 95th percentile query time, slow queries and queries per open for every dashboard |
| [`refresh-performance.sql`](refresh-performance.sql) | Failure rate and duration of scheduled refreshes, compared with the timeout and the period before |
| [`data-sources.sql`](data-sources.sql) | Import, DirectQuery and live connections, how they sign in, and imports without a refresh plan |

## Before you run them

- Connect to the **catalog database** (default `ReportServer`, or `PBIReportServer`), not to `master`.
- A login with `db_datareader` is enough for everything except the `UPDATE` in `execution-log-retention.sql` and the job created by `create-email-job.sql`.
- `subscription-schedules.sql`, `orphaned-agent-jobs.sql` and `email-failed-jobs.sql` also need `SELECT` on the SQL Agent job tables in `msdb`. `server-health-check.sql` skips those checks when the permission is missing.
- `email-failed-jobs.sql` sends nothing by default. To send, it needs a Database Mail profile and the `msdb` role `DatabaseMailUserRole`. The error texts can contain server names and e-mail addresses, so choose the recipients with care.
- `create-email-job.sql` holds a copy of `email-failed-jobs.sql`. If you change the query, delete the job and create it again.
- Some queries return a ready-made command as text (*Run Again Command*, *Delete Command*). Nothing happens until you copy and run it yourself, so check it first.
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
| `Schedule` / `ReportSchedule` | Schedules and the subscriptions they start. The SQL Agent job has the `ScheduleID` as its name |
| `Event` / `Notifications` | Queue of events and deliveries waiting to be processed |
| `Policies` / `Roles` | Security policies and role names |
| `DataModelDataSource` | Data sources of Power BI reports |
| `CatalogItemExtendedContent` | Content of Power BI files, including the data model |
| `msdb` job tables and `backupset` | SQL Agent jobs of the schedules, and the backup history |
