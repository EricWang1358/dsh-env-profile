<#
.SYNOPSIS
  Read-only audit: report what this machine has, compared to the env-profile baseline.
.DESCRIPTION
  Writes nothing. Prints proxy clients, services, autostarts, adapters, DNS servers,
  default routes, listening ports, timezone, egress, Clash Verge DNS settings and
  FAswitch profiles/accounts.
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/audit.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'SilentlyContinue'

function Sec([string]$t) { Write-Host ''; Write-Host ('== ' + $t + ' ==') }
function Note([string]$t) { Write-Host ('  ' + $t) }

Sec 'OS / shell'
Note ((Get-CimInstance Win32_OperatingSystem).Caption)
Note ('PowerShell ' + $PSVersionTable.PSVersion)
Note ('elevated: ' + ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator))

Sec 'Proxy clients (processes)'
$procs = Get-Process | Where-Object { $_.ProcessName -match 'clash|mihomo|verge|FAswitch|sing-box|v2ray|xray' }
if ($procs) { $procs | Format-Table -AutoSize ProcessName, Id | Out-String -Width 120 | Write-Host }
else { Note 'none running' }

Sec 'Proxy clients (installed)'
$cands = @(
  'C:\Program Files\Clash Verge\clash-verge.exe',
  'C:\Program Files\Clash-Neo\clash-neo.exe',
  'D:\Network\Clash.for.Windows-0.20.15-win\Clash for Windows.exe',
  'C:\Program Files\FAswitch\FAswitch.exe'
)
foreach ($c in $cands) {
  if (Test-Path $c) {
    $v = (Get-Item $c).VersionInfo.ProductVersion
    Note ('FOUND ' + $c + '  version=' + $v)
  }
}

Sec 'Services'
Get-Service | Where-Object { $_.Name -match 'clash|verge|mihomo' } |
  Format-Table -AutoSize Name, Status, StartType | Out-String -Width 120 | Write-Host

Sec 'Autostart (task / run key / startup folder)'
Get-ScheduledTask | Where-Object { $_.TaskName -match 'clash|verge|neo|FAswitch' } |
  Format-Table -AutoSize TaskName, State | Out-String -Width 120 | Write-Host
foreach ($k in 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run') {
  $item = Get-ItemProperty $k
  if ($item) {
    foreach ($p in $item.PSObject.Properties) {
      if ($p.Name -notlike 'PS*' -and $p.Value -match 'clash|verge|FAswitch') { Note ($k + ' :: ' + $p.Name + ' = ' + $p.Value) }
    }
  }
}
Get-ChildItem "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup" | ForEach-Object { Note ('startup: ' + $_.Name) }

Sec 'Adapters (Up)'
Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } |
  Format-Table -AutoSize Name, InterfaceDescription | Out-String -Width 140 | Write-Host

Sec 'Default routes'
Get-NetRoute -DestinationPrefix '0.0.0.0/0' |
  Format-Table -AutoSize InterfaceAlias, NextHop, InterfaceMetric | Out-String -Width 120 | Write-Host

Sec 'DNS servers per interface'
Get-DnsClientServerAddress -AddressFamily IPv4 |
  Where-Object { $_.ServerAddresses.Count -gt 0 } |
  Format-Table -AutoSize InterfaceAlias, ServerAddresses | Out-String -Width 140 | Write-Host

Sec 'Listening ports of interest'
Get-NetTCPConnection -State Listen |
  Where-Object { $_.LocalPort -in 53, 7890, 7891, 7892, 7897, 7898, 9090, 9097, 17900 } |
  Format-Table -AutoSize LocalAddress, LocalPort, OwningProcess | Out-String -Width 120 | Write-Host

Sec 'Timezone'
Note ((Get-TimeZone).Id)

Sec 'Egress'
$j = & curl.exe -s --max-time 12 https://ipinfo.io/json 2>$null
if ($j) { Note $j } else { Note 'lookup failed' }

Sec 'Clash Verge config'
$vd = Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev'
if (Test-Path $vd) {
  $vy = Get-Content (Join-Path $vd 'verge.yaml') -Raw
  if ($vy -match 'enable_tun_mode:\s*(\S+)') { Note ('enable_tun_mode = ' + $Matches[1]) }
  if ($vy -match 'profile_dns_settings:([\s\S]{0,400})') { Note ('profile_dns_settings present: ' + ($Matches[1] -replace '\s+', ' ').Trim()) }
  $rt = Join-Path $vd 'clash-verge.yaml'
  if (Test-Path $rt) {
    $lines = Get-Content $rt
    $s = -1
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^dns:\s*$') { $s = $i; break } }
    if ($s -ge 0) {
      Note 'runtime dns:'
      for ($i = $s; $i -lt $lines.Count; $i++) {
        if ($i -gt $s -and $lines[$i] -match '^\S') { break }
        if ($lines[$i] -match '^(\s*(respect-rules|nameserver|default-nameserver|proxy-server-nameserver|direct-nameserver|listen):|\s*- https?:|\s{4}\S)') { Note ('  ' + $lines[$i]) }
      }
    }
  }
} else { Note 'Clash Verge data dir not found' }

Sec 'FAswitch'
$fd = Join-Path $env:LOCALAPPDATA 'FAswitch\Data'
if (Test-Path $fd) {
  Note ('data root: ' + $fd)
  Get-ChildItem (Join-Path $fd 'profiles') -Directory | ForEach-Object { Note ('profile: ' + $_.Name) }
  $acc = Get-ChildItem (Join-Path $fd 'profiles') -Recurse -Filter accounts.json
  foreach ($a in $acc) {
    $data = Get-Content $a.FullName -Raw | ConvertFrom-Json
    $profile = Split-Path (Split-Path $a.FullName -Parent) -Leaf
    foreach ($client in $data.accounts.PSObject.Properties) {
      foreach ($item in $client.Value) {
        Note ('  [' + $profile + '] ' + $client.Name + ' / ' + $item.label + '  engine=' + $item.browser_engine)
      }
    }
  }
} else { Note 'FAswitch data dir not found' }

Sec 'Clients'
Get-Process claude, codex | Format-Table -AutoSize ProcessName, Id | Out-String -Width 120 | Write-Host
Get-CimInstance Win32_Process | Where-Object { $_.Name -in @('claude.exe', 'codex.exe') } | ForEach-Object {
  if ($_.CommandLine -match '--proxy-server=(\S+)') { Note ('PID ' + $_.ProcessId + ' proxy=' + $Matches[1]) }
}

Sec 'Git proxy'
Note ('http.proxy = ' + (git config --global --get http.proxy))
