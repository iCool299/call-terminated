# Moves each cell of a strip sideways (whole pixels, no scaling) so the back (left-most) foot sits where idle frame 0's
# back foot is. ChatGPT edits drift a few px sideways; without this she slides when a move starts or ends.
param([Parameter(Mandatory)][string]$Strip, [string]$Idle = 'assets\characters\zee\zee_idle_right.png')
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
function Get-FootX($b, $k) { for ($x = 0; $x -lt 300; $x++) { for ($y = 290; $y -lt 310; $y++) { if ($b.GetPixel($k * 300 + $x, $y).A -gt 100) { return $x } } }; return $null }
$im = [System.Drawing.Bitmap]::FromFile((Join-Path $root $Idle)); $ref = Get-FootX $im 0; $im.Dispose()
$p = Join-Path $root $Strip; $src = [System.Drawing.Bitmap]::FromFile($p); $n = $src.Width / 300
$o = New-Object System.Drawing.Bitmap $src.Width, 320; $g = [System.Drawing.Graphics]::FromImage($o)
for ($k = 0; $k -lt $n; $k++) { $fx = Get-FootX $src $k; $d = $ref - $fx
  $g.SetClip([System.Drawing.Rectangle]::new($k * 300, 0, 300, 320)); $g.DrawImage($src, [System.Drawing.Rectangle]::new($k * 300 + $d, 0, 300, 320), [System.Drawing.Rectangle]::new($k * 300, 0, 300, 320), [System.Drawing.GraphicsUnit]::Pixel); $g.ResetClip()
  "{0,2}: back foot {1} -> {2} (moved {3})" -f $k, $fx, $ref, $d }
$g.Dispose(); $src.Dispose(); $o.Save($p); $o.Dispose()
