# Run-cycle reference sheet for ChatGPT (sprites/zee/run/cycle/run_reference.png, 1536x1024, 2x4 cells of 384x512):
# a mannequin in the 8 classic run poses (contact, down, push-off, airborne, then the other leg), side view facing right.
# Near limbs white, far limbs dark grey, so the drawing can tell which arm/leg is in front. Angles: degrees from
# straight down, positive = forward.
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot; $out = Join-Path $root 'sprites\zee\run\cycle\run_reference.png'
$Lean = 15; $Th = 88; $Sh = 88; $Up = 60; $Lo = 56; $Torso = 120; $Ground = 470
# per half-cycle pose: stance leg s / swing leg w (thigh, shin), arm on the stance side a / swing side b (upper, fore), body lift
$Poses = @(
  @{ sT = 25;  sS = 10;  wT = -20; wS = -95;  aU = -35; aL = 50;  bU = 35;  bL = 125; lift = 0;  ground = 's' },   # contact
  @{ sT = 5;   sS = -25; wT = 10;  wS = -120; aU = 0;   aL = 80;  bU = 0;   bL = 80;  lift = 0;  ground = 's' },   # down: arms passing
  @{ sT = -35; sS = -45; wT = 75;  wS = -15;  aU = 50;  aL = 145; bU = -50; bL = 40;  lift = 0;  ground = 's' },   # push-off, knee drive
  @{ sT = -30; sS = -105; wT = 50; wS = 10;   aU = 40;  aL = 135; bU = -45; bL = 45;  lift = 30; ground = '' })   # airborne
function Get-Pt($p, $a, $len) { [System.Drawing.PointF]::new($p.X + $len * [Math]::Sin($a * [Math]::PI / 180), $p.Y + $len * [Math]::Cos($a * [Math]::PI / 180)) }
function New-Pen($c, $w) { $p = New-Object System.Drawing.Pen $c, $w; $p.StartCap = 'Round'; $p.EndCap = 'Round'; $p.LineJoin = 'Round'; $p }
$sheet = New-Object System.Drawing.Bitmap 1536, 1024; $g = [System.Drawing.Graphics]::FromImage($sheet); $g.SmoothingMode = 'AntiAlias'; $g.Clear([System.Drawing.Color]::White)
$black = [System.Drawing.Color]::Black; $dark = [System.Drawing.Color]::FromArgb(90, 90, 90); $light = [System.Drawing.Color]::FromArgb(245, 245, 245); $mid = [System.Drawing.Color]::FromArgb(170, 170, 170)
$font = New-Object System.Drawing.Font 'Arial', 18, ([System.Drawing.FontStyle]::Bold)
$names = 'CONTACT', 'DOWN', 'PUSH-OFF', 'AIRBORNE'
for ($f = 0; $f -lt 8; $f++) {
  $s = $Poses[$f % 4]; $nearStance = $f -lt 4; $ox = ($f % 4) * 384; $oy = [Math]::Floor($f / 4) * 512; $hipX = $ox + 170
  $leg = { param($k, $hy) $h = [System.Drawing.PointF]::new($hipX, $hy); $kn = Get-Pt $h $s["${k}T"] $Th; $an = Get-Pt $kn $s["${k}S"] $Sh; $toe = Get-Pt $an ($s["${k}S"] + 90) 28; @($h, $kn, $an, $toe) }
  $t = & $leg 's' 0; $u = & $leg 'w' 0
  $low = $(if ($s.ground) { $t[2].Y } else { [Math]::Max($t[2].Y, $u[2].Y) }); $hy = $oy + $Ground - 20 - $low - $s.lift
  $sLeg = & $leg 's' $hy; $wLeg = & $leg 'w' $hy
  $hip = $sLeg[0]; $neck = [System.Drawing.PointF]::new($hipX + $Torso * [Math]::Sin($Lean * [Math]::PI / 180), $hy - $Torso * [Math]::Cos($Lean * [Math]::PI / 180))
  $shoulder = [System.Drawing.PointF]::new($neck.X - 4, $neck.Y + 12)
  $arm = { param($a, $b) $el = Get-Pt $shoulder $a $Up; $ha = Get-Pt $el $b $Lo; @($shoulder, $el, $ha) }
  $aArm = & $arm $s.aU $s.aL; $bArm = & $arm $s.bU $s.bL
  if ($nearStance) { $nL = $sLeg; $fL = $wLeg; $nA = $aArm; $fA = $bArm } else { $nL = $wLeg; $fL = $sLeg; $nA = $bArm; $fA = $aArm }
  $g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(190, 190, 190)), 2), $ox + 10, $oy + $Ground, $ox + 374, $oy + $Ground)
  $g.DrawLines((New-Pen $black 22), [System.Drawing.PointF[]]$fL); $g.DrawLines((New-Pen $dark 16), [System.Drawing.PointF[]]$fL)
  $g.DrawLines((New-Pen $black 18), [System.Drawing.PointF[]]$fA); $g.DrawLines((New-Pen $dark 12), [System.Drawing.PointF[]]$fA)
  $g.DrawLine((New-Pen $black 44), $hip, $neck); $g.DrawLine((New-Pen $mid 38), $hip, $neck)
  $hc = [System.Drawing.PointF]::new($neck.X + 12, $neck.Y - 34)
  $g.FillEllipse([System.Drawing.Brushes]::Black, $hc.X - 32, $hc.Y - 32, 64, 64); $g.FillEllipse((New-Object System.Drawing.SolidBrush $mid), $hc.X - 29, $hc.Y - 29, 58, 58)
  $g.FillPolygon([System.Drawing.Brushes]::Black, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new($hc.X + 26, $hc.Y - 8), [System.Drawing.PointF]::new($hc.X + 44, $hc.Y + 2), [System.Drawing.PointF]::new($hc.X + 26, $hc.Y + 10)))
  $g.DrawLines((New-Pen $black 24), [System.Drawing.PointF[]]$nL); $g.DrawLines((New-Pen $light 18), [System.Drawing.PointF[]]$nL)
  $g.DrawLines((New-Pen $black 20), [System.Drawing.PointF[]]$nA); $g.DrawLines((New-Pen $light 14), [System.Drawing.PointF[]]$nA)
  foreach ($p in $nA[2], $fA[2]) { $g.FillEllipse([System.Drawing.Brushes]::Black, $p.X - 10, $p.Y - 10, 20, 20) }
  $g.DrawString("$($f + 1) $($names[$f % 4])", $font, [System.Drawing.Brushes]::Black, $ox + 10, $oy + 478) }
$g.Dispose(); $sheet.Save($out); $sheet.Dispose(); "reference -> $out"
