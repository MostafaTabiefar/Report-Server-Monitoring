/* =============================================================================
   Unused Dashboards
   -----------------------------------------------------------------------------
   Lists Power BI reports that have not been opened for more than
   @DaysSinceLastVisit days, including reports with no visit at all inside the
   execution log retention window (Days Since Last Visit = NULL).
   Use it to find candidates for archiving or clean-up.

   Run against : the Report Server catalog database
   Requires    : read access (db_datareader) on that database
   Note        : "never visited" only means "not visited within the period kept
                 in the execution log" — see docs/execution-log-retention.md
   ============================================================================= */

DECLARE @DaysSinceLastVisit INT = 30;   -- Change to your threshold

WITH LastVisit AS
(
    SELECT
         EL.ReportID
        ,MAX(EL.TimeStart) AS LastVisit
    FROM dbo.ExecutionLogStorage AS EL WITH (NOLOCK)
    WHERE EL.RequestType  = 0    -- Interactive (excludes subscriptions and cache refreshes)
      AND EL.ReportAction = 13   -- ConceptualSchema: logged when a Power BI report is opened
    GROUP BY EL.ReportID
)
SELECT
     R.[Name]                                   AS [Report Name]
    ,F.[Name]                                   AS [Folder Name]
    ,R.[Path]                                   AS [Report Path]
    ,UC.UserName                                AS [Created By]
    ,CAST(R.CreationDate AS SMALLDATETIME)      AS [Created Date]
    ,UM.UserName                                AS [Modified By]
    ,CAST(LV.LastVisit AS SMALLDATETIME)        AS [Last Visit]
    ,DATEDIFF(DAY, LV.LastVisit, GETDATE())     AS [Days Since Last Visit]   -- NULL = no visit in the log
FROM dbo.[Catalog]      AS R
LEFT JOIN dbo.[Catalog] AS F  ON F.ItemID  = R.ParentID       -- Parent folder
LEFT JOIN dbo.Users     AS UC ON UC.UserID = R.CreatedByID
LEFT JOIN dbo.Users     AS UM ON UM.UserID = R.ModifiedByID
LEFT JOIN LastVisit     AS LV ON LV.ReportID = R.ItemID       -- Match on ID, not name (names are not unique across folders)
WHERE R.[Type] = 13                                           -- Power BI reports only
  AND (
        LV.LastVisit IS NULL
     OR DATEDIFF(DAY, LV.LastVisit, GETDATE()) > @DaysSinceLastVisit
      )
ORDER BY
     CASE WHEN LV.LastVisit IS NULL THEN 0 ELSE 1 END   -- Never-visited reports first
    ,LV.LastVisit;
