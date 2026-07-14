$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$docPkg = Join-Path $root 'pkg/CUX_DOC_HEC_PCK.pck'
$processPkg = Join-Path $root 'pkg/CUX_PROCESS_DOC_HEC_PCK.pck'
$releaseSql = Join-Path $root 'sql/release/alter_cux_payment_schedules_source_code_sqlplus.sql'

$failures = New-Object System.Collections.Generic.List[string]

function Assert-Contains {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Pattern
    )

    if ($Text -notmatch $Pattern) {
        $failures.Add("$Name missing pattern: $Pattern")
    }
}

if (-not (Test-Path -LiteralPath $releaseSql)) {
    $failures.Add('release script missing: sql/release/alter_cux_payment_schedules_source_code_sqlplus.sql')
} else {
    $releaseText = Get-Content -LiteralPath $releaseSql -Raw
    Assert-Contains 'release script' $releaseText 'ALTER TABLE\s+EMSTOERP\.CUX_PAYMENT_SCHEDULES\s+ADD\s+SOURCE_CODE\s+VARCHAR2\(30\)'
    Assert-Contains 'release script' $releaseText "COMMENT ON COLUMN\s+EMSTOERP\.CUX_PAYMENT_SCHEDULES\.SOURCE_CODE\s+IS\s+'付款计划来源系统代码"
    Assert-Contains 'release script' $releaseText "UPDATE\s+EMSTOERP\.CUX_PAYMENT_SCHEDULES\s+T\s+SET\s+T\.SOURCE_CODE\s*=\s*'N_HEC'"
    Assert-Contains 'release script' $releaseText "T\.SOURCE_CODE\s+IS\s+NULL\s*\r?\n\s*AND\s+T\.SOURCE_ID\s+IS\s+NOT\s+NULL"
    Assert-Contains 'release script' $releaseText "T\.SOURCE_CODE\s*=\s*'N_HEC'\s*\r?\n\s*AND\s+T\.SOURCE_ID\s+IS\s+NULL"
    Assert-Contains 'release script' $releaseText "DBMS_OUTPUT\.PUT_LINE\('SOURCE_CODE column added\.'\)"
    Assert-Contains 'release script' $releaseText 'EXIT;'
}

$docText = Get-Content -LiteralPath $docPkg -Raw
$processText = Get-Content -LiteralPath $processPkg -Raw

Assert-Contains 'CUX_DOC_HEC_PCK' $docText "X_SCHEDULE_REC\.SOURCE_CODE\s*:=\s*NVL\(JSON_EXT\.GET_STRING\(P_JSON_DATA,\s*'SOURCE_CODE'\),\s*G_SOURCE\)"
Assert-Contains 'CUX_DOC_HEC_PCK' $docText 'SOURCE_CODE,\s*\r?\n\s*SOURCE_ID,'
Assert-Contains 'CUX_DOC_HEC_PCK' $docText 'L_SCHEDULE_TBL\(I\)\.SOURCE_CODE,\s*\r?\n\s*L_SCHEDULE_TBL\(I\)\.SOURCE_ID,'

$sourceFilterCount = ([regex]::Matches($processText, 'CPS\.SOURCE_CODE\s*=\s*G_DOC_SOURCE')).Count
if ($sourceFilterCount -lt 8) {
    $failures.Add("CUX_PROCESS_DOC_HEC_PCK expected at least 8 payment schedule SOURCE_CODE filters, found $sourceFilterCount")
}

Assert-Contains 'CUX_PROCESS_DOC_HEC_PCK' $processText 'AND CPS\.SOURCE_CODE\s*=\s*G_DOC_SOURCE\s*\r?\n\s*AND \(CPS\.ATTRIBUTE4 = P_USER OR P_USER IS NULL\)'

if ($failures.Count -gt 0) {
    Write-Host 'FAIL payment schedule SOURCE_CODE static verification'
    $failures | ForEach-Object { Write-Host "- $_" }
    exit 1
}

Write-Host 'PASS payment schedule SOURCE_CODE static verification'
