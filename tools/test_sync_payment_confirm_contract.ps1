[CmdletBinding()]
param(
    [string]$Root = ''
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($Root)) {
    $Root = Split-Path -Parent $PSScriptRoot
}

function Assert-Contract {
    param(
        [bool]$Condition,
        [string]$Message
    )

    if (-not $Condition) {
        throw "FAIL: $Message"
    }

    Write-Host "PASS: $Message"
}

$payPath = Join-Path $Root 'pkg\CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck'
$pubPath = Join-Path $Root 'pkg\CUX_ERP_2_HEC_PUB.pck'
$payText = Get-Content -Raw -LiteralPath $payPath
$pubText = Get-Content -Raw -LiteralPath $pubPath

Assert-Contract ($payText -match 'L_RETURN_MSG\s+CLOB;') `
    'caller keeps HTTP response in CLOB'
Assert-Contract ($payText -match 'FOR REC IN CUR_PAYMENT_CONFIRM LOOP') `
    'candidate cursor is processed by a record loop'
Assert-Contract ($payText -match "L_JSON_BODY\s*:=\s*'\['\s*\|\|\s*'\{'") `
    'each request starts as a one-element JSON array'
Assert-Contract ($payText -match "\|\|\s*'\]'\s*;") `
    'each request closes as a one-element JSON array'
Assert-Contract ($payText -notmatch 'IF\s+L_RECORD_COUNT\s*>\s*1') `
    'batch comma aggregation was removed'

$loopStart = $payText.IndexOf('FOR REC IN CUR_PAYMENT_CONFIRM LOOP')
$loopEnd = $payText.IndexOf('END LOOP;', $loopStart)
$postCall = $payText.IndexOf('CUX_ERP_2_HEC_PUB.SEND_HTTP_POST4', $loopStart)
Assert-Contract ($loopStart -ge 0 -and $loopEnd -gt $loopStart -and $postCall -gt $loopStart -and $postCall -lt $loopEnd) `
    'HTTP call is inside the record loop'

Assert-Contract ($payText -match 'L_TECH_FAIL_CNT\s+NUMBER') `
    'technical failures have a separate counter'
Assert-Contract ($payText -match 'L_FAIL_TOTAL_CNT\s+NUMBER') `
    'total failures are reported'
Assert-Contract ($payText -match "L_IS_SUCCESS\s*=\s*'true'") `
    'success response is recognized explicitly'
Assert-Contract ($payText -match "L_RESULT_STATUS\s*:=\s*'ERROR'") `
    'business failure maps to ERROR'
Assert-Contract ($payText -match 'PAYMENT_RESULT_MESSAGE\s*=\s*L_ERROR_MESSAGE') `
    'business error message is persisted'
Assert-Contract ($payText -match "RETCODE\s*:=\s*'2'") `
    'technical failures map to RETCODE 2'
Assert-Contract ($payText -match "RETCODE\s*:=\s*'1'") `
    'business failures map to RETCODE 1'
Assert-Contract ($payText -match 'FREE_TEMP_CLOB\(L_RETURN_MSG\)') `
    'response temporary CLOB is released per record'

$techStart = $payText.IndexOf('HTTP/')
$techElse = $payText.IndexOf('ELSE', $techStart)
$techBlock = if ($techStart -ge 0 -and $techElse -gt $techStart) {
    $payText.Substring($techStart, $techElse - $techStart)
} else {
    ''
}
Assert-Contract ($techBlock -notmatch 'UPDATE\s+CUX_PAYMENT_SCHEDULES') `
    'technical HTTP failures do not update business status'

Assert-Contract (($pubText -split 'X_RETURN_MSG\s+OUT\s+CLOB').Count -ge 3) `
    'HTTP helper spec and body both return CLOB'
Assert-Contract ($pubText -match 'UTL_HTTP\.READ_RAW\(RESP, L_RESPONSE_RAW, 32767\)') `
    'HTTP response is read as raw chunks'
Assert-Contract ($pubText -match 'UTL_HTTP\.END_OF_BODY') `
    'HTTP response is read until END_OF_BODY'
Assert-Contract ($pubText -match 'DBMS_LOB\.WRITEAPPEND\(L_RESPONSE_BLOB') `
    'response chunks are accumulated in BLOB'
Assert-Contract ($pubText -match 'DBMS_LOB\.CONVERTTOCLOB') `
    'raw response bytes are converted to CLOB'
Assert-Contract ($pubText -match "NLS_CHARSET_ID\('AL32UTF8'\)") `
    'UTF-8 response bytes keep Chinese text intact'

Write-Host 'Contract test completed.'
