# cmdcode-proxy watchdog (single service).
# Singleton via mutex. Every 5s: if port 8799 is down, revive via explorer-delegated hidden vbs.
# Start at logon: copy the Startup shortcut commands in README, or run watchdog-launch.vbs manually.
$root = Split-Path -Parent $PSScriptRoot
$logDir = Join-Path $root 'logs'
$log = Join-Path $logDir 'watchdog.log'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null

$mutex = New-Object System.Threading.Mutex($false, 'ZcodeCmdcodeWatchdog')
if (-not $mutex.WaitOne(0)) { exit }

function Log($m) { Add-Content $log "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $m" -Encoding UTF8 }

function Test-PortListening($port) {
    return ((Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) -ne $null)
}

# Detached spawn WITHOUT WMI: delegate to explorer (outside any tool-call job tree),
# which runs the hidden vbs launcher (Run windowStyle 0 => no window, no taskbar icon).
function Spawn-Detached($vbsPath) {
    try {
        Start-Process -FilePath 'explorer.exe' -ArgumentList ('"' + $vbsPath + '"')
    } catch {
        Log ("spawn error: $($_.Exception.Message) :: $vbsPath")
    }
}

$proxyVbs = Join-Path $PSScriptRoot 'proxy-launch.vbs'
$lastSpawn = $null

Log 'cmdcode watchdog started (5s patrol, port 8799)'

while ($true) {
    try {
        if (-not (Test-PortListening 8799)) {
            $elapsed = if ($lastSpawn) { ((Get-Date) - $lastSpawn).TotalSeconds } else { [double]::PositiveInfinity }
            if ($elapsed -ge 15) {
                $lastSpawn = Get-Date
                Log '8799 down -> spawning proxy'
                Spawn-Detached $proxyVbs
            }
        }
    } catch {
        Log ("loop error: $($_.Exception.Message)")
    }
    Start-Sleep -Seconds 5
}
