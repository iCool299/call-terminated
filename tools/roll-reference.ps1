# Dodge-roll reference sheet for ChatGPT (sprites/zee/roll/roll_reference.png, 1536x1024, 2x4 cells of 384x512): a
# mannequin doing a forward roll, side view facing right: crouch, dive, tucked ball rolling over (3 frames, the same tuck
# turned 70/160/250 degrees), feet landing, rising, almost the guard stance. Near limbs white, far limbs dark grey.
# Limb angles in degrees from straight down, positive = forward; Lean = torso tilt forward from upright; R turns the
# whole pose forward (the roll). Each figure is dropped onto the floor line by its lowest point.
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot; $dir = Join-Path $root 'sprites\zee\roll'; New-Item -ItemType Directory -Force $dir | Out-Null
$ThighLen = 80; $ShinLen = 80; $UpperLen = 56; $ForeLen = 52; $TorsoLen = 110; $HeadR = 30; $GroundY = 470
$Tuck = @{ lean = 40; nT = 150; nS = 0; fT = 140; fS = -8; nU = 110; nF = 20; fU = 100; fF = 15 }   # knees to chest, arms hugging the shins
$Keys = @(
  @{ n = 'CROUCH';    lean = 30; nT = 70;  nS = -25; fT = 60;  fS = -30; nU = 50; nF = 90;  fU = 40; fF = 80;  R = 0 },
  @{ n = 'DIVE';      lean = 72; nT = -25; nS = -35; fT = 40;  fS = -20; nU = 15; nF = 10;  fU = 25; fF = 15;  R = 0 },
  ($Tuck + @{ n = 'ROLL 1'; R = 70 }),
  ($Tuck + @{ n = 'ROLL 2'; R = 160 }),
  ($Tuck + @{ n = 'ROLL 3'; R = 250 }),
  @{ n = 'FEET LAND'; lean = 50; nT = 100; nS = -5;  fT = 90;  fS = -12; nU = 80; nF = 100; fU = 70; fF = 95;  R = 0 },
  @{ n = 'RISING';    lean = 28; nT = 65;  nS = -25; fT = 55;  fS = -30; nU = 20; nF = 150; fU = 10; fF = 140; R = 0 },
  @{ n = 'GUARD';     lean = 8;  nT = 20;  nS = -10; fT = -10; fS = -20; nU = 15; nF = 160; fU = 5;  fF = 150; R = 0 })
function Get-Dir($a) { [System.Drawing.PointF]::new([Math]::Sin($a * [Math]::PI / 180), [Math]::Cos($a * [Math]::PI / 180)) }
function Get-Pt($p, $a, $len) { $d = Get-Dir $a; [System.Drawing.PointF]::new($p.X + $len * $d.X, $p.Y + $len * $d.Y) }
function New-Pen($c, $w) { $pen = New-Object System.Drawing.Pen $c, $w; $pen.StartCap = 'Round'; $pen.EndCap = 'Round'; $pen.LineJoin = 'Round'; $pen }
function Get-Figure($k) {   # all joints around a hip at 0,0
  $R = $k.R; $o = [System.Drawing.PointF]::new(0, 0); $t = 180 - $k.lean - $R
  $kn = Get-Pt $o ($k.nT - $R) $ThighLen; $an = Get-Pt $kn ($k.nS - $R) $ShinLen; $nLeg = @($o, $kn, $an, (Get-Pt $an ($k.nS - $R + 90) 26))
  $kn = Get-Pt $o ($k.fT - $R) $ThighLen; $an = Get-Pt $kn ($k.fS - $R) $ShinLen; $fLeg = @($o, $kn, $an, (Get-Pt $an ($k.fS - $R + 90) 26))
  $neck = Get-Pt $o $t $TorsoLen; $sh = Get-Pt $neck ($t + 180) 12
  $e = Get-Pt $sh ($k.nU - $R) $UpperLen; $nArm = @($sh, $e, (Get-Pt $e ($k.nF - $R) $ForeLen))
  $e = Get-Pt $sh ($k.fU - $R) $UpperLen; $fArm = @($sh, $e, (Get-Pt $e ($k.fF - $R) $ForeLen))
  $head = Get-Pt $neck $t ($HeadR + 4); @{ t = $t; neck = $neck; head = $head; nLeg = $nLeg; fLeg = $fLeg; nArm = $nArm; fArm = $fArm } }
