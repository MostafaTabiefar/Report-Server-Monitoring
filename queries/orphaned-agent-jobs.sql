/* =============================================================================
   Orphaned Report Server Jobs in SQL Agent
   -----------------------------------------------------------------------------
   Lists SQL Agent jobs that were created by the Report Server but no longer
   belong to a schedule, for example after a catalog restore, a migration or a
   failed delete. They keep firing events that nobody needs and fill the job
   history.

   Two cases are reported:
     - The job calls this catalog, but the schedule does not exist any more
     - The job calls a catalog database that does not exist on this instance

   Run against : the Report Server catalog database (default: ReportServer /
                 PBIReportServer)
   Requires    : db_datareader on that database and SELECT on the msdb tables
                 sysjobs, sysjobsteps and sysjobservers
   Note        : This query changes nothing. [Delete Command] is only text: check
                 the job first, and script it out so that you can restore it.
                 If two report servers share this SQL Server instance, run the
                 query once in each catalog database.
   ============================================================================= */

WITH ReportServerJobs AS
(
    SELECT
         J.job_id
        ,J.[name]
        ,J.[enabled]
        ,J.date_created
        ,ST.command
        -- Catalog name from: exec [ReportServer].dbo.AddEvent @EventType='...', @EventData='...'
        ,SUBSTRING(ST.command
                  ,CHARINDEX('[', ST.command) + 1
                  ,ABS(CHARINDEX('].dbo.AddEvent', ST.command) - CHARINDEX('[', ST.command) - 1)) AS CatalogName
    FROM msdb.dbo.sysjobs     AS J
    JOIN msdb.dbo.sysjobsteps AS ST ON ST.job_id = J.job_id
    WHERE ST.command LIKE '%![%!].dbo.AddEvent%' ESCAPE '!'
      AND TRY_CAST(J.[name] AS UNIQUEIDENTIFIER) IS NOT NULL       -- Report Server jobs are named after the schedule GUID
)
SELECT
     CASE WHEN DB_ID(RJ.CatalogName) IS NULL
          THEN 'Catalog database does not exist'
          ELSE 'Schedule does not exist' END                        AS [Problem]
    ,RJ.CatalogName                                                 AS [Catalog Database]
    ,RJ.[name]                                                      AS [Agent Job Name]
    ,CASE RJ.[enabled] WHEN 1 THEN 'Yes' ELSE 'No' END              AS [Enabled]
    ,CAST(RJ.date_created AS SMALLDATETIME)                         AS [Created]
    ,CASE WHEN JS.last_run_date > 0
          THEN DATETIMEFROMPARTS(JS.last_run_date / 10000, JS.last_run_date / 100 % 100, JS.last_run_date % 100
                                ,JS.last_run_time / 10000, JS.last_run_time / 100 % 100, JS.last_run_time % 100, 0)
     END                                                            AS [Last Run]
    ,RJ.command                                                     AS [Job Command]
    ,CONCAT('EXEC msdb.dbo.sp_delete_job @job_name = N''', RJ.[name], ''';') AS [Delete Command]
FROM ReportServerJobs            AS RJ
LEFT JOIN msdb.dbo.sysjobservers AS JS ON JS.job_id    = RJ.job_id
LEFT JOIN dbo.Schedule           AS S  ON S.ScheduleID = TRY_CAST(RJ.[name] AS UNIQUEIDENTIFIER)
WHERE DB_ID(RJ.CatalogName) IS NULL
   OR (DB_ID(RJ.CatalogName) = DB_ID() AND S.ScheduleID IS NULL)
ORDER BY RJ.[enabled] DESC, [Last Run] DESC;
