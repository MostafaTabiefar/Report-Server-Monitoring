# Execution Log Retention

The dashboard reads user activity from the Report Server **execution log**
(`dbo.ExecutionLogStorage`). The server deletes old entries automatically, so the
dashboard can never show more history than the log keeps.

| `ExecutionLogDaysKept` value | Behaviour |
|---|---|
| `60` | **Default.** Keeps about two months of history |
| `366` | **Recommended for this dashboard.** One full year, so year-to-date and 6-month views are complete |
| `0` | Entries are deleted; no history is kept |
| `-1` | Entries are never deleted (not recommended, see below) |

> [!IMPORTANT]
> Increasing the value only affects data from now on. Entries that were already
> deleted cannot be recovered.

## How to change it

### Option A: SQL Server Management Studio (GUI)

1. In SSMS, choose **Connect → Reporting Services…** and connect to your Report Server.
2. Right-click the server and open **Properties → Advanced**.
3. Set **ExecutionLogDaysKept** to the number of days you want and click **OK**.

### Option B: T-SQL

Connect to the Report Server catalog database and run
[`queries/execution-log-retention.sql`](../queries/execution-log-retention.sql):

```sql
-- Check the current value
SELECT [Name], [Value]
FROM dbo.ConfigurationInfo
WHERE [Name] = 'ExecutionLogDaysKept';

-- Keep one year of history
UPDATE dbo.ConfigurationInfo
SET [Value] = '366'
WHERE [Name] = 'ExecutionLogDaysKept';
```

## Things to consider before keeping long history

| Concern | What can happen | Mitigation |
|---|---|---|
| **Disk space** | The log grows with every report view; busy servers can add millions of rows per year, which affects the catalog database and anything sharing its disk. | Check the size of `ExecutionLogStorage` regularly and pick a retention that matches your storage. |
| **Query performance** | Large logs make monitoring queries and the dashboard refresh slower. | Refresh outside office hours. |
| **Security & privacy** | The log records user names, report paths and parameters. Keeping it forever increases what is exposed in a breach. | Keep only what you need; restrict who can read the catalog database. |
