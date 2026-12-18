# Height check: for each cell, the top of the head (first opaque row) and the lowest foot row; height = feet - top.
# Compared with idle frame 0. Usage: tools\height-report.ps1 -Strip <png> [-CellW 400]
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300)
Add-Type -AssemblyName System.Drawing
function Get-Span($b, $x0, $w) { $t = -1; $bt = -1; for ($y = 0; $y -lt $b.Height; $y++) { for ($x = 0; $x -lt $w; $x += 2) { if ($b.GetPixel($x0 + $x, $y).A -gt 100) { if ($t -lt 0) { $t = $y }; $bt = $y; break } } }; @($t, $bt) }
$root = Split-Path -Parent $PSScriptRoot; $i = [System.Drawing.Bitmap]::FromFile((Join-Path $root 'assets\characters\zee\zee_idle_right.png')); $ri = Get-Span $i 0 300; $i.Dispose(); $ih = $ri[1] - $ri[0]
$s = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Strip).Path); $n = [int]($s.Width / $CellW); $out = @()
for ($c = 0; $c -lt $n; $c++) { $r = Get-Span $s ($c * $CellW) $CellW; if ($r[0] -lt 0) { continue }; $h = $r[1] - $r[0]; $out += "{0}:{1}%" -f $c, [int](100 * $h / $ih) }
$s.Dispose(); "idle height $ih px (top $($ri[0]), feet $($ri[1])) | " + ($out -join ' ')
