# Aligns a ChatGPT face-edit image to the approved still, so only face areas can be copied across.
# 1) scales/places the edit like sprite-fix.ps1 (same height, floor, leg centre), 2) finds the pixel offset (+-Search) that best
# matches the approved still around the face box (Box = x0,y0,x1,y1 in the approved still), 3) writes the aligned edit + a zoomed
# comparison strip (approved | aligned edit | difference).
param([string]$Approved, [string]$Edit, [string]$Out, [int[]]$Box, [int]$Search = 10, [string]$Compare)
Add-Type -AssemblyName System.Drawing
& (Join-Path $PSScriptRoot 'sprite-fix.ps1') -HairRef $Approved -In $Edit -Out $Out | Out-Null   # loads [SpriteFix], places the edit
if (-not ('FaceAlign' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing;
public static class FaceAlign {
  public static int[] Best(Bitmap a, Bitmap b, int x0,int y0,int x1,int y1,int S){
    double best=double.MaxValue; int bx=0,by=0;
    for(int dy=-S;dy<=S;dy++)for(int dx=-S;dx<=S;dx++){ double e=0;
      for(int y=y0;y<=y1;y+=2)for(int x=x0;x<=x1;x+=2){ var p=a.GetPixel(x,y); var q=b.GetPixel(x+dx,y+dy);
        e+=Math.Abs(p.R-q.R)+Math.Abs(p.G-q.G)+Math.Abs(p.B-q.B); }
      if(e<best){best=e;bx=dx;by=dy;} }
    return new int[]{bx,by,(int)(best/(((x1-x0)/2+1)*((y1-y0)/2+1)))}; }
  public static Bitmap Shift(Bitmap b,int dx,int dy){ var o=new Bitmap(b.Width,b.Height); using(var g=Graphics.FromImage(o)){ g.Clear(Color.FromArgb(0,255,0)); g.DrawImageUnscaled(b,-dx,-dy);} return o; }
}
"@
}
$a = New-Object System.Drawing.Bitmap $Approved
$b0 = New-Object System.Drawing.Bitmap $Out; $b = New-Object System.Drawing.Bitmap $b0; $b0.Dispose()
$r = [FaceAlign]::Best($a, $b, $Box[0], $Box[1], $Box[2], $Box[3], $Search)
$s = [FaceAlign]::Shift($b, $r[0], $r[1]); $b.Dispose()
$s.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
"offset dx $($r[0]) dy $($r[1]), mean error $($r[2]) per pixel (0 = identical)"
if ($Compare) {
  $w = $Box[2]-$Box[0]+1; $h = $Box[3]-$Box[1]+1; $z = 4
  $c = New-Object System.Drawing.Bitmap ($w*$z*3+20), ($h*$z)
  $g = [System.Drawing.Graphics]::FromImage($c); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'; $g.Clear([System.Drawing.Color]::Black)
  $src = New-Object System.Drawing.Rectangle $Box[0], $Box[1], $w, $h
  $g.DrawImage($a, (New-Object System.Drawing.Rectangle 0,0,($w*$z),($h*$z)), $src, 'Pixel')
  $g.DrawImage($s, (New-Object System.Drawing.Rectangle ($w*$z+10),0,($w*$z),($h*$z)), $src, 'Pixel')
  $d = New-Object System.Drawing.Bitmap $w, $h
  for ($y=0; $y -lt $h; $y++) { for ($x=0; $x -lt $w; $x++) { $p=$a.GetPixel($Box[0]+$x,$Box[1]+$y); $q=$s.GetPixel($Box[0]+$x,$Box[1]+$y); $v=[Math]::Min(255,([Math]::Abs($p.R-$q.R)+[Math]::Abs($p.G-$q.G)+[Math]::Abs($p.B-$q.B))); $d.SetPixel($x,$y,[System.Drawing.Color]::FromArgb($v,$v,$v)) } }
  $g.DrawImage($d, (New-Object System.Drawing.Rectangle ($w*$z*2+20),0,($w*$z),($h*$z)), (New-Object System.Drawing.Rectangle 0,0,$w,$h), 'Pixel')
  $g.Dispose(); $c.Save($Compare, [System.Drawing.Imaging.ImageFormat]::Png); $c.Dispose(); $d.Dispose()
}
$a.Dispose(); $s.Dispose()
