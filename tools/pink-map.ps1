# Paints the pixels frame-audit counts as pink in magenta on one cell (4x), to see WHERE they are.
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300, [int]$Cell = 0, [Parameter(Mandatory)][string]$Out)
Add-Type -AssemblyName System.Drawing
$s = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Strip).Path); $o = New-Object System.Drawing.Bitmap ($CellW*2), 320
for ($y = 0; $y -lt 320; $y++) { for ($x = 0; $x -lt $CellW; $x++) { $p = $s.GetPixel($Cell*$CellW + $x, $y); if ($p.A -lt 128) { continue }
  $o.SetPixel($x, $y, $p); $sum = $p.R + $p.G + $p.B; $pink = $sum -gt 480 -and ($p.R - $p.G) -ge 8 -and ($p.R - $p.G) -le 70 -and $p.B -ge ($p.G - 10)
  $o.SetPixel($CellW + $x, $y, $(if ($pink) { [System.Drawing.Color]::Magenta } else { [System.Drawing.Color]::FromArgb(255, [int]($p.R/3+120), [int]($p.G/3+120), [int]($p.B/3+120)) })) } }
$o.Save((Join-Path (Get-Location) $Out)); $s.Dispose(); $o.Dispose()
