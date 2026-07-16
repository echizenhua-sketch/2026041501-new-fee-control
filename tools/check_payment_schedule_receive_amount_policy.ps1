$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
$pkgPath = Join-Path $repoRoot 'pkg\CUX_DOC_HEC_PCK.pck'
$text = Get-Content -LiteralPath $pkgPath -Raw

$procMatch = [regex]::Match(
    $text,
    'PROCEDURE\s+SAVE_PAYMENT_SCHEDULES_DOC\b(?<body>[\s\S]*?)END\s+SAVE_PAYMENT_SCHEDULES_DOC;',
    [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
)

if (-not $procMatch.Success) {
    throw 'SAVE_PAYMENT_SCHEDULES_DOC procedure not found'
}

$body = $procMatch.Groups['body'].Value
$requiredPatterns = @(
    'L_AMOUNT_GROUP_KEY',
    'L_AMOUNT_GROUP_MAP',
    'L_AMOUNT_PAYMENT_TOTAL',
    'L_AMOUNT_GROUP_GROSS',
    'APPEND_RETURN_MSG',
    'EXPENSE_DOC_NUM \+ ORG_ID \+ VENDOR_ID \+ UPDATE_FLAG'
)

foreach ($pattern in $requiredPatterns) {
    if ($body -notmatch $pattern) {
        throw "SAVE_PAYMENT_SCHEDULES_DOC missing receive amount policy fragment: $pattern"
    }
}

# 符号一致性校验已取消，源码中不应再强制 SIGN(GROSS) vs SIGN(PAYMENT)
if ($body -match 'SIGN\(ROUND\(NVL\(L_SCHEDULE_TBL\(I\)\.GROSS_AMOUNT') {
    throw 'SAVE_PAYMENT_SCHEDULES_DOC should not keep forced GROSS/PAYMENT sign check'
}

$compilePaths = @(
    'compile\code\package\CUX_DOC_HEC_PCK.pck',
    'compile\code\sql\130_pkg_CUX_DOC_HEC_PCK.pck.sql'
)

$pkgHash = (Get-FileHash -LiteralPath $pkgPath -Algorithm SHA256).Hash
foreach ($relPath in $compilePaths) {
    $path = Join-Path $repoRoot $relPath
    $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
    if ($hash -ne $pkgHash) {
        throw "package copy is not synchronized: $relPath"
    }
}

Write-Output 'OK: payment schedule receive amount policy and package copies are synchronized'
