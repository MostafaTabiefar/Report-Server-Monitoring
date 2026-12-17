/* =============================================================================
   Slow Dashboards
   -----------------------------------------------------------------------------
   Ranks Power BI reports by the total time the server spent on their queries
   over the last @DaysBack days. The median and the 95th percentile show what a
   typical and an unlucky user wait for; an average would hide both.

   How to read it:
     - High [P95 Query (sec)]      : heavy measures or a slow data source
     - High [Queries per Open]     : many visuals on a page, or slicers that send
                                     a query on every click
     - High [Total Query Time (h)] : this dashboard costs the server the most

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   ============================================================================= */

DECLARE @DaysBack    INT = 7;
DECLARE @SlowSeconds INT = 10;    -- A query is counted as slow above this limit

DECLARE @From   DATETIME = DATEADD(DAY, -@DaysBack, GETDATE());
-- First log row of the period: keeps the query fast when the log has millions of rows.
-- FORCESEEK makes SQL Server use the standard index on TimeStart instead of scanning the whole log.
DECLARE @FromId BIGINT   = (SELECT MIN(LogEntryId) FROM dbo.ExecutionLogStorage WITH (NOLOCK, FORCESEEK) WHERE TimeStart >= @From);

WITH Executions AS
(
    SELECT
         E.ReportID
        ,E.ReportAction
        ,E.UserName
        ,DATEDIFF_BIG(MILLISECOND, E.TimeStart, E.TimeEnd) AS Ms
    FROM dbo.ExecutionLogStorage AS E WITH (NOLOCK)
    WHERE E.LogEntryId  >= @FromId
      AND E.TimeStart   >= @From
      AND E.RequestType  = 0             -- Interactive
      AND E.ReportAction IN (13, 14)     -- 13 = ConceptualSchema (report opened), 14 = QueryData (a visual asked for data)
      AND E.[Status]     = 'rsSuccess'
),
Ranked AS
(
    SELECT
         *
        ,ROW_NUMBER() OVER (PARTITION BY ReportID, ReportAction ORDER BY Ms) AS Rn
        ,COUNT(*)     OVER (PARTITION BY ReportID, ReportAction)             AS Cnt
    FROM Executions
),
PerReport AS
(
    SELECT
         ReportID
        ,SUM(CASE WHEN ReportAction = 13 THEN 1 ELSE 0 END)                     AS Opens
        ,COUNT(DISTINCT UserName)                                               AS Users
        ,SUM(CASE WHEN ReportAction = 14 THEN 1 ELSE 0 END)                     AS Queries
        ,MIN(CASE WHEN ReportAction = 14 AND Rn >= 0.50 * Cnt THEN Ms END)      AS P50
        ,MIN(CASE WHEN ReportAction = 14 AND Rn >= 0.95 * Cnt THEN Ms END)      AS P95
        ,MAX(CASE WHEN ReportAction = 14 THEN Ms END)                           AS MaxMs
        ,SUM(CASE WHEN ReportAction = 14 AND Ms > @SlowSeconds * 1000 THEN 1 ELSE 0 END) AS SlowQueries
        ,SUM(CASE WHEN ReportAction = 14 THEN Ms ELSE 0 END)                    AS TotalMs
    FROM Ranked
    GROUP BY ReportID
)
SELECT
     C.[Name]                                                       AS [Report Name]
    ,C.[Path]                                                       AS [Report Path]
    ,R.Opens                                                        AS [Opens]
    ,R.Users                                                        AS [Users]
    ,R.Queries                                                      AS [Queries]
    ,CAST(1.0 * R.Queries / NULLIF(R.Opens, 0) AS DECIMAL(12,1))    AS [Queries per Open]
    ,CAST(R.P50   / 1000.0 AS DECIMAL(12,1))                        AS [Median Query (sec)]
    ,CAST(R.P95   / 1000.0 AS DECIMAL(12,1))                        AS [P95 Query (sec)]
    ,CAST(R.MaxMs / 1000.0 AS DECIMAL(12,1))                        AS [Max Query (sec)]
    ,R.SlowQueries                                                  AS [Slow Queries]
    ,CAST(100.0 * R.SlowQueries / NULLIF(R.Queries, 0) AS DECIMAL(5,1)) AS [Slow Queries %]
    ,CAST(R.TotalMs / 3600000.0 AS DECIMAL(12,2))                   AS [Total Query Time (h)]
FROM PerReport     AS R
JOIN dbo.[Catalog] AS C ON C.ItemID = R.ReportID
ORDER BY R.TotalMs DESC;
