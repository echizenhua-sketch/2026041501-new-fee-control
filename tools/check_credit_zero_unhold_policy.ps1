# Offline contract for HEC credit zero payments. No connection or payment is made.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$file = 'CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG.pck'
$pkg = Join-Path $root "pkg/$file"
$source = Get-Content -LiteralPath $pkg -Raw -Encoding UTF8
$sql = (($source -replace '(?s)/\*.*?\*/|--[^\r\n]*', '') -replace '\s+', ' ')

function Require-Order([string]$text, [string[]]$steps) {
    $start = 0
    foreach ($step in $steps) {
        $pos = $text.IndexOf($step, $start, [StringComparison]::OrdinalIgnoreCase)
        if ($pos -lt 0) { throw "Missing or out of order: $step" }
        $start = $pos + $step.Length
    }
}

$direction = [regex]::Match($sql, 'PROCEDURE VALIDATE_SCHEDULE_DIRECTION\(.*?END VALIDATE_SCHEDULE_DIRECTION;').Value
Require-Order $direction @("HOLD_FLAG = 'Y'", 'CUX_PAYMENT_SCHEDULES CPS', 'FOR UPDATE OF CPS.FROZEN_FLAG NOWAIT',
    'L_UNHOLD_COUNT := L_UNHOLD_COUNT + 1', 'L_MERGE_REMAINING :=', 'P_EXPECT_SIGN > 0', 'P_EXPECT_SIGN < 0')
foreach ($guard in @('CPS.SOURCE_CODE = G_DOC_SOURCE', 'CPS.ORG_ID = L_COMPANY_CODE', 'CPS.EXPENSE_DOC_NUM =',
    'CPS.SOURCE_ID = APS.ATTRIBUTE2', 'CPS.APS_PAYMENT_NUM IS NULL OR CPS.APS_PAYMENT_NUM = APS.PAYMENT_NUM',
    "CPS.FROZEN_FLAG = 'Y'", "CPS.UPDATE_FLAG = 'N'", 'G_PAY_STATUS_SUCCESS', 'CPS.PAYMENT_RESULT_STATUS IS NULL',
    'APS.LAST_UPDATED_BY = APS.CREATED_BY', 'APS.LAST_UPDATE_DATE = APS.CREATION_DATE',
    'CPS.PAYMENT_AMOUNT = APS.AMOUNT_REMAINING', 'NO_DATA_FOUND', 'TOO_MANY_ROWS')) {
    if (!$direction.Contains($guard)) { throw "Missing frozen source guard: $guard" }
}
if ($direction -match '\b(COMMIT|ROLLBACK|UPDATE AP_PAYMENT_SCHEDULES_ALL)\b') { throw 'Preflight must not unhold or commit' }

$release = [regex]::Match($sql, 'PROCEDURE RELEASE_HEC_HOLDS\(.*?END RELEASE_HEC_HOLDS;').Value
Require-Order $release @("HOLD_FLAG = 'Y'", 'UPDATE AP_PAYMENT_SCHEDULES_ALL APS', "SET APS.HOLD_FLAG = 'N'",
    'WHERE APS.INVOICE_ID =', 'APS.PAYMENT_NUM =', "APS.HOLD_FLAG = 'Y'", 'APS.AMOUNT_REMAINING =',
    'SQL%ROWCOUNT <> 1', 'RAISE_APPLICATION_ERROR(')
$assignments = [regex]::Match($release, 'UPDATE AP_PAYMENT_SCHEDULES_ALL APS SET (.*?) WHERE ').Groups[1].Value
if (!$assignments -or $assignments -match '\b(GROSS_AMOUNT|AMOUNT_REMAINING)\b' -or
    $release -match 'COMMIT|ROLLBACK|RAISE_ERROR\(|AUTONOMOUS_TRANSACTION') {
    throw 'Unhold must not change amounts or finish the transaction'
}

$main = $sql.Substring($sql.IndexOf('END INSERT_INVOICE_PAYMENT;'))
Require-Order $main @('VALIDATE_SCHEDULE_DIRECTION(P_INV_LINES => L_POS_INV_LINES',
    'VALIDATE_SCHEDULE_DIRECTION(P_INV_LINES => L_CREDIT_INV_LINES', 'VALIDATE_NO_PREPAY_DISTS(P_INV => L_POS_INV',
    'VALIDATE_NO_PREPAY_DISTS(P_INV => L_CREDIT_INV', 'ROUND(L_TOTAL_REMAINING, 2) <> 0', 'IF L_UNHOLD_COUNT > 0',
    'L_DUP_COUNT > 0', "GPS.CLOSING_STATUS = 'O'", 'FIND_STRICT_VIRTUAL_BANK(', 'RESOLVE_DOC_SEQUENCE(',
    'RELEASE_HEC_HOLDS(L_POS_INV_LINES', 'RELEASE_HEC_HOLDS(L_CREDIT_INV_LINES', 'INSERT INTO AP_CHECKS_ALL',
    'INSERT_INVOICE_PAYMENT(L_POS_INV_LINES(I))', 'INSERT_INVOICE_PAYMENT(L_CREDIT_INV_LINES(I))',
    'AP_ACCOUNTING_CREDIT_ZERO_PAY(L_CHECK_ID)', "P_DO_COMMIT => 'N'", 'COMMIT;', 'EXCEPTION WHEN OTHERS THEN ROLLBACK;',
    'UPDATE_CREDIT_ZERO_PAY_STATUS(', "P_DO_COMMIT => 'Y'")
$pair = $main.Substring($main.IndexOf('IF L_UNHOLD_COUNT > 0'), $main.IndexOf('INTO L_DUP_COUNT') - $main.IndexOf('IF L_UNHOLD_COUNT > 0'))
foreach ($guard in @('L_POS_INV.INVOICE_ID', 'L_CREDIT_INV.INVOICE_ID', "NVL(APS.ATTRIBUTE1, 'N') = 'N'",
    "APS.PAYMENT_STATUS_FLAG = 'N'", 'APS.CHECKRUN_ID IS NULL', 'APS.IBY_HOLD_REASON IS NULL',
    'AP_HOLDS_ALL', 'RELEASE_LOOKUP_CODE IS NULL', 'L_SAFE_COUNT <> L_SCHEDULE_COUNT')) {
    if (!$pair.Contains($guard)) { throw "Missing pair guard: $guard" }
}
$start = $main.IndexOf('RELEASE_HEC_HOLDS(L_POS_INV_LINES')
$payment = $main.Substring($start, $main.IndexOf('EXCEPTION WHEN OTHERS THEN ROLLBACK;', $start) - $start)
if ([regex]::Matches($payment, '\bCOMMIT;').Count -ne 1 -or $payment -match 'RAISE_ERROR\(|COMMIT_STATUS|\bRETURN;') {
    throw 'An early exit or error commit can retain a partial unhold'
}
foreach ($copy in @("compile/code/package/$file", "compile/code/sql/153_pkg_$file.sql")) {
    if ((Get-FileHash $pkg).Hash -ne (Get-FileHash (Join-Path $root $copy)).Hash) { throw "Unsynced: $copy" }
}
'PASS: HEC source, both invoice roles, pair guards, late unhold, rollback and compile copies'
