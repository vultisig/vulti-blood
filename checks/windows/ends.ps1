# ends.ps1 KEYS-PORT.EXE      the addresses that the app tells the other device, on this PC, and whether it hears that they changed: read as Windows' own list has them (Get-NetIPAddress), and those of IPv6
# told, at most two of one network. For a machine that nobody uses, as an administrator: three made-up addresses of 2001:db8::/32 are put on an adapter and taken off.
param([string]$exe)
$ErrorActionPreference = 'Stop'; $script:good = 0; $script:bad = 0
function Is($what, $yes, $else = '') { if ($yes) { $script:good++; "ok   $what" } else { $script:bad++; "FAIL $what $else" } }
function Same($a) { [Net.IPAddress]::Parse(($a -replace '%.*$', '')).ToString() }
function Ask { $o = @(& $exe ends | ForEach-Object { $_.Trim() }); @{ has = @($o -like 'has *' | ForEach-Object { $a, $n = $_.Substring(4).Split('/'); $a = Same $a; if ($a -notmatch ':') { $n = [int]$n - 96 }; "$a/$n" } | Sort-Object); tells = @($o -like 'tells *' | ForEach-Object { Same $_.Substring(6) }) } }
function Listed { @(Get-NetIPAddress | ForEach-Object { "$(Same $_.IPAddress)/$($_.PrefixLength)" } | Sort-Object) }
$new = '2001:db8:77::1', '2001:db8:77::2', '2001:db8:77::3'
$r = Ask; $w = Listed; Is "as Windows lists them: $($w.Count)" (($r.has -join ' ') -eq ($w -join ' ')) "`n  app     $($r.has -join ' ')`n  Windows $($w -join ' ')"
Is 'something is told, and no loopback' ($r.tells.Count -gt 0 -and -not ($r.tells | Where-Object { $_ -eq '::1' -or $_ -like '127.*' })) ($r.tells -join ' ')
Is 'none of a link alone' (-not ($r.tells | Where-Object { $_ -like 'fe80:*' }))
# Windows' word that the network is another, waited for as the app does: none while nothing changes, then one soon after an address came.
$log = New-TemporaryFile; $p = Start-Process -FilePath $exe -ArgumentList 'changes' -RedirectStandardOutput $log -PassThru -WindowStyle Hidden; Start-Sleep -Seconds 4
# The adapter by which this PC reaches the network.
$on = @(Get-NetRoute -DestinationPrefix '0.0.0.0/0' | Sort-Object { $_.RouteMetric + $_.InterfaceMetric })[0].ifIndex
try {
    foreach ($a in $new) { [void](New-NetIPAddress -InterfaceIndex $on -IPAddress $a -PrefixLength 64 -SkipAsSource $true -PolicyStore ActiveStore) }
    [void]$p.WaitForExit(25000); $told = @(Get-Content $log | ForEach-Object { $_.Trim() }); $first = @($told -like 'told *')
    Is 'the app is told that the network is another, and of nothing before' ($told -contains 'quiet' -and $told -contains 'again' -and $first.Count -gt 0 -and -not ($told -like 'FAIL*')) ($told -join '; ')
    Is 'and waits for it without turning in a circle' ([int](($told -like 'turns *') -replace 'turns ', '' | Select-Object -First 1) -lt 60) ($told -join '; ')
    $r = Ask; $w = Listed; Is 'three more of IPv6 are read, each with the length of its network' (($r.has -join ' ') -eq ($w -join ' ') -and @($new | Where-Object { $r.has -contains "$_/64" }).Count -eq 3) ($r.has -join ' ')
    Is 'and two of them are told, for they are of one network' (@($new | Where-Object { $r.tells -contains $_ }).Count -eq 2) ($r.tells -join ' ')
} catch { Is 'three made-up addresses can be put on an adapter' $false "(number $on): $_"; Get-NetAdapter | ForEach-Object { "      $($_.ifIndex) $($_.Name): $($_.Status)" } } finally { foreach ($a in $new) { Remove-NetIPAddress -IPAddress $a -Confirm:$false -ErrorAction SilentlyContinue } }
"$script:good good, $script:bad bad"; exit [int]($script:bad -gt 0)
