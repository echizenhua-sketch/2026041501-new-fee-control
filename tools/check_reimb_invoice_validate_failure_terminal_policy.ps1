$ErrorActionPreference = 'Stop'

$packageFiles = @(
  'pkg/CUX_PROCESS_DOC_HEC_PCK.pck',
  'compile/code/package/CUX_PROCESS_DOC_HEC_PCK.pck',
  'compile/code/sql/160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql'
)

$failures = New-Object System.Collections.Generic.List[string]

foreach ($path in $packageFiles) {
  if (-not (Test-Path -LiteralPath $path)) {
    $failures.Add("$path missing")
    continue
  }

  $content = Get-Content -Raw -LiteralPath $path
  $processMatch = [regex]::Match(
    $content,
    '(?is)PROCEDURE\s+PROCESS_ONE_REIMB_INVOICE\s*\(.*?END\s+PROCESS_ONE_REIMB_INVOICE\s*;'
  )

  if (-not $processMatch.Success) {
    $failures.Add("$path PROCESS_ONE_REIMB_INVOICE body not found")
    continue
  }

  $body = $processMatch.Value
  $validatePos = $body.IndexOf("V_ERROR_CODE := 'VALIDATE_FAILED'", [StringComparison]::OrdinalIgnoreCase)
  $schedulePos = $body.IndexOf('PROCESS_REIMB_PAYMENT_SCHEDULE', [StringComparison]::OrdinalIgnoreCase)

  if ($validatePos -lt 0) {
    $failures.Add("$path validate failure branch not found")
  }

  if ($schedulePos -lt 0) {
    $failures.Add("$path payment schedule call not found")
  }

  if ($validatePos -ge 0 -and $schedulePos -ge 0) {
    $between = $body.Substring($validatePos, $schedulePos - $validatePos)
    if ($between -match '(?is)\bRETURN\s*;') {
      $failures.Add("$path validate failure branch returns before payment schedule creation")
    }
  }

  if ($body -notmatch "L_VALIDATE_WARNING_MSG") {
    $failures.Add("$path does not preserve validation failure as a completion warning")
  }

  if ($body -notmatch "发票已生成但验证未通过，已视同发票处理完成") {
    $failures.Add("$path completion message does not document generated-but-unvalidated terminal policy")
  }
}

if ($failures.Count -gt 0) {
  Write-Host 'Reimb invoice validation failure terminal policy check failed:'
  foreach ($failure in $failures) {
    Write-Host " - $failure"
  }
  exit 1
}

Write-Host 'Reimb invoice validation failure terminal policy check passed.'
