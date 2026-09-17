param(
  [string[]]$Paths = @(
    "pkg/CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck",
    "compile/code/package/CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck",
    "compile/code/sql/152_pkg_CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck.sql"
  )
)

$ErrorActionPreference = "Stop"
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$failed = $false

foreach ($relativePath in $Paths) {
  $path = Join-Path $repoRoot $relativePath
  if (-not (Test-Path -LiteralPath $path)) {
    Write-Error "Missing file: $relativePath"
  }

  $content = Get-Content -LiteralPath $path -Raw

  $requiredPatterns = @(
    "SYNC_PAYMENT_CONFIRM",
    "PAYMENT_TIME",
    "TRUNC\(MAX\(AC\.CREATION_DATE\)\)",
    "23:59:59"
  )

  foreach ($pattern in $requiredPatterns) {
    if ($content -notmatch $pattern) {
      Write-Host "FAIL $relativePath missing pattern: $pattern"
      $failed = $true
    }
  }

  $badPattern = "TO_CHAR\(MAX\(AC\.CHECK_DATE\),\s*'YYYY-MM-DD HH24:MI:SS'\)"
  if ($content -match $badPattern) {
    Write-Host "FAIL $relativePath still formats PAYMENT_TIME without forcing end-of-day"
    $failed = $true
  }

  $zeroPattern = 'paymentTime":"[^"]*00:00:00'
  if ($content -match $zeroPattern) {
    Write-Host "FAIL $relativePath still allows PAYMENT_TIME default 00:00:00 in JSON output"
    $failed = $true
  }
}

if ($failed) {
  exit 1
}

Write-Host 'PASS sync payment confirm payment time policy'
