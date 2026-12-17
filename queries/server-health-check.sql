/* =============================================================================
   Server Health Check (one row per check)
   -----------------------------------------------------------------------------
   A quick morning check for the DBA: log retention and size, failed
   executions, failed and inactive subscriptions, stuck events, SQL Agent jobs,
   last backup and items open to everyone. Problems are listed first, and
   [Next Step] names the query in this folder that shows the details.

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : db_datareader on that database. The SQL Agent and backup checks
                 also need SELECT on the msdb tables; without it they are skipped.
   Note        : The thresholds are starting points. Change them to fit your server.
   ============================================================================= */

SET NOCOUNT ON;

DECLARE @Now    DATETIME = GETDATE();
DECLARE @From   DATETIME = DATEADD(HOUR, -24, @Now);
-- First log row of the period: keeps the query fast when the log has millions of rows (FORCESEEK = use the index on TimeStart)
DECLARE @FromId BIGINT   = (SELECT MIN(LogEntryId) FROM dbo.ExecutionLogStorage WITH (NOLOCK, FORCESEEK) WHERE TimeStart >= @From);
DECLARE @Checks TABLE
(
     [Check]     NVARCHAR(100)
    ,[Value]     NVARCHAR(200)
    ,[Status]    VARCHAR(10)      -- OK / INFO / WARNING / CRITICAL / SKIPPED
    ,[Next Step] NVARCHAR(200)
);

-- 1) Execution log retention
INSERT INTO @Checks
SELECT
     'Execution log retention (days)'
    ,CAST([Value] AS NVARCHAR(20))
    ,CASE WHEN CAST([Value] AS NVARCHAR(20)) IN ('-1', '0') THEN 'WARNING' ELSE 'OK' END
    ,'-1 = the log grows forever, 0 = nothing is kept. See execution-log-retention.sql'
FROM dbo.ConfigurationInfo
WHERE [Name] = 'ExecutionLogDaysKept';

-- 2) Execution log size
INSERT INTO @Checks
SELECT
     'Execution log size'
    ,CONCAT(FORMAT(SUM(CASE WHEN P.index_id IN (0, 1) AND A.[type] = 1 THEN P.[rows] ELSE 0 END), 'N0'), ' rows, '
           ,FORMAT(SUM(A.total_pages) / 128, 'N0'), ' MB')
    ,CASE WHEN SUM(A.total_pages) / 128 > 10240 THEN 'WARNING' ELSE 'OK' END       -- More than 10 GB
    ,'See catalog-storage.sql'
FROM sys.partitions       AS P
JOIN sys.allocation_units AS A ON A.container_id = CASE WHEN A.[type] = 2 THEN P.[partition_id] ELSE P.hobt_id END
WHERE P.[object_id] = OBJECT_ID('dbo.ExecutionLogStorage');

-- 3) Is the server still logging executions?
INSERT INTO @Checks
SELECT
     'Minutes since the last logged execution'
    ,ISNULL(CAST(DATEDIFF(MINUTE, MAX(TimeStart), @Now) AS NVARCHAR(20)), 'log is empty')
    ,CASE WHEN DATEDIFF(MINUTE, MAX(TimeStart), @Now) <= 720 THEN 'OK' ELSE 'WARNING' END   -- 12 hours
    ,'Check the Report Server service and the EnableExecutionLogging setting'
FROM dbo.ExecutionLogStorage WITH (NOLOCK);

-- 4) Failed executions in the last 24 hours (a user who closes the report early is not counted as a failure)
INSERT INTO @Checks
SELECT
     'Failed executions, last 24 hours'
    ,CONCAT(T.Failed, ' of ', T.Total, ' (', ISNULL(CAST(100.0 * T.Failed / NULLIF(T.Total, 0) AS DECIMAL(5,1)), 0), '%)')
    ,CASE WHEN T.Failed > 0.20 * T.Total THEN 'CRITICAL'
          WHEN T.Failed > 0.05 * T.Total THEN 'WARNING'
          ELSE 'OK' END
    ,'See failed-executions.sql'
