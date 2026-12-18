# Sheet for judging size BY EYE: one row per cell; the cell's head (left, 4x) next to idle's head drawn at -Scales.
# Pick the idle head whose face (eye, nose, mouth, chin) is as big as the cell's; that value is the cell's size vs idle.
# Usage: tools\head-compare.ps1 -Strip <png> [-CellW 400] -Out <png>
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300, [Parameter(Mandatory)][string]$Out, [double[]]$Scales = @(0.75,0.8,0.85,0.9,0.95,1.0,1.05,1.1,1.15))
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$i = [System.Drawing.Bitmap]::FromFile((Join-Path $root 'assets\characters\zee\zee_idle_right.png')); $s = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Strip).Path)
function Get-Top($b, $x0, $w) { for ($y = 0; $y -lt 320; $y++) { for ($x = 0; $x -lt $w; $x++) { if ($b.GetPixel($x0 + $x, $y).A -gt 100) { return @($x, $y) } } } }
$n = [int]($s.Width / $CellW); $Z = 3; $B = 80; $o = New-Object System.Drawing.Bitmap ($B * $Z * (1 + $Scales.Count)), ($B * $Z * $n); $g = [System.Drawing.Graphics]::FromImage($o)
$g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'; $g.Clear([System.Drawing.Color]::White); $f = New-Object System.Drawing.Font 'Arial', 14
$ti = Get-Top $i 0 300
for ($c = 0; $c -lt $n; $c++) { $t = Get-Top $s ($c * $CellW) $CellW; $y0 = $c * $B * $Z
  $g.DrawImage($s, [System.Drawing.Rectangle]::new(0, $y0, $B * $Z, $B * $Z), [System.Drawing.Rectangle]::new($c * $CellW + $t[0] - 40, $t[1] - 4, $B, $B), 'Pixel'); $g.DrawString("cell $c", $f, [System.Drawing.Brushes]::Blue, 2, $y0 + 2)
  $k = 1; foreach ($sc in $Scales) { $src = $B / $sc; $g.DrawImage($i, [System.Drawing.RectangleF]::new($k * $B * $Z, $y0, $B * $Z, $B * $Z), [System.Drawing.RectangleF]::new($ti[0] - 40 / $sc, $ti[1] - 4 / $sc, $src, $src), 'Pixel'); $g.DrawString("$sc", $f, [System.Drawing.Brushes]::Black, $k * $B * $Z + 2, $y0 + 2); $k++ } }
$o.Save((Join-Path (Get-Location) $Out)); $i.Dispose(); $s.Dispose(); $o.Dispose()
