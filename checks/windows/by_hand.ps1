# by_hand.ps1 VULTI.EXE FOLDER [release|again]     an installed app as a person uses it: by its window alone, through what a screen reader is told (UI Automation) and the
# keyboard. A new vault with made-up names, its key saved twice and its backup to FOLDER, a login, the lock, the way back in, a new start. Says ok or FAIL a line; at the
# first FAIL what the window then says. For a machine whose account has no such app and no vault of its own, and for the test build with VULTI_TEST_KEYS=1:
# a release build makes no vault on a PC without Windows Hello. `release`: that it says so, and has made none.
# `again`: the vault and the key in FOLDER are there already, made so by an older build (runner.sh real): it opens, all is there, and it can be written to.
param([string]$exe, [string]$folder, [string]$kind = '')
$ErrorActionPreference = 'Stop'; $script:good = 0
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms
Add-Type 'using System; using System.Runtime.InteropServices; public class U { [DllImport("user32.dll")] public static extern bool GetWindowDisplayAffinity(IntPtr h, out uint a); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int how); [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h); [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, string l); [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h); [DllImport("user32.dll")] static extern IntPtr GetParent(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, System.Text.StringBuilder s, int n); delegate bool Each(IntPtr h, IntPtr l); [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr h, Each f, IntPtr l);
    static string Kind(IntPtr h) { var s = new System.Text.StringBuilder(64); GetClassNameW(h, s, 64); return s.ToString(); }
    // The field for a name in the window for a file is the one Edit that lies in a ComboBox and is seen; 1 is the button that goes on.
    public static bool Name(IntPtr d, string path) { IntPtr f = IntPtr.Zero; EnumChildWindows(d, (h, l) => { if (f == IntPtr.Zero && Kind(h) == "Edit" && IsWindowVisible(h) && Kind(GetParent(h)) == "ComboBox") f = h; return true; }, IntPtr.Zero); if (f == IntPtr.Zero) return false; SendMessageW(f, 0xB1, IntPtr.Zero, (IntPtr)(-1)); SendMessageW(f, 0xC2, (IntPtr)1, path); return true; }
    [DllImport("user32.dll")] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l); [StructLayout(LayoutKind.Sequential)] public struct At { public int x, y; } [StructLayout(LayoutKind.Sequential)] public struct Box { public int l, t, r, b; }
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(At p); [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint f); [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out Box b);
    // Whether nothing lies over the middle of the window; else the kind of what does.
    public static string Over(IntPtr h) { Box b; GetWindowRect(h, out b); var o = GetAncestor(WindowFromPoint(new At { x = (b.l + b.r) / 2, y = (b.t + b.b) / 2 }), 2); return o == h ? "" : Kind(o); }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowExW(IntPtr p, IntPtr after, string c, string t); [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint id);
    // What Windows says to the window that the app has for it when the PC sleeps (4) or has woken (18).
    public static bool Power(int pid, int what) { for (var h = IntPtr.Zero; (h = FindWindowExW(IntPtr.Zero, h, "VultiBloodSession", null)) != IntPtr.Zero;) { uint id; GetWindowThreadProcessId(h, out id); if (id == pid) { SendMessageW(h, 0x218, (IntPtr)what, IntPtr.Zero); return true; } } return false; }
    public static void Go(IntPtr d) { PostMessageW(d, 0x111, (IntPtr)1, IntPtr.Zero); } }'
