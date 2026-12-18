# Zoomed heads (3x) for colour checking: idle frame 0 first, then strip:cell pairs given as -Pick "run:0","combo:5",...
param([Parameter(Mandatory)][string[]]$Pick, [Parameter(Mandatory)][string]$Out)
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot; $Z = 3; $B = 90
function Get-Top($b, $x0, $w) { for ($y = 0; $y -lt 320; $y++) { for ($x = 0; $x -lt $w; $x += 2) { if ($b.GetPixel($x0 + $x, $y).A -gt 100) { return @($x, $y) } } } }
$all = @('idle:0') + $Pick; $o = New-Object System.Drawing.Bitmap ($B*$Z*[math]::Min(8,$all.Count)), ($B*$Z*[math]::Ceiling($all.Count/8)); $g = [System.Drawing.Graphics]::FromImage($o)
$g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'; $g.Clear([System.Drawing.Color]::FromArgb(150,150,150)); $f = New-Object System.Drawing.Font 'Arial', 12
for ($k = 0; $k -lt $all.Count; $k++) { $n, $c = $all[$k] -split ':'; $c = [int]$c; $cw = $(if ($n -eq 'hurt') { 400 } else { 300 })
  $s = [System.Drawing.Bitmap]::FromFile((Join-Path $root "assets\characters\zee\zee_${n}_right.png")); $t = Get-Top $s ($c*$cw) $cw
  $x = ($k % 8) * $B * $Z; $y = [math]::Floor($k / 8) * $B * $Z
  $g.DrawImage($s, [System.Drawing.Rectangle]::new($x, $y, $B*$Z, $B*$Z), [System.Drawing.Rectangle]::new($c*$cw + $t[0] - 45, $t[1] - 4, $B, $B), 'Pixel'); $g.DrawString($all[$k], $f, [System.Drawing.Brushes]::Black, $x + 3, $y + 3); $s.Dispose() }
$o.Save((Join-Path (Get-Location) $Out)); $o.Dispose()
