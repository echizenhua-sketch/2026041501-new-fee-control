param(
    [string]$PackagePath = (Join-Path $PSScriptRoot '..\pkg\CUX_REIMB_PAY_TO_REC_PKG.pck')
)

$ErrorActionPreference = 'Stop'

$source = Get-Content -LiteralPath $PackagePath -Raw
$mainStart = $source.LastIndexOf('PROCEDURE MAIN(ERRBUF', [System.StringComparison]::OrdinalIgnoreCase)
if ($mainStart -lt 0) {
    throw 'Package body MAIN definition was not found.'
}

$mainEnd = $source.IndexOf('END MAIN;', $mainStart, [System.StringComparison]::OrdinalIgnoreCase)
if ($mainEnd -lt 0) {
    throw 'Package body MAIN end marker was not found.'
}

$mainBody = $source.Substring($mainStart, $mainEnd - $mainStart + 'END MAIN;'.Length)
$reimbCall = $mainBody.IndexOf('PROCESS_REQUEST(', [System.StringComparison]::OrdinalIgnoreCase)
$prepayCall = $mainBody.IndexOf('PROCESS_PREPAY_REQUEST(', [System.StringComparison]::OrdinalIgnoreCase)

if ($reimbCall -lt 0 -or $prepayCall -lt 0 -or $prepayCall -le $reimbCall) {
    throw 'MAIN must call PROCESS_REQUEST first and PROCESS_PREPAY_REQUEST second.'
}

$requiredMainTokens = @(
    'L_REIMB_RETCODE',
    'L_REIMB_MSG',
    'L_PREPAY_RETCODE',
    'L_PREPAY_MSG',
    'L_FINAL_RETCODE',
    "IF L_REIMB_RETCODE <> '2' THEN",
    'GREATEST(TO_NUMBER(L_REIMB_RETCODE)',
    '[应付路径]',
    '[预付路径]'
)

foreach ($token in $requiredMainTokens) {
    if ($mainBody.IndexOf($token, [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
        throw "MAIN unified-entry contract is missing token: $token"
    }
}

$prepayBusinessFailurePattern = "(?s)ELSIF\s+L_ERR_CNT\s*>=\s*L_TOTAL_CNT\s+THEN.*?RETCODE\s*:=\s*'1'\s*;"
if (-not [regex]::IsMatch($source, $prepayBusinessFailurePattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
    throw 'PROCESS_PREPAY_REQUEST must return RETCODE=1 when all rows fail for business reasons.'
}

$reimbBusinessFailurePattern = "(?s)L_RETURN_STATUS\s*=\s*FND_API\.G_RET_STS_ERROR\s+THEN\s+L_REIMB_RETCODE\s*:=\s*'1'\s*;"
if (-not [regex]::IsMatch($mainBody, $reimbBusinessFailurePattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
    throw 'MAIN must map PROCESS_REQUEST business failure E to warning RETCODE=1.'
}

$unexpectedFailurePattern = "(?s)L_RETURN_STATUS\s*=\s*FND_API\.G_RET_STS_UNEXP_ERROR\s+THEN\s+L_REIMB_RETCODE\s*:=\s*'2'\s*;"
if (-not [regex]::IsMatch($mainBody, $unexpectedFailurePattern, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
    throw 'MAIN must map PROCESS_REQUEST unexpected/public-environment failure U to RETCODE=2.'
}

$companyMessageMatch = [regex]::Match($source, "X_MSG_DATA\s*:=\s*P_COM\s*\|\|", [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
if (-not $companyMessageMatch.Success) {
    throw 'PROCESS_REQUEST company validation message assignment was not found.'
}

$companyRaise = $source.IndexOf('RAISE FND_API.G_EXC_UNEXPECTED_ERROR;', $companyMessageMatch.Index, [System.StringComparison]::OrdinalIgnoreCase)
$companyMessagePush = $source.IndexOf('FND_MSG_PUB.ADD_EXC_MSG(', $companyMessageMatch.Index, [System.StringComparison]::OrdinalIgnoreCase)
if ($companyMessagePush -lt 0 -or $companyRaise -lt 0 -or $companyMessagePush -ge $companyRaise) {
    throw 'PROCESS_REQUEST company validation must push X_MSG_DATA to FND_MSG_PUB before raising the public-environment error.'
}

$companyValidationBlock = $source.Substring($companyMessagePush, $companyRaise - $companyMessagePush)
if ($companyValidationBlock.IndexOf('P_ERROR_TEXT     => SUBSTRB(X_MSG_DATA, 1, 240)', [System.StringComparison]::OrdinalIgnoreCase) -lt 0) {
    throw 'PROCESS_REQUEST company validation must push the current X_MSG_DATA text to FND_MSG_PUB.'
}

Write-Output 'PASS: DEDPAY unified MAIN entry contract is present.'
