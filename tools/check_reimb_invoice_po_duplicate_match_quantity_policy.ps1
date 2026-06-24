param(
    [string[]]$Paths = @(
        "pkg\CUX_DOC_HEC_PCK.pck",
        "compile\code\package\CUX_DOC_HEC_PCK.pck",
        "compile\code\sql\130_pkg_CUX_DOC_HEC_PCK.pck.sql"
    )
)

$ErrorActionPreference = "Stop"
$failed = $false

foreach ($path in $Paths) {
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Host ("FAIL {0} missing" -f $path)
        $failed = $true
        continue
    }

    $content = Get-Content -LiteralPath $path -Raw
    $checks = @(
        'L_LINE_TBL(I).MATCH_QUANTITY IS NULL',
        'L_SEEN_PO_ITEM_MAP.EXISTS(L_PO_ITEM_KEY)',
        'L_SEEN_PO_NUMBER_MAP.EXISTS(L_PO_NUMBER_KEY)',
        'L_HAS_FULL_PO_ITEM_LINE AND L_HAS_PO_ONLY_LINE',
        'AND L_LINE_TBL(I).MATCH_QUANTITY IS NULL'
    )

    $missing = @()
    foreach ($check in $checks) {
        if ($content -notlike "*$check*") {
            $missing += $check
        }
    }

    if ($missing.Count -gt 0) {
        Write-Host ("FAIL {0} missing: {1}" -f $path, ($missing -join '; '))
        $failed = $true
    } else {
        Write-Host ("PASS {0}" -f $path)
    }
}

if ($failed) {
    exit 1
}
