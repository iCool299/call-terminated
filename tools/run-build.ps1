# Zee's run (sprites/zee/run7): ChatGPT drew one 4-frame run sheet from idle (gpt_1.png, top row = cells c0..c3, cut to
# 1024 canvases at 2x by NN); single-frame edits (fresh chat each) gave the arm positions the sheet lacked:
#   e_pass = c2 with both arms passing her sides; e_sw0/e_sw1/e_sw3 = c0/c1/c3 with near and far arm swapped;
#   p_pass = e_pass re-edited so only ONE fist shows (built at e_pass's height via -MatchTo).
# Every frame lives on the same 1024 canvas, so ONE uniform scale maps them all to the 300x320 cell (no per-frame size
# guessing): -Height sets it from frame 1 (head top to feet = idle's 250 px). Grounded frames stand on y 307, airborne
# frames keep their height above the floor (measured against frame 1's feet), and each frame's jacket centre goes to
# idle's jacket x so she doesn't slide.
param([string]$Dir = 'sprites\zee\run7', [string[]]$Frames = @('c0', 'c1', 'p_pass', 'e_sw3', 'e_sw0', 'e_sw1', 'p_pass', 'c3'),
      [int[]]$Air = @(3, 7), [double]$Height = 251, [string]$Out = 'sprites\zee\run7\run.png', [double]$JacketX = 149.4, [int]$FeetY = 307,
      [string[]]$MatchTo = @('', '', 'e_pass', '', '', '', 'e_pass', ''))   # per frame: a canvas (same pose) whose height this frame is scaled to (redrawn frames drawn smaller)
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
if (-not ('RunBuild1' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Drawing.Drawing2D;
public class RunBuild1 {
  public Bitmap Bmp; public int Top = 9999, Bot = -1; public double JX = 512;
  // any size -> 1024 canvas, green keyed out (fringe neutralised); top, feet and jacket-blue centre measured
  public RunBuild1(string path) {
    using (var src = new Bitmap(path)) { Bmp = new Bitmap(1024, 1024, PixelFormat.Format32bppArgb);
      using (var g = Graphics.FromImage(Bmp)) { g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.DrawImage(src, 0, 0, 1024, 1024); } }
    double bx = 0; int bc = 0;
    for (int y = 0; y < 1024; y++) for (int x = 0; x < 1024; x++) { var c = Bmp.GetPixel(x, y); int R = c.R, G = c.G, B = c.B;
      if (G > 140 && G > R + 50 && G > B + 50) { Bmp.SetPixel(x, y, Color.Transparent); continue; }
      if (G > R + 25 && G > B + 25) Bmp.SetPixel(x, y, Color.FromArgb(c.A, R, Math.Max(R, B), B));
      if (y < Top) Top = y; if (y > Bot) Bot = y; }
    for (int y = Top + 150; y < 1024; y++) for (int x = 0; x < 1024; x++) { var c = Bmp.GetPixel(x, y);
      if (c.A > 0 && c.B > c.R + 50 && c.B > c.G + 10) { bx += x; bc++; } }
    if (bc > 0) JX = bx / bc; }
}
'@ }
function Load-Canvas($name) { New-Object RunBuild1 (Join-Path $root "$Dir\$name.png") }
$cs = @(); foreach ($f in $Frames) { $cs += Load-Canvas $f }
$ms = @(); for ($k = 0; $k -lt $cs.Count; $k++) { if ($MatchTo.Count -gt $k -and $MatchTo[$k]) { $ms += Load-Canvas $MatchTo[$k] } else { $ms += $cs[$k] } }
$ground = $ms[0].Bot; $S = $Height / ($ms[0].Bot - $ms[0].Top)
$strip = New-Object System.Drawing.Bitmap (300 * $cs.Count), 320
$g = [System.Drawing.Graphics]::FromImage($strip); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
for ($k = 0; $k -lt $cs.Count; $k++) { $c = $cs[$k]; $m = $ms[$k]
  $Sk = $S * ($m.Bot - $m.Top) / ($c.Bot - $c.Top)   # uniform; same height as the matched frame
  $feet = if ($Air -contains $k) { $FeetY - ($ground - $m.Bot) * $S } else { $FeetY }
  $x0 = $k * 300 + $JacketX - $c.JX * $Sk; $y0 = $feet - $c.Bot * $Sk
  $g.DrawImage($c.Bmp, [float]$x0, [float]$y0, [float](1024 * $Sk), [float](1024 * $Sk))
  "f$($k+1) $($Frames[$k]): top $([Math]::Round($y0 + $c.Top * $Sk)) feet $([Math]::Round($feet)) height $([Math]::Round(($c.Bot - $c.Top) * $Sk)) scale $([Math]::Round($Sk,4))"
  $c.Bmp.Dispose() }
$g.Dispose()
# hard alpha (pixel art), no half-transparent edge
for ($yy = 0; $yy -lt 320; $yy++) { for ($xx = 0; $xx -lt $strip.Width; $xx++) { $px = $strip.GetPixel($xx, $yy)
  if ($px.A -gt 0 -and $px.A -lt 255) { if ($px.A -lt 128) { $strip.SetPixel($xx, $yy, [System.Drawing.Color]::Transparent) } else { $strip.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb(255, $px.R, $px.G, $px.B)) } } } }
$strip.Save((Join-Path $root $Out)); $strip.Dispose(); "scale $([Math]::Round($S,4)) -> $Out"
