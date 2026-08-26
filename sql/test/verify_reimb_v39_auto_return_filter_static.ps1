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
$processBlock = Get-CodeBlock 'PROCESS_ONE_REIMB_INVOICE body' $packageBodyText `
    'PROCEDURE\s+PROCESS_ONE_REIMB_INVOICE\s*\(' `
    'END\s+PROCESS_ONE_REIMB_INVOICE\s*;'
$autoReturnQuery = Get-CodeBlock 'GET_AUTO_RETURN_LINES query' $autoReturnBlock `
    'FOR\s+R\s+IN\s*\(' `
    'ORDER\s+BY\s+RT\.TRANSACTION_DATE,\s*RT\.TRANSACTION_ID,\s*RT\.ROWID\s*\)\s*LOOP'

Assert-Contains 'package version V3.9' $packageText 'V3\.9\s+2026-08-26'
Assert-Contains 'auto return procedure signature with PO and ITEM' $autoReturnBlock 'PROCEDURE\s+GET_AUTO_RETURN_LINES\s*\(\s*P_RETURN_TRANSACTION_TYPE\s+IN\s+VARCHAR2,\s*P_PO_NUMBER\s+IN\s+VARCHAR2\s+DEFAULT\s+NULL,\s*P_ITEM_CODE\s+IN\s+VARCHAR2\s+DEFAULT\s+NULL'
Assert-Contains 'auto return query PO filter' $autoReturnQuery 'AND\s+\(P_PO_NUMBER\s+IS\s+NULL\s+OR\s+PH\.SEGMENT1\s*=\s*P_PO_NUMBER\)'
Assert-Contains 'auto return query Item filter' $autoReturnQuery 'AND\s+\(P_ITEM_CODE\s+IS\s+NULL\s+OR\s+MSI\.SEGMENT1\s*=\s*P_ITEM_CODE\)'
Assert-Contains 'L_AUTO_TXN_MODE generalized trigger' $processBlock 'L_AUTO_TXN_MODE\s*:=\s*R_INVOICES_L\.MATCH_QUANTITY\s+IS\s+NULL\s*;'
Assert-Contains 'call GET_AUTO_RETURN_LINES passes PO_NUMBER' $processBlock 'P_PO_NUMBER\s*=>\s*R_INVOICES_L\.PO_NUMBER'
Assert-Contains 'call GET_AUTO_RETURN_LINES passes ITEM_CODE' $processBlock 'P_ITEM_CODE\s*=>\s*R_INVOICES_L\.ITEM_CODE'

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
    Write-Host 'FAIL V3.9 auto return filtering static verification'
    $failures | ForEach-Object { Write-Host "- $_" }
    exit 1
}

Write-Host 'PASS V3.9 auto return filtering static verification'
