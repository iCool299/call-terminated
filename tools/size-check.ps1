# Zee's size per cell, measured by the white shoes (the one rigid part: face/hair area changes with head turn).
# Prints sqrt(shoe area / idle frame 0 shoe area): 1.000 = same size as idle. Feed 1/value into run-cycle.ps1 -Grow.
# Usage: tools\size-check.ps1 -Strip assets\characters\zee\zee_combo_right.png
param([string]$Strip, [int]$CellW = 300)
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
function Measure-Shoe($b, $c) { $n = 0; for ($y = 250; $y -lt $b.Height; $y++) { for ($x = $c * $CellW; $x -lt $c * $CellW + $CellW; $x++) { $p = $b.GetPixel($x, $y); if ($p.A -gt 128 -and $p.R -gt 190 -and $p.G -gt 170 -and $p.B -gt 180) { $n++ } } }; $n }
$i = New-Object System.Drawing.Bitmap (Join-Path $root 'assets\characters\zee\zee_idle_right.png'); $s0 = Measure-Shoe $i 0; $i.Dispose()
$b = New-Object System.Drawing.Bitmap (Join-Path $root $Strip); $n = [Math]::Floor($b.Width / $CellW)
for ($c = 0; $c -lt $n; $c++) { "cell {0}: size {1:N3} of idle" -f $c, [Math]::Sqrt((Measure-Shoe $b $c) / $s0) }; $b.Dispose()
