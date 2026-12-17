/* =============================================================================
   Permission Audit
   -----------------------------------------------------------------------------
   Lists the role assignments a DBA should review:
     - Server-level roles (System Administrator, System User)
     - Access for very large groups: Everyone, Authenticated Users, all domain users
     - Every role other than Browser: Content Manager, Publisher, Report Builder,
       My Reports and custom roles
   Browser access for normal users and groups is left out; see user-access.sql
   for the complete list.

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   Note        : An item without its own security inherits it from its folder. Such
                 items are not listed one by one but counted in [Items Covered].
   ============================================================================= */

WITH Assignments AS
(
    SELECT
         PU.PolicyID
        ,P.PolicyFlag                                                           -- 1 = server-level policy
        ,R.RoleName
        ,U.UserName
        ,CASE
            WHEN U.[Sid] IN (0x010100000000000100000000                         -- Everyone
                            ,0x01010000000000050B000000                         -- Authenticated Users
                            ,0x01020000000000052000000021020000)                -- BUILTIN\Users
              OR (DATALENGTH(U.[Sid]) = 28
                  AND SUBSTRING(U.[Sid], 25, 4) = 0x01020000)                   -- Domain Users (RID 513)
            THEN 1 ELSE 0
         END AS IsLargeGroup
    FROM dbo.PolicyUserRole AS PU
    JOIN dbo.Policies       AS P ON P.PolicyID = PU.PolicyID
    JOIN dbo.Roles          AS R ON R.RoleID   = PU.RoleID
    JOIN dbo.Users          AS U ON U.UserID   = PU.UserID
),
Covered AS
(
    -- All items that use the same security policy
    SELECT PolicyID, COUNT(*) AS Items
    FROM dbo.[Catalog]
    GROUP BY PolicyID
)
SELECT
     CASE
        WHEN A.PolicyFlag = 1                               THEN '1 - Server-level role'
        WHEN A.IsLargeGroup = 1 AND A.RoleName <> 'Browser' THEN '2 - Large group with more than Browser'
        WHEN A.IsLargeGroup = 1                             THEN '3 - Open to a large group'
        ELSE                                                     '4 - More than Browser'
     END                                                    AS [Finding]
    ,A.UserName                                             AS [User or Group]
    ,A.RoleName                                             AS [Role]
    ,CASE WHEN A.PolicyFlag = 1 THEN '(server)'
          WHEN C.[Path] = ''    THEN '/ (Home)'
          ELSE C.[Path] END                                 AS [Path]
    ,CASE WHEN A.PolicyFlag = 1 THEN 'Server' ELSE
     CASE C.[Type]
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
     END END                                                AS [Item Type]
    ,CV.Items                                               AS [Items Covered]
FROM Assignments        AS A
LEFT JOIN dbo.[Catalog] AS C  ON C.PolicyID   = A.PolicyID
                             AND C.PolicyRoot = 1                 -- The item on which the security was set
LEFT JOIN Covered       AS CV ON CV.PolicyID  = A.PolicyID
WHERE A.PolicyFlag   = 1
   OR A.IsLargeGroup = 1
   OR A.RoleName    <> 'Browser'
ORDER BY [Finding], [Items Covered] DESC, [User or Group];
