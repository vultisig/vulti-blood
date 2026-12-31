# times.ps1 FOLDER NAMES      the times of the app's files (the slots, their folder, and those of NAMES that are there): `3 kinds, 1 time`, or which file has another.
param($d, $names)
# The folder before its list is read: where Windows keeps the time of the last access, reading the list is one.
$s = Get-Item "$d\slots"; [void]$s.LastAccessTimeUtc; [void]$s.CreationTimeUtc; [void]$s.LastWriteTimeUtc
$f = @(Get-ChildItem "$d\slots" -File | Where-Object { $_.Name -notlike '*.lock' }) + @($s) + @($names -split ',' | ForEach-Object { if (Test-Path "$d\$_") { Get-Item "$d\$_" } })
$t = @{}; foreach ($i in $f) { foreach ($k in 'CreationTimeUtc', 'LastAccessTimeUtc', 'LastWriteTimeUtc') { $x = $i.$k.Ticks; if (-not $t[$x]) { $t[$x] = @() }; $t[$x] += "$($i.Name -replace '^([0-9a-f]{4})[0-9a-f]{60}$', 'slot $1') $($k -replace 'TimeUtc$', '')" } }
if ($t.Count -eq 1) { "one time" } else { $most = ($t.GetEnumerator() | Sort-Object { $_.Value.Count } -Descending)[0].Key; "$($t.Count) times: " + (($t.GetEnumerator() | Where-Object { $_.Key -ne $most } | ForEach-Object { "$([Math]::Round(($_.Key - $most) / 10000)) ms: $($_.Value -join ', ')" }) -join '; ') }
[Console]::Error.WriteLine("     $($f.Count) files and folders")