FROM (
    SELECT
         COUNT(*) AS Total
        ,ISNULL(SUM(CASE WHEN [Status] NOT IN ('rsSuccess', 'rsHttpRuntimeClientDisconnectionError') THEN 1 ELSE 0 END), 0) AS Failed
    FROM dbo.ExecutionLogStorage WITH (NOLOCK)
    WHERE LogEntryId >= @FromId
      AND TimeStart  >= @From
) AS T;

-- 5) Active subscriptions and refresh plans whose last run failed
INSERT INTO @Checks
SELECT
     'Active subscriptions / refresh plans whose last run failed'
    ,CONCAT(T.Failed, ' of ', T.Total)
    ,CASE WHEN T.Failed > 0 THEN 'WARNING' ELSE 'OK' END
    ,'See subscription-schedules.sql'
FROM (
    SELECT
         COUNT(*) AS Total
        ,ISNULL(SUM(CASE WHEN (LastStatus LIKE '%fail%' OR LastStatus LIKE '%error%')
                          AND LastStatus NOT LIKE '%; 0 errors%' THEN 1 ELSE 0 END), 0) AS Failed
    FROM dbo.Subscriptions
    WHERE InactiveFlags = 0
) AS T;

-- 6) Subscriptions the server has deactivated (128 = disabled by a user, which is intentional)
INSERT INTO @Checks
SELECT
     'Subscriptions / refresh plans deactivated by the server'
    ,CAST(COUNT(*) AS NVARCHAR(20))
    ,CASE WHEN COUNT(*) > 0 THEN 'WARNING' ELSE 'OK' END
    ,'See [Problem] in subscription-schedules.sql'
FROM dbo.Subscriptions
WHERE InactiveFlags NOT IN (0, 128);

-- 7) Events waiting in the queue: a long wait means the server does not process them
INSERT INTO @Checks
SELECT
     'Oldest waiting event in the queue (minutes)'
    ,CONCAT(ISNULL(DATEDIFF(MINUTE, MIN(TimeEntered), @Now), 0), ' (', COUNT(*), ' waiting)')
    ,CASE WHEN DATEDIFF(MINUTE, MIN(TimeEntered), @Now) > 60 THEN 'CRITICAL'
          WHEN DATEDIFF(MINUTE, MIN(TimeEntered), @Now) > 15 THEN 'WARNING'
          ELSE 'OK' END
    ,'See running-now.sql'
FROM dbo.[Event]
WHERE ProcessStart IS NULL;

-- 8) Scheduled refreshes that run longer than the server's own timeout
INSERT INTO @Checks
SELECT
     'Refreshes running longer than the timeout'
    ,CAST(COUNT(*) AS NVARCHAR(20))
    ,CASE WHEN COUNT(*) > 0 THEN 'WARNING' ELSE 'OK' END
    ,'See running-now.sql'
FROM dbo.SubscriptionHistory AS H
WHERE H.EndTime IS NULL
  AND H.StartTime < DATEADD(MINUTE
        ,-ISNULL((SELECT TRY_CAST(CAST([Value] AS NVARCHAR(20)) AS INT) FROM dbo.ConfigurationInfo
                  WHERE [Name] = 'ScheduleRefreshTimeoutMinutes'), 120)
        ,@Now);

-- 9) Items that everyone can open
INSERT INTO @Checks
SELECT
     'Items open to Everyone or all domain users'
    ,CAST(COUNT(DISTINCT C.ItemID) AS NVARCHAR(20))
    ,CASE WHEN COUNT(*) > 0 THEN 'INFO' ELSE 'OK' END
    ,'See permission-audit.sql'
