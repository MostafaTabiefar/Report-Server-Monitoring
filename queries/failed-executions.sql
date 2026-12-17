/* =============================================================================
   Failed Executions
   -----------------------------------------------------------------------------
   Shows what fails and why. Returns two result sets:
     1) Failures of the last @DaysBack days per report, action and error, with
        the number of affected users and a hint about the usual cause
     2) The latest @Details failures one by one, with their parameters

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   Tip         : For the full error text, search the Report Server log files
                 for the time and user of the second result set.
   ============================================================================= */

DECLARE @DaysBack INT = 7;
DECLARE @Details  INT = 100;

DECLARE @From   DATETIME = DATEADD(DAY, -@DaysBack, GETDATE());
-- First log row of the period: keeps the query fast when the log has millions of rows.
-- FORCESEEK makes SQL Server use the standard index on TimeStart instead of scanning the whole log.
DECLARE @FromId BIGINT   = (SELECT MIN(LogEntryId) FROM dbo.ExecutionLogStorage WITH (NOLOCK, FORCESEEK) WHERE TimeStart >= @From);

-- 1) Summary
WITH Executions AS
(
    SELECT
         E.ReportID
        ,E.ReportAction
        ,E.RequestType
        ,E.[Status]
        ,COUNT(*)                   AS Cnt
        ,COUNT(DISTINCT E.UserName) AS Users
        ,MIN(E.TimeStart)           AS FirstSeen
        ,MAX(E.TimeStart)           AS LastSeen
    FROM dbo.ExecutionLogStorage AS E WITH (NOLOCK)
    WHERE E.LogEntryId >= @FromId
      AND E.TimeStart  >= @From
    GROUP BY E.ReportID, E.ReportAction, E.RequestType, E.[Status]
),
WithTotals AS
(
    SELECT *, SUM(Cnt) OVER (PARTITION BY ReportID, ReportAction, RequestType) AS Total
    FROM Executions
)
SELECT
     ISNULL(C.[Name], '(deleted item)')                     AS [Report Name]
    ,C.[Path]                                               AS [Report Path]
    ,CASE T.RequestType
        WHEN 0 THEN 'Interactive'
        WHEN 1 THEN 'Subscription'
        WHEN 2 THEN 'Cache / data refresh'
        ELSE 'Other'
     END                                                    AS [Request Type]
    ,CASE T.ReportAction
        WHEN 1  THEN 'Render'
        WHEN 13 THEN 'Open report'
        WHEN 14 THEN 'Query data'
        WHEN 15 THEN 'Load model'
        WHEN 18 THEN 'Save model'
        WHEN 19 THEN 'Refresh data'
        ELSE 'Other'
     END                                                    AS [Action]
    ,T.[Status]                                             AS [Error]
    ,T.Cnt                                                  AS [Failures]
    ,CAST(100.0 * T.Cnt / T.Total AS DECIMAL(5,1))          AS [Failure %]           -- Of all runs of this report with the same action
    ,T.Users                                                AS [Affected Users]
    ,CAST(T.FirstSeen AS SMALLDATETIME)                     AS [First Seen]
    ,CAST(T.LastSeen  AS SMALLDATETIME)                     AS [Last Seen]
    ,CASE
        WHEN T.[Status] = 'rsHttpRuntimeClientDisconnectionError' THEN 'The user closed the report before it finished: often a slow report'
        WHEN T.[Status] = 'rsProcessingAborted'                   THEN 'A dataset query failed or timed out: check the data source'
        WHEN T.[Status] = 'rsReportServerDatabaseError'           THEN 'The server could not use its own catalog database: check blocking, timeouts and space'
        WHEN T.[Status] = 'rsAccessDenied'                        THEN 'The user, or the owner of the subscription, has no permission'
        WHEN T.[Status] LIKE '%DataSource%'                       THEN 'The data source is missing, disabled or has wrong credentials'
        WHEN T.[Status] LIKE '%Parameter%'                        THEN 'Missing or invalid parameter value: check saved links and subscriptions'
        WHEN T.[Status] LIKE '%RenderingError%'                   THEN 'The export failed: check the size of the result and the limits of the format'
        WHEN T.[Status] LIKE '%InternalError%'                    THEN 'Generic error: look it up in the Report Server log files'
     END                                                    AS [Usual Cause]
FROM WithTotals         AS T
LEFT JOIN dbo.[Catalog] AS C ON C.ItemID = T.ReportID
WHERE T.[Status] <> 'rsSuccess'
ORDER BY T.Cnt DESC;

-- 2) Latest failures
SELECT TOP (@Details)
     E.TimeStart                                            AS [Started At]
    ,DATEDIFF(SECOND, E.TimeStart, E.TimeEnd)               AS [Duration (sec)]
    ,ISNULL(C.[Path], '(deleted item)')                     AS [Report Path]
    ,LOWER(E.UserName)                                      AS [User Name]
    ,CASE E.ReportAction
        WHEN 1  THEN 'Render'
        WHEN 13 THEN 'Open report'
        WHEN 14 THEN 'Query data'
        WHEN 15 THEN 'Load model'
        WHEN 18 THEN 'Save model'
        WHEN 19 THEN 'Refresh data'
        ELSE 'Other'
     END                                                    AS [Action]
    ,E.[Format]                                             AS [Format]
    ,E.[Status]                                             AS [Error]
    ,CAST(E.[Parameters] AS NVARCHAR(1000))                 AS [Parameters]
    ,E.ExecutionId                                          AS [Execution ID]
FROM dbo.ExecutionLogStorage AS E WITH (NOLOCK)
LEFT JOIN dbo.[Catalog]      AS C ON C.ItemID = E.ReportID
WHERE E.LogEntryId >= @FromId
  AND E.TimeStart  >= @From
  AND E.[Status]   <> 'rsSuccess'
ORDER BY E.LogEntryId DESC;
