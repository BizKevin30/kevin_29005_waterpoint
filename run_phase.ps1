# =====================================================================
# Student : Kevin Bizimana | ID 29005 | Group tue
# Project : Rwanda Community Water Point Functionality and Maintenance Tracking System
# PDB     : tue_29005_kevin_waterpoint_db
# File    : run_phase.ps1
# Purpose : Helper that runs SQL scripts in the documented order with
#           SQL*Plus and saves each script's output in screenshots/.
# Usage   : .\run_phase.ps1 -Password <your_password> -Scripts database/ddl/01_create_tables.sql, ...
#           .\run_phase.ps1 -Password <your_password> -Phase 4     (runs the whole phase: 4, 5, 6 or 7)
#           Phase 6 also needs -LabPassword <password for the demo users wp_officer, wp_app ...>;
#           it is passed to SQL*Plus as DEFINE lab_pwd and never written to a file.
#           Phase 3 (PDB, user, tablespaces, ARCHIVELOG) runs as SYSDBA: see README "How to run".
# =====================================================================
param(
  [Parameter(Mandatory = $true)][string]$Password,
  [string[]]$Scripts,
  [int]$Phase = 0,
  [string]$Connect = "localhost:1521/tue_29005_kevin_waterpoint_db",
  [string]$LabPassword = ""
)
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot
$conn = "kevin_admin/$Password@$Connect"

$phases = @{
  4 = @('database/ddl/01_create_tables.sql','database/ddl/02_constraints.sql','database/ddl/03_indexes.sql',
        'database/ddl/04_views.sql','database/dml/05_staging_load.sql','SQLLDR',
        'database/dml/06_clean.sql','database/dml/07_load_tables.sql',
        'database/tests/08_constraint_tests.sql','database/tests/09_cascade_tests.sql','database/tests/10_validation.sql',
        'queries/phase4_test_queries.sql','queries/trace_one_record.sql')
  5 = @('plsql/functions/01_fn_get_param.sql','plsql/functions/02_fn_priority_score.sql','plsql/functions/03_fn_downtime_days.sql',
        'plsql/functions/04_fn_functionality_rate.sql','plsql/functions/05_fn_sla_due_date.sql','plsql/functions/06_fn_is_valid_wp_code.sql',
        'plsql/procedures/07_prc_register_technician.sql','plsql/procedures/08_prc_restock_part.sql',
        'plsql/procedures/09_prc_escalate_overdue_tickets.sql',
        'plsql/packages/10_pkg_waterpoint_maint_spec.sql','plsql/packages/11_pkg_waterpoint_maint_body.sql',
        'tests/phase5_00_test_setup.sql','tests/phase5_01_function_tests.sql','tests/phase5_02_procedure_tests.sql',
        'plsql/analytics/01_rank_districts_by_downtime.sql','plsql/analytics/02_monthly_trend_lag.sql',
        'plsql/analytics/03_running_total_people_restored.sql','plsql/analytics/04_technician_ranking_by_district.sql',
        'plsql/analytics/05_top_open_ticket_per_district.sql')
  6 = @('plsql/triggers/01_holidays_audit_tables.sql','plsql/triggers/02_fn_check_restriction.sql','plsql/triggers/03_pkg_restriction.sql',
        'plsql/triggers/04_simple_restriction_triggers.sql','plsql/triggers/05_compound_trigger_maint_ticket.sql',
        'plsql/triggers/06_prc_search_water_points.sql','plsql/triggers/07_security_roles_users.sql',
        'tests/phase6_01_rule_tests.sql','tests/phase6_02_access_and_injection_tests.sql',
        'trace/trace_transactions.sql','queries/audit_log_queries.sql')
  7 = @('innovation/scheduler_job.sql')
}
if ($Phase -gt 0) { $Scripts = $phases[$Phase] }

foreach ($s in $Scripts) {
  if ($s -eq 'SQLLDR') {
    sqlldr $conn control=database/dml/wpdx_staging.ctl log=screenshots/phase4_sqlldr_log.txt silent=header,feedback | Out-Null
    Write-Host "== SQL*Loader:" ((Select-String -Path screenshots/phase4_sqlldr_log.txt -Pattern 'successfully loaded' | Select-Object -First 1).Line)
    continue
  }
  $name = [IO.Path]::GetFileNameWithoutExtension($s)
  $out  = "screenshots/output_$name.txt"
  $define = if ($LabPassword) { "DEFINE lab_pwd = $LabPassword`n" } else { "" }
  if (-not $LabPassword -and (Select-String -Path $s -Pattern '&&lab_pwd' -Quiet)) {
    Write-Host "== $s skipped: needs -LabPassword"; continue
  }
  "SET LINESIZE 220 PAGESIZE 200 TRIMSPOOL ON TRIMOUT ON`n$define@$s`nexit" | sqlplus -s -L $conn | Out-File -Encoding utf8 $out
  $errs = Select-String -Path $out -Pattern '(^|\s)(ORA|PLS|SP2)-\d|compilation errors' | Where-Object { $_.Line -notmatch 'EXPECTED' }
  Write-Host ("== {0,-45} -> {1}  ({2} error lines)" -f $s, $out, $errs.Count)
}
