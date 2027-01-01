# quit.ps1 VULTI.EXE FOLDER save|close|rest [HOST PASSWORD] [HANG.EXE]      for quit.sh: the test build's window over a test vault's folder, by by_hand.ps1's own ways. `save`: a login is typed, Save is
# pressed and in the same breath Windows' word comes that the session ends (WM_QUERYENDSESSION, WM_ENDSESSION to the window that the app has for it); when that returns, the program is ended, as
# Windows does. `close`: in place of that the person closes the window, and the program ends by itself. `rest`: nothing waits to be saved. HANG.EXE: no file of the vault can be replaced from before the press on. Says how long the app kept Windows waiting, and how long it then lived.
param([string]$exe, [string]$folder, [string]$what, [string]$site = '', [string]$word = '', [string]$hang = '')
$text = Get-Content -Raw (Join-Path $PSScriptRoot 'by_hand.ps1'); $at = $text.IndexOf('New-Item -ItemType Directory -Force $folder'); if ($at -lt 0) { 'FAIL by_hand.ps1 is not as it was'; exit 1 }
. ([scriptblock]::Create($text.Substring(0, $at))) $exe $folder
Add-Type 'using System; using System.Runtime.InteropServices; public class Q { [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindowExW(IntPtr p, IntPtr after, string c, string t); [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint id);
    [DllImport("user32.dll")] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
    public static IntPtr Of(int pid) { for (var h = IntPtr.Zero; (h = FindWindowExW(IntPtr.Zero, h, "VultiBloodSession", null)) != IntPtr.Zero;) { uint id; GetWindowThreadProcessId(h, out id); if (id == pid) return h; } return IntPtr.Zero; }
    public static long Ends(IntPtr h) { var t = System.Diagnostics.Stopwatch.StartNew(); SendMessageW(h, 0x11, IntPtr.Zero, IntPtr.Zero); SendMessageW(h, 0x16, (IntPtr)1, IntPtr.Zero); return t.ElapsedMilliseconds; } }'
function Start-App { $script:p = Start-Process -FilePath $exe -ArgumentList 'window', "`"$folder`"" -WorkingDirectory $folder -PassThru; for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; if (Window) { return } }; Bad 'no window' }
$held = $null
try {
    Start-App; if (Find 'Continue' 'Button' 3) { Press 'Continue' }; if (Find 'Got it' 'Button' 1) { Press 'Got it' }; Into; $h = [Q]::Of($script:p.Id); if ($h -eq [IntPtr]::Zero) { Bad 'the app has no window for the end of a session' }; Start-Sleep -Seconds 3
    if ($what -ne 'rest') {
        Press 'Add'; $m = Find 'Login' 'MenuItem' 5; if (-not $m) { $m = Find 'Login' 'Button' 2 }; if (-not $m) { Bad 'no menu of what can be added' }; $m.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); Start-Sleep -Milliseconds 700
        Field 'Site' $site; Field 'Username' 'ada'; Field 'Password' $word; $b = Find 'Save' 'Button' 10; if (-not $b) { Bad 'no Save' }; $press = $b.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern)
        if ($hang) { $held = Start-Process -FilePath $hang -ArgumentList (@('main\roster.json', 'main\main.log') + @(Get-ChildItem "$folder\slots" -File | Select-Object -First 40 | ForEach-Object { "slots\$($_.Name)" }) | ForEach-Object { "`"$folder\$_`"" }) -WindowStyle Hidden -PassThru; Start-Sleep -Seconds 2 }
        $press.Invoke()
    }
    if ($what -eq 'close') { $t = [System.Diagnostics.Stopwatch]::StartNew(); [void]$script:p.CloseMainWindow(); $gone = $script:p.WaitForExit(25000); "closed: the program was $(if ($gone) { 'gone' } else { 'still there' }) after $($t.ElapsedMilliseconds) ms"; if (-not $gone) { $script:p.Kill(); $script:p.WaitForExit() }; exit 0 }
    $ms = [Q]::Ends($h); "kept Windows waiting $ms ms"
    if ($what -eq 'rest') { $gone = $script:p.WaitForExit(6000); "the program is $(if ($gone) { 'gone' } else { 'still there' }) $(if ($gone) { [int]((Get-Date) - $script:p.ExitTime).TotalMilliseconds } else { 6000 }) ms later" }
    if (-not $script:p.HasExited) { $script:p.Kill() }; $script:p.WaitForExit()
} catch { Bad "$_ $($_.InvocationInfo.PositionMessage)" } finally { if ($held) { $held.Kill() } }
