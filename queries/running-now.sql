/* =============================================================================
   Running Now: active work and the waiting queue
   -----------------------------------------------------------------------------
   Use it when the server is slow or subscriptions do not arrive. Returns two
   result sets:
     1) Scheduled refreshes in progress and how close they are to the timeout
     2) Events and notifications waiting to be processed (the schedule queue)

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : read access (db_datareader) on that database
   Note        : Dashboards that users have open and their queries are not listed
                 here. The server logs them only when they finish.
   ============================================================================= */

-- 1) Scheduled refreshes in progress
DECLARE @TimeoutMinutes INT = ISNULL((
    SELECT TRY_CAST(CAST([Value] AS NVARCHAR(20)) AS INT)
    FROM dbo.ConfigurationInfo
    WHERE [Name] = 'ScheduleRefreshTimeoutMinutes'), 120);

SELECT
     C.[Name]                                                           AS [Report Name]
    ,C.[Path]                                                           AS [Report Path]
    ,LOWER(U.UserName)                                                  AS [Owner]
    ,H.StartTime                                                        AS [Started At]
    ,DATEDIFF(MINUTE, H.StartTime, GETDATE())                           AS [Running (min)]
    ,@TimeoutMinutes                                                    AS [Timeout (min)]
    ,CASE WHEN DATEDIFF(MINUTE, H.StartTime, GETDATE()) > @TimeoutMinutes
          THEN 'Over the timeout: probably stuck or left behind by a restart'
          ELSE 'Running' END                                            AS [Comment]
    ,H.[Message]                                                        AS [Message]
FROM dbo.SubscriptionHistory AS H
LEFT JOIN dbo.Subscriptions  AS S ON S.SubscriptionID = H.SubscriptionID
LEFT JOIN dbo.[Catalog]      AS C ON C.ItemID         = S.Report_OID
LEFT JOIN dbo.Users          AS U ON U.UserID         = S.OwnerID
WHERE H.EndTime IS NULL
ORDER BY H.StartTime;

-- 2) Waiting queue. Rows that stay in 'Waiting' for a long time mean that the Report
--    Server service is down, overloaded or does not handle this event type.
SELECT
     Q.[Queue]
    ,Q.[Type]
    ,Q.[State]
    ,COUNT(*)                                       AS [Items]
    ,MIN(Q.EnteredAt)                               AS [Oldest]
    ,DATEDIFF(MINUTE, MIN(Q.EnteredAt), GETDATE())  AS [Oldest Age (min)]
FROM (
    SELECT
         'Event'                                                             AS [Queue]
        ,EventType                                                           AS [Type]
        ,CASE WHEN ProcessStart IS NULL THEN 'Waiting' ELSE 'Processing' END AS [State]
        ,TimeEntered                                                         AS EnteredAt
    FROM dbo.[Event]
    UNION ALL
    SELECT
         'Notification'                                                      -- Report that has to be delivered
        ,DeliveryExtension
        ,CASE WHEN ProcessStart IS NULL THEN 'Waiting' ELSE 'Processing' END
        ,NotificationEntered
    FROM dbo.Notifications
) AS Q
GROUP BY Q.[Queue], Q.[Type], Q.[State]
ORDER BY [Oldest];
