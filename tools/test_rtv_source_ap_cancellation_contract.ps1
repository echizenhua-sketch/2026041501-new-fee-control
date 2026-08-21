$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$sourcePath = Join-Path $root 'pkg/CUX_PROCESS_DOC_HEC_UTIL_PKG.pck'
$source = Get-Content -LiteralPath $sourcePath -Raw

$functionStart = $source.IndexOf('FUNCTION GET_PO_RCV_OCCUPIED_QTY(')
$functionEnd = $source.IndexOf('END GET_PO_RCV_OCCUPIED_QTY;', $functionStart)
if ($functionStart -lt 0 -or $functionEnd -lt $functionStart) {
    throw "GET_PO_RCV_OCCUPIED_QTY body was not found: $sourcePath"
}

$functionBody = $source.Substring($functionStart, $functionEnd - $functionStart)
$sourceMatchCount = ([regex]::Matches($functionBody, 'AIL\.RCV_TRANSACTION_ID\s*=\s*L_SOURCE_RCV_TRANSACTION_ID')).Count

$checks = @(
    [pscustomobject]@{
        Name = 'private source transaction resolver exists'
        Pass = $source -match 'FUNCTION\s+GET_RCV_SOURCE_TRANSACTION_ID\s*\('
    }
    [pscustomobject]@{
        Name = 'resolver walks the RCV parent chain'
        Pass = $source -match 'CONNECT BY\s+NOCYCLE[\s\S]*PARENT_TRANSACTION_ID[\s\S]*TRANSACTION_ID'
    }
    [pscustomobject]@{
        Name = 'resolver selects RECEIVE or MATCH source'
        Pass = $source -match "TRANSACTION_TYPE\s+IN\s*\('RECEIVE',\s*'MATCH'\)"
    }
    [pscustomobject]@{
        Name = 'occupied query resolves the source transaction'
        Pass = $functionBody -match 'L_SOURCE_RCV_TRANSACTION_ID\s*:=\s*GET_RCV_SOURCE_TRANSACTION_ID'
    }
    [pscustomobject]@{
        Name = 'active and canceled AP branches use the source transaction'
        Pass = $sourceMatchCount -ge 2
    }
)

$failed = @($checks | Where-Object { -not $_.Pass })
foreach ($check in $checks) {
    if ($check.Pass) {
        Write-Host "PASS: $($check.Name)"
    } else {
        Write-Host "FAIL: $($check.Name)"
    }
}

if ($failed.Count -gt 0) {
    throw "RTV source/AP cancellation contract failed: $($failed.Count) check(s)"
}

Write-Host 'SUMMARY: PASS=5 FAIL=0'