$A = [System.Windows.Automation.AutomationElement]; $T = [System.Windows.Automation.ControlType]; $all = [System.Windows.Automation.Condition]::TrueCondition; $below = [System.Windows.Automation.TreeScope]::Descendants
$arm = (Get-CimInstance Win32_Processor | Select-Object -First 1).Architecture -eq 12   # the variable says what this shell is, not the machine
$name = 'blood test one'
function Window { $script:p.Refresh(); if ($script:p.HasExited) { throw "the app has ended, with $($script:p.ExitCode)" }; if ($script:p.MainWindowHandle -eq 0) { return $null }; $A::FromHandle($script:p.MainWindowHandle) }
# Its window and what stands beside it, as a menu does.
function All { $w = Window; if ($w) { $mine = New-Object System.Windows.Automation.PropertyCondition $A::ProcessIdProperty, $script:p.Id
    @(@($w) + @($A::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, $mine) | Where-Object { $_.Current.NativeWindowHandle -ne $script:p.MainWindowHandle }) | ForEach-Object { $_.FindAll($below, $all) } | ForEach-Object { try { [pscustomobject]@{ e = $_; name = $_.Current.Name; type = $_.Current.ControlType.ProgrammaticName -replace 'ControlType\.', ''; on = $_.Current.IsEnabled } } catch {} }) } else { @() } }
function Said { All | ForEach-Object { "      $($_.type) '$($_.name)'$(if (-not $_.on) { ' (off)' })" } }
function Ok($what) { $script:good++; "ok   $what" }
function Bad($what) { "FAIL $what"; Said
    try { $script:p.Kill() } catch {}; "$script:good good, 1 bad"; exit 1 }
# The first thing of that kind whose name is, or begins with, `what`. A page that tells something on the way (`Got it`) is put away, as a person does.
function Find($what, $type, $seconds) { $end = (Get-Date).AddSeconds($seconds); do { $now = @(All); $g = @($now | Where-Object { $_.name -eq 'Got it' -and $_.type -eq 'Button' }); if ($g.Count -and $what -ne 'Got it') { $g[0].e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep -Milliseconds 700; continue }
    $x = @($now | Where-Object { $_.type -eq $type -and $_.on -and ($_.name -eq $what -or $_.name -like "$what*") } | Sort-Object { $_.name -ne $what }); if ($x.Count) { return $x[0].e }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $end); $null }
function Press($what, $seconds = 15) { $e = Find $what 'Button' $seconds; if (-not $e) { Bad "no button '$what'" }; $e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Ok "pressed '$what'"; Start-Sleep -Milliseconds 500 }
# The first thing that can be pressed, of whatever kind, whose name is like `what`; pressed by what it offers.
function Tap($what, $seconds = 10) { $I = [System.Windows.Automation.InvokePattern]::Pattern; $O = [System.Windows.Automation.TogglePattern]::Pattern; $S = [System.Windows.Automation.SelectionItemPattern]::Pattern; $X = [System.Windows.Automation.ExpandCollapsePattern]::Pattern; $end = (Get-Date).AddSeconds($seconds)
    do { foreach ($y in @(All | Where-Object { $_.on -and $_.name -match $what })) { $k = $null
            if ($y.e.TryGetCurrentPattern($I, [ref]$k)) { $k.Invoke() } elseif ($y.e.TryGetCurrentPattern($O, [ref]$k)) { $k.Toggle() } elseif ($y.e.TryGetCurrentPattern($S, [ref]$k)) { $k.Select() } elseif ($y.e.TryGetCurrentPattern($X, [ref]$k)) { $k.Expand() } else { continue }
            Start-Sleep -Milliseconds 700; return }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $end); Bad "nothing to press that is like '$what'" }
function There($what, $seconds = 5) { $end = (Get-Date).AddSeconds($seconds); do { $x = @(All | Where-Object { $_.name -match $what }); if ($x.Count) { return $x[0].name }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $end); $null }
function Front { [void][U]::SetForegroundWindow($script:p.MainWindowHandle); Start-Sleep -Milliseconds 200 }
function Put($e, $what, $text) { if (-not $e) { Bad "no field '$what'" }; Front; $e.SetFocus(); Start-Sleep -Milliseconds 500
    # GitHub's ARM machine passes no keys on: there the window is given the letters, as Windows gives them after a key.
    if ($arm) { foreach ($c in $text.ToCharArray()) { [void][U]::PostMessageW($script:p.MainWindowHandle, 0x102, [IntPtr][int]$c, [IntPtr]1); Start-Sleep -Milliseconds 15 } } else { [System.Windows.Forms.SendKeys]::SendWait($text) } Start-Sleep -Milliseconds 300; Ok "typed into '$what'" }
