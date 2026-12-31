# times.ps1 LIST.EXE FOLDER SCRIPTS     whether the times that the app gives its files (app.places.even) stay as given: after a read before them, with a reader that ends after
# them, with one that shares nothing, and once more from the disk itself, taken away and brought back (NTFS may keep a time of access back for an hour).
param($exe, $d, $s); $ErrorActionPreference = 'Stop'
function Show($what) { "$what"; $t = @{}; foreach ($n in 'slot-a', 'slot-b', 'activity.bin') { $i = Get-Item "$d\$n"; "    {0,-13} access {1:HH:mm:ss.fffffff}  write {2:HH:mm:ss.fffffff}  made {3:HH:mm:ss.fffffff}" -f $n, $i.LastAccessTime, $i.LastWriteTime, $i.CreationTime; $t["$($i.LastAccessTime.Ticks) $($i.LastWriteTime.Ticks)"] = 1 }; "    access and write alike on all: $($t.Count -eq 1)" }
function Again { diskpart /s "$s\off.txt" | Out-Null; Start-Sleep 1; diskpart /s "$s\back.txt" | Out-Null; Start-Sleep 2 }
function Fresh { Remove-Item -Recurse -Force $d -ErrorAction SilentlyContinue; New-Item -ItemType Directory $d | Out-Null; foreach ($n in 'slot-a', 'slot-b', 'activity.bin') { [IO.File]::WriteAllText("$d\$n", $n); Start-Sleep -Milliseconds 300 } }
foreach ($way in 'as it is', 'last access on') {
    if ($way -ne 'as it is') { fsutil behavior set disablelastaccess 0 | Out-Null; Again }
    "== $way`: $(fsutil behavior query disablelastaccess)"
    Fresh; [void][IO.File]::ReadAllText("$d\activity.bin"); Start-Sleep 1; & $exe even $d; Show '1. read before, then made even'; Again; Show '   from the disk'
    [void][IO.File]::ReadAllText("$d\activity.bin"); Again; Show '2. a read after it (the control: with last access on, it must show)'
    Fresh; $f = [IO.File]::Open("$d\activity.bin", 'Open', 'Read', 'ReadWrite'); [void]$f.ReadByte(); Start-Sleep 1; & $exe even $d; Show '3. a reader has it open'; $f.Close(); Show '   and has closed it'; Again; Show '   from the disk'
    Fresh; $f = [IO.File]::Open("$d\activity.bin", 'Open', 'ReadWrite', 'None'); Start-Sleep 1; & $exe even $d; $f.Close(); Show '4. one that shares nothing had it open'
}
