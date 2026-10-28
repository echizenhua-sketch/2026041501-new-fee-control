$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$packagePath = Join-Path $root 'pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck'
$compilePackagePath = Join-Path $root 'compile/code/package/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck'
$compileSqlPath = Join-Path $root 'compile/code/sql/158_pkg_CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck.sql'

$failures = New-Object System.Collections.Generic.List[string]

function Assert-Contains {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Pattern
    )

    if ($Text -notmatch $Pattern) {
        $failures.Add("$Name missing pattern: $Pattern")
    }
}

function Get-CodeBlock {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$StartPattern,
        [Parameter(Mandatory = $true)][string]$EndPattern
    )

    $match = [regex]::Match(
        $Text,
        "(?ms)$StartPattern.*?$EndPattern"
    )
    if (-not $match.Success) {
        $failures.Add("$Name block not found")
        return ''
    }
    return $match.Value
}

$packageText = Get-Content -LiteralPath $packagePath -Raw
$packageBodyText = [regex]::Split(
    $packageText,
    'CREATE\s+OR\s+REPLACE\s+PACKAGE\s+BODY',
    [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
)[1]

$autoReturnBlock = Get-CodeBlock 'GET_AUTO_RETURN_LINES' $packageBodyText `
    'PROCEDURE\s+GET_AUTO_RETURN_LINES\s*\(' `
    'END\s+GET_AUTO_RETURN_LINES\s*;'

Assert-Contains 'package version V4.4' $packageText 'V4\.4\s+2026-10-28'
Assert-Contains 'GET_AUTO_RETURN_LINES declares L_OCC_NEG_QTY' $autoReturnBlock 'L_OCC_NEG_QTY\s+NUMBER\s*:=\s*0\s*;'
Assert-Contains 'GET_AUTO_RETURN_LINES checks GET_PO_RCV_OCCUPIED_QTY' $autoReturnBlock 'L_OCC_NEG_QTY\s*:=\s*CUX_PROCESS_DOC_HEC_UTIL_PKG\.GET_PO_RCV_OCCUPIED_QTY\s*\(\s*P_RCV_TRANSACTION_ID\s*=>\s*R\.RCV_TRANSACTION_ID'
Assert-Contains 'GET_AUTO_RETURN_LINES skips occupied return' $autoReturnBlock 'IF\s+NVL\s*\(\s*R\.QUANTITY\s*,\s*0\s*\)\s*-\s*L_OCC_NEG_QTY\s*<=\s*0\s+THEN'

$packageHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $packagePath).Hash
$compilePackageHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $compilePackagePath).Hash
$compileSqlHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $compileSqlPath).Hash

if ($packageHash -ne $compilePackageHash) {
    $failures.Add('compile/code/package mirror differs from pkg source')
}

if ($packageHash -ne $compileSqlHash) {
    $failures.Add('compile/code/sql mirror differs from pkg source')
}

if ($failures.Count -gt 0) {
    Write-Host 'FAIL V4.4 auto return occupied filter static verification'
    $failures | ForEach-Object { Write-Host "- $_" }
    exit 1
}

Write-Host 'PASS V4.4 auto return occupied filter static verification'
