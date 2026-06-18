param(
    [string]$Path = "pkg/CUX_PROCESS_DOC_HEC_PCK.pck"
)

$ErrorActionPreference = "Stop"

$fullPath = Resolve-Path -LiteralPath $Path
$text = Get-Content -LiteralPath $fullPath -Raw

$functionNames = @(
    "GET_REIMB_LOCK_REQUEST_ID",
    "GET_PREPAY_LOCK_REQUEST_ID",
    "GET_PREPAY_APPLY_LOCK_REQUEST_ID",
    "GET_PAY_SCHED_LOCK_REQUEST_ID"
)

$failures = New-Object System.Collections.Generic.List[string]

foreach ($name in $functionNames) {
    $pattern = "(?is)FUNCTION\s+$name\s+RETURN\s+NUMBER\s+IS(?<body>.*?)END\s+$name\s*;"
    $match = [regex]::Match($text, $pattern)
    if (-not $match.Success) {
        $failures.Add("${name}: function body not found")
        continue
    }

    $body = $match.Groups["body"].Value
    if ($body -notmatch "NVL\s*\(\s*G_REQUEST_ID\s*,\s*-1\s*\)\s*>=\s*0") {
        $failures.Add("${name}: does not prefer G_REQUEST_ID when it is non-negative")
    }
    if ($body -notmatch "SYS_CONTEXT\s*\(\s*'USERENV'\s*,\s*'SID'\s*\)") {
        $failures.Add("${name}: does not fall back to USERENV SID")
    }
    if ($body -match "FND_GLOBAL\.CONC_REQUEST_ID") {
        $failures.Add("${name}: still reads FND_GLOBAL.CONC_REQUEST_ID directly")
    }
}

if ($failures.Count -gt 0) {
    Write-Host "Lock request id policy check failed:"
    foreach ($failure in $failures) {
        Write-Host " - $failure"
    }
    exit 1
}

Write-Host "Lock request id policy check passed for $($functionNames.Count) functions."
