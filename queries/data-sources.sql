/* =============================================================================
   Data Sources of Power BI Reports
   -----------------------------------------------------------------------------
   Which reports import data, which use DirectQuery or a live connection, how
   they sign in, and which imports have no refresh plan. Use it before you move
   a database, change a password or retire a source. Returns two result sets:
     1) Number of reports per mode, source type and authentication
     2) One row per report and data source

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   Note        : Server names and user names are encrypted in the catalog, so a
                 query cannot show them. Use the web portal or the REST API to
                 read them.
   ============================================================================= */

-- 1) Summary
SELECT
     D.DSType                       AS [Mode]               -- Import, DirectQuery or Live
    ,D.DSKind                       AS [Source Type]
    ,D.AuthType                     AS [Authentication]
    ,COUNT(DISTINCT D.ItemId)       AS [Reports]
    ,COUNT(*)                       AS [Data Sources]
FROM dbo.DataModelDataSource AS D
GROUP BY D.DSType, D.DSKind, D.AuthType
ORDER BY [Reports] DESC;

-- 2) Details
SELECT
     C.[Name]                                               AS [Report Name]
    ,C.[Path]                                               AS [Report Path]
    ,D.DSType                                               AS [Mode]
    ,D.DSKind                                               AS [Source Type]
    ,D.AuthType                                             AS [Authentication]
    ,CASE WHEN D.[Password] IS NOT NULL THEN 'Yes' ELSE 'No' END AS [Stored Password]   -- Yes = stops working when that password changes
    ,CASE WHEN D.DSType <> 'Import'    THEN 'Not needed'
          WHEN R.Report_OID IS NULL    THEN 'No'
          ELSE 'Yes' END                                    AS [Has Refresh Plan]       -- No = the data gets old unless someone uploads the file again
    ,LOWER(UM.UserName)                                     AS [Modified By]
    ,CAST(D.ModifiedDate AS SMALLDATETIME)                  AS [Modified Date]
FROM dbo.DataModelDataSource AS D
JOIN dbo.[Catalog]           AS C  ON C.ItemID  = D.ItemId
LEFT JOIN dbo.Users          AS UM ON UM.UserID = D.ModifiedByID
LEFT JOIN (SELECT DISTINCT Report_OID FROM dbo.Subscriptions WHERE EventType = 'DataModelRefresh') AS R
       ON R.Report_OID = D.ItemId
ORDER BY C.[Path], D.DSKind;
