[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$SchedulePackagePath = Join-Path $ProjectRoot 'pkg\CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck'
$ConfirmPackagePath = Join-Path $ProjectRoot 'pkg\CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck'
$ReleasePath = Join-Path $ProjectRoot 'sql\release\add_cux_payment_schedules_aps_payment_num_sqlplus.sql'

$ScheduleSource = Get-Content -LiteralPath $SchedulePackagePath -Raw
$ConfirmSource = Get-Content -LiteralPath $ConfirmPackagePath -Raw
$ReleaseSource = if (Test-Path -LiteralPath $ReleasePath) {
    Get-Content -LiteralPath $ReleasePath -Raw
} else {
    ''
}

$Checks = [System.Collections.Generic.List[object]]::new()

function Add-ContractCheck {
    param(
        [Parameter(Mandatory)]
        [string]$Name,
        [Parameter(Mandatory)]
        [bool]$Passed,
        [Parameter(Mandatory)]
        [string]$Expected
    )

    $Checks.Add([PSCustomObject]@{
        Name = $Name
        Passed = $Passed
        Expected = $Expected
    })
}

Add-ContractCheck -Name 'DDL_APS_PAYMENT_NUM' `
    -Passed ($ReleaseSource -match '(?is)ADD\s*\(\s*APS_PAYMENT_NUM\s+NUMBER\s*\(\s*15\s*,\s*0\s*\)') `
    -Expected '发布脚本新增 APS_PAYMENT_NUM NUMBER(15,0)'

Add-ContractCheck -Name 'SCHEDULE_WRITEBACK_HELPER' `
    -Passed ($ScheduleSource -match '(?is)PROCEDURE\s+WRITEBACK_CPS_APS_PAYMENT_NUM\b') `
    -Expected '付款计划包定义精确回写过程'

Add-ContractCheck -Name 'SCHEDULE_RESOLVER_HELPER' `
    -Passed ($ScheduleSource -match '(?is)(PROCEDURE|FUNCTION)\s+RESOLVE_APS_PAYMENT_NUM\b') `
    -Expected '付款计划包定义 APS 票次解析过程'

$WritebackCallCount = [regex]::Matches(
    $ScheduleSource,
    '(?im)^\s*WRITEBACK_CPS_APS_PAYMENT_NUM\s*\('
).Count
Add-ContractCheck -Name 'SCHEDULE_WRITEBACK_COVERAGE' `
    -Passed ($WritebackCallCount -ge 5) `
    -Expected 'CREATE、普通 UPDATE、拆分和冻结转付款至少存在 5 个回写调用'

$Update2Match = [regex]::Match(
    $ScheduleSource,
    '(?is)PROCEDURE\s+UPDATE_PAY_SCHEDULE2\b.*?(?=\n\s*(?:PROCEDURE|FUNCTION)\s+\w+|\nEND\s+CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG\s*;)'
)
Add-ContractCheck -Name 'UPDATE2_FOUND' `
    -Passed $Update2Match.Success `
    -Expected '能够识别 UPDATE_PAY_SCHEDULE2 实现范围'
Add-ContractCheck -Name 'UPDATE2_NO_SINGLE_WRITEBACK' `
    -Passed ($Update2Match.Success -and $Update2Match.Value -notmatch '(?i)WRITEBACK_CPS_APS_PAYMENT_NUM\s*\(') `
    -Expected 'UPDATE_PAY_SCHEDULE2 不调用单值回写过程'

Add-ContractCheck -Name 'NO_ATTRIBUTE14_LINKAGE' `
    -Passed ($ScheduleSource -notmatch '(?is)ATTRIBUTE14\s*(?:=|INTO).*PAYMENT_NUM|PAYMENT_NUM\s*(?:=|INTO).*ATTRIBUTE14') `
    -Expected '不得使用 ATTRIBUTE14 保存 APS.PAYMENT_NUM'

Add-ContractCheck -Name 'CONFIRM_NEW_LINK' `
    -Passed ($ConfirmSource -match '(?is)APS\.PAYMENT_NUM\s*=\s*CPS\.APS_PAYMENT_NUM') `
    -Expected '付款确认优先按 APS.PAYMENT_NUM=CPS.APS_PAYMENT_NUM 关联'

Add-ContractCheck -Name 'CONFIRM_NULL_ONLY_FALLBACK' `
    -Passed ($ConfirmSource -match '(?is)CPS\.APS_PAYMENT_NUM\s+IS\s+NULL.{0,1200}APS\.ATTRIBUTE2') `
    -Expected '仅当新字段为空时回落 APS.ATTRIBUTE2'

Add-ContractCheck -Name 'CONFIRM_CREDIT_GUARD' `
    -Passed ($ConfirmSource -match "(?is)NVL\s*\(\s*AI\.INVOICE_TYPE_LOOKUP_CODE\s*,\s*'#'\s*\)\s*<>\s*'CREDIT'") `
    -Expected '付款确认保留 CREDIT 排除条件'

$FailedChecks = @($Checks | Where-Object { -not $_.Passed })
$Checks | ForEach-Object {
    $Status = if ($_.Passed) { 'PASS' } else { 'FAIL' }
    Write-Host ('[{0}] {1} - {2}' -f $Status, $_.Name, $_.Expected)
}

Write-Host ('TOTAL={0}; PASSED={1}; FAILED={2}' -f $Checks.Count, ($Checks.Count - $FailedChecks.Count), $FailedChecks.Count)

if ($FailedChecks.Count -gt 0) {
    exit 1
}

exit 0