$sheet = New-Object System.Drawing.Bitmap 1536, 1024; $g = [System.Drawing.Graphics]::FromImage($sheet); $g.SmoothingMode = 'AntiAlias'; $g.Clear([System.Drawing.Color]::White)
$black = [System.Drawing.Color]::Black; $dark = [System.Drawing.Color]::FromArgb(90, 90, 90); $light = [System.Drawing.Color]::FromArgb(245, 245, 245); $mid = [System.Drawing.Color]::FromArgb(170, 170, 170)
$font = New-Object System.Drawing.Font 'Arial', 18, ([System.Drawing.FontStyle]::Bold)
for ($i = 0; $i -lt 8; $i++) {
  $k = $Keys[$i]; $F = Get-Figure $k; $ox = ($i % 4) * 384; $oy = [Math]::Floor($i / 4) * 512
  $pts = @($F.nLeg + $F.fLeg + $F.nArm + $F.fArm); $low = ($pts | ForEach-Object { $_.Y } | Measure-Object -Maximum).Maximum + 10
  $low = [Math]::Max($low, $F.head.Y + $HeadR); $xs = $pts + @($F.head) | ForEach-Object { $_.X }; $cx = (($xs | Measure-Object -Minimum).Minimum + ($xs | Measure-Object -Maximum).Maximum) / 2
  $dx = $ox + 192 - $cx; $dy = $oy + $GroundY - $low
  $mv = { param($p) [System.Drawing.PointF]::new($p.X + $dx, $p.Y + $dy) }
  $nLeg = [System.Drawing.PointF[]]($F.nLeg | ForEach-Object { & $mv $_ }); $fLeg = [System.Drawing.PointF[]]($F.fLeg | ForEach-Object { & $mv $_ })
  $nArm = [System.Drawing.PointF[]]($F.nArm | ForEach-Object { & $mv $_ }); $fArm = [System.Drawing.PointF[]]($F.fArm | ForEach-Object { & $mv $_ })
  $hip = & $mv ([System.Drawing.PointF]::new(0, 0)); $neck = & $mv $F.neck; $hc = & $mv $F.head
  $g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(190, 190, 190)), 2), $ox + 10, $oy + $GroundY, $ox + 374, $oy + $GroundY)
  $g.DrawLines((New-Pen $black 22), $fLeg); $g.DrawLines((New-Pen $dark 16), $fLeg)
  $g.DrawLines((New-Pen $black 18), $fArm); $g.DrawLines((New-Pen $dark 12), $fArm)
  $g.DrawLine((New-Pen $black 44), $hip, $neck); $g.DrawLine((New-Pen $mid 38), $hip, $neck)
  $g.FillEllipse([System.Drawing.Brushes]::Black, $hc.X - $HeadR - 2, $hc.Y - $HeadR - 2, 2 * $HeadR + 4, 2 * $HeadR + 4); $g.FillEllipse((New-Object System.Drawing.SolidBrush $mid), $hc.X - $HeadR, $hc.Y - $HeadR, 2 * $HeadR, 2 * $HeadR)
  $f = $F.t - 90; $nose = Get-Pt $hc $f ($HeadR + 14); $a1 = Get-Pt (Get-Pt $hc $f ($HeadR - 2)) $F.t 9; $a2 = Get-Pt (Get-Pt $hc $f ($HeadR - 2)) ($F.t + 180) 9
  $g.FillPolygon([System.Drawing.Brushes]::Black, [System.Drawing.PointF[]]@($a1, $nose, $a2))
  $g.DrawLines((New-Pen $black 24), $nLeg); $g.DrawLines((New-Pen $light 18), $nLeg)
  $g.DrawLines((New-Pen $black 20), $nArm); $g.DrawLines((New-Pen $light 14), $nArm)
  foreach ($h in $nArm[2], $fArm[2]) { $g.FillEllipse([System.Drawing.Brushes]::Black, $h.X - 9, $h.Y - 9, 18, 18) }
  $g.DrawString("$($i + 1) $($k.n)", $font, [System.Drawing.Brushes]::Black, $ox + 10, $oy + 478) }
$g.Dispose(); $out = Join-Path $dir 'roll_reference.png'; $sheet.Save($out); $sheet.Dispose(); "reference -> $out"
