/* =============================================================================
   E-mail the Failed Jobs
   -----------------------------------------------------------------------------
   Builds one HTML e-mail with everything that failed in the last @HoursBack
   hours and sends it with Database Mail:
     - SQL Agent jobs, with the message of the step that failed
     - Scheduled refreshes of Power BI reports, with the real error
     - Other subscriptions and cache refresh plans
   A job that failed several times is one row. [Status Now] shows whether a later
   run succeeded. When nothing failed, no e-mail is sent.

   Why not only the SQL Agent jobs? A Report Server job just puts an event in the
   queue, so it reports success even when the report itself fails afterwards.

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : db_datareader on that database and SELECT on the msdb tables
                 sysjobs, sysjobhistory and sysjobservers. To send: a Database
                 Mail profile and the msdb role DatabaseMailUserRole
   How to use  : 1) Run it as it is. @SendMail = 0 only shows the result.
                 2) Set @Recipients (and @MailProfile), then @SendMail = 1.
                 3) To send it automatically, run create-email-job.sql. It creates
                    an hourly SQL Agent job with this query.
   Note        : Subscriptions keep only their last result and their start time. A
                 failure is missed if the next run succeeds before this query runs,
                 or if the report itself runs longer than @HoursBack.
   ============================================================================= */

SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @HoursBack    INT          = 24;
DECLARE @SendMail     BIT          = 0;                        -- 0 = preview only, 1 = send the e-mail
DECLARE @Recipients   VARCHAR(MAX) = 'dba-team@example.com';   -- Separate several addresses with ;
DECLARE @MailProfile  SYSNAME      = NULL;                     -- NULL = default Database Mail profile
DECLARE @AllAgentJobs BIT          = 1;                        -- 0 = only the jobs of this report server
DECLARE @MaxRows      INT          = 100;                      -- Maximum number of rows in the e-mail

IF @SendMail = 1 AND (@Recipients IS NULL OR @Recipients LIKE '%@example.com%')
    THROW 50000, 'Set @Recipients before you send the e-mail.', 1;

-- One extra minute, so that a job with the same interval misses nothing between two runs
DECLARE @From DATETIME = DATEADD(MINUTE, -60 * @HoursBack - 1, GETDATE());

DECLARE @Failed TABLE
(
     Source      NVARCHAR(60)
    ,JobName     NVARCHAR(1000)
    ,Failures    INT
    ,LastFailure DATETIME
    ,StatusNow   NVARCHAR(20)
    ,ErrorText   NVARCHAR(1000)
);

-- 1) SQL Agent jobs (step_id 0 = result of the whole job, run_status 0 = failed)
WITH FailedRuns AS
(
    SELECT
         H.job_id
        ,H.instance_id
        ,H.run_date
        ,H.run_time
        ,H.[message]
        ,R.EndTime
        ,COUNT(*)     OVER (PARTITION BY H.job_id)                             AS Failures
        ,ROW_NUMBER() OVER (PARTITION BY H.job_id ORDER BY H.instance_id DESC) AS RowNo
    FROM msdb.dbo.sysjobhistory AS H
    CROSS APPLY (
        -- run_date (yyyymmdd), run_time (hhmmss) and run_duration (hhmmss) are integers
        SELECT DATEADD(SECOND
                      ,H.run_duration / 10000 * 3600 + H.run_duration / 100 % 100 * 60 + H.run_duration % 100
                      ,DATETIMEFROMPARTS(H.run_date / 10000, H.run_date / 100 % 100, H.run_date % 100
                                        ,H.run_time / 10000, H.run_time / 100 % 100, H.run_time % 100, 0)) AS EndTime
    ) AS R
    WHERE H.step_id    = 0
      AND H.run_status = 0
      AND R.EndTime   >= @From
)
INSERT INTO @Failed (Source, JobName, Failures, LastFailure, StatusNow, ErrorText)
SELECT
     'SQL Agent job'
    ,CONCAT(J.[name]
           ,CASE WHEN RP.Reports > 0 THEN CONCAT(' = schedule of ', RP.FirstPath) END   -- Report Server jobs only have a GUID as name
           ,CASE WHEN RP.Reports > 1 THEN CONCAT(' and ', RP.Reports - 1, ' more') END)
    ,FR.Failures
    ,FR.EndTime
    ,CASE JS.last_run_outcome WHEN 0 THEN 'Still failing' WHEN 1 THEN 'Recovered' ELSE 'Unknown' END
    ,LEFT(CASE WHEN ST.step_id IS NULL THEN FR.[message]
               ELSE CONCAT('Step ', ST.step_id, ' (', ST.step_name, '): ', ST.[message]) END, 1000)