function Field($what, $text) { Put (Find $what 'Edit' 15) $what $text }
# Windows' own window: a message's words, or, for a file, its field and its button.
$of = New-Object System.Windows.Automation.PropertyCondition $A::ClassNameProperty, '#32770'
function Dialog($seconds) { $end = (Get-Date).AddSeconds($seconds); do { $w = Window; if ($w) { $d = $w.FindFirst([System.Windows.Automation.TreeScope]::Children, $of); if ($d) { return $d } }
        $d = $A::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Children, (New-Object System.Windows.Automation.AndCondition $of, (New-Object System.Windows.Automation.PropertyCondition $A::ProcessIdProperty, $script:p.Id))); if ($d) { return $d }; Start-Sleep -Milliseconds 300 } while ((Get-Date) -lt $end); $null }
function File($path, $what) {
    $d = Dialog 20; if (-not $d) { Bad "no window for a file, $what" }; Start-Sleep -Milliseconds 1000
    $h = [IntPtr]$d.Current.NativeWindowHandle; if (-not [U]::Name($h, $path)) { Bad "the window for a file has no field, $what" }; Start-Sleep -Milliseconds 500; [U]::Go($h)
    for ($i = 0; $i -lt 40; $i++) { Start-Sleep -Milliseconds 300; try { [void]$d.Current.Name; if (-not (Dialog 0)) { Ok $what; return } } catch { Ok $what; return } }; Bad "the window for a file stays, $what"
}
# A choice of the person's, in Settings under Decoy: whether it is on; pressed first where `turn` is said.
function Choice([switch]$turn) { if (-not (Find 'Decoy' 'Button' 1)) { Press 'Settings' }; if (Find 'Use iroh' 'CheckBox' 1) { Bad 'Settings lets a person choose the way to the other devices (decision 97)' }; Press 'Decoy'; $e = Find 'Use retired logins as decoy' 'CheckBox' 15; if (-not $e) { Bad 'Settings has no switch for the decoy' }; $s = $e.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
    if ($turn) { $s.Toggle(); Start-Sleep -Milliseconds 700; $e = Find 'Use retired logins as decoy' 'CheckBox' 5; $s = $e.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern) }; $script:choice = "$($s.Current.ToggleState)" }
function Start-App { $script:p = Start-Process -FilePath $exe -PassThru; for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; if (Window) { return } }; Bad 'no window' }
# Whether Windows leaves the window, and what stands beside it, in screenshots and screen sharing: as release/capture says for this kind of build (runner.sh gives it as CAPTURE).
function Pictured($where) { if ($env:CAPTURE -notin 'allowed', 'blocked') { Bad "CAPTURE is '$env:CAPTURE'" }; $want = if ($env:CAPTURE -eq 'blocked') { 17 } else { 0 }; $mine = New-Object System.Windows.Automation.PropertyCondition $A::ProcessIdProperty, $script:p.Id
    foreach ($h in @($script:p.MainWindowHandle) + @($A::RootElement.FindAll([System.Windows.Automation.TreeScope]::Children, $mine) | ForEach-Object { [IntPtr]$_.Current.NativeWindowHandle })) {
        [uint32]$told = 99; if (-not [U]::GetWindowDisplayAffinity($h, [ref]$told)) { Bad "Windows does not say whether the window can be pictured, $where" }; if ($told -ne $want) { Bad "screenshots and screen sharing, ${where}: Windows says $told, not $want" } }; Ok "screenshots and screen sharing, ${where}: $(if ($want) { 'kept out' } else { 'the window is in them' })" }
