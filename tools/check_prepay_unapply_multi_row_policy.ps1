param(
  [string[]]$Paths = @(
    "pkg/CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.pck",
    "compile/code/package/CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.pck",
    "compile/code/sql/154_pkg_CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.pck.sql"
  )
)

$ErrorActionPreference = "Stop"
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$failed = $false
$hashes = @()

foreach ($relativePath in $Paths) {
  $path = Join-Path $repoRoot $relativePath
  if (-not (Test-Path -LiteralPath $path)) {
    Write-Host "FAIL missing file: $relativePath"
    $failed = $true
    continue
  }

  $hashes += (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
  $content = Get-Content -LiteralPath $path -Raw -Encoding UTF8

  if ($content -match "EDITIONABLE") {
    Write-Host "FAIL $relativePath contains forbidden keyword EDITIONABLE"
    $failed = $true
  }

  $requiredPatterns = @(
    "V1\.1\s+2026-12-30",
    "CURSOR\s+C_UNAPPLY_GROUPS\s+IS",
    "GROUP\s+BY\s+CUA\.PREPAY_NUM",
    "CURSOR\s+C_UNAPPLY_GROUP_ROWS\s*\(\s*P_PREPAY_NUM\s+IN\s+VARCHAR2\s*\)\s+IS",
    "P_PREPAY_NUM\s+IS\s+NULL\s+AND\s+CUA\.PREPAY_NUM\s+IS\s+NULL",
    "INVALID_AMT_CNT",
    "CURRENCY_CNT\s*>\s*1",
    "VENDOR_ID_CNT\s*>\s*1",
    "IF\s+R_GROUP\.GROUP_AMOUNT\s*<>\s*V_TOTAL_UNAPPLIED\s+THEN",
    "L_UNAPPLY_REMAIN_AMOUNT\s*:=\s*V_TOTAL_UNAPPLIED;",
    "ORDER\s+BY\s+APS\.GROSS_AMOUNT\s+DESC",
    "P_DO_COMMIT\s*=>\s*'N'",
    "COMMIT_STATUS\s*\(\s*P_MODULE\s*=>\s*'PROCESS_ONE_PREPAY_UNAPPLY'"
  )

  foreach ($pattern in $requiredPatterns) {
    if ($content -notmatch $pattern) {
      Write-Host "FAIL $relativePath missing pattern: $pattern"
      $failed = $true
    }
  }
}

$uniqueHashes = @($hashes | Sort-Object -Unique)
if ($uniqueHashes.Count -ne 1) {
  Write-Host "FAIL three copies SHA256 mismatch: $($hashes -join ', ')"
  $failed = $true
}

if ($failed) {
  exit 1
}

Write-Host "PASS prepay unapply multi-row group policy (SHA256=$($uniqueHashes[0]))"
