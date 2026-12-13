cls
# Export-TradingViewScripts.ps1
# Bulk-exports every saved Pine script in your TradingView account to .txt files.
# Uses the undocumented pine-facade endpoint the Pine Editor uses. May break without notice.
#
# Get your cookies: log in at tradingview.com > F12 > Application (Chrome) / Storage (Firefox)
#   > Cookies > https://www.tradingview.com > copy values of 'sessionid' and 'sessionid_sign'.
# Treat these like a password. Log out afterwards to invalidate them.

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$BaseDir = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$OutDir  = Join-Path $BaseDir ("TradingView_Export_" + (Get-Date -Format 'yyyyMMdd_HHmmss'))
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null

$SessionId   = Read-Host 'sessionid cookie value'
$SessionSign = Read-Host 'sessionid_sign cookie value (Enter if none)'

if ([string]::IsNullOrWhiteSpace($SessionId)) {
    Write-Host 'sessionid is required.' -ForegroundColor Red
    return
}

$Session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
foreach ($domain in '.tradingview.com', 'pine-facade.tradingview.com') {
    $Session.Cookies.Add((New-Object System.Net.Cookie('sessionid', $SessionId.Trim(), '/', $domain)))
    if (-not [string]::IsNullOrWhiteSpace($SessionSign)) {
        $Session.Cookies.Add((New-Object System.Net.Cookie('sessionid_sign', $SessionSign.Trim(), '/', $domain)))
    }
}

$Headers = @{
    'Origin'     = 'https://www.tradingview.com'
    'Referer'    = 'https://www.tradingview.com/'
    'User-Agent' = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0 Safari/537.36'
    'Accept'     = 'application/json'
}

$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Get-SafeName([string]$Name) {
    $invalid = [IO.Path]::GetInvalidFileNameChars() -join ''
    $clean = ($Name -replace "[$([Regex]::Escape($invalid))]", '_').Trim()
    if ($clean.Length -gt 120) { $clean = $clean.Substring(0, 120) }
    if (-not $clean) { $clean = 'unnamed' }
    return $clean
}

# --- List saved scripts ---
Write-Host 'Fetching script list...'
$ListUrl = 'https://pine-facade.tradingview.com/pine-facade/list/?filter=saved'
$List = Invoke-RestMethod -Uri $ListUrl -WebSession $Session -Headers $Headers -Method Get

if ($List -isnot [array]) {
    if ($List.PSObject.Properties.Name -contains 'result') { $List = @($List.result) } else { $List = @($List) }
}

if ($List.Count -eq 0) {
    Write-Host 'No scripts returned. Cookie likely invalid/expired, or endpoint changed.' -ForegroundColor Red
    return
}
Write-Host ("Found {0} scripts." -f $List.Count)

# --- Download each ---
$Index    = New-Object System.Collections.Generic.List[object]
$UsedName = @{}
$Ok = 0; $Fail = 0

foreach ($s in $List) {
    $id   = [string]$s.scriptIdPart
    $name = if ($s.scriptName) { [string]$s.scriptName } else { $id }
    $ver  = if ($s.version) { [string]$s.version } else { 'last' }

    $base = Get-SafeName $name
    if ($UsedName.ContainsKey($base)) { $base = "{0}__{1}" -f $base, (Get-SafeName ($id -replace '^.*;', '')) }
    $UsedName[$base] = $true
    $file = Join-Path $OutDir ($base + '.txt')

    $url = 'https://pine-facade.tradingview.com/pine-facade/get/{0}/{1}' -f [Uri]::EscapeDataString($id), $ver
    try {
        $r = Invoke-RestMethod -Uri $url -WebSession $Session -Headers $Headers -Method Get
        $src = $r.source
        if (-not $src -and $ver -ne 'last') {
            $url = 'https://pine-facade.tradingview.com/pine-facade/get/{0}/last' -f [Uri]::EscapeDataString($id)
            $r = Invoke-RestMethod -Uri $url -WebSession $Session -Headers $Headers -Method Get
            $src = $r.source
        }
        if (-not $src) { throw 'Empty source in response' }

        [IO.File]::WriteAllText($file, $src, $Utf8NoBom)
        $Ok++
        Write-Host ("[OK]   {0}" -f $name) -ForegroundColor Green
        $Index.Add([pscustomobject]@{ Name = $name; ScriptId = $id; Version = $ver; File = (Split-Path $file -Leaf); Status = 'OK'; Error = '' })
    }
    catch {
        $Fail++
        Write-Host ("[FAIL] {0} - {1}" -f $name, $_.Exception.Message) -ForegroundColor Yellow
        $Index.Add([pscustomobject]@{ Name = $name; ScriptId = $id; Version = $ver; File = ''; Status = 'FAIL'; Error = $_.Exception.Message })
    }
    Start-Sleep -Milliseconds 300   # be polite, avoid rate limiting
}

$Index | Export-Csv -Path (Join-Path $OutDir '_index.csv') -NoTypeInformation -Encoding UTF8

Write-Host ''
Write-Host ("Done. OK: {0}  Failed: {1}" -f $Ok, $Fail)
Write-Host ("Output: {0}" -f $OutDir)