function Welcomed { [bool]@(All | Where-Object { $_.name -like 'Welcome to *' }).Count }
function Into { Press 'Unlock'; Press 'Choose your key'; File "$folder\picture.png" 'the picture key is chosen'; Field 'Vault name' $name; Press 'Open'; if (-not (Find 'Lock' 'Button' 40)) { Bad 'the vault does not open' }; Ok 'the vault is open' }
New-Item -ItemType Directory -Force $folder | Out-Null
try {
    Start-App; Ok 'it starts and shows a window'; Pictured 'at the start'
    if ($kind -eq 'again') {
        if (Welcomed) { Bad 'the app knows nothing of the vault that is here' }; Ok 'no welcome: it knows the vault'; $n = { param($x) for ($i = 0; $i -lt 20; $i++) { if (@(All | Where-Object { $_.name -match $x }).Count) { return $true }; Start-Sleep -Milliseconds 300 }; $false }
        Into; if (-not (& $n 'lamp')) { Bad 'the login of the older build is not there' }; Ok 'the login of the older build is there'
        $x = @(All | Where-Object { $_.name -like '*lamp.example*' -and $_.on } | ForEach-Object { $k = $null; if ($_.e.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$k)) { $k } }); if (-not $x.Count) { Bad 'the row of the login cannot be pressed' }; $x[0].Invoke(); Start-Sleep -Seconds 1
        if (-not (& $n 'ada@mail\.example')) { Bad 'its name is not as it was' }; Press 'Copy password'; if ([System.Windows.Forms.Clipboard]::GetText() -ne 'Test-1!amber lamp') { Bad 'its password is not as it was' }; Ok 'its name and its password are as they were'; Press 'Back'
        Choice; if ($script:choice -ne 'Off') { Bad "the choice in Settings, on in a new vault and turned off in the older build, is $script:choice" }; Ok 'the choice in Settings is as the older build left it'; Press 'Back'; Press 'Done'
        Tap '^Add$'; Tap '^Login$'; Field 'Site' 'reed.example'; Field 'Username' 'bob'; Field 'Password' 'Test-2!reed'; Press 'Save'; if (-not (& $n 'reed')) { Bad 'a new login is not in the list' }; Ok 'a login is added'
        Start-Sleep -Seconds 3; Press 'Lock'; if (-not (Find 'Unlock' 'Button' 15)) { Bad 'it does not lock' }; [void]$script:p.CloseMainWindow(); if (-not $script:p.WaitForExit(15000)) { $script:p.Kill(); $script:p.WaitForExit() }
        Start-App; Into; if (-not (& $n 'lamp') -or -not (& $n 'reed')) { Bad 'after a new start not both logins are there' }; Ok 'after a new start both logins are there'; $script:p.Kill(); "$script:good good, 0 bad"; exit 0
    }
    # A first start: the welcome, once (screens/d_first.blood), then the row of the browsers' extension where a browser is that it fits, and what the page behind them tells.
    if (-not (Find 'Continue' 'Button' 15) -or -not (Welcomed)) { Bad 'a first start has no welcome' }; Press 'Continue'
    # A release build has no extension beside it (windows/pkg/installer.sh: it comes from the browsers' stores), so there is nothing to show the steps of.
    if ($kind -eq 'release') { if (Find 'Browser extension' 'Button' 2) { Bad 'there is a row for an extension that is not in the package' }; Ok 'no row for an extension that is not in the package' }
    elseif ($env:BROWSER) { if (-not (Find 'Browser extension' 'Button' 10)) { Bad "no row for the browsers' extension, though $env:BROWSER is here" }; Ok "there is a row for the browsers' extension"; Press 'Continue' }
    if (Find 'Got it' 'Button' 5) { Press 'Got it' }
    Press 'Add vault'; Press 'This computer and a picture key'; Press 'Continue'
    Field 'Vault name' $name; Field 'Vault name again' $name; Press 'Create vault'
    if ($kind -eq 'release') {
        $d = Dialog 20; if (-not $d) { Bad 'it does not say that Windows Hello is wanted' }
        $s = @($d.FindAll($below, $all) | ForEach-Object { $_.Current.Name }) -join ' '; if ($s -notmatch 'Windows Hello') { Bad "it says something else: $s" }; Ok 'with no Windows Hello it says how to set it up'
        $script:p.Kill(); [void]$script:p.WaitForExit(5000); $n = @(Get-ChildItem "$env:LOCALAPPDATA\$((Get-Item (Split-Path $exe)).Name)" -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.DirectoryName -match 'slots' }).Count; if ($n) { Bad 'and yet it has made a vault' }; Ok 'and has made no vault'
        # As a person starts it, by Explorer: its window comes to the front.
        & explorer.exe $exe; $script:p = $null; for ($i = 0; $i -lt 60 -and -not $script:p; $i++) { Start-Sleep -Milliseconds 300; $script:p = Get-Process vulti -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe -and $_.MainWindowHandle -ne 0 } | Select-Object -First 1 }
        if (-not $script:p) { "FAIL started by Explorer it has no window"; "$script:good good, 1 bad"; exit 1 }; Start-Sleep -Seconds 4; $o = [U]::Over($script:p.MainWindowHandle); if ($o -and -not $arm) { Bad "started by Explorer, something lies over it: $o" }; Ok "started by Explorer it is in front$(if ($o) { ', but for ' + $o })"; $script:p.Kill()
        "$script:good good, 0 bad"; exit 0
    }
    # Its one key is a picture, saved in two places and looked at again; then its backup, without which nobody goes on (decisions 81 and 83).
    $g = $null; for ($i = 0; $i -lt 50 -and -not $g; $i++) { Start-Sleep -Milliseconds 300; $g = @(All | Where-Object { $_.type -eq 'Button' -and $_.name -match ' picture 3$' })[0] }
    if (-not $g) { Bad 'no pictures to choose from' }; $g.e.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Ok 'a picture is chosen'
    $since = Get-Date; [void](Find 'Save to Files' 'Button' 300); "      the key was hidden in the picture in $([int]((Get-Date) - $since).TotalSeconds) s"
    if (Find 'Next' 'Button' 0) { Bad 'it goes on with no copy of the key saved' }
    Press 'Save to Files'; File "$folder\picture.png" 'the picture key is saved'
    [void](Find 'Save a second copy' 'Button' 15); if (Find 'Next' 'Button' 0) { Bad 'it goes on with one copy of the key' }; Ok 'one copy is not enough'
    Press 'Save a second copy'; File "$folder\second.png" 'a second copy is saved'; Press 'Next'
    Press 'Choose image' 30; File "$folder\second.png" 'the picture is chosen'
    Press 'Save a backup' 40; File "$folder\backup.vultibackup" 'the backup is saved'; Press 'Not now' 40
    foreach ($f in 'picture.png', 'second.png', 'backup.vultibackup') { if ((Test-Path "$folder\$f") -and (Get-Item "$folder\$f").Length -gt 500) { Ok "$f is a file" } else { Bad "$f is not there, or empty" } }
    if (-not (Find 'Lock' 'Button' 30)) { Bad 'the new vault is not open' }; Ok 'the new vault is open'
    Press 'Add'; $m = Find 'Login' 'MenuItem' 5; if (-not $m) { $m = Find 'Login' 'Button' 2 }; if (-not $m) { Bad 'no menu of what can be added' }
    $m.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep -Milliseconds 700
    $u = Find 'Username' 'Edit' 10; if (-not $u) { Bad 'no form for a login' }
    $edits = @(All | Where-Object { $_.type -eq 'Edit' }); "      fields: $(($edits | ForEach-Object { $_.name }) -join ', ')"
    Field 'Site' 'lamp.example'; Field 'Username' 'ada@mail.example'; Field 'Password' 'Test-1!amber lamp'; Press 'Save'
    # What tells something on the way may lie over the list (browsers, once there is a login): it is put away, as a person does.
    $row = { if (@(All | Where-Object { $_.name -eq 'Got it' -and $_.type -eq 'Button' }).Count) { Press 'Got it' | Out-Null }; @(All | Where-Object { $_.name -match 'lamp' }).Count }
    for ($i = 0; $i -lt 30 -and -not (& $row); $i++) { Start-Sleep -Milliseconds 300 }; if (-not (& $row)) { Bad 'the login is not in the list' }; Ok 'the login is in the list'
    Start-Sleep -Seconds 3; Press 'Lock'; if (-not (Find 'Unlock' 'Button' 15)) { Bad 'it does not lock' }; Ok 'it is locked'
    if (& $row) { Bad 'the login can be read while it is locked' }; Ok 'and says nothing of the login'
    Into; if (-not (& $row)) { Start-Sleep -Seconds 3 }; if (-not (& $row)) { Bad 'the login is gone' }; Ok 'the login is there'
    if (-not [U]::Power($script:p.Id, 18)) { Bad 'the app has no window that Windows tells of a sleep' }; Start-Sleep -Seconds 3; if (-not (Find 'Lock' 'Button' 3)) { Bad 'the vault is locked because the PC woke' }; Ok 'the PC woke: the vault stays open'
    [void][U]::Power($script:p.Id, 4); if (-not (Find 'Unlock' 'Button' 10)) { Bad 'the PC sleeps and the vault stays open' }; if (& $row) { Bad 'the login can be read while the PC sleeps' }; Ok 'the PC sleeps: the vault is locked'
    [void][U]::Power($script:p.Id, 18); Into
    Choice; $first = $script:choice; Press 'Back'; Choice -turn; if ($script:choice -eq $first) { Bad "pressed, the switch is still $first" }; $chosen = $script:choice; Ok 'a choice in Settings can be changed'; Start-Sleep -Seconds 2
    [void]$script:p.CloseMainWindow(); if (-not $script:p.WaitForExit(15000)) { '      (it goes on after its window is closed: ended here)'; $script:p.Kill(); $script:p.WaitForExit() }
    Start-App; Ok 'it starts again'; if (Welcomed) { Bad 'the welcome is there again' }; Into; for ($i = 0; $i -lt 20 -and -not (& $row); $i++) { Start-Sleep -Milliseconds 300 }; if (-not (& $row)) { Bad 'the login is gone after a new start' }; Ok 'the login is there after a new start'
    # A second copy brings the first to the front and ends.
    $q = Start-Process -FilePath $exe -PassThru; if (-not $q.WaitForExit(15000)) { $q.Kill(); Bad 'a second copy goes on beside the first' }; Start-Sleep -Seconds 1; $n = @(Get-Process vulti -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $exe }).Count; if ($n -ne 1 -or $script:p.HasExited) { Bad "after a second start $n run" }
    if (-not $arm -and [U]::GetForegroundWindow() -ne $script:p.MainWindowHandle) { Bad 'a second start does not bring the first to the front' }; Ok 'a second copy ends, and the first is in front'
    # A second login, with a password made here: its words, its numbers and special characters, how long it takes to guess; and a label.
    Tap '^Add$'; Tap '^Login$'; Field 'Site' 'reed.example'; Field 'Username' 'bob'; Tap '^Generate password$'; $was = There '^Takes .* to guess'; $n = There '^\d words$'; if (-not $was -or -not $n) { Bad "a made password has no words or strength: '$n', '$was'" }
    Tap '^\+$'; $more = There '^\d words$'; $now = There '^Takes .* to guess'; if ([int]$more[0] -ne [int]$n[0] + 1 -or $now -eq $was) { Bad "one word more: '$n' to '$more', '$was' to '$now'" }; Ok "one word more: from $n to $more, and it says so of the time to guess"
    Tap '^Numbers$'; Tap '^Special character$'; $less = There '^Takes .* to guess'; if ($less -eq $now) { Bad "without numbers and special characters it still says '$less'" }; Ok 'numbers and special characters can be turned off, and the time to guess is another'
    Tap '^Label'; Tap '^Work'; if (-not (There 'Work')) { Bad 'the label is not chosen' }; Press 'Save'; if (-not (There 'reed')) { Bad 'the second login is not in the list' }; Ok 'a login with a made password and a label is in the list'
    $row2 = { @(All | Where-Object { $_.name -match 'reed\.example' }).Count }
    Tap '^Sort$'; Tap '^Label, \d+$'; if (-not (There '^Work, 1$')) { Bad 'sorted by label there is no heading for Work' }; Tap '^Sort$'; Tap '^Name, \d+$'; if (There '^Work, 1$' 1) { Bad 'sorted by name the headings stay' }; Ok 'the list by label and by name'
    # The choice of a kind is there once the vault holds more than logins.
    Tap '^Add$'; Tap '^Wi-Fi$'; Field 'Network name' 'rig net'; Press 'Save'; if (-not (Find 'Join' 'Button' 10)) { Bad 'the page of the network has no Join' }; Press 'Back'; $net = { @(All | Where-Object { $_.name -match 'rig net' }).Count }; if (-not (There 'rig net')) { Bad 'the network is not in the list' }; Ok 'a Wi-Fi network is in the list'
    Tap '^Show$'; Tap '^Wi-Fi \(1\)$'; Start-Sleep -Milliseconds 700; if (-not (& $net) -or (& $row2) -or (& $row)) { Bad 'with Wi-Fi alone the list is not the network alone' }
    Tap '^Show$'; Tap '^2FA \(0\)$'; Start-Sleep -Milliseconds 700; if ((& $net) -or (& $row2) -or (& $row)) { Bad 'with 2FA alone something without a code is in the list' }
    Tap '^Show$'; Tap '^Passwords \(2\)$'; Start-Sleep -Milliseconds 700; if ((& $net) -or -not (& $row2) -or -not (& $row)) { Bad 'with passwords alone the list is not the two logins' }; Ok 'one kind alone: Wi-Fi, 2FA with none, passwords'
    Tap '^Show$'; Tap '^All \(3\)$'; if (-not (There 'rig net')) { Bad 'with all kinds the network is not in the list' }; Ok 'and all kinds again'
    Tap '^Files$'; Start-Sleep -Milliseconds 700; if (& $row2) { Bad 'a login is among the files' }; Tap '^Passwords$'; if (-not (There 'reed')) { Bad 'back from the files the logins are gone' }; Ok 'Passwords or Files'
    # A copied password: on the clipboard, with Windows' marks that keep it out of its history and of other devices, and gone after a minute.
    $x = @(All | Where-Object { $_.name -like '*lamp.example*' -and $_.on } | ForEach-Object { $k = $null; if ($_.e.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$k)) { $k } }); if (-not $x.Count) { Bad 'the row of the login cannot be pressed' }; $x[0].Invoke(); Start-Sleep -Seconds 1
    Press 'Copy password'; $d = [System.Windows.Forms.Clipboard]::GetDataObject(); $f = @($d.GetFormats()); $same = [System.Windows.Forms.Clipboard]::GetText() -eq 'Test-1!amber lamp'; if (-not $same) { Bad 'the copied password is not on the clipboard' }
    foreach ($w in 'ExcludeClipboardContentFromMonitorProcessing', 'CanIncludeInClipboardHistory', 'CanUploadToCloudClipboard') { if ($f -notcontains $w) { Bad "the clipboard has not the mark $w; it has $($f -join ', ')" } }; Ok 'a copied password is marked: not for the history, nor for other devices'
    Start-Sleep -Seconds 50; $still = [System.Windows.Forms.Clipboard]::GetText() -eq 'Test-1!amber lamp'; Start-Sleep -Seconds 14; if (-not $still -or [System.Windows.Forms.Clipboard]::GetText()) { Bad "after 50 s it is $(if ($still) { 'there' } else { 'gone' }), after 64 s $(if ([System.Windows.Forms.Clipboard]::GetText()) { 'there' } else { 'gone' })" }; Ok 'after a minute the password is gone from the clipboard'; Press 'Back'
    # The released app's keys. GitHub's ARM machine passes none on.
    if (-not $arm) { $type = { param($k) Front; [System.Windows.Forms.SendKeys]::SendWait($k); Start-Sleep -Milliseconds 900 }
        & $type '^n'; if (-not (Find 'Password' 'Edit' 5)) { Bad 'Ctrl+N opens no new login' }; Press 'Cancel'; & $type '^,'; if (-not (Find 'Decoy' 'Button' 5)) { Bad 'Ctrl+comma opens no Settings' }; Press 'Done'
        & $type '^f'; & $type 'lamp'; $e = Find 'Search' 'Edit' 5; if (-not $e -or $e.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).Current.Value -ne 'lamp') { Bad 'Ctrl+F does not go to the search' }
        & $type '^l'; if (-not (Find 'Unlock' 'Button' 10)) { Bad 'Ctrl+L does not lock' }; Ok 'Ctrl+N, Ctrl+comma, Ctrl+F and Ctrl+L'; Into }
    Choice; if ($script:choice -ne $chosen) { Bad "after a new start the choice is $script:choice, not $chosen" }; Ok 'the choice is kept after a new start'
    # A browser's Save leaves the window where it is; a 2FA code from a browser brings it, out of the task bar, as in the released app.
    $ask = { param($m) $i = New-Object System.Diagnostics.ProcessStartInfo "$(Split-Path $exe)\vulti-native-host.exe"; $i.UseShellExecute = $false; $i.RedirectStandardInput = $i.RedirectStandardOutput = $true; $q = [System.Diagnostics.Process]::Start($i)
        $b = [System.Text.Encoding]::UTF8.GetBytes($m); $s = $q.StandardInput.BaseStream; $s.Write([BitConverter]::GetBytes([int]$b.Length), 0, 4); $s.Write($b, 0, $b.Length); $s.Flush(); $r = $q.StandardOutput.ReadToEndAsync(); $s.Close()
        if (-not $q.WaitForExit(30000)) { $q.Kill(); Bad 'the browser''s helper does not answer' }; Start-Sleep -Seconds 2; $r.Result }
    $h = $script:p.MainWindowHandle; [void][U]::ShowWindow($h, 6); Start-Sleep -Seconds 1; if (-not [U]::IsIconic($h)) { Bad 'the window cannot be minimised' }
    $r = & $ask '{"type":"save","host":"oak.example","username":"eve","password":"Test-2 oak"}'; if ($r -notmatch '"ok":true') { Bad "a browser's Save: $r" }; if (-not [U]::IsIconic($h)) { Bad 'a browser''s Save brings the window' }; Ok 'a browser''s Save leaves the window in the task bar'
    $r = & $ask '{"type":"add-code","host":"lamp.example","text":"GEZDGNBVGY3TQOJQ"}'; if ($r -notmatch '"ok":true') { Bad "a browser's 2FA code: $r" }; if ([U]::IsIconic($h)) { Bad 'a 2FA code from a browser leaves the window in the task bar' }
    Ok "a 2FA code from a browser brings the window$(if ([U]::GetForegroundWindow() -eq $h) { ', with the keyboard' })"
    $script:p.Kill(); "$script:good good, 0 bad"
} catch { Bad "$_ $($_.InvocationInfo.PositionMessage)" }
