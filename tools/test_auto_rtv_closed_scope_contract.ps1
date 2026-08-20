$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $PSScriptRoot
$packagePath = Join-Path $root 'pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck'
$packageText = Get-Content -LiteralPath $packagePath -Raw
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

# 1. GET_PO_RECEIPT_LINES 必须使用独立开关承载自动模式定向放开，不能复用负数全量放开开关。
Assert-Contains 'auto RTV closed-scope parameter' $packageText `
    "P_ALLOW_CLOSED_FOR_AUTO_RTV\s+IN\s+VARCHAR2\s+DEFAULT\s+'N'"

# 2. FINALLY CLOSED 必须是硬过滤，不能被负数或自动模式的 OR 分支绕过。
Assert-Contains 'PO header FINALLY CLOSED hard exclusion' $packageText `
    "NVL\(PH\.CLOSED_CODE,\s*'OPEN'\)\s*<>\s*'FINALLY CLOSED'"
Assert-Contains 'PO shipment FINALLY CLOSED hard exclusion' $packageText `
    "NVL\(PS\.CLOSED_CODE,\s*'OPEN'\)\s*<>\s*'FINALLY CLOSED'"

# 3. 自动模式只允许同期间存在 RETURN TO VENDOR 的同一发运行进入关闭状态例外。
Assert-Contains 'same shipment whitelist' $packageText `
    'RTV\.PO_LINE_LOCATION_ID\s*=\s*RT\.PO_LINE_LOCATION_ID'
Assert-Contains 'same-period RTV whitelist' $packageText `
    "RTV\.TRANSACTION_TYPE\s*=\s*'RETURN TO VENDOR'[\s\S]*TRUNC\(RTV\.TRANSACTION_DATE\)[\s\S]*BETWEEN\s+P_RECEIVE_START_DATE\s+AND\s+P_RECEIVE_END_DATE"

# 4. 主流程必须先取得 RTV 白名单，再查询正向候选，并且只在自动模式存在 RTV 时打开定向开关。
$mainStart = $packageText.IndexOf('-- ===== 12.A PO 接收匹配路径 =====')
$mainEnd = $packageText.IndexOf('-- 12.A.1.05 V3.0', $mainStart)
if ($mainStart -lt 0 -or $mainEnd -lt 0) {
    $failures.Add('cannot locate main auto transaction candidate block')
} else {
    $mainBlock = $packageText.Substring($mainStart, $mainEnd - $mainStart)
    $rtvCall = $mainBlock.IndexOf('GET_AUTO_RTV_LINES(')
    $receiptCall = $mainBlock.IndexOf('GET_PO_RECEIPT_LINES(')
    if ($rtvCall -lt 0 -or $receiptCall -lt 0 -or $rtvCall -gt $receiptCall) {
        $failures.Add('automatic mode must query GET_AUTO_RTV_LINES before GET_PO_RECEIPT_LINES')
    }
    Assert-Contains 'main auto RTV scoped flag' $mainBlock `
        "P_ALLOW_CLOSED_FOR_AUTO_RTV\s*=>\s*CASE[\s\S]*WHEN\s+L_AUTO_TXN_MODE[\s\S]*AND\s+L_AUTO_RTV_LINES\.COUNT\s*>\s*0\s+THEN\s+'Y'[\s\S]*ELSE\s+'N'"
}

if ($failures.Count -gt 0) {
    Write-Host 'FAIL auto RTV closed-scope contract verification'
    $failures | ForEach-Object { Write-Host "- $_" }
    exit 1
}

Write-Host 'PASS auto RTV closed-scope contract verification'
