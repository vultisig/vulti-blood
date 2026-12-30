# by_hand.ps1 VULTI.EXE FOLDER [release]     an installed app as a person uses it: by its window alone, through what a screen reader is told (UI Automation) and the
# keyboard. A new vault with made-up names, its two keys saved to FOLDER, a login, the lock, the way back in, a new start. Says ok or FAIL a line; at the
# first FAIL what the window then says. For a machine whose account has no such app and no vault of its own, and for the test build with VULTI_TEST_KEYS=1:
# a release build makes no vault on a PC without Windows Hello. `release`: that it says so, and has made none.
param([string]$exe, [string]$folder, [string]$kind = '')
$ErrorActionPreference = 'Stop'; $script:good = 0
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms
Add-Type 'using System; using System.Runtime.InteropServices; public class U { [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l); }'
$A = [System.Windows.Automation.AutomationElement]; $T = [System.Windows.Automation.ControlType]; $all = [System.Windows.Automation.Condition]::TrueCondition; $below = [System.Windows.Automation.TreeScope]::Descendants
$name = 'blood test one'; $phrase = 'test phrase nine lamps'
function Window { $script:p.Refresh(); if ($script:p.HasExited) { throw "the app has ended, with $($script:p.ExitCode)" }; if ($script:p.MainWindowHandle -eq 0) { return $null }; $A::FromHandle($script:p.MainWindowHandle) }
function All { $w = Window; if ($w) { @($w.FindAll($below, $all) | ForEach-Object { try { [pscustomobject]@{ e = $_; name = $_.Current.Name; type = $_.Current.ControlType.ProgrammaticName -replace 'ControlType\.', ''; on = $_.Current.IsEnabled } } catch {} }) } else { @() } }
function Said { All | ForEach-Object { "      $($_.type) '$($_.name)'$(if (-not $_.on) { ' (off)' })" } }
function Ok($what) { $script:good++; "ok   $what" }
function Bad($what) { "FAIL $what"; Said
    try { $script:p.Kill() } catch {}; "$script:good good, 1 bad"; exit 1 }
# The first thing of that kind whose name is, or begins with, `what`.
function Find($what, $type, $seconds) { $end = (Get-Date).AddSeconds($seconds); do { $x = @(All | Where-Object { $_.type -eq $type -and $_.on -and ($_.name -eq $what -or $_.name -like "$what*") } | Sort-Object { $_.name -ne $what }); if ($x.Count) { return $x[0].e }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $end); $null }
function Press($what, $seconds = 15) { $e = Find $what 'Button' $seconds; if (-not $e) { Bad "no button '$what'" }; $e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Ok "pressed '$what'"; Start-Sleep -Milliseconds 500 }
function Front { [void][U]::SetForegroundWindow($script:p.MainWindowHandle); Start-Sleep -Milliseconds 200 }
function Put($e, $what, $text) { if (-not $e) { Bad "no field '$what'" }; Front; $e.SetFocus(); Start-Sleep -Milliseconds 500
    # GitHub's ARM machine passes no keys on: there the window is given the letters, as Windows gives them after a key.
    if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { foreach ($c in $text.ToCharArray()) { [void][U]::PostMessageW($script:p.MainWindowHandle, 0x102, [IntPtr][int]$c, [IntPtr]1); Start-Sleep -Milliseconds 15 } } else { [System.Windows.Forms.SendKeys]::SendWait($text) } Start-Sleep -Milliseconds 300; Ok "typed into '$what'" }
function Field($what, $text) { Put (Find $what 'Edit' 15) $what $text }
# Windows' own window: a message's words, or, for a file, its field and its button.
$of = New-Object System.Windows.Automation.PropertyCondition $A::ClassNameProperty, '#32770'
function Dialog($seconds) { $end = (Get-Date).AddSeconds($seconds); do { $w = Window; if ($w) { $d = $w.FindFirst([System.Windows.Automation.TreeScope]::Children, $of); if ($d) { return $d } }
        $d = $A::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Children, (New-Object System.Windows.Automation.AndCondition $of, (New-Object System.Windows.Automation.PropertyCondition $A::ProcessIdProperty, $script:p.Id))); if ($d) { return $d }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $end); $null }
