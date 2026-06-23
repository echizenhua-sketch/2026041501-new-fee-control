param(
    [string[]]$Paths = @(
        "pkg/CUX_DOC_HEC_PCK.pck",
        "compile/code/package/CUX_DOC_HEC_PCK.pck",
        "compile/code/sql/130_pkg_CUX_DOC_HEC_PCK.pck.sql"
    )
)

$ErrorActionPreference = "Stop"
$root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$failed = $false

foreach ($relativePath in $Paths) {
    $path = Join-Path $root $relativePath
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Error "File not found: $relativePath"
    }

    $content = Get-Content -LiteralPath $path -Raw
    $checks = @(
        @{
            Field = "EMS_CHECK_ID"
            Pattern = "(?s)IF\s+X_APPLY_REC\.EMS_CHECK_ID\s+IS\s+NULL.*?SOURCE_ID.*?X_APPLY_REC\.EMS_CHECK_ID\s*:=\s*TO_NUMBER\(X_APPLY_REC\.SOURCE_ID\)"
        },
        @{
            Field = "EMS_INVOICE_ID"
            Pattern = "(?s)IF\s+X_APPLY_REC\.EMS_INVOICE_ID\s+IS\s+NULL.*?SOURCE_ID.*?X_APPLY_REC\.EMS_INVOICE_ID\s*:=\s*TO_NUMBER\(X_APPLY_REC\.SOURCE_ID\)"
        }
    )

    foreach ($check in $checks) {
        if ($content -match $check.Pattern) {
            Write-Host "FAIL $relativePath still falls back $($check.Field) from SOURCE_ID"
            $failed = $true
        }
    }
}

if ($failed) {
    exit 1
}

Write-Host "PASS no SOURCE_ID fallback for EMS_CHECK_ID or EMS_INVOICE_ID"
