# looks.ps1 VULTI.EXE FOLDER OUT      for looks.sh: pictures of the test build's own window, 900 x 652 inside, over a made-up vault's folder: the first page, the list, a login and Settings
# (the same as reports/handoff/mac/ui/parity-bundle-mac has of this app on a Mac). By by_hand.ps1's own ways.
param([string]$exe, [string]$folder, [string]$out)
$text = Get-Content -Raw (Join-Path $PSScriptRoot 'by_hand.ps1'); $at = $text.IndexOf('New-Item -ItemType Directory -Force $folder'); if ($at -lt 0) { 'FAIL by_hand.ps1 is not as it was'; exit 1 }
. ([scriptblock]::Create($text.Substring(0, $at))) $exe $folder
Add-Type -AssemblyName System.Drawing
Add-Type 'using System; using System.Runtime.InteropServices; public class P { [StructLayout(LayoutKind.Sequential)] public struct R { public int l, t, r, b; } [StructLayout(LayoutKind.Sequential)] public struct O { public int x, y; } [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr h, out R r); [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr h, ref O o); [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int t, uint f); [DllImport("user32.dll")] static extern uint GetDpiForWindow(IntPtr h); [DllImport("user32.dll")] static extern bool SetProcessDPIAware(); [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l); [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr d, uint f);
    public static void Size(IntPtr h, int w, int t) { SetProcessDPIAware(); R c, o; GetClientRect(h, out c); GetWindowRect(h, out o); SetWindowPos(h, IntPtr.Zero, 0, 0, w + (o.r - o.l) - c.r, t + (o.b - o.t) - c.b, 4); }
    public static int[] In(IntPtr h) { R c; GetClientRect(h, out c); O o = new O(); ClientToScreen(h, ref o); return new[] { o.x, o.y, c.r, c.b, (int)GetDpiForWindow(h) }; } }'
function Start-App { $script:p = Start-Process -FilePath $exe -ArgumentList 'window', "`"$folder`"" -WorkingDirectory $folder -PassThru; for ($i = 0; $i -lt 100; $i++) { Start-Sleep -Milliseconds 200; if (Window) { return } }; Bad 'no window' }
function Picture($n) { Front; [System.Windows.Forms.Cursor]::Position = New-Object System.Drawing.Point 1020, 760; Start-Sleep -Seconds 2; $r = [P]::In($script:p.MainWindowHandle); $b = New-Object System.Drawing.Bitmap $r[2], $r[3]
    # What Windows draws for that window, whatever lies over it: GitHub's ARM machine has Windows' own first questions in front.
    $g = [System.Drawing.Graphics]::FromImage($b); $d = $g.GetHdc(); if (-not [P]::PrintWindow($script:p.MainWindowHandle, $d, 3)) { Bad 'Windows gives no picture of the window' }; $g.ReleaseHdc($d); $b.Save("$out\$n.png"); Ok "$n, $($r[2]) x $($r[3]) at $($r[4]) dpi" }
try {
    Start-App; if (Find 'Continue' 'Button' 3) { Press 'Continue' }; if (Find 'Got it' 'Button' 1) { Press 'Got it' }; [P]::Size($script:p.MainWindowHandle, 900, 652); Picture 'home'
    Into; Start-Sleep -Seconds 2; Picture 'list'
    [void][P]::PostMessageW($script:p.MainWindowHandle, 0x20A, [IntPtr](-40 * 65536), [IntPtr](400 * 65536 + 450)); Picture 'list-scrolled'; [void][P]::PostMessageW($script:p.MainWindowHandle, 0x20A, [IntPtr](400 * 65536), [IntPtr](400 * 65536 + 450)); Start-Sleep -Seconds 1
    $x = @(All | Where-Object { $_.name -like 'amber.example*' -and $_.on } | ForEach-Object { $q = $null; if ($_.e.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$q)) { $q } }); if (-not $x.Count) { Bad 'no row amber.example' }; $x[0].Invoke(); Start-Sleep -Seconds 1; Picture 'login'
    Press 'Back'; Press 'Settings'; Picture 'settings'; $script:p.Kill(); "$script:good good, 0 bad"
} catch { Bad "$_ $($_.InvocationInfo.PositionMessage)" }