function In($d, $id, $type) { $d.FindFirst($below, (New-Object System.Windows.Automation.AndCondition (New-Object System.Windows.Automation.PropertyCondition $A::AutomationIdProperty, $id), (New-Object System.Windows.Automation.PropertyCondition $A::ControlTypeProperty, $type))) }
function File($path, $what) {
    $d = Dialog 20; if (-not $d) { Bad "no window for a file, $what" }; Start-Sleep -Milliseconds 1000
    $f = In $d '1001' $T::Edit; if (-not $f) { $f = In $d '1148' $T::Edit }; if (-not $f) { Bad "the window for a file has no field, $what" }
    $f.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue($path); Start-Sleep -Milliseconds 500; $g = In $d '1' $T::Button; if (-not $g) { $g = In $d '1' $T::SplitButton }; if (-not $g) { Bad "the window for a file has no button, $what" }
    $g.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); for ($i = 0; $i -lt 40; $i++) { Start-Sleep -Milliseconds 300; try { [void]$d.Current.Name; if (-not (Dialog 0)) { Ok $what; return } } catch { Ok $what; return } }; Bad "the window for a file stays, $what"
}
function Start-App { $script:p = Start-Process -FilePath $exe -PassThru; for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; if (Window) { return } }; Bad 'no window' }
function Into { Press 'Unlock'; Press 'Choose your key'; File "$folder\picture.png" 'the picture key is chosen'; Field 'Vault name' $name; Press 'Open'; if (-not (Find 'Lock' 'Button' 40)) { Bad 'the vault does not open' }; Ok 'the vault is open' }
New-Item -ItemType Directory -Force $folder | Out-Null
try {
    Start-App; Ok 'it starts and shows a window'
    if (Find 'Got it' 'Button' 5) { Press 'Got it' }   # what a first start tells
    Press 'Add vault'; Press 'This computer, a picture key and a QR code'; Press 'Continue'
    Field 'Vault name' $name; Field 'Vault name again' $name; Press 'Create vault'
    if ($kind -eq 'release') {
        $d = Dialog 20; if (-not $d) { Bad 'it does not say that Windows Hello is wanted' }
        $s = @($d.FindAll($below, $all) | ForEach-Object { $_.Current.Name }) -join ' '; if ($s -notmatch 'Windows Hello') { Bad "it says something else: $s" }; Ok 'with no Windows Hello it says how to set it up'
        $script:p.Kill(); [void]$script:p.WaitForExit(5000); $n = @(Get-ChildItem "$env:LOCALAPPDATA\$((Get-Item (Split-Path $exe)).Name)" -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.DirectoryName -match 'slots' }).Count; if ($n) { Bad 'and yet it has made a vault' }; Ok 'and has made no vault'; "$script:good good, 0 bad"; exit 0
    }
    Field 'Passphrase' $phrase; Field 'Repeat passphrase' $phrase; Press 'Make code'
    Press 'Save to Files' 60; File "$folder\code.png" 'the code is saved'; Press 'Next'
    $g = $null; for ($i = 0; $i -lt 50 -and -not $g; $i++) { Start-Sleep -Milliseconds 300; $g = @(All | Where-Object { $_.type -eq 'Button' -and $_.name -match ' picture 3$' })[0] }
    if (-not $g) { Bad 'no pictures to choose from' }; $g.e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Ok 'a picture is chosen'
    Press 'Save to Files' 60; File "$folder\picture.png" 'the picture key is saved'
    foreach ($f in 'code', 'picture') { if ((Get-Item "$folder\$f.png").Length -gt 1000) { Ok "$f.png is a file" } else { Bad "$f.png is empty" } }
    Press 'Create vault'; Press 'Not now' 40
    if (-not (Find 'Lock' 'Button' 30)) { Bad 'the new vault is not open' }; Ok 'the new vault is open'
    Press 'Add'; if (Find 'Login' 'MenuItem' 2) { (Find 'Login' 'MenuItem' 2).GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep -Milliseconds 500 }
    $u = Find 'Username' 'Edit' 10; if (-not $u) { Bad 'no form for a login' }
    $edits = @(All | Where-Object { $_.type -eq 'Edit' }); "      fields: $(($edits | ForEach-Object { $_.name }) -join ', ')"
    Field 'Site' 'lamp.example'; Field 'Username' 'ada@mail.example'; Field 'Password' 'Test-1!amber lamp'; Press 'Save'
    $row = { @(All | Where-Object { $_.name -match 'lamp' }).Count }
    for ($i = 0; $i -lt 30 -and -not (& $row); $i++) { Start-Sleep -Milliseconds 300 }; if (-not (& $row)) { Bad 'the login is not in the list' }; Ok 'the login is in the list'
    Start-Sleep -Seconds 3; Press 'Lock'; if (-not (Find 'Unlock' 'Button' 15)) { Bad 'it does not lock' }; Ok 'it is locked'
    if (& $row) { Bad 'the login can be read while it is locked' }; Ok 'and says nothing of the login'
    Into; if (-not (& $row)) { Start-Sleep -Seconds 3 }; if (-not (& $row)) { Bad 'the login is gone' }; Ok 'the login is there'
    [void]$script:p.CloseMainWindow(); if (-not $script:p.WaitForExit(15000)) { '      (it goes on after its window is closed: ended here)'; $script:p.Kill(); $script:p.WaitForExit() }
    Start-App; Ok 'it starts again'; Into; for ($i = 0; $i -lt 20 -and -not (& $row); $i++) { Start-Sleep -Milliseconds 300 }; if (-not (& $row)) { Bad 'the login is gone after a new start' }; Ok 'the login is there after a new start'
    $script:p.Kill(); "$script:good good, 0 bad"
} catch { Bad "$_ $($_.InvocationInfo.PositionMessage)" }
