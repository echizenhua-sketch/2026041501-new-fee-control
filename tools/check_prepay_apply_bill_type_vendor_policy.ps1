$ErrorActionPreference = 'Stop'

$packageFiles = @(
  'pkg/CUX_DOC_HEC_PCK.pck',
  'compile/code/package/CUX_DOC_HEC_PCK.pck',
  'compile/code/sql/130_pkg_CUX_DOC_HEC_PCK.pck.sql'
)

function U {
  param([int[]]$CodePoints)
  return -join ($CodePoints | ForEach-Object { [char]$_ })
}

$baoxiaodan = U 0x62A5,0x9500,0x5355
$jiekuandan = U 0x501F,0x6B3E,0x5355
$huankuandan = U 0x8FD8,0x6B3E,0x5355
$duigongzhifudan = U 0x5BF9,0x516C,0x652F,0x4ED8,0x5355
$duigongshoukuandan = U 0x5BF9,0x516C,0x6536,0x6B3E,0x5355
$yutidan = U 0x9884,0x63D0,0x5355

$privateTypes = @($baoxiaodan, $jiekuandan, $huankuandan)
$publicTypes = @($duigongzhifudan, $duigongshoukuandan, $yutidan)
$failures = New-Object System.Collections.Generic.List[string]

function Get-Utf8Content {
  param([string]$Path)
  return [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $Path)))
}

function Get-ParseBlock {
  param([string]$Content)

  $match = [regex]::Match(
    $Content,
    'PROCEDURE\s+PARSE_PREPAY_NUM_APPLY\b.*?END\s+PARSE_PREPAY_NUM_APPLY;',
    [System.Text.RegularExpressions.RegexOptions]::Singleline -bor [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
  )

  if (-not $match.Success) {
    return $null
  }

  return $match.Value
}

foreach ($path in $packageFiles) {
  if (-not (Test-Path -LiteralPath $path)) {
    $failures.Add("$path missing")
    continue
  }

  $content = Get-Utf8Content $path
  $block = Get-ParseBlock $content

  if ($null -eq $block) {
    $failures.Add("$path missing PARSE_PREPAY_NUM_APPLY block")
    continue
  }

  $billTypeRead = "X_APPLY_REC.BILL_TYPE            := JSON_EXT.GET_STRING(P_JSON_DATA, 'BILL_TYPE')"
  $vendorRead = "L_VENDOR_CODE                    := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_ID')"
  $billTypeIndex = $block.IndexOf($billTypeRead)
  $vendorIndex = $block.IndexOf($vendorRead)

  if ($billTypeIndex -lt 0) {
    $failures.Add("$path does not read BILL_TYPE before vendor policy")
  }

  if ($vendorIndex -lt 0) {
    $failures.Add("$path does not read input VENDOR_ID as supplier code")
  }

  if ($billTypeIndex -ge 0 -and $vendorIndex -ge 0 -and $billTypeIndex -gt $vendorIndex) {
    $failures.Add("$path reads BILL_TYPE after VENDOR_ID policy; cannot classify private/public before lookup")
  }

  foreach ($type in $privateTypes) {
    if ($block -notmatch [regex]::Escape($type)) {
      $failures.Add("$path missing private BILL_TYPE $type")
    }
  }

  foreach ($type in $publicTypes) {
    if ($block -notmatch [regex]::Escape($type)) {
      $failures.Add("$path missing public BILL_TYPE $type")
    }
  }

  $privatePattern = "(?s)X_APPLY_REC\.BILL_TYPE\s+IN\s*\([^\)]*$([regex]::Escape($baoxiaodan))[^\)]*$([regex]::Escape($jiekuandan))[^\)]*$([regex]::Escape($huankuandan))[^\)]*\).*?X_APPLY_REC\.VENDOR_ID\s*:=\s*NULL"
  if ($block -notmatch $privatePattern) {
    $failures.Add("$path does not force VENDOR_ID null for private bill types")
  }

  $publicPattern = "(?s)X_APPLY_REC\.BILL_TYPE\s+IN\s*\([^\)]*$([regex]::Escape($duigongzhifudan))[^\)]*$([regex]::Escape($duigongshoukuandan))[^\)]*$([regex]::Escape($yutidan))[^\)]*\)\s+AND\s+L_VENDOR_CODE\s+IS\s+NOT\s+NULL\s+THEN.*?SELECT\s+PV\.VENDOR_ID\s+INTO\s+X_APPLY_REC\.VENDOR_ID"
  if ($block -notmatch $publicPattern) {
    $failures.Add("$path does not limit vendor lookup to public bill types with provided VENDOR_ID")
  }
}

if ($failures.Count -gt 0) {
  Write-Host 'Prepay apply BILL_TYPE vendor policy check failed:'
  foreach ($failure in $failures) {
    Write-Host " - $failure"
  }
  exit 1
}

Write-Host 'Prepay apply BILL_TYPE vendor policy check passed.'