$ErrorActionPreference = 'Stop'

$packageFiles = @(
  'pkg/CUX_PROCESS_DOC_HEC_PCK.pck',
  'compile/code/package/CUX_PROCESS_DOC_HEC_PCK.pck',
  'compile/code/sql/160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql'
)

$testScript = 'sql/test/process_prepay_apply_bg260600092_sqlplus.sql'
$failures = New-Object System.Collections.Generic.List[string]

function Test-Pattern {
  param(
    [string]$Content,
    [string]$Pattern
  )

  return [regex]::IsMatch($Content, $Pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
}

$proxyListPattern = '\(G_FK_PROXY_CODE,\s*G_DOC_SOURCE,\s*G_PS_PROXY_CODE,\s*G_RMA_PROXY_CODE\)'
$employeeProxyPattern = '\(G_FK_PROXY_CODE,\s*G_DOC_SOURCE\)'

foreach ($path in $packageFiles) {
  if (-not (Test-Path -LiteralPath $path)) {
    $failures.Add("$path missing")
    continue
  }

  $content = Get-Content -Raw -LiteralPath $path

  if (-not (Test-Pattern $content "CPA\.PROXY_USER\s+IN\s+$proxyListPattern")) {
    $failures.Add("$path apply cursor does not treat G_DOC_SOURCE/N_HEC as HEC proxy")
  }

  if (-not (Test-Pattern $content "NVL\(CPA\.PROXY_USER,\s*'#NULL#'\)\s+NOT\s+IN\s+$proxyListPattern")) {
    $failures.Add("$path apply cursor NOT IN branch does not exclude G_DOC_SOURCE/N_HEC")
  }

  if (-not (Test-Pattern $content "R_INVOICE\.PROXY_USER\s+IN\s+$employeeProxyPattern\s+AND\s+L_VENDOR_ID\s+IS\s+NULL")) {
    $failures.Add("$path apply employee vendor lookup does not include G_DOC_SOURCE/N_HEC")
  }

  if (-not (Test-Pattern $content "CUA\.PROXY_USER\s+IN\s+$proxyListPattern")) {
    $failures.Add("$path unapply cursor does not treat G_DOC_SOURCE/N_HEC as HEC proxy")
  }

  if (-not (Test-Pattern $content "NVL\(CUA\.PROXY_USER,\s*'#NULL#'\)\s+NOT\s+IN\s+$proxyListPattern")) {
    $failures.Add("$path unapply cursor NOT IN branch does not exclude G_DOC_SOURCE/N_HEC")
  }

  if (-not (Test-Pattern $content "R_UNAPPLY\.PROXY_USER\s+IN\s+$employeeProxyPattern\s+AND\s+L_VENDOR_ID\s+IS\s+NULL")) {
    $failures.Add("$path unapply employee vendor lookup does not include G_DOC_SOURCE/N_HEC")
  }
}

if (-not (Test-Path -LiteralPath $testScript)) {
  $failures.Add("$testScript missing")
} else {
  $testContent = Get-Content -Raw -LiteralPath $testScript

  if (Test-Pattern $testContent "CPA\.PROXY_USER\s*=\s*'HEC'") {
    $failures.Add("$testScript must not rewrite PROXY_USER to HEC")
  }

  if (-not (Test-Pattern $testContent "CPA\.PROXY_USER\s*=\s*'N_HEC'")) {
    $failures.Add("$testScript should preserve/reset PROXY_USER to N_HEC for regression coverage")
  }
}

if ($failures.Count -gt 0) {
  Write-Host 'HEC proxy user policy check failed:'
  foreach ($failure in $failures) {
    Write-Host " - $failure"
  }
  exit 1
}

Write-Host 'HEC proxy user policy check passed.'
