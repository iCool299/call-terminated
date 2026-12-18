# Puts strip cells back on ChatGPT's canvas layout (3x, 1024x1024 #00FF00, idle layout offset 62,40), so an approved
# frame can be uploaded as a POSE reference next to idle_edit_base.png: "pose from image 2, character and size from image 1".
# Usage: tools\pose-ref.ps1 -Strip <png> [-CellW 400] -Cells 0,1,2 -OutDir <dir> [-Prefix ref_]
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300, [Parameter(Mandatory)][int[]]$Cells, [Parameter(Mandatory)][string]$OutDir, [string]$Prefix = 'ref_')
Add-Type -AssemblyName System.Drawing
$s = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Strip).Path); New-Item -ItemType Directory -Force $OutDir | Out-Null
foreach ($c in $Cells) { $o = New-Object System.Drawing.Bitmap 1024, 1024; $g = [System.Drawing.Graphics]::FromImage($o); $g.Clear([System.Drawing.Color]::FromArgb(0, 255, 0)); $g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
  $x0 = $c * $CellW + ($CellW - 300) / 2; $g.DrawImage($s, [System.Drawing.Rectangle]::new(62, 40, 900, 960), [System.Drawing.Rectangle]::new($x0, 0, 300, 320), 'Pixel'); $g.Dispose()
  $p = Join-Path $OutDir "$Prefix$c.png"; $o.Save($p); $o.Dispose(); $p }
$s.Dispose()
