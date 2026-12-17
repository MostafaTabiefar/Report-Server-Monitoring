/* =============================================================================
   Catalog Database Storage
   -----------------------------------------------------------------------------
   Explains why the catalog database is large and what to clean up. Returns
   four result sets:
     1) Database files: size, used and free space
     2) The largest tables
     3) Execution log: the period it covers and how fast it grows
     4) The @TopItems largest items on the server, with their last change

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   Note        : After you lower ExecutionLogDaysKept, the server deletes the old
                 log rows in its daily clean-up, but the files do not get smaller.
                 On a very large log, lower the value in steps.
   ============================================================================= */

DECLARE @TopItems INT = 50;

-- 1) Files
SELECT
     F.[name]                                                                       AS [File]
    ,F.type_desc                                                                    AS [Type]
    ,F.physical_name                                                                AS [Path]
    ,F.size / 128                                                                   AS [Size (MB)]
    ,FILEPROPERTY(F.[name], 'SpaceUsed') / 128                                      AS [Used (MB)]
    ,(F.size - FILEPROPERTY(F.[name], 'SpaceUsed')) / 128                           AS [Free (MB)]
    ,CASE WHEN F.is_percent_growth = 1 THEN CONCAT(F.growth, ' %')
          ELSE CONCAT(F.growth / 128, ' MB') END                                    AS [Growth]
FROM sys.database_files AS F;

-- 2) Largest tables
SELECT TOP (15)
     T.[name]                                                                       AS [Table]
    ,SUM(CASE WHEN P.index_id IN (0, 1) AND A.[type] = 1 THEN P.[rows] ELSE 0 END)  AS [Rows]
    ,SUM(A.total_pages) / 128                                                       AS [Total (MB)]
    ,SUM(CASE WHEN A.[type] = 2 THEN A.total_pages ELSE 0 END) / 128                AS [of which LOB (MB)]
FROM sys.tables           AS T
JOIN sys.partitions       AS P ON P.[object_id]  = T.[object_id]
JOIN sys.allocation_units AS A ON A.container_id = CASE WHEN A.[type] = 2 THEN P.[partition_id] ELSE P.hobt_id END
GROUP BY T.[name]
ORDER BY SUM(A.total_pages) DESC;

-- 3) Execution log
WITH LogSize AS
(
    SELECT
         SUM(CASE WHEN P.index_id IN (0, 1) AND A.[type] = 1 THEN P.[rows] ELSE 0 END) AS TotalRows
        ,SUM(A.total_pages) / 128.0                                                    AS TotalMB
    FROM sys.partitions       AS P
    JOIN sys.allocation_units AS A ON A.container_id = CASE WHEN A.[type] = 2 THEN P.[partition_id] ELSE P.hobt_id END
    WHERE P.[object_id] = OBJECT_ID('dbo.ExecutionLogStorage')
),
LogPeriod AS
(
    SELECT
         (SELECT MIN(TimeStart) FROM dbo.ExecutionLogStorage WITH (NOLOCK))         AS OldestEntry
        ,(SELECT COUNT_BIG(*)   FROM dbo.ExecutionLogStorage WITH (NOLOCK)
          WHERE TimeStart >= DATEADD(DAY, -30, GETDATE()))                          AS RowsLast30Days
        ,(SELECT CAST([Value] AS NVARCHAR(20)) FROM dbo.ConfigurationInfo
          WHERE [Name] = 'ExecutionLogDaysKept')                                    AS DaysKept
)
SELECT
     P.DaysKept                                                                     AS [ExecutionLogDaysKept]
    ,CAST(P.OldestEntry AS SMALLDATETIME)                                           AS [Oldest Entry]
    ,DATEDIFF(DAY, P.OldestEntry, GETDATE())                                        AS [Days Covered]
    ,S.TotalRows                                                                    AS [Rows]
    ,CAST(S.TotalMB AS DECIMAL(12,0))                                               AS [Size (MB)]
    ,P.RowsLast30Days / 30                                                          AS [Rows per Day (last 30 days)]
    -- Estimates: assume that new rows are as large as the average row in the log
    ,CAST(S.TotalMB / NULLIF(S.TotalRows, 0) * P.RowsLast30Days AS DECIMAL(12,0))   AS [Estimated Growth (MB per month)]
    ,CAST(S.TotalMB / NULLIF(S.TotalRows, 0) * P.RowsLast30Days / 30 * 366 AS DECIMAL(12,0)) AS [Estimated Size for 366 Days (MB)]
FROM LogPeriod AS P
CROSS JOIN LogSize AS S;

-- 4) Largest items
WITH Extended AS
(
    -- Power BI and other large files keep their content here instead of in dbo.Catalog
    SELECT ItemId, SUM(DATALENGTH(Content)) AS Bytes
    FROM dbo.CatalogItemExtendedContent
    GROUP BY ItemId
)
SELECT TOP (@TopItems)
     C.[Name]                                                                       AS [Item Name]
    ,C.[Path]                                                                       AS [Item Path]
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
     END                                                                            AS [Item Type]
    ,CAST((ISNULL(DATALENGTH(C.Content), 0) + ISNULL(X.Bytes, 0)) / 1048576.0 AS DECIMAL(12,1)) AS [Stored Size (MB)]
    ,LOWER(U.UserName)                                                              AS [Modified By]
    ,CAST(C.ModifiedDate AS SMALLDATETIME)                                          AS [Modified Date]
FROM dbo.[Catalog]  AS C
LEFT JOIN Extended  AS X ON X.ItemId = C.ItemID
LEFT JOIN dbo.Users AS U ON U.UserID = C.ModifiedByID
ORDER BY [Stored Size (MB)] DESC;
