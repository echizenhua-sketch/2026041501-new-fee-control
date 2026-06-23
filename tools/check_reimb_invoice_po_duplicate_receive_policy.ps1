param(
  [string]$PackagePath = "pkg/CUX_DOC_HEC_PCK.pck"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $PackagePath)) {
  throw "Package file not found: $PackagePath"
}

$content = Get-Content -Raw -LiteralPath $PackagePath

$requiredPatterns = @(
  "L_SEEN_PO_ITEM_MAP",
  "L_SEEN_PO_NUMBER_MAP",
  "L_HAS_FULL_PO_ITEM_LINE",
  "L_HAS_PO_ONLY_LINE",
  "L_HAS_BLANK_PO_LINE",
  "同一张发票接收期间内",
  "PO_NUMBER\+ITEM_CODE重复",
  "PO_NUMBER重复",
  "不允许同时存在PO匹配行和无PO无物料行"
)

$missing = @()
foreach ($pattern in $requiredPatterns) {
  if ($content -notmatch $pattern) {
    $missing += $pattern
  }
}

if ($missing.Count -gt 0) {
  Write-Host "FAIL: CUX_DOC_HEC_PCK is missing reimb invoice PO duplicate receive policy markers:"
  foreach ($pattern in $missing) {
    Write-Host "  - $pattern"
  }
  exit 1
}

Write-Host "PASS: CUX_DOC_HEC_PCK contains reimb invoice PO duplicate receive policy markers."
