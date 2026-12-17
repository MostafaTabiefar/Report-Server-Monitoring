/* =============================================================================
   Subscriptions, Schedules and SQL Agent Jobs
   -----------------------------------------------------------------------------
   The Report Server starts every schedule through a SQL Agent job whose name is
   only a GUID. This query connects the three and answers:
     - Which job belongs to which report, and when does it run next?
     - Why did a subscription or refresh plan not run? ([Problem])
     - How do I run one again? ([Run Again Command])

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : db_datareader on that database and SELECT on the msdb tables
                 sysjobs, sysjobservers and sysjobschedules
   Note        : This query changes nothing. [Run Again Command] is only text: if
                 you run it, the server really refreshes the data again.
   ============================================================================= */

SELECT
     P.[Problem]
    ,C.[Name]                                               AS [Report Name]
    ,C.[Path]                                               AS [Report Path]
    ,S.[Description]                                        AS [Description]
    ,LOWER(U.UserName)                                      AS [Owner]
    ,S.EventType                                            AS [Event Type]
    ,S.LastStatus                                           AS [Last Status]
    ,CAST(S.LastRunTime AS SMALLDATETIME)                   AS [Last Run Time]
    ,CASE WHEN SC.EventType = 'SharedSchedule' THEN SC.[Name]
          WHEN SC.ScheduleID IS NOT NULL       THEN '(own schedule)' END AS [Schedule]
    ,CASE SC.RecurrenceType
        WHEN 1 THEN 'Once'
        WHEN 2 THEN CONCAT('Every ', SC.MinutesInterval, ' min')
        WHEN 3 THEN CONCAT('Every ', SC.DaysInterval, ' day(s)')
        WHEN 4 THEN 'Weekly'
        WHEN 5 THEN 'Monthly (day of month)'
        WHEN 6 THEN 'Monthly (week of month)'
     END                                                    AS [Recurrence]
    ,NJ.NextRun                                             AS [Next Run]
    ,J.[name]                                               AS [Agent Job Name]
    ,CASE JS.last_run_outcome
        WHEN 0 THEN 'Failed'
        WHEN 1 THEN 'Succeeded'
        WHEN 3 THEN 'Canceled'
        WHEN 5 THEN 'Unknown / not run yet'
     END                                                    AS [Agent Job Outcome]   -- 'Succeeded' only means that the event was queued
    ,CONCAT('EXEC ', QUOTENAME(DB_NAME()), '.dbo.AddEvent @EventType = N''', S.EventType
           ,''', @EventData = N''', S.SubscriptionID, ''';') AS [Run Again Command]
FROM dbo.Subscriptions           AS S
LEFT JOIN dbo.[Catalog]          AS C  ON C.ItemID          = S.Report_OID
LEFT JOIN dbo.Users              AS U  ON U.UserID          = S.OwnerID
LEFT JOIN dbo.ReportSchedule     AS RS ON RS.SubscriptionID = S.SubscriptionID
LEFT JOIN dbo.Schedule           AS SC ON SC.ScheduleID     = RS.ScheduleID
LEFT JOIN msdb.dbo.sysjobs       AS J  ON J.[name]          = CAST(SC.ScheduleID AS NVARCHAR(128))
LEFT JOIN msdb.dbo.sysjobservers AS JS ON JS.job_id         = J.job_id
OUTER APPLY (
    -- next_run_date (yyyymmdd) and next_run_time (hhmmss) are integers; date 0 = no next run
    SELECT MIN(DATETIMEFROMPARTS(X.next_run_date / 10000, X.next_run_date / 100 % 100, X.next_run_date % 100
                                ,X.next_run_time / 10000, X.next_run_time / 100 % 100, X.next_run_time % 100, 0)) AS NextRun
    FROM msdb.dbo.sysjobschedules AS X
    WHERE X.job_id = J.job_id
      AND X.next_run_date > 0
) AS NJ
CROSS APPLY (
    SELECT CASE
        WHEN S.InactiveFlags = 128                       THEN 'Disabled by a user'
        WHEN S.InactiveFlags & 1  = 1                    THEN 'Inactive: delivery extension was removed'
        WHEN S.InactiveFlags & 2  = 2                    THEN 'Inactive: shared data source was removed'
        WHEN S.InactiveFlags & 64 = 64                   THEN 'Inactive: caching is not enabled on the item'
        WHEN S.InactiveFlags & 28 > 0                    THEN 'Inactive: missing, invalid or unknown parameter'   -- 4 + 8 + 16
        WHEN S.InactiveFlags <> 0                        THEN CONCAT('Inactive (flags ', S.InactiveFlags, ')')
        WHEN SC.ScheduleID IS NULL                       THEN 'No schedule: never runs by itself'
        WHEN J.job_id IS NULL                            THEN 'SQL Agent job is missing'
        WHEN J.[enabled] = 0                             THEN 'SQL Agent job is disabled'
        WHEN JS.last_run_outcome = 0                     THEN 'SQL Agent job failed: see its job history'
        WHEN (S.LastStatus LIKE '%fail%' OR S.LastStatus LIKE '%error%')
         AND S.LastStatus NOT LIKE '%; 0 errors%'        THEN 'Last run failed'
        WHEN SC.EndDate < GETDATE()                      THEN 'Schedule has expired'
        WHEN NJ.NextRun IS NULL AND SC.RecurrenceType = 1 THEN 'One-time schedule: will not run again'
        WHEN NJ.NextRun IS NULL                          THEN 'No next run planned'
     END AS [Problem]                                    -- NULL = no problem found
) AS P
ORDER BY
     CASE WHEN P.[Problem] IS NULL THEN 2 WHEN P.[Problem] = 'Disabled by a user' THEN 1 ELSE 0 END
    ,P.[Problem]
    ,C.[Path];
