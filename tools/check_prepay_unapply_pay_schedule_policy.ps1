param(
  [string[]]$Paths = @(
    "pkg/CUX_PROCESS_DOC_HEC_PCK.pck",
    "compile/code/package/CUX_PROCESS_DOC_HEC_PCK.pck",
    "compile/code/sql/160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql"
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
    "L_UNAPPLY_REMAIN_AMOUNT",
    "L_SCHEDULE_ADD_AMOUNT",
    "ORDER BY APS.GROSS_AMOUNT DESC",
    "LEAST\(L_UNAPPLY_REMAIN_AMOUNT,\s*R_PAY_SCHEDULE\.GROSS_AMOUNT\s*-\s*R_PAY_SCHEDULE\.AMOUNT_REMAINING\)",
    "L_UNAPPLY_REMAIN_AMOUNT := L_UNAPPLY_REMAIN_AMOUNT - L_SCHEDULE_ADD_AMOUNT"
  )

  foreach ($pattern in $requiredPatterns) {
    if ($content -notmatch $pattern) {
      Write-Host "FAIL $relativePath missing pattern: $pattern"
      $failed = $true
    }
  }

  $badPattern = "UPDATE\s+AP_PAYMENT_SCHEDULES_ALL\s+SET\s+AMOUNT_REMAINING\s*=\s*AMOUNT_REMAINING\s*\+\s*V_TOTAL_UNAPPLIED"
  if ($content -match $badPattern) {
    Write-Host "FAIL $relativePath still restores unapplied amount to every payment schedule line"
    $failed = $true
  }
}

if ($failed) {
  exit 1
}

Write-Host "PASS prepay unapply payment schedule restore policy"
