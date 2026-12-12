# Zee sprite clean-up for ChatGPT drawings on a green #00FF00 background.
#   -HairRef  : image whose hair colour is the standard (the approved front T-pose)
#   -In / -Out: source and result
#   -Smudge   : x0,y0,x1,y1 box (source pixels) where bluish/purple specks inside dark clothing are repainted from their neighbours
#   -Height / -Floor / -CentreX: the figure is scaled (nearest neighbour) to Height px, feet on Floor, legs centred on CentreX
# Usage: powershell -ExecutionPolicy Bypass -File tools\sprite-fix.ps1 -HairRef a.png -In b.png -Out c.png [-Smudge 520,600,720,800]
param([string]$HairRef, [string]$In, [string]$Out, [int[]]$Smudge = @(), [int]$Height = 990, [int]$Floor = 1142, [int]$CentreX = 600)
Add-Type -AssemblyName System.Drawing
if (-not ('SpriteFix' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Collections.Generic;
public static class SpriteFix {
  public static bool Green(Color c){ return c.G > 150 && c.G > c.R + 60 && c.G > c.B + 60; }
  static bool Hair(Color c){ int s=c.R+c.G+c.B; return c.R>c.G && c.G>=c.B && s>120 && s<420 && !(c.R>190 && c.G>120) && (c.R-c.B)>40; }
  public static int[] Box(Bitmap b){ int top=b.Height,bot=-1,l=b.Width,r=-1;
    for(int y=0;y<b.Height;y++)for(int x=0;x<b.Width;x++){ if(!Green(b.GetPixel(x,y))){ if(y<top)top=y; if(y>bot)bot=y; if(x<l)l=x; if(x>r)r=x; } }
    return new int[]{top,bot,l,r}; }
  static double[] Stats(Bitmap b, int[] box, double frac){
    double[] sum=new double[3], sq=new double[3]; int n=0; int fh=box[1]-box[0]+1;
    for(int y=box[0]; y<box[0]+fh*frac; y++) for(int x=0;x<b.Width;x++){ var c=b.GetPixel(x,y); if(Green(c)||!Hair(c)) continue;
      int[] v={c.R,c.G,c.B}; for(int k=0;k<3;k++){sum[k]+=v[k]; sq[k]+=v[k]*v[k];} n++; }
    var o=new double[6]; for(int k=0;k<3;k++){ o[k]=sum[k]/n; o[3+k]=Math.Sqrt(Math.Max(1,sq[k]/n-o[k]*o[k])); } return o; }
  // match the hair colour (mean/spread per channel) of src to refb; hair = brown pixels in the top 30% of the figure
  public static string FixHair(Bitmap src, Bitmap refb){
    var bs=Box(src); var br=Box(refb); var s=Stats(src,bs,0.30); var r=Stats(refb,br,0.25);
    int fh=bs[1]-bs[0]+1, n=0;
    for(int y=bs[0]; y<bs[0]+fh*0.30; y++) for(int x=0;x<src.Width;x++){ var c=src.GetPixel(x,y); if(Green(c)||!Hair(c)) continue;
      int[] v={c.R,c.G,c.B}; int[] o=new int[3];
      for(int k=0;k<3;k++){ o[k]=(int)Math.Round((v[k]-s[k])/s[3+k]*r[3+k]+r[k]); o[k]=Math.Max(0,Math.Min(255,o[k])); }
      src.SetPixel(x,y,Color.FromArgb(o[0],o[1],o[2])); n++; }
    return string.Format("hair ({0:F0},{1:F0},{2:F0}) -> ({3:F0},{4:F0},{5:F0}), {6} px", s[0],s[1],s[2],r[0],r[1],r[2],n); }
  static bool Bluish(Color c){ return c.B > c.R + 12 && c.B > c.G + 12; }
  // repaint bluish specks inside the box with the median of non-bluish, non-green neighbours
  public static string FixSmudge(Bitmap b, int x0,int y0,int x1,int y1){
    var bad=new List<Point>(); for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){ var c=b.GetPixel(x,y); if(!Green(c)&&Bluish(c)) bad.Add(new Point(x,y)); }
    var badSet=new HashSet<Point>(bad); int R=6;
    var outc=new Dictionary<Point,Color>();
    foreach(var p in bad){ var rs=new List<int>(); var gs=new List<int>(); var bs=new List<int>();
      for(int dy=-R;dy<=R;dy++)for(int dx=-R;dx<=R;dx++){ var q=new Point(p.X+dx,p.Y+dy); if(badSet.Contains(q)) continue; var c=b.GetPixel(q.X,q.Y); if(Green(c)) continue; rs.Add(c.R); gs.Add(c.G); bs.Add(c.B); }
      if(rs.Count==0) continue; rs.Sort(); gs.Sort(); bs.Sort(); int m=rs.Count/2; outc[p]=Color.FromArgb(rs[m],gs[m],bs[m]); }
    foreach(var kv in outc) b.SetPixel(kv.Key.X,kv.Key.Y,kv.Value);
    return "smudge: repainted "+outc.Count+" px"; }
  public static Bitmap Place(Bitmap b, int targetH, int floorY, int centreX){
    var box=Box(b); int fh=box[1]-box[0]+1; double s=targetH/(double)fh;
    double sx=0; int n=0; for(int y=box[1]-(int)(fh*0.4); y<=box[1]; y++) for(int x=0;x<b.Width;x++) if(!Green(b.GetPixel(x,y))){sx+=x;n++;}
    double cx=sx/n; int W=b.Width, H=b.Height;
    var o=new Bitmap(W,H,PixelFormat.Format32bppArgb);
    using(var g=Graphics.FromImage(o)){ g.Clear(Color.FromArgb(0,255,0)); }
    for(int y=0;y<H;y++) for(int x=0;x<W;x++){
      int ix=(int)Math.Floor(cx+(x-centreX)/s), iy=(int)Math.Floor(box[1]+(y-floorY)/s);
      if(ix<0||iy<0||ix>=W||iy>=H) continue; o.SetPixel(x,y,b.GetPixel(ix,iy)); }
    return o; }
}
"@
}
$ref = New-Object System.Drawing.Bitmap $HairRef
$src = New-Object System.Drawing.Bitmap $In
$work = New-Object System.Drawing.Bitmap $src; $src.Dispose()
if ($Smudge.Count -eq 4) { [SpriteFix]::FixSmudge($work, $Smudge[0], $Smudge[1], $Smudge[2], $Smudge[3]) }
[SpriteFix]::FixHair($work, $ref)
$o = [SpriteFix]::Place($work, $Height, $Floor, $CentreX)
$o.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bx = [SpriteFix]::Box($o); "$([IO.Path]::GetFileName($Out)): top $($bx[0]) bottom $($bx[1]) height $($bx[1]-$bx[0]+1)"
$o.Dispose(); $work.Dispose(); $ref.Dispose()
