<#
.SYNOPSIS
  Verify that egress, DNS path, TUN and the FAswitch listener are consistent.
.DESCRIPTION
  Read-only. Runs five checks and exits non-zero if any fails:
    1. exactly one TUN client owns the default route
    2. egress country
    3. ECS country seen by an authoritative DNS
    4. FAswitch profile listener is up
    5. domestic and foreign connectivity
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File scripts/verify.ps1 -ProfilePort 17900 -Expect TW
#>
[CmdletBinding()]
param(
  [int]$ProfilePort = 17900,
  [string]$Expect = '',
  [int]$TimeoutSec = 20
)

$ErrorActionPreference = 'Continue'
$fail = 0

function Check([string]$name, [bool]$ok, [string]$detail) {
  if ($ok) { Write-Host ('  PASS  ' + $name + '  ' + $detail) }
  else { Write-Host ('  FAIL  ' + $name + '  ' + $detail); $script:fail++ }
}

Write-Host ''
Write-Host '== tunnel =='
$tunAdapters = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' -and $_.InterfaceDescription -match 'Tunnel|Wintun|WireGuard' }
Check 'one tun adapter at most' ($tunAdapters.Count -le 1) (($tunAdapters | ForEach-Object { $_.Name }) -join ', ')
$def = Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Sort-Object InterfaceMetric | Select-Object -First 1
$viaTun = $def -and ($tunAdapters.Name -contains $def.InterfaceAlias)
Check 'default route via tun' ([bool]$viaTun) $(if ($def) { $def.InterfaceAlias + ' -> ' + $def.NextHop } else { 'none' })

Write-Host ''
Write-Host '== egress =='
$exitIp = ''; $exitCc = ''
$j = & curl.exe -s --max-time 15 https://ipinfo.io/json 2>$null
if ($j) {
  try { $o = $j | ConvertFrom-Json; $exitIp = $o.ip; $exitCc = $o.country } catch { }
}
Check 'egress reachable' ([bool]$exitIp) ($exitIp + ' ' + $exitCc)
if ($Expect) { Check ('egress country is ' + $Expect) ($exitCc -eq $Expect) $exitCc }

Write-Host ''
Write-Host '== dns path (ecs) =='
$ns = ''; $ecs = ''
$rec = Resolve-DnsName -Name whoami.ds.akahelp.net -Type TXT -ErrorAction SilentlyContinue
foreach ($r in $rec) {
  if ($r.Strings -and $r.Strings.Count -ge 2) {
    if ($r.Strings[0] -eq 'ns') { $ns = $r.Strings[1] }
    if ($r.Strings[0] -eq 'ecs') { $ecs = $r.Strings[1] }
  }
}
Write-Host ('  resolver ns : ' + $ns)
Write-Host ('  authority ecs: ' + $ecs)
if ($ecs) {
  $sub = $ecs.Split('/')[0]
  $cc = ''
  $g = & curl.exe -s --max-time 10 ('https://ipinfo.io/' + $sub + '/json') 2>$null
  if ($g) { try { $cc = ($g | ConvertFrom-Json).country } catch { } }
  Check 'ecs country matches egress' ($cc -eq $exitCc) ($sub + ' ' + $cc + ' vs ' + $exitCc)
} else {
  Check 'no ecs disclosure' $true 'resolver does not forward ECS'
}

Write-Host ''
Write-Host '== profile listener =='
$l = Get-NetTCPConnection -State Listen -LocalPort $ProfilePort -ErrorAction SilentlyContinue
Check ('port ' + $ProfilePort + ' listening') ([bool]$l) $(if ($l) { 'pid ' + $l[0].OwningProcess } else { 'not listening - activate and switch the profile first' })

Write-Host ''
Write-Host '== connectivity =='
foreach ($t in @(@{n='baidu'; u='https://www.baidu.com'; max=3.0}, @{n='taobao'; u='https://www.taobao.com'; max=4.0}, @{n='github'; u='https://github.com'; max=10.0})) {
  $out = & curl.exe -s -o NUL -w '%{http_code} %{time_total}' --max-time $TimeoutSec $t.u 2>$null
  $p = "$out".Trim().Split(' ')
  $code = $p[0]
  $sec = 0.0
  if ($p.Count -gt 1) { [void][double]::TryParse($p[1], [ref]$sec) }
  $ok = $code -in @('200','204','301','302')
  if ($ok -and $sec -gt $t.max) { $ok = $false }
  Check $t.n $ok ('http ' + $code + ' in ' + $sec + 's')
}

Write-Host ''
if ($fail -eq 0) { Write-Host 'RESULT: all checks passed'; exit 0 }
Write-Host ('RESULT: ' + $fail + ' check(s) failed')
exit 1
