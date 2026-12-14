# Zee's run from a ChatGPT run-cycle sheet (sprites/zee/run/cycle/<Sheet>.png: 2x4 cells of 384x512 on green), drawn over
# the pose reference from tools/run-reference.ps1. The drawings are used as drawn: green keyed out, ONE scale for all
# frames (her head as wide as in the walk), jacket centred so she doesn't slide, grounded frames standing on the floor
# (y 308), airborne frames (-Air) keeping the grounded body height raised by -Lift. -Swap 4=run_f4 takes a redone frame
# (a 384x512 single cell) for that cell; with -Count 9 a 9th frame must come from -Swap 9=file.
param([string]$Sheet = 'run_cycle_full', [string[]]$Swap = @('4=run_f4', '5=run_f5'), [int[]]$Air = @(4, 7), [double]$Lift = 8, [double]$Scale = 0.48,   # cell -> strip: her head as big as in the walk (checked side by side)
      
      [string]$Out = '', [int]$CellW = 300, [int]$CellH = 320, [int]$FeetY = 308, [int]$BodyX = 155, [string]$Dir = 'sprites\zee\run\cycle', [int]$Count = 8, [switch]$CenterBox, [string[]]$Grow = @())   # -CenterBox: centre on the whole figure (roll); -Grow 8=1.15: one frame drawn bigger   # -Dir sprites\zee\jump: the same processing for the jump sheet
Add-Type -AssemblyName System.Drawing
if (-not ('RunCell3' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class RunCell3 {
  // keys green out of a 384x512 cell; returns { hair width, jacket cx, jacket cy, bottom }
  public static double[] Key(Bitmap b){
    var d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb);
    var a=new byte[d.Stride*b.Height]; Marshal.Copy(d.Scan0,a,0,a.Length); int W=b.Width,H=b.Height,bot=0,minx=W,maxx=0; double sx=0,sy=0,n=0; var hl=new int[H]; var hr=new int[H];
    for(int y=0;y<H;y++){ hl[y]=-1; for(int x=0;x<W;x++){ int i=y*d.Stride+x*4; int B=a[i],G=a[i+1],R=a[i+2];
      if((G>140&&G>R+50&&G>B+50)||x<14||x>=W-14){ a[i+3]=0; continue; }   /* edge strip: bits of the neighbouring drawing */
      if(G>R&&G>B){ a[i+1]=(byte)Math.Max(R,B); G=a[i+1]; }                       // green spill on the outline
      if(y>bot) bot=y; if(x<minx) minx=x; if(x>maxx) maxx=x;
      if(B>R+60&&B>120){ sx+=x; sy+=y; n++; }                                      // denim
      if(R>G+15&&R>=B&&R+G+B<380&&R>90){ if(hl[y]<0) hl[y]=x; hr[y]=x; } } }      // brown hair
    double jy=sy/n; int hair=0; for(int y=0;y<jy-40;y++) if(hl[y]>=0&&hr[y]-hl[y]>hair) hair=hr[y]-hl[y];
    Marshal.Copy(a,0,d.Scan0,a.Length); b.UnlockBits(d); return new double[]{hair,sx/n,jy,bot,(minx+maxx)/2.0}; }
}
"@ }
$root = Split-Path -Parent $PSScriptRoot; $dir = Join-Path $root $Dir
$fr = @(); for ($i = 1; $i -le $Count; $i++) {
  $file = Join-Path $dir "$Sheet.png"; if ($i -gt 8) { $file = $null }; $cx = (($i - 1) % 4) * 384; $cy = [Math]::Floor(($i - 1) / 4) * 512
  foreach ($s in $Swap) { $n, $f = $s.Split('='); if ([int]$n -eq $i) { $file = Join-Path $dir "$f.png"; $cx = 0; $cy = 0 } }
  $src = New-Object System.Drawing.Bitmap $file
  $c = $src.Clone((New-Object System.Drawing.Rectangle $cx, $cy, 384, 512), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb); $src.Dispose()
  $m = [RunCell3]::Key($c); $fr += [pscustomobject]@{ I = $i; Img = $c; Hair = $m[0]; Jx = $m[1]; Jy = $m[2]; Bot = $m[3]; Bx = $m[4]; Air = $Air -contains $i } }
$S = $Scale          # one scale for every frame
$gJy = ($fr | Where-Object { -not $_.Air } | ForEach-Object { $FeetY - ($_.Bot - $_.Jy) * $S } | Measure-Object -Average).Average
$strip = New-Object System.Drawing.Bitmap ($CellW * ($Count + 1)), $CellH, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($strip); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'HighQuality'
foreach ($f in $fr) {
  $fs = $S; foreach ($gr in $Grow) { $n, $v = $gr.Split('='); if ([int]$n -eq $f.I) { $fs = $S * [double]$v } }
  $cxp = $(if ($CenterBox) { $f.Bx } else { $f.Jx }); $bx = $(if ($CenterBox) { 150 } else { $BodyX })
  $dx = ($f.I - 1) * $CellW + $bx - $cxp * $fs
  $dy = $(if ($f.Air) { [Math]::Min($gJy - $Lift - $f.Jy * $fs, $FeetY - $f.Bot * $fs) } else { $FeetY - $f.Bot * $fs })   # air frames never below the floor
  $g.DrawImage($f.Img, [float]$dx, [float]$dy, [float](384 * $fs), [float](512 * $fs)) }
# bridge cell (idle -> gait in-between), same as the walk strip's last cell
$old = New-Object System.Drawing.Bitmap (Join-Path $root 'assets\characters\zee\zee_walk_right.png')
$g.DrawImage($old, (New-Object System.Drawing.Rectangle ($Count * $CellW), 0, $CellW, $CellH), (New-Object System.Drawing.Rectangle ($old.Width - $CellW), 0, $CellW, $CellH), [System.Drawing.GraphicsUnit]::Pixel); $old.Dispose()
$g.Dispose(); if (-not $Out) { $Out = Join-Path $root 'assets\characters\zee\zee_run_right.png' }; $strip.Save($Out); $strip.Dispose()
"scale $([Math]::Round($S,3)); hair widths: $(($fr | ForEach-Object { $_.Hair }) -join ', '); run strip -> $Out"
