/* =============================================================================
   Subscription & Scheduled Refresh Monitoring
   -----------------------------------------------------------------------------
   Returns one row per subscription / scheduled refresh plan with its owner,
   target report, last status, last run time, average run duration and the
   size of the report it belongs to.

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   Applies to  : Power BI Report Server (uses dbo.SubscriptionHistory)
   Feeds page  : "Schedule Refresh Monitoring"
   ============================================================================= */

SELECT
     S.SubscriptionID                                       AS [Subscription ID]
    ,LOWER(U.UserName)                                      AS [Created By]          -- Owner of the subscription
    ,S.ModifiedDate                                         AS [Modified Date]       -- Last time the subscription was changed
    ,C.[Name]                                               AS [Report Name]
    ,C.[Path]                                               AS [Report Path]
    ,S.EventType                                            AS [Event Type]          -- e.g. TimedSubscription, DataModelRefresh
    ,S.LastStatus                                           AS [Last Status]         -- Text of the last run result (success or error message)
    ,CAST(S.LastRunTime AS SMALLDATETIME)                   AS [Last Run Time]
    ,ISNULL(H.AvgDurationSeconds, 0)                        AS [Avg Duration (sec)]  -- 0 when no history is available
    ,CAST(C.ContentSize / 1024.0 / 1024.0 AS DECIMAL(10,2)) AS [Report Size (MB)]
FROM dbo.Subscriptions          AS S
LEFT JOIN dbo.[Catalog]         AS C ON C.ItemID = S.Report_OID
LEFT JOIN dbo.Users             AS U ON U.UserID = S.OwnerID
LEFT JOIN (
    -- Average duration of every finished run, per subscription
    SELECT
         SubscriptionID
        ,AVG(DATEDIFF(SECOND, StartTime, EndTime)) AS AvgDurationSeconds
    FROM dbo.SubscriptionHistory
    WHERE EndTime IS NOT NULL
    GROUP BY SubscriptionID
) AS H ON H.SubscriptionID = S.SubscriptionID
ORDER BY S.LastRunTime DESC;
