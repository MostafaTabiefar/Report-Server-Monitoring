/* =============================================================================
   Create the SQL Agent Job that E-mails the Failed Jobs
   -----------------------------------------------------------------------------
   Creates one SQL Agent job that runs email-failed-jobs.sql every @EveryHours
   hours and sends one e-mail when something has failed. When nothing failed, no
   e-mail is sent.

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer).
                 The job reads the database in which you run this script
   Requires    : sysadmin (recommended), or SQLAgentUserRole in msdb for a job you
                 own yourself. The owner of the job needs the permissions listed in
                 email-failed-jobs.sql, and SQL Server Agent must be running
   How to use  : 1) Run email-failed-jobs.sql first and check the preview.
                 2) Set @Recipients (and @MailProfile) below and run this script.
                 3) Test it: EXEC msdb.dbo.sp_start_job @job_name = N'<job name>';
                    It only sends an e-mail if something failed in the last hours.
   To remove it: EXEC msdb.dbo.sp_delete_job @job_name = N'<job name>';
   Note        : This script changes the server: it creates a job. It stops with an
                 error if the job already exists. The job holds a copy of
                 email-failed-jobs.sql, so after a change in that query, delete the
                 job and run the new version of this script.
   ============================================================================= */

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Recipients   VARCHAR(MAX) = 'dba-team@example.com';   -- Separate several addresses with ;
DECLARE @MailProfile  SYSNAME      = NULL;                     -- NULL = default Database Mail profile
DECLARE @EveryHours   INT          = 1;                        -- 1, 2, 3, 4, 6, 8, 12 or 24
DECLARE @AllAgentJobs BIT          = 1;                        -- 0 = only the jobs of this report server
DECLARE @JobOwner     SYSNAME      = NULL;                     -- NULL = you. A job stops working when the login of its owner is removed
DECLARE @JobName      SYSNAME      = CONCAT(N'DBA - E-mail failed jobs (', DB_NAME(), N')');

-- 1) Checks
IF OBJECT_ID('dbo.ReportSchedule') IS NULL OR OBJECT_ID('dbo.Subscriptions') IS NULL
    THROW 50000, 'This is not a Report Server catalog database. Connect to it first.', 1;
IF NULLIF(@Recipients, '') IS NULL OR @Recipients LIKE '%@example.com%'
    THROW 50000, 'Set @Recipients first.', 1;
IF @EveryHours IS NULL OR @EveryHours NOT IN (1, 2, 3, 4, 6, 8, 12, 24)
    THROW 50000, '@EveryHours must be 1, 2, 3, 4, 6, 8, 12 or 24.', 1;
IF @MailProfile IS NOT NULL AND NOT EXISTS (SELECT 1 FROM msdb.dbo.sysmail_profile WHERE [name] = @MailProfile)
    THROW 50000, 'The Database Mail profile in @MailProfile does not exist.', 1;
IF @MailProfile IS NULL AND NOT EXISTS (SELECT 1 FROM msdb.dbo.sysmail_principalprofile WHERE is_default = 1)
    THROW 50000, 'There is no default Database Mail profile. Set @MailProfile.', 1;
IF EXISTS (SELECT 1 FROM msdb.dbo.sysjobs WHERE [name] = @JobName)
    THROW 50000, 'A job with this name already exists. Delete it first, or change @JobName.', 1;

-- 2) The job step: email-failed-jobs.sql with @SendMail = 1. The settings above replace the <<...>> marks
DECLARE @Command NVARCHAR(MAX) = N'
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @HoursBack    INT          = <<EveryHours>>;
DECLARE @SendMail     BIT          = 1;                        -- 0 = preview only, 1 = send the e-mail
DECLARE @Recipients   VARCHAR(MAX) = ''<<Recipients>>'';   -- Separate several addresses with ;
DECLARE @MailProfile  SYSNAME      = <<MailProfile>>;                     -- NULL = default Database Mail profile
DECLARE @AllAgentJobs BIT          = <<AllAgentJobs>>;                        -- 0 = only the jobs of this report server
DECLARE @MaxRows      INT          = 100;                      -- Maximum number of rows in the e-mail

