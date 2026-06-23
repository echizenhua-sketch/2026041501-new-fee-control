$ErrorActionPreference = 'Stop'

$packageFiles = @(
  'pkg/CUX_DOC_HEC_PCK.pck',
  'compile/code/package/CUX_DOC_HEC_PCK.pck',
  'compile/code/sql/130_pkg_CUX_DOC_HEC_PCK.pck.sql'
)

$failures = New-Object System.Collections.Generic.List[string]

function Get-ParseBlock {
  param([string]$Content)

  $match = [regex]::Match(
    $Content,
    'PROCEDURE\s+PARSE_PREPAY_NUM_APPLY\b.*?END\s+PARSE_PREPAY_NUM_APPLY;',
    [System.Text.RegularExpressions.RegexOptions]::Singleline -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
  )

  if (-not $match.Success) {
    return $null
  }

  return $match.Value
}

foreach ($path in $packageFiles) {
  if (-not (Test-Path -LiteralPath $path)) {
    $failures.Add("$path missing")
    continue
  }

  $content = Get-Content -Raw -LiteralPath $path
  $block = Get-ParseBlock $content

  if ($null -eq $block) {
    $failures.Add("$path missing PARSE_PREPAY_NUM_APPLY block")
    continue
  }

  if ($block -match "X_APPLY_REC\.VENDOR_ID\s*:=\s*GET_NUMBER_VALUE\s*\(\s*P_JSON_DATA\s*,\s*'VENDOR_ID'\s*\)") {
    $failures.Add("$path still treats input VENDOR_ID as numeric database vendor_id")
  }

  if ($block -notmatch "L_VENDOR_CODE\s*:=\s*JSON_EXT\.GET_STRING\s*\(\s*P_JSON_DATA\s*,\s*'VENDOR_ID'\s*\)") {
    $failures.Add("$path does not read input VENDOR_ID as supplier vendor_number")
  }

  if ($block -notmatch "PV\.SEGMENT1\s*=\s*L_VENDOR_CODE") {
    $failures.Add("$path does not lookup PO_VENDORS by SEGMENT1")
  }

  if ($block -notmatch "IF\s+L_VENDOR_CODE\s+IS\s+NOT\s+NULL\s+THEN") {
    $failures.Add("$path should only lookup vendor_id when input VENDOR_ID is provided")
  }

  if (-not (($block -match 'RAISE_APPLICATION_ERROR') -and
            ($block -match '-20001'))) {
    $failures.Add("$path must reject invalid input VENDOR_ID supplier code")
  }

  if (-not (($block -match 'RAISE_APPLICATION_ERROR') -and
            ($block -match '-20002'))) {
    $failures.Add("$path must reject duplicate input VENDOR_ID supplier code")
  }

  if (($block -match "NO_DATA_FOUND") -and
      ($block -notmatch "-20001")) {
    $failures.Add("$path still silently keeps VENDOR_ID empty for provided invalid supplier code")
  }

  if ($block -notmatch "vendor_number") {
    $failures.Add("$path missing business comment for VENDOR_ID as vendor_number")
  }
}

if ($failures.Count -gt 0) {
  Write-Host 'Prepay apply vendor number policy check failed:'
  foreach ($failure in $failures) {
    Write-Host " - $failure"
  }
  exit 1
}

Write-Host 'Prepay apply vendor number policy check passed.'
