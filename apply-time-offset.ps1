$ErrorActionPreference = "Continue"

$CiRoot       = $PSScriptRoot
$SettingsPath = Join-Path $CiRoot "data\Settings.json"
if (-not (Test-Path $SettingsPath)) {
    $SettingsPath = Join-Path $CiRoot "Settings.json"
}
$ExePath = Join-Path $CiRoot "ClassIsland.exe"
$LogPath = Join-Path $CiRoot "time-offset.log"

function Write-Log($msg) {
    try {
        Add-Content -LiteralPath $LogPath -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')  $msg" -Encoding UTF8
    } catch {}
}

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
} catch {}

# 1. 先停 CI，防止它退出时把旧设置写回
$proc = Get-Process -Name "ClassIsland" -ErrorAction SilentlyContinue
if ($proc) {
    $proc | Stop-Process -Force
    Start-Sleep -Seconds 1
    Write-Log "Stopped running ClassIsland"
}

# 2. 拉取 time-offset.json，带时间戳防缓存
$rawUrl = "https://raw.githubusercontent.com/FurryNanhan/classisland-mgmt-cfg/main/time-offset.json"
$cacheBust = "?t=" + (Get-Date).Ticks
$prefixes = @(
    "https://gh-proxy.com/",
    "https://ghproxy.net/",
    "https://githubproxy.cc/"
)

$newOffset = $null
foreach ($p in $prefixes) {
    try {
        $url = $p + $rawUrl + $cacheBust
        $resp = Invoke-WebRequest -Uri $url -TimeoutSec 4 -UseBasicParsing
        if ($resp.StatusCode -eq 200) {
            $cfg = $resp.Content | ConvertFrom-Json
            $val = $cfg.TimeOffsetSeconds
            if ($null -ne $val -and "$val" -match '^-?\d+(\.\d+)?$') {
                $newOffset = [double]$val
                Write-Log "Fetched TimeOffsetSeconds=$newOffset via $p"
                break
            } else {
                Write-Log "Invalid TimeOffsetSeconds from $p : $val"
            }
        }
    } catch {
        Write-Log "Fetch failed via $p : $($_.Exception.Message)"
    }
}

if ($null -eq $newOffset) {
    Write-Log "All mirrors failed, keep existing Settings"
} elseif (Test-Path $SettingsPath) {
    try {
        $text = [System.IO.File]::ReadAllText($SettingsPath, [System.Text.Encoding]::UTF8)
        $pattern = '("TimeOffsetSeconds"\s*:\s*)(-?\d+(?:\.\d+)?)'

        if ($text -match $pattern) {
            $oldText = $Matches[2]
            $newStr = $newOffset.ToString([System.Globalization.CultureInfo]::InvariantCulture)
            $newText = [regex]::Replace($text, $pattern, ('${1}' + $newStr))

            if ($newText -ne $text) {
                $null = $newText | ConvertFrom-Json
                Copy-Item -LiteralPath $SettingsPath -Destination "$SettingsPath.bak" -Force
                $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
                [System.IO.File]::WriteAllText($SettingsPath, $newText, $utf8NoBom)
                Write-Log "Updated TimeOffsetSeconds: $oldText -> $newStr"
            } else {
                Write-Log "TimeOffsetSeconds unchanged: $oldText"
            }
        } else {
            Write-Log "TimeOffsetSeconds field not found"
        }
    } catch {
        Write-Log "Update Settings failed: $($_.Exception.Message)"
    }
} else {
    Write-Log "Settings.json not found: $SettingsPath"
}

# 3. 最后启动 CI
if ((Test-Path $ExePath) -and -not (Get-Process -Name "ClassIsland" -ErrorAction SilentlyContinue)) {
    Start-Process -FilePath $ExePath -WorkingDirectory $CiRoot
    Write-Log "Started ClassIsland"
}