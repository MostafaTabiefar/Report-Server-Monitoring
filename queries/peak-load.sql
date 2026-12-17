/* =============================================================================
   Peak Load by Weekday and Hour
   -----------------------------------------------------------------------------
   Shows when the server is busiest: executions, users, failures, average
   duration and the highest number of requests running at the same moment.
   Use it to pick a maintenance window, to move schedules away from busy hours
   and to size the server.

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   Note        : A request is counted in the hour in which it started.
   ============================================================================= */

DECLARE @DaysBack INT = 14;   -- Use full weeks (7, 14, 28) so that all weekdays are comparable

DECLARE @To     DATETIME = CAST(CAST(GETDATE() AS DATE) AS DATETIME);      -- Today is left out because it is not complete
DECLARE @From   DATETIME = DATEADD(DAY, -@DaysBack, @To);
-- First log row of the period: keeps the query fast when the log has millions of rows (FORCESEEK = use the index on TimeStart)
DECLARE @FromId BIGINT   = (SELECT MIN(LogEntryId) FROM dbo.ExecutionLogStorage WITH (NOLOCK, FORCESEEK) WHERE TimeStart >= @From);

WITH Executions AS
(
    SELECT
         E.UserName
        ,E.RequestType
        ,E.[Status]
        ,E.TimeStart
        ,E.TimeEnd
        ,DATEDIFF(DAY, '19000101', E.TimeStart) % 7  AS DayNo      -- 0 = Monday, independent of SET DATEFIRST
        ,DATEPART(HOUR, E.TimeStart)                 AS HourNo
    FROM dbo.ExecutionLogStorage AS E WITH (NOLOCK)
    WHERE E.LogEntryId >= @FromId
      AND E.TimeStart  >= @From
      AND E.TimeStart  <  @To
),
Points AS
(
    -- +1 when a request starts, -1 when it ends: the running total is the number of open requests
    SELECT TimeStart AS PointTime,  1 AS Delta, DayNo, HourNo FROM Executions
    UNION ALL
    SELECT TimeEnd,                -1,          NULL,  NULL   FROM Executions
),
OpenAtPoint AS
(
    SELECT
         DayNo
        ,HourNo
        ,SUM(Delta) OVER (ORDER BY PointTime, Delta ROWS UNBOUNDED PRECEDING) AS OpenRequests
    FROM Points
),
MaxConcurrent AS
(
    SELECT DayNo, HourNo, MAX(OpenRequests) AS MaxOpen
    FROM OpenAtPoint
    WHERE DayNo IS NOT NULL
    GROUP BY DayNo, HourNo
)
SELECT
     DATENAME(WEEKDAY, DATEADD(DAY, E.DayNo, '19000101'))                   AS [Weekday]
    ,E.HourNo                                                               AS [Hour]
    ,COUNT(*)                                                               AS [Executions]
    ,CAST(COUNT(*) / (@DaysBack / 7.0) AS DECIMAL(12,1))                    AS [Avg Executions per Week]
    ,SUM(CASE WHEN E.RequestType <> 0 THEN 1 ELSE 0 END)                    AS [Scheduled]          -- Subscriptions, cache and data refreshes
    ,COUNT(DISTINCT E.UserName)                                             AS [Users]
    ,MAX(M.MaxOpen)                                                         AS [Max Concurrent]
    ,CAST(AVG(DATEDIFF_BIG(MILLISECOND, E.TimeStart, E.TimeEnd) / 1000.0) AS DECIMAL(12,1)) AS [Avg Duration (sec)]
    ,CAST(100.0 * SUM(CASE WHEN E.[Status] <> 'rsSuccess' THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS [Failed %]
FROM Executions    AS E
JOIN MaxConcurrent AS M ON M.DayNo = E.DayNo AND M.HourNo = E.HourNo
GROUP BY E.DayNo, E.HourNo
ORDER BY [Executions] DESC;         -- Busiest hours first. Use "ORDER BY E.DayNo, E.HourNo" for a calendar view.
