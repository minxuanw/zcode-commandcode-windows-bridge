# cmdcode-proxy watchdog (single service).
# cmdcode-proxy 看门狗（单个服务）。
# Singleton via mutex. Every 5s: if port 8799 is down, revive via explorer-delegated hidden vbs.
# 互斥锁单例。每 5 秒巡检一次：8799 端口不在线时，经 explorer 委托的隐藏 vbs 拉起服务。
# Start at logon: copy the Startup shortcut commands in README, or run watchdog-launch.vbs manually.
# 开机自启：在 Startup 目录放指向 watchdog-launch.vbs 的快捷方式，或手动运行该脚本。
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
# 无 WMI 的分离启动：委托给 explorer（不在任何工具调用的进程树里），
# 由它运行隐藏的 vbs 启动器（窗口样式 0 => 无窗口、无任务栏图标）。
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