IF @SendMail = 1 AND (@Recipients IS NULL OR @Recipients LIKE ''%@example.com%'')
    THROW 50000, ''Set @Recipients before you send the e-mail.'', 1;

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
     ''SQL Agent job''
    ,CONCAT(J.[name]
           ,CASE WHEN RP.Reports > 0 THEN CONCAT('' = schedule of '', RP.FirstPath) END   -- Report Server jobs only have a GUID as name
           ,CASE WHEN RP.Reports > 1 THEN CONCAT('' and '', RP.Reports - 1, '' more'') END)
    ,FR.Failures
    ,FR.EndTime
    ,CASE JS.last_run_outcome WHEN 0 THEN ''Still failing'' WHEN 1 THEN ''Recovered'' ELSE ''Unknown'' END
    ,LEFT(CASE WHEN ST.step_id IS NULL THEN FR.[message]
               ELSE CONCAT(''Step '', ST.step_id, '' ('', ST.step_name, ''): '', ST.[message]) END, 1000)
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
     ''Scheduled refresh''
    ,CONCAT(ISNULL(C.[Path], ''(deleted report)''), '' - '' + NULLIF(S.[Description], ''''))
    ,FR.Failures
    ,FR.EndTime
    ,CASE LR.[Status] WHEN 0 THEN ''Recovered'' ELSE ''Still failing'' END
    ,LEFT(CASE WHEN P.StartPos > 11
               THEN SUBSTRING(FR.Details, P.StartPos, ISNULL(NULLIF(CHARINDEX(''","CallStack"'', FR.Details, P.StartPos), 0) - P.StartPos, 1000))
               ELSE FR.[Message] END, 1000)
FROM FailedRefreshes        AS FR
LEFT JOIN dbo.Subscriptions AS S ON S.SubscriptionID = FR.SubscriptionID
LEFT JOIN dbo.[Catalog]     AS C ON C.ItemID         = S.Report_OID
-- [Message] is often only ''Data refresh failed''. The real error is in the JSON of Details, which can be cut off
-- at 4000 characters, so it is read as text
CROSS APPLY (SELECT CHARINDEX(''"Message":"'', FR.Details) + 11 AS StartPos) AS P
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
        WHEN ''TimedSubscription'' THEN ''Subscription''
        WHEN ''RefreshCache''      THEN ''Cache refresh plan''
        ELSE S.EventType
     END
    ,CONCAT(ISNULL(C.[Path], ''(deleted report)''), '' - '' + NULLIF(S.[Description], ''''))
    ,1
    ,S.LastRunTime
    ,''Still failing''
    ,LEFT(S.LastStatus, 1000)
FROM dbo.Subscriptions  AS S
LEFT JOIN dbo.[Catalog] AS C ON C.ItemID = S.Report_OID
WHERE S.LastRunTime >= @From
  AND S.EventType <> ''DataModelRefresh''                       -- Already in part 2
  AND (S.LastStatus LIKE ''%fail%'' OR S.LastStatus LIKE ''%error%'')
  AND S.LastStatus NOT LIKE ''%; 0 errors%'';

DECLARE @Total INT = (SELECT COUNT(*) FROM @Failed);
DECLARE @Still INT = (SELECT COUNT(*) FROM @Failed WHERE StatusNow = ''Still failing'');

-- FOR XML also escapes <, > and & in the error texts
DECLARE @Rows NVARCHAR(MAX) =
(
    SELECT TOP (@MaxRows)
         CASE F.StatusNow WHEN ''Still failing'' THEN ''#FDE7E9'' ELSE ''#FFFFFF'' END AS [@bgcolor]
        ,F.StatusNow                              AS [td], ''''
        ,F.Source                                 AS [td], ''''
        ,F.JobName                                AS [td], ''''
        ,F.Failures                               AS [td], ''''
        ,CONVERT(NCHAR(16), F.LastFailure, 120)   AS [td], ''''
        ,ISNULL(F.ErrorText, '''')                  AS [td]
    FROM @Failed AS F
    ORDER BY CASE F.StatusNow WHEN ''Still failing'' THEN 0 ELSE 1 END, F.LastFailure DESC
    FOR XML PATH(''tr'')
);

DECLARE @Subject NVARCHAR(255) = CONCAT(''['', @@SERVERNAME, ''] '', @Total, '' failed job(s), '', @Still, '' still failing'');
DECLARE @Body    NVARCHAR(MAX) = CONCAT(
     CAST('''' AS NVARCHAR(MAX))
    ,''<html><body style="font-family:Segoe UI,Arial,sans-serif;font-size:13px">''
    ,''<p>Failed jobs on <b>'', @@SERVERNAME, ''</b> ('', DB_NAME(), '') since '', CONVERT(CHAR(16), @From, 120), ''.</p>''
    ,''<table border="1" cellpadding="5" cellspacing="0" style="border-collapse:collapse;font-size:12px">''
    ,''<tr bgcolor="#D9E2EC"><th>Status Now</th><th>Type</th><th>Job</th><th>Failures</th><th>Last Failure</th><th>Error</th></tr>''
    ,@Rows
    ,''</table>''
    ,CASE WHEN @Total > @MaxRows THEN CONCAT(''<p>Only the first '', @MaxRows, '' of '', @Total, '' rows are shown.</p>'') END
    ,''</body></html>'');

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
    ORDER BY CASE StatusNow WHEN ''Still failing'' THEN 0 ELSE 1 END, LastFailure DESC;

    SELECT @Subject AS [Mail Subject], @Body AS [Mail Body (HTML)] WHERE @Total > 0;
END
ELSE IF @Total > 0
    -- The e-mail is only queued here. To see whether it was delivered: SELECT * FROM msdb.dbo.sysmail_faileditems
    EXEC msdb.dbo.sp_send_dbmail
         @profile_name = @MailProfile
        ,@recipients   = @Recipients
        ,@subject      = @Subject
        ,@body         = @Body
        ,@body_format  = ''HTML'';
ELSE
    PRINT ''Nothing failed. No e-mail was sent.'';';

SET @Command = REPLACE(@Command, N'<<EveryHours>>',   CAST(@EveryHours AS NVARCHAR(10)));
SET @Command = REPLACE(@Command, N'<<AllAgentJobs>>', CAST(@AllAgentJobs AS NVARCHAR(1)));
SET @Command = REPLACE(@Command, N'<<MailProfile>>',  ISNULL(N'N''' + REPLACE(@MailProfile, '''', '''''') + N'''', N'NULL'));
SET @Command = REPLACE(@Command, N'<<Recipients>>',   REPLACE(@Recipients, '''', ''''''));

-- 3) Create the job. If one step fails, nothing is created
DECLARE @Database     SYSNAME = DB_NAME();
DECLARE @Owner        SYSNAME = ISNULL(@JobOwner, SUSER_SNAME());
DECLARE @FreqType     INT     = CASE WHEN @EveryHours = 24 THEN 1 ELSE 8 END;    -- 1 = once a day at the start time, 8 = every n hours
DECLARE @FreqInterval INT     = CASE WHEN @EveryHours = 24 THEN 0 ELSE @EveryHours END;
DECLARE @JobId        UNIQUEIDENTIFIER;

BEGIN TRY
    BEGIN TRANSACTION;

    EXEC msdb.dbo.sp_add_job
         @job_name         = @JobName
        ,@description      = N'Sends one e-mail with the SQL Agent jobs, subscriptions and refreshes that failed. Source: email-failed-jobs.sql'
        ,@owner_login_name = @Owner
        ,@job_id           = @JobId OUTPUT;

    EXEC msdb.dbo.sp_add_jobstep
         @job_id        = @JobId
        ,@step_name     = N'Send e-mail'
        ,@subsystem     = N'TSQL'
        ,@database_name = @Database
        ,@command       = @Command;

    EXEC msdb.dbo.sp_add_jobschedule
         @job_id               = @JobId
        ,@name                 = N'E-mail failed jobs'
        ,@freq_type            = 4                  -- Daily
        ,@freq_interval        = 1                  -- Every day
        ,@freq_subday_type     = @FreqType
        ,@freq_subday_interval = @FreqInterval
        ,@active_start_time    = 000500;            -- hhmmss: 5 minutes past the hour, after most jobs of the full hour have started

    EXEC msdb.dbo.sp_add_jobserver @job_id = @JobId, @server_name = N'(local)';

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

-- 4) Result
SELECT
     J.[name]                                                             AS [Job Name]
    ,CASE J.[enabled] WHEN 1 THEN 'Yes' ELSE 'No' END                     AS [Enabled]
    ,SUSER_SNAME(J.owner_sid)                                             AS [Owner]
    ,CASE WHEN @EveryHours = 24 THEN 'Every day at 00:05'
          ELSE CONCAT('Every ', @EveryHours, ' hour(s), 5 minutes past the hour') END AS [Schedule]
    ,@Recipients                                                          AS [Recipients]
    ,CONCAT('EXEC msdb.dbo.sp_start_job @job_name = N''', REPLACE(J.[name], '''', ''''''), ''';') AS [Test Command]
FROM msdb.dbo.sysjobs AS J
WHERE J.job_id = @JobId;
