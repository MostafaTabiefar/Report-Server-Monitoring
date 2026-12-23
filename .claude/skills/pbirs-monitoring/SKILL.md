---
name: pbirs-monitoring
description: "Diagnose Power BI Report Server usage, refresh failures, slow dashboards and access with this repository's PBIX and catalog SQL. Use for PBIRS monitoring; choose the separate SSRS workflow for paginated-report analysis."
---

# PBIRS Monitoring

Read [query index](../../../queries/README.md) to choose a query and [setup guide](../../../docs/how-to-use.md) for the PBIX. The source is the SQL catalog database hosting ReportServer, not the report portal URL.

- Usage and cleanup: `queries/unused-dashboards.sql` and `queries/user-access.sql`. No recent views is evidence only within the retained log window, not permission to delete a report.
- Failures and current state: `queries/server-health-check.sql`, `queries/failed-executions.sql`, `queries/running-now.sql`.
- Performance: `queries/slow-dashboards.sql`, `queries/refresh-performance.sql`, `queries/peak-load.sql`.
- Subscriptions and connections: `queries/subscription-monitoring.sql`, `queries/subscription-schedules.sql`, `queries/data-sources.sql`.

Obtain the intended SQL server/database and date window from available context. Read the **entire** chosen SQL before running it. Limit the diagnostic scope and use authorized read access. Missing msdb access makes some checks incomplete; it does not mean no jobs exist. Keep user names, parameters and connection details out of public output.

`queries/create-email-job.sql` creates a job; `execution-log-retention.sql` includes a setting change; `email-failed-jobs.sql` can send mail when enabled. These are separate actions requiring the user's explicit request. Never run every SQL file as a diagnostic batch or execute a generated Run Again/Delete command as query output.

For setup, preserve the PBIX and change its Server/Database parameters in the matching Desktop release. Do not rewrite a binary PBIX as text. Report query path, selected period, observed finding, retention/NOLOCK limitations, and checks not run. Offline work delivers selected SQL and setup instructions; it does not establish live server health.

## Repository context

This skill uses the tools and documentation in this repository checkout. Resolve the checkout before running commands and run them from its root. If this skill was copied elsewhere, locate the checkout first; copying this folder alone does not copy the application or its tools. Follow [AGENTS.md](../../../AGENTS.md).

For a chat without repository access, use the attached files, request only the missing source needed for the task, deliver complete proposed files/commands and mark unrun checks pending. Do not claim local execution or live changes from a written example.
