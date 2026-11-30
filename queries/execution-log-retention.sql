/* =============================================================================
   Execution Log Retention (ExecutionLogDaysKept)
   -----------------------------------------------------------------------------
   The dashboard can only show history that the Report Server still keeps in
   its execution log (default: 60 days). See docs/execution-log-retention.md
   before changing this value.

   Run against : the Report Server catalog database
   Requires    : write access on dbo.ConfigurationInfo (step 2 only)
   ============================================================================= */

-- 1) Check the current value
SELECT [Name], [Value]
FROM dbo.ConfigurationInfo
WHERE [Name] = 'ExecutionLogDaysKept';

-- 2) Change it (recommended for this dashboard: 366 days = one full year)
--     0  = do not keep execution log entries
--    -1  = keep them forever (not recommended)
UPDATE dbo.ConfigurationInfo
SET [Value] = '366'
WHERE [Name] = 'ExecutionLogDaysKept';