FROM dbo.[Catalog]      AS C
JOIN dbo.PolicyUserRole AS PU ON PU.PolicyID = C.PolicyID
JOIN dbo.Users          AS U  ON U.UserID    = PU.UserID
WHERE C.[Type] <> 1                                              -- Folders are not counted
  AND (   U.[Sid] IN (0x010100000000000100000000                 -- Everyone
                     ,0x01010000000000050B000000                 -- Authenticated Users
                     ,0x01020000000000052000000021020000)        -- BUILTIN\Users
       OR (DATALENGTH(U.[Sid]) = 28 AND SUBSTRING(U.[Sid], 25, 4) = 0x01020000));   -- Domain Users (RID 513)

-- 10) SQL Agent jobs created by this catalog
IF HAS_PERMS_BY_NAME('msdb.dbo.sysjobs', 'OBJECT', 'SELECT') = 1
   AND HAS_PERMS_BY_NAME('msdb.dbo.sysjobsteps', 'OBJECT', 'SELECT') = 1
   AND HAS_PERMS_BY_NAME('msdb.dbo.sysjobservers', 'OBJECT', 'SELECT') = 1
    INSERT INTO @Checks
    SELECT V.[Check], CAST(V.Cnt AS NVARCHAR(20)), CASE WHEN V.Cnt > 0 THEN 'WARNING' ELSE 'OK' END, V.[Next Step]
    FROM (
        SELECT
             ISNULL(SUM(CASE WHEN S.ScheduleID IS NULL THEN 1 ELSE 0 END), 0) AS Orphaned
            ,ISNULL(SUM(CASE WHEN S.ScheduleID IS NOT NULL AND JS.last_run_outcome = 0 THEN 1 ELSE 0 END), 0) AS Failed
        FROM msdb.dbo.sysjobs            AS J
        JOIN msdb.dbo.sysjobsteps        AS ST ON ST.job_id = J.job_id
        LEFT JOIN msdb.dbo.sysjobservers AS JS ON JS.job_id = J.job_id
        LEFT JOIN dbo.Schedule           AS S  ON S.ScheduleID = TRY_CAST(J.[name] AS UNIQUEIDENTIFIER)
        WHERE CHARINDEX('[' + DB_NAME() + '].dbo.AddEvent', ST.command) > 0
    ) AS T
    CROSS APPLY (VALUES
         ('Orphaned SQL Agent jobs (no matching schedule)', T.Orphaned, 'See orphaned-agent-jobs.sql')
        ,('Schedule jobs whose last run failed',            T.Failed,   'See subscription-schedules.sql')
    ) AS V ([Check], Cnt, [Next Step]);
ELSE
    INSERT INTO @Checks VALUES ('SQL Agent jobs', 'no permission on msdb', 'SKIPPED', 'Grant SELECT on the msdb job tables');

-- 11) Last full backup of the catalog database
IF HAS_PERMS_BY_NAME('msdb.dbo.backupset', 'OBJECT', 'SELECT') = 1
    INSERT INTO @Checks
    SELECT
         'Last full backup of this database'
        ,ISNULL(CONVERT(NVARCHAR(16), MAX(backup_finish_date), 120), 'none found')
        ,CASE WHEN MAX(backup_finish_date) >= DATEADD(DAY, -7, @Now) THEN 'OK' ELSE 'CRITICAL' END
        ,'Back up the catalog and, separately, the Report Server encryption key'
    FROM msdb.dbo.backupset
    WHERE database_name = DB_NAME()
      AND [type] = 'D';
ELSE
    INSERT INTO @Checks VALUES ('Last full backup of this database', 'no permission on msdb', 'SKIPPED', 'Grant SELECT on msdb.dbo.backupset');

SELECT [Status], [Check], [Value], [Next Step]
FROM @Checks
ORDER BY
     CASE [Status] WHEN 'CRITICAL' THEN 1 WHEN 'WARNING' THEN 2 WHEN 'SKIPPED' THEN 3 WHEN 'INFO' THEN 4 ELSE 5 END
    ,[Check];
