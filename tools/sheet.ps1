# Contact sheet for checking by eye: idle frame 0 then the chosen cells of a strip, true size, grey background, rows of -PerRow.
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300, [int[]]$Cells = @(), [int]$PerRow = 8, [Parameter(Mandatory)][string]$Out)
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot; $i = [System.Drawing.Bitmap]::FromFile((Join-Path $root 'assets\characters\zee\zee_idle_right.png')); $s = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Strip).Path)
if (-not $Cells.Count) { $Cells = 0..([int]($s.Width / $CellW) - 1) }; $W = [math]::Max($CellW, 300); $rows = [math]::Ceiling(($Cells.Count) / $PerRow)
$o = New-Object System.Drawing.Bitmap ($W * ($PerRow + 1)), (320 * $rows); $g = [System.Drawing.Graphics]::FromImage($o); $g.Clear([System.Drawing.Color]::FromArgb(150,150,150)); $f = New-Object System.Drawing.Font 'Arial', 12
for ($r = 0; $r -lt $rows; $r++) { $g.DrawImage($i, [System.Drawing.Rectangle]::new(($W-300)/2, $r*320, 300, 320), [System.Drawing.Rectangle]::new(0,0,300,320), 'Pixel'); $g.DrawString('idle', $f, [System.Drawing.Brushes]::Black, 4, $r*320+4) }
for ($k = 0; $k -lt $Cells.Count; $k++) { $c = $Cells[$k]; $x = $W * (1 + $k % $PerRow); $y = 320 * [math]::Floor($k / $PerRow)
  $g.DrawImage($s, [System.Drawing.Rectangle]::new($x, $y, $CellW, 320), [System.Drawing.Rectangle]::new($c*$CellW, 0, $CellW, 320), 'Pixel'); $g.DrawString("$c", $f, [System.Drawing.Brushes]::Black, $x+4, $y+4) }
$o.Save((Join-Path (Get-Location) $Out)); $o.Dispose(); $s.Dispose(); $i.Dispose()