FROM FailedRuns                  AS FR
JOIN msdb.dbo.sysjobs            AS J  ON J.job_id  = FR.job_id
LEFT JOIN msdb.dbo.sysjobservers AS JS ON JS.job_id = FR.job_id AND JS.server_id = 0
OUTER APPLY (
    -- The last failed step of the same run
    SELECT TOP (1) X.step_id, X.step_name, X.[message]
    FROM msdb.dbo.sysjobhistory AS X
    WHERE X.job_id      = FR.job_id
      AND X.step_id     > 0
      AND X.run_status  = 0
      AND X.instance_id < FR.instance_id
      AND CAST(X.run_date AS BIGINT) * 1000000 + X.run_time >= CAST(FR.run_date AS BIGINT) * 1000000 + FR.run_time
    ORDER BY X.instance_id DESC
) AS ST
OUTER APPLY (
    SELECT COUNT(DISTINCT C.ItemID) AS Reports, MIN(C.[Path]) AS FirstPath
    FROM dbo.ReportSchedule AS RS
    JOIN dbo.[Catalog]      AS C ON C.ItemID = RS.ReportID
    WHERE RS.ScheduleID = TRY_CAST(J.[name] AS UNIQUEIDENTIFIER)
) AS RP
WHERE FR.RowNo = 1
  AND (@AllAgentJobs = 1
       OR EXISTS (SELECT 1 FROM dbo.Schedule AS S WHERE S.ScheduleID = TRY_CAST(J.[name] AS UNIQUEIDENTIFIER)));

-- 2) Scheduled refreshes of Power BI reports (Status 0 = succeeded, 1 = running, 2 = failed)
WITH FailedRefreshes AS
(
    SELECT
         H.SubscriptionID
        ,H.EndTime
        ,H.[Message]
        ,H.Details
        ,COUNT(*)     OVER (PARTITION BY H.SubscriptionID)                         AS Failures
        ,ROW_NUMBER() OVER (PARTITION BY H.SubscriptionID ORDER BY H.EndTime DESC) AS RowNo
    FROM dbo.SubscriptionHistory AS H
    WHERE H.[Status] = 2
      AND H.EndTime >= @From
)
INSERT INTO @Failed (Source, JobName, Failures, LastFailure, StatusNow, ErrorText)
SELECT
     'Scheduled refresh'
    ,CONCAT(ISNULL(C.[Path], '(deleted report)'), ' - ' + NULLIF(S.[Description], ''))
    ,FR.Failures
    ,FR.EndTime
    ,CASE LR.[Status] WHEN 0 THEN 'Recovered' ELSE 'Still failing' END
    ,LEFT(CASE WHEN P.StartPos > 11
               THEN SUBSTRING(FR.Details, P.StartPos, ISNULL(NULLIF(CHARINDEX('","CallStack"', FR.Details, P.StartPos), 0) - P.StartPos, 1000))
               ELSE FR.[Message] END, 1000)
FROM FailedRefreshes        AS FR
LEFT JOIN dbo.Subscriptions AS S ON S.SubscriptionID = FR.SubscriptionID
LEFT JOIN dbo.[Catalog]     AS C ON C.ItemID         = S.Report_OID
-- [Message] is often only 'Data refresh failed'. The real error is in the JSON of Details, which can be cut off
-- at 4000 characters, so it is read as text
CROSS APPLY (SELECT CHARINDEX('"Message":"', FR.Details) + 11 AS StartPos) AS P
OUTER APPLY (
    SELECT TOP (1) X.[Status]
    FROM dbo.SubscriptionHistory AS X
    WHERE X.SubscriptionID = FR.SubscriptionID
      AND X.[Status] IN (0, 2)
    ORDER BY X.EndTime DESC
) AS LR
WHERE FR.RowNo = 1;

