$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$pkgPath = Join-Path $repoRoot 'pkg\CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck'
$text = Get-Content -LiteralPath $pkgPath -Raw
$procMatch = [regex]::Match($text, 'PROCEDURE\s+VALIDATE_PAY_SCHEDULE_SUMMARY\b(?<body>[\s\S]*?)END\s+VALIDATE_PAY_SCHEDULE_SUMMARY;', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
if (-not $procMatch.Success) { throw 'VALIDATE_PAY_SCHEDULE_SUMMARY procedure not found' }
$body = $procMatch.Groups['body'].Value
$requiredPatterns = @(
  'INVOICE_TYPE_LOOKUP_CODE',
  "=\s*'CREDIT'",
  'L_INVOICE_TYPE_LOOKUP_CODE',
  'AP_INVOICES_ALL',
  'HOLD_FLAG',
  'L_MERGE_GROSS',
  'L_MERGE_REMAIN',
  'MERGE_GROSS'
)
foreach ($pattern in $requiredPatterns) {
  if ($body -notmatch $pattern) { throw "VALIDATE_PAY_SCHEDULE_SUMMARY missing policy fragment: $pattern" }
}
foreach ($pattern in @('INSERT_CREATE_MERGED', 'GET_PAY_SCHED_MERGE_AMOUNT', 'L_MERGE_ATTR2')) {
  if ($text -notmatch $pattern) { throw "package missing merge fragment: $pattern" }
}
$compilePaths = @(
  'compile\code\package\CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck',
  'compile\code\sql\156_pkg_CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck.sql'
)
$pkgHash = (Get-FileHash -LiteralPath $pkgPath -Algorithm SHA256).Hash
foreach ($relPath in $compilePaths) {
  $path = Join-Path $repoRoot $relPath
  if (-not (Test-Path -LiteralPath $path)) { throw "missing compile copy: $relPath" }
  $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
  if ($hash -ne $pkgHash) { throw "package copy is not synchronized: $relPath" }
}
Write-Output 'OK: payment schedule merge/summary policy and package copies are synchronized'