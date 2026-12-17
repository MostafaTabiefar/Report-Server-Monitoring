/* =============================================================================
   Scheduled Refresh Performance
   -----------------------------------------------------------------------------
   One row per dashboard that was refreshed in the last @DaysBack days: how
   often it failed, how long it takes, how close it comes to the server timeout
   and whether it has become slower than in the period before.
   It reads the execution log because dbo.SubscriptionHistory keeps only the
   latest runs of each refresh plan.

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   ============================================================================= */

DECLARE @DaysBack INT = 14;    -- Compared with the same number of days before it

DECLARE @PeriodStart    DATETIME = DATEADD(DAY, -@DaysBack, GETDATE());
DECLARE @From           DATETIME = DATEADD(DAY, -2 * @DaysBack, GETDATE());
-- First log row of the period: keeps the query fast when the log has millions of rows (FORCESEEK = use the index on TimeStart)
DECLARE @FromId         BIGINT   = (SELECT MIN(LogEntryId) FROM dbo.ExecutionLogStorage WITH (NOLOCK, FORCESEEK) WHERE TimeStart >= @From);
DECLARE @TimeoutMinutes INT      = ISNULL((
    SELECT TRY_CAST(CAST([Value] AS NVARCHAR(20)) AS INT)
    FROM dbo.ConfigurationInfo
    WHERE [Name] = 'ScheduleRefreshTimeoutMinutes'), 120);

WITH Refreshes AS
(
    SELECT
         E.ReportID
        ,E.TimeStart
        ,DATEDIFF(SECOND, E.TimeStart, E.TimeEnd)                       AS Sec
        ,CASE WHEN E.TimeStart >= @PeriodStart THEN 1 ELSE 0 END        AS IsCurrent
        ,CASE WHEN E.[Status] = 'rsSuccess'    THEN 1 ELSE 0 END        AS IsOk
    FROM dbo.ExecutionLogStorage AS E WITH (NOLOCK)
    WHERE E.LogEntryId  >= @FromId
      AND E.TimeStart   >= @From
      AND E.ReportAction = 19            -- DataRefresh
),
Ranked AS
(
    SELECT
         *
        ,ROW_NUMBER() OVER (PARTITION BY ReportID, IsCurrent, IsOk ORDER BY Sec) AS Rn
        ,COUNT(*)     OVER (PARTITION BY ReportID, IsCurrent, IsOk)              AS Cnt
    FROM Refreshes
),
PerReport AS
(
    SELECT
         ReportID
        ,SUM(IsCurrent)                                                              AS Runs
        ,SUM(CASE WHEN IsCurrent = 1 AND IsOk = 0 THEN 1 ELSE 0 END)                 AS Failed
        ,MAX(CASE WHEN IsOk = 1 THEN TimeStart END)                                  AS LastSuccess
        ,MAX(CASE WHEN IsOk = 0 THEN TimeStart END)                                  AS LastFailure
        ,MIN(CASE WHEN IsCurrent = 1 AND IsOk = 1 AND Rn >= 0.50 * Cnt THEN Sec END) AS P50
        ,MIN(CASE WHEN IsCurrent = 1 AND IsOk = 1 AND Rn >= 0.95 * Cnt THEN Sec END) AS P95
        ,MAX(CASE WHEN IsCurrent = 1 THEN Sec END)                                   AS MaxSec
        ,SUM(CASE WHEN IsCurrent = 1 THEN CAST(Sec AS BIGINT) ELSE 0 END)            AS TotalSec
        ,MIN(CASE WHEN IsCurrent = 0 AND IsOk = 1 AND Rn >= 0.50 * Cnt THEN Sec END) AS PrevP50
    FROM Ranked
    GROUP BY ReportID
)
SELECT
     ISNULL(C.[Name], '(deleted item)')                                     AS [Report Name]
    ,C.[Path]                                                               AS [Report Path]
    ,R.Runs                                                                 AS [Refreshes]
    ,R.Failed                                                               AS [Failed]
    ,CAST(100.0 * R.Failed / R.Runs AS DECIMAL(5,1))                        AS [Failed %]
    ,CASE WHEN R.LastFailure > ISNULL(R.LastSuccess, 0) THEN 'Failed' ELSE 'OK' END AS [Last Result]
    ,CAST(R.LastSuccess AS SMALLDATETIME)                                   AS [Last Success]          -- NULL = none in both periods
    ,CAST(R.P50    / 60.0 AS DECIMAL(10,1))                                 AS [Median (min)]
    ,CAST(R.P95    / 60.0 AS DECIMAL(10,1))                                 AS [P95 (min)]
    ,CAST(R.MaxSec / 60.0 AS DECIMAL(10,1))                                 AS [Max (min)]
    ,CAST(100.0 * R.MaxSec / (@TimeoutMinutes * 60) AS DECIMAL(10,1))       AS [Max as % of Timeout]   -- Above ~80%: close to being canceled
    ,CAST(100.0 * (R.P50 - R.PrevP50) / NULLIF(R.PrevP50, 0) AS DECIMAL(12,1)) AS [Median Change %]    -- Positive = slower than the period before
    ,CAST(R.TotalSec / 3600.0 AS DECIMAL(10,1))                             AS [Total Refresh Time (h)]
FROM PerReport          AS R
LEFT JOIN dbo.[Catalog] AS C ON C.ItemID = R.ReportID
WHERE R.Runs > 0
ORDER BY [Failed %] DESC, R.TotalSec DESC;
