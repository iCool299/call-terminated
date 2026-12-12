# Jump reference sheet for ChatGPT (sprites/zee/jump/jump_reference.png, 1536x1024, 2x4 cells of 384x512): a mannequin in
# the 8 key poses of a standing jump, side view facing right: crouch, take-off, rising, top, falling, reaching for the
# ground, landing crouch, recovery. Near limbs white, far limbs dark grey. Angles in degrees from straight down,
# positive = forward; Lift = how far the hips are above standing height in the air frames.
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot; $dir = Join-Path $root 'sprites\zee\jump'; New-Item -ItemType Directory -Force $dir | Out-Null
$ThighLen = 88; $ShinLen = 88; $UpperLen = 60; $ForeLen = 56; $TorsoLen = 120; $GroundY = 470
$Keys = @(
  @{ n = 'CROUCH';     lean = 28; nT = 70; nS = -25; fT = 60; fS = -30; nU = -55; nF = -25; fU = -45; fF = -15; lift = -1 },
  @{ n = 'TAKE-OFF';   lean = 8;  nT = -8; nS = -15; fT = 4;  fS = -20; nU = 165; nF = 170; fU = 155; fF = 165; lift = -1 },
  @{ n = 'RISING';     lean = 5;  nT = 50; nS = -35; fT = 20; fS = -55; nU = 150; nF = 140; fU = 140; fF = 130; lift = 10 },
  @{ n = 'TOP';        lean = 12; nT = 85; nS = -15; fT = 65; fS = -35; nU = 100; nF = 60;  fU = 85;  fF = 50;  lift = 45 },
  @{ n = 'FALLING';    lean = 5;  nT = 35; nS = 0;   fT = 10; fS = -20; nU = 125; nF = 115; fU = 60;  fF = 50;  lift = 35 },
  @{ n = 'REACH DOWN'; lean = 0;  nT = 18; nS = 8;   fT = -2; fS = -6;  nU = 95;  nF = 95;  fU = 80;  fF = 85;  lift = 10 },
  @{ n = 'LANDING';    lean = 28; nT = 68; nS = -25; fT = 58; fS = -30; nU = 45;  nF = 75;  fU = 35;  fF = 70;  lift = -1 },
  @{ n = 'RECOVER';    lean = 10; nT = 20; nS = -8;  fT = 14; fS = -14; nU = 10;  nF = 55;  fU = -5;  fF = 45;  lift = -1 })
function Get-Pt($p, $a, $len) { [System.Drawing.PointF]::new($p.X + $len * [Math]::Sin($a * [Math]::PI / 180), $p.Y + $len * [Math]::Cos($a * [Math]::PI / 180)) }
function New-Pen($c, $w) { $pen = New-Object System.Drawing.Pen $c, $w; $pen.StartCap = 'Round'; $pen.EndCap = 'Round'; $pen.LineJoin = 'Round'; $pen }
function Get-Leg($hip, $t, $s) { $kn = Get-Pt $hip $t $ThighLen; $an = Get-Pt $kn $s $ShinLen; $toe = Get-Pt $an ($s + 90) 28; @($hip, $kn, $an, $toe) }
$sheet = New-Object System.Drawing.Bitmap 1536, 1024; $g = [System.Drawing.Graphics]::FromImage($sheet); $g.SmoothingMode = 'AntiAlias'; $g.Clear([System.Drawing.Color]::White)
$black = [System.Drawing.Color]::Black; $dark = [System.Drawing.Color]::FromArgb(90, 90, 90); $light = [System.Drawing.Color]::FromArgb(245, 245, 245); $mid = [System.Drawing.Color]::FromArgb(170, 170, 170)
$font = New-Object System.Drawing.Font 'Arial', 18, ([System.Drawing.FontStyle]::Bold)
$standHip = $GroundY - 20 - ($ThighLen + $ShinLen)
for ($i = 0; $i -lt 8; $i++) {
  $k = $Keys[$i]; $ox = ($i % 4) * 384; $oy = [Math]::Floor($i / 4) * 512; $hipX = $ox + 175
  $zero = [System.Drawing.PointF]::new($hipX, 0); $a = Get-Leg $zero $k.nT $k.nS; $b = Get-Leg $zero $k.fT $k.fS
  if ($k.lift -lt 0) { $hy = $oy + $GroundY - 20 - [Math]::Max($a[2].Y, $b[2].Y) } else { $hy = $oy + $standHip - $k.lift }
  $hip = [System.Drawing.PointF]::new($hipX, $hy); $nLeg = Get-Leg $hip $k.nT $k.nS; $fLeg = Get-Leg $hip $k.fT $k.fS
  $neck = [System.Drawing.PointF]::new($hipX + $TorsoLen * [Math]::Sin($k.lean * [Math]::PI / 180), $hy - $TorsoLen * [Math]::Cos($k.lean * [Math]::PI / 180))
  $shoulder = [System.Drawing.PointF]::new($neck.X - 4, $neck.Y + 12)
  $e1 = Get-Pt $shoulder $k.nU $UpperLen; $nArm = @($shoulder, $e1, (Get-Pt $e1 $k.nF $ForeLen))
  $e2 = Get-Pt $shoulder $k.fU $UpperLen; $fArm = @($shoulder, $e2, (Get-Pt $e2 $k.fF $ForeLen))
  $g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(190, 190, 190)), 2), $ox + 10, $oy + $GroundY, $ox + 374, $oy + $GroundY)
  $g.DrawLines((New-Pen $black 22), [System.Drawing.PointF[]]$fLeg); $g.DrawLines((New-Pen $dark 16), [System.Drawing.PointF[]]$fLeg)
  $g.DrawLines((New-Pen $black 18), [System.Drawing.PointF[]]$fArm); $g.DrawLines((New-Pen $dark 12), [System.Drawing.PointF[]]$fArm)
  $g.DrawLine((New-Pen $black 44), $hip, $neck); $g.DrawLine((New-Pen $mid 38), $hip, $neck)
  $hc = [System.Drawing.PointF]::new($neck.X + 12, $neck.Y - 34)
  $g.FillEllipse([System.Drawing.Brushes]::Black, $hc.X - 32, $hc.Y - 32, 64, 64); $g.FillEllipse((New-Object System.Drawing.SolidBrush $mid), $hc.X - 29, $hc.Y - 29, 58, 58)
  $g.FillPolygon([System.Drawing.Brushes]::Black, [System.Drawing.PointF[]]@([System.Drawing.PointF]::new($hc.X + 26, $hc.Y - 8), [System.Drawing.PointF]::new($hc.X + 44, $hc.Y + 2), [System.Drawing.PointF]::new($hc.X + 26, $hc.Y + 10)))
  $g.DrawLines((New-Pen $black 24), [System.Drawing.PointF[]]$nLeg); $g.DrawLines((New-Pen $light 18), [System.Drawing.PointF[]]$nLeg)
  $g.DrawLines((New-Pen $black 20), [System.Drawing.PointF[]]$nArm); $g.DrawLines((New-Pen $light 14), [System.Drawing.PointF[]]$nArm)
  foreach ($h in $nArm[2], $fArm[2]) { $g.FillEllipse([System.Drawing.Brushes]::Black, $h.X - 10, $h.Y - 10, 20, 20) }
  $g.DrawString("$($i + 1) $($k.n)", $font, [System.Drawing.Brushes]::Black, $ox + 10, $oy + 478) }
$g.Dispose(); $out = Join-Path $dir 'jump_reference.png'; $sheet.Save($out); $sheet.Dispose(); "reference -> $out"
