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

function Assert-NotContains {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Pattern
    )

    if ($Text -match $Pattern) {
        $failures.Add("$Name contains forbidden pattern: $Pattern")
    }
}

function Assert-ExactCount {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Pattern,
        [Parameter(Mandatory = $true)][int]$Expected
    )

    $count = ([regex]::Matches($Text, $Pattern)).Count
    if ($count -ne $Expected) {
        $failures.Add("$Name expected $Expected matches, found $count`: $Pattern")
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
$dateBasisBlock = Get-CodeBlock 'GET_RECEIPT_DATE_BASIS' $packageBodyText `
    'FUNCTION\s+GET_RECEIPT_DATE_BASIS\s*\(' `
    'END\s+GET_RECEIPT_DATE_BASIS\s*;'
$returnTypeBlock = Get-CodeBlock 'GET_AUTO_RETURN_TRANSACTION_TYPE' $packageBodyText `
    'FUNCTION\s+GET_AUTO_RETURN_TRANSACTION_TYPE\s*\(' `
    'END\s+GET_AUTO_RETURN_TRANSACTION_TYPE\s*;'
$receiptBlock = Get-CodeBlock 'GET_PO_RECEIPT_LINES' $packageBodyText `
    'PROCEDURE\s+GET_PO_RECEIPT_LINES\s*\(' `
    'END\s+GET_PO_RECEIPT_LINES\s*;'
$autoReturnBlock = Get-CodeBlock 'GET_AUTO_RETURN_LINES' $packageBodyText `
    'PROCEDURE\s+GET_AUTO_RETURN_LINES\s*\(' `
    'END\s+GET_AUTO_RETURN_LINES\s*;'
$processBlock = Get-CodeBlock 'PROCESS_ONE_REIMB_INVOICE body' $packageBodyText `
    'PROCEDURE\s+PROCESS_ONE_REIMB_INVOICE\s*\(' `
    'END\s+PROCESS_ONE_REIMB_INVOICE\s*;'
$autoReturnQuery = Get-CodeBlock 'GET_AUTO_RETURN_LINES query' $autoReturnBlock `
    'FOR\s+R\s+IN\s*\(' `
    'ORDER\s+BY\s+RT\.TRANSACTION_DATE,\s*RT\.TRANSACTION_ID,\s*RT\.ROWID\s*\)\s*LOOP'
$reserveCall = Get-CodeBlock 'RESERVE_PO_RCV_MATCH_QTY call' $processBlock `
    'CUX_PROCESS_DOC_HEC_UTIL_PKG\.RESERVE_PO_RCV_MATCH_QTY\s*\(' `
    'X_RETURN_MSG\s*=>\s*L_RCV_MATCH_MSG\s*\);'

Assert-Contains 'package version' $packageText 'V3\.8\s+2026-08-21'
Assert-Contains 'RTR constant' $packageText "G_AUTO_RETURN_TYPE_RTR\s+CONSTANT\s+VARCHAR2\(30\)\s*:=\s*'RETURN TO RECEIVING'"
Assert-Contains 'RTV constant' $packageText "G_AUTO_RETURN_TYPE_RTV\s+CONSTANT\s+VARCHAR2\(30\)\s*:=\s*'RETURN TO VENDOR'"
Assert-Contains 'procure prefix maps to DELIVER' $dateBasisBlock '(?s)L_ORDER_TYPE\s+LIKE\s+G_DELIVER_BASIS_PREFIX_1.*?RETURN\s+G_DATE_BASIS_DELIVER'
Assert-Contains 'OEM prefix maps to DELIVER' $dateBasisBlock 'G_DELIVER_BASIS_PREFIX_2'
Assert-Contains 'mould prefix maps to DELIVER' $dateBasisBlock 'G_DELIVER_BASIS_PREFIX_3'
Assert-Contains 'return type function signature' $returnTypeBlock 'FUNCTION\s+GET_AUTO_RETURN_TRANSACTION_TYPE\s*\(P_DATE_BASIS\s+IN\s+VARCHAR2\)\s+RETURN\s+VARCHAR2'
Assert-Contains 'DELIVER maps to RTR' $returnTypeBlock 'WHEN\s+NVL\(P_DATE_BASIS,\s*G_DATE_BASIS_RECEIVE\)\s*=\s*G_DATE_BASIS_DELIVER\s+THEN\s+G_AUTO_RETURN_TYPE_RTR'
Assert-Contains 'RECEIVE maps to RTV' $returnTypeBlock 'ELSE\s+G_AUTO_RETURN_TYPE_RTV'
Assert-Contains 'generic auto return procedure signature' $autoReturnBlock 'PROCEDURE\s+GET_AUTO_RETURN_LINES\s*\(P_RETURN_TRANSACTION_TYPE\s+IN\s+VARCHAR2'
Assert-Contains 'auto return type allowlist' $autoReturnBlock 'P_RETURN_TRANSACTION_TYPE\s+NOT\s+IN\s*\(G_AUTO_RETURN_TYPE_RTR,\s*G_AUTO_RETURN_TYPE_RTV\)'
Assert-Contains 'dynamic auto return query' $autoReturnQuery '(?<![A-Z_])RT\.TRANSACTION_TYPE\s*=\s*P_RETURN_TRANSACTION_TYPE'
Assert-ExactCount 'single auto return transaction filter' $autoReturnQuery '(?<![A-Z_])RT\.TRANSACTION_TYPE' 2
Assert-NotContains 'no hard-coded auto return query' $autoReturnQuery "(?<![A-Z_])RT\.TRANSACTION_TYPE\s*(?:=|IN\s*\()[^\r\n;]*'RETURN TO (?:RECEIVING|VENDOR)'"
Assert-Contains 'dynamic closed schedule whitelist' $receiptBlock 'RET\.TRANSACTION_TYPE\s*=\s*P_AUTO_RETURN_TRANSACTION_TYPE'
Assert-Contains 'PO header FINALLY CLOSED remains excluded' $receiptBlock "NVL\(PH\.CLOSED_CODE,\s*'OPEN'\)\s*<>\s*'FINALLY CLOSED'"
Assert-Contains 'shipment FINALLY CLOSED remains excluded' $receiptBlock "NVL\(PS\.CLOSED_CODE,\s*'OPEN'\)\s*<>\s*'FINALLY CLOSED'"
Assert-Contains 'main derives expected return type' $processBlock 'L_AUTO_RETURN_TRANSACTION_TYPE\s*:=\s*GET_AUTO_RETURN_TRANSACTION_TYPE\(L_DATE_BASIS\)'
Assert-Contains 'main passes expected return type' $processBlock 'P_RETURN_TRANSACTION_TYPE\s*=>\s*L_AUTO_RETURN_TRANSACTION_TYPE'
Assert-Contains 'main passes type to closed whitelist' $processBlock '(?s)P_AUTO_RETURN_TRANSACTION_TYPE\s*=>\s*CASE.*?L_AUTO_RETURN_TRANSACTION_TYPE'
Assert-Contains 'runtime validates expected return type' $processBlock 'L_RECEIPT_LINES\(I\)\.TRANSACTION_TYPE\s*<>\s*L_AUTO_RETURN_TRANSACTION_TYPE'
Assert-Contains 'reserve actual return transaction' $reserveCall 'P_RCV_TRANSACTION_ID\s*=>\s*L_RECEIPT_LINES\(I\)\.RCV_TRANSACTION_ID'
Assert-NotContains 'reserve must not use source receive' $reserveCall 'P_RCV_TRANSACTION_ID\s*=>\s*L_RECEIPT_LINES\(I\)\.SOURCE_RCV_TRANSACTION_ID'
Assert-Contains 'AP interface resolves source receive' $processBlock 'RT\.TRANSACTION_ID\s*=\s*L_RECEIPT_LINES\(I\)\.SOURCE_RCV_TRANSACTION_ID'
Assert-Contains 'AP interface uses resolved receive' $processBlock '(?s)INSERT\s+INTO\s+AP_INVOICE_LINES_INTERFACE\s*\(.*?RCV_TRANSACTION_ID.*?\)\s*VALUES\s*\(.*?L_IFACE_RCV_TRANSACTION_ID'
Assert-Contains 'all-or-nothing count check' $processBlock 'L_AUTO_RETURN_SUCCESS_COUNT\s*<>\s*L_AUTO_RETURN_EXPECTED_COUNT'
Assert-NotContains 'legacy auto RTV procedure' $packageText 'PROCEDURE\s+GET_AUTO_RTV_LINES'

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
    Write-Host 'FAIL V3.8 auto return transaction type static verification'
    $failures | ForEach-Object { Write-Host "- $_" }
    exit 1
}

Write-Host 'PASS V3.8 auto return transaction type static verification'
