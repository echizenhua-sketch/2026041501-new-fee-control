$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$pkgPath = Join-Path $repoRoot 'pkg\CUX_PROCESS_DOC_HEC_PCK.pck'
$text = Get-Content -LiteralPath $pkgPath -Raw

$procMatch = [regex]::Match(
    $text,
    'PROCEDURE\s+VALIDATE_PAY_SCHEDULE_SUMMARY\b(?<body>[\s\S]*?)END\s+VALIDATE_PAY_SCHEDULE_SUMMARY;',
    [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
)

if (-not $procMatch.Success) {
    throw 'VALIDATE_PAY_SCHEDULE_SUMMARY procedure not found'
}

$body = $procMatch.Groups['body'].Value
$requiredPatterns = @(
    'INVOICE_TYPE_LOOKUP_CODE',
    "=\s*'CREDIT'",
    'L_INVOICE_TYPE_LOOKUP_CODE',
    'AP_INVOICES_ALL',
    'GROSS_AMOUNT',
    'AMOUNT_REMAINING',
    'INV_CURR_GROSS_AMOUNT',
    '付款计划金额出现负数，不允许提交'
)

foreach ($pattern in $requiredPatterns) {
    if ($body -notmatch $pattern) {
        throw "VALIDATE_PAY_SCHEDULE_SUMMARY missing policy fragment: $pattern"
    }
}

$compilePaths = @(
    'compile\code\package\CUX_PROCESS_DOC_HEC_PCK.pck',
    'compile\code\sql\160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql'
)

$pkgHash = (Get-FileHash -LiteralPath $pkgPath -Algorithm SHA256).Hash
foreach ($relPath in $compilePaths) {
    $path = Join-Path $repoRoot $relPath
    $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    if ($hash -ne $pkgHash) {
        throw "package copy is not synchronized: $relPath"
    }
}

Write-Output 'OK: credit negative payment schedule policy and package copies are synchronized'