-- 3) Other subscriptions and cache refresh plans
INSERT INTO @Failed (Source, JobName, Failures, LastFailure, StatusNow, ErrorText)
SELECT
     CASE S.EventType
        WHEN 'TimedSubscription' THEN 'Subscription'
        WHEN 'RefreshCache'      THEN 'Cache refresh plan'
        ELSE S.EventType
     END
    ,CONCAT(ISNULL(C.[Path], '(deleted report)'), ' - ' + NULLIF(S.[Description], ''))
    ,1
    ,S.LastRunTime
    ,'Still failing'
    ,LEFT(S.LastStatus, 1000)
FROM dbo.Subscriptions  AS S
LEFT JOIN dbo.[Catalog] AS C ON C.ItemID = S.Report_OID
WHERE S.LastRunTime >= @From
  AND S.EventType <> 'DataModelRefresh'                       -- Already in part 2
  AND (S.LastStatus LIKE '%fail%' OR S.LastStatus LIKE '%error%')
  AND S.LastStatus NOT LIKE '%; 0 errors%';

DECLARE @Total INT = (SELECT COUNT(*) FROM @Failed);
DECLARE @Still INT = (SELECT COUNT(*) FROM @Failed WHERE StatusNow = 'Still failing');

-- FOR XML also escapes <, > and & in the error texts
DECLARE @Rows NVARCHAR(MAX) =
(
    SELECT TOP (@MaxRows)
         CASE F.StatusNow WHEN 'Still failing' THEN '#FDE7E9' ELSE '#FFFFFF' END AS [@bgcolor]
        ,F.StatusNow                              AS [td], ''
        ,F.Source                                 AS [td], ''
        ,F.JobName                                AS [td], ''
        ,F.Failures                               AS [td], ''
        ,CONVERT(NCHAR(16), F.LastFailure, 120)   AS [td], ''
        ,ISNULL(F.ErrorText, '')                  AS [td]
    FROM @Failed AS F
    ORDER BY CASE F.StatusNow WHEN 'Still failing' THEN 0 ELSE 1 END, F.LastFailure DESC
    FOR XML PATH('tr')
);

DECLARE @Subject NVARCHAR(255) = CONCAT('[', @@SERVERNAME, '] ', @Total, ' failed job(s), ', @Still, ' still failing');
DECLARE @Body    NVARCHAR(MAX) = CONCAT(
     CAST('' AS NVARCHAR(MAX))
    ,'<html><body style="font-family:Segoe UI,Arial,sans-serif;font-size:13px">'
    ,'<p>Failed jobs on <b>', @@SERVERNAME, '</b> (', DB_NAME(), ') since ', CONVERT(CHAR(16), @From, 120), '.</p>'
    ,'<table border="1" cellpadding="5" cellspacing="0" style="border-collapse:collapse;font-size:12px">'
    ,'<tr bgcolor="#D9E2EC"><th>Status Now</th><th>Type</th><th>Job</th><th>Failures</th><th>Last Failure</th><th>Error</th></tr>'
    ,@Rows
    ,'</table>'
    ,CASE WHEN @Total > @MaxRows THEN CONCAT('<p>Only the first ', @MaxRows, ' of ', @Total, ' rows are shown.</p>') END
    ,'</body></html>');

IF @SendMail = 0
BEGIN
    -- Preview: the rows, and the e-mail that would be sent
    SELECT
         StatusNow                          AS [Status Now]
        ,Source                             AS [Type]
        ,JobName                            AS [Job]
        ,Failures                           AS [Failures]
        ,CAST(LastFailure AS SMALLDATETIME) AS [Last Failure]
        ,ErrorText                          AS [Error]
    FROM @Failed
    ORDER BY CASE StatusNow WHEN 'Still failing' THEN 0 ELSE 1 END, LastFailure DESC;

    SELECT @Subject AS [Mail Subject], @Body AS [Mail Body (HTML)] WHERE @Total > 0;
END
ELSE IF @Total > 0
    -- The e-mail is only queued here. To see whether it was delivered: SELECT * FROM msdb.dbo.sysmail_faileditems
    EXEC msdb.dbo.sp_send_dbmail
         @profile_name = @MailProfile
        ,@recipients   = @Recipients
        ,@subject      = @Subject
        ,@body         = @Body
        ,@body_format  = 'HTML';
ELSE
    PRINT 'Nothing failed. No e-mail was sent.';
