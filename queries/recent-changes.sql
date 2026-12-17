/* =============================================================================
   Recent Changes
   -----------------------------------------------------------------------------
   Who created or changed what in the last @DaysBack days: reports, folders,
   data sources, subscriptions and refresh plans. The first thing to check when
   something that worked yesterday fails today.

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   Note        : The catalog keeps only the last change of each item, and deleted
                 items leave no trace here.
   ============================================================================= */

DECLARE @DaysBack INT = 7;
DECLARE @From DATETIME = DATEADD(DAY, -@DaysBack, GETDATE());

SELECT
     C.ModifiedDate                                         AS [Changed At]
    ,CASE WHEN C.CreationDate >= @From THEN 'Created' ELSE 'Modified' END AS [Change]
    ,CASE C.[Type]
        WHEN 1  THEN 'Folder'
        WHEN 2  THEN 'Paginated Report'
        WHEN 3  THEN 'File'
        WHEN 4  THEN 'Linked Report'
        WHEN 5  THEN 'Data Source'
        WHEN 8  THEN 'Shared Dataset'
        WHEN 9  THEN 'Report Part'
        WHEN 11 THEN 'KPI'
        WHEN 12 THEN 'Mobile Report'
        WHEN 13 THEN 'Power BI Report'
        WHEN 14 THEN 'Excel Workbook'
        ELSE 'Other'
     END                                                    AS [Item Type]
    ,C.[Name]                                               AS [Item Name]
    ,C.[Path]                                               AS [Item Path]
    ,LOWER(UM.UserName)                                     AS [Changed By]
    ,LOWER(UC.UserName)                                     AS [Created By / Owner]
    ,CAST(C.CreationDate AS SMALLDATETIME)                  AS [Created Date]
FROM dbo.[Catalog]  AS C
LEFT JOIN dbo.Users AS UM ON UM.UserID = C.ModifiedByID
LEFT JOIN dbo.Users AS UC ON UC.UserID = C.CreatedByID
WHERE C.ModifiedDate >= @From

UNION ALL

SELECT
     S.ModifiedDate
    ,'Created or modified'                                  -- The catalog stores no creation date for subscriptions
    ,CASE WHEN S.EventType IN ('RefreshCache', 'DataModelRefresh') THEN 'Refresh plan' ELSE 'Subscription' END
    ,ISNULL(NULLIF(S.[Description], ''), C.[Name])
    ,C.[Path]
    ,LOWER(UM.UserName)
    ,LOWER(UO.UserName)
    ,NULL
FROM dbo.Subscriptions  AS S
LEFT JOIN dbo.[Catalog] AS C  ON C.ItemID  = S.Report_OID
LEFT JOIN dbo.Users     AS UM ON UM.UserID = S.ModifiedByID
LEFT JOIN dbo.Users     AS UO ON UO.UserID = S.OwnerID
WHERE S.ModifiedDate >= @From
ORDER BY [Changed At] DESC;
