# picture.ps1 FILE     the whole screen as a PNG; says how many colours are in it, looked at every second point, and its size
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $p = New-Object System.Drawing.Bitmap $b.Width, $b.Height
[System.Drawing.Graphics]::FromImage($p).CopyFromScreen($b.Location, [System.Drawing.Point]::Empty, $b.Size); $p.Save($args[0]); $c = @{}; for ($y = 0; $y -lt $b.Height; $y += 2) { for ($x = 0; $x -lt $b.Width; $x += 2) { $c[$p.GetPixel($x, $y).ToArgb()] = 1 } }; "$($c.Count) colours, $($b.Width)x$($b.Height)"
