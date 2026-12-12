# Puts the master's head (face + hair) onto a full-body drawing whose body/legs are wanted but whose head drifted.
#   -Master : side master (sprites/zee/master/zee_side_master.png)   -Pose : the drawing, already at master scale
#   -Dx/-Dy : where the master head goes in the pose (from head-match.ps1)
#   -Cut    : master rows above this are the head (face, hair, neck top)
#   -HairTo : below -Cut, master hair pixels down to this row are pasted too (hair over the shoulders)
#   -Clear  : x0,y0,x1,y1 box (pose coords): the pose's own head/hair is cleared there first
#   -Keep   : shapes in pose coords ("poly:x,y,...;...") that stay on top (fists or props in front of the face)
param([string]$Master, [string]$Pose, [string]$Out, [int]$Dx, [int]$Dy, [int]$Cut = 372, [int]$HairTo = 425,
      [int[]]$Clear, [string]$Keep = '')
Add-Type -AssemblyName System.Drawing
if (-not ('HeadSwap' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Drawing2D;
public static class HeadSwap {
  static bool Green(Color c){ return c.G > 150 && c.G > c.R + 60 && c.G > c.B + 60; }
  static bool Hair(Color c){ int s=c.R+c.G+c.B; return c.R>c.G+15 && c.R>=c.B && s<380; }   // brown or dark outline
  static bool Blue(Color c){ return c.B>c.R+10; }
  static bool White(Color c){ return c.R>200&&c.G>200&&c.B>200; }
  public static bool[,] Mask(string spec,int W,int H){ var m=new bool[W,H]; if(string.IsNullOrEmpty(spec)) return m;
    using(var path=new GraphicsPath()){ foreach(var part in spec.Split(new[]{';'},StringSplitOptions.RemoveEmptyEntries)){ var v=Array.ConvertAll(part.Split(':')[1].Split(','),s=>float.Parse(s));
        var pts=new PointF[v.Length/2]; for(int i=0;i<pts.Length;i++) pts[i]=new PointF(v[2*i],v[2*i+1]); path.AddPolygon(pts); }
      var r=path.GetBounds(); for(int y=Math.Max(0,(int)r.Top);y<=Math.Min(H-1,(int)r.Bottom+1);y++) for(int x=Math.Max(0,(int)r.Left);x<=Math.Min(W-1,(int)r.Right+1);x++) if(path.IsVisible(x+0.5f,y+0.5f)) m[x,y]=true; }
    return m; }
  public static Bitmap Run(Bitmap M, Bitmap P, int dx,int dy,int cut,int hairTo,int cx0,int cy0,int cx1,int cy1,string keepSpec){
    int W=P.Width,H=P.Height; var o=new Bitmap(P); var G=Color.FromArgb(0,255,0); var keep=Mask(keepSpec,W,H);
    int line=cut+dy;   // the neck line in pose coords
    int cut0x=612;     // below the neck line only hair left of the neck (behind her) is cleared, so hands in front stay
    for(int y=cy0;y<=cy1;y++) for(int x=cx0;x<=cx1;x++){ if(keep[x,y]) continue; var c=P.GetPixel(x,y); if(Green(c)) continue;
      bool fringe = c.G>c.R && c.G>c.B;                                // pale green edge pixels of the old outline
      bool clear = fringe || (y<line-12 ? !(Blue(c)||White(c)) : (Hair(c)&&!Blue(c)&&y<line+60&&x<cut0x+dx));
      if(clear) o.SetPixel(x,y,G); }
    for(int y=0;y<hairTo;y++) for(int x=0;x<M.Width;x++){ var c=M.GetPixel(x,y); if(Green(c)) continue; if(y>=cut && !Hair(c)) continue;
      int u=x+dx,v=y+dy; if(u<0||v<0||u>=W||v>=H||keep[u,v]) continue; o.SetPixel(u,v,c); }
    // fill pin-holes: a green pixel with 6+ non-green neighbours takes their average
    var holes=new System.Collections.Generic.List<int[]>();
    for(int y=Math.Max(1,cy0);y<Math.Min(H-1,cy1+60);y++) for(int x=Math.Max(1,cx0);x<Math.Min(W-1,cx1);x++){ if(!Green(o.GetPixel(x,y))) continue; int n=0,r=0,g=0,b=0;
      for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){ if(i==0&&j==0) continue; var q=o.GetPixel(x+i,y+j); if(!Green(q)){n++;r+=q.R;g+=q.G;b+=q.B;} }
      if(n>=6) holes.Add(new int[]{x,y,r/n,g/n,b/n}); }
    foreach(var h in holes) o.SetPixel(h[0],h[1],Color.FromArgb(h[2],h[3],h[4]));
    return o; }
}
"@
}
$m = New-Object System.Drawing.Bitmap $Master; $p0 = New-Object System.Drawing.Bitmap $Pose; $p = New-Object System.Drawing.Bitmap $p0; $p0.Dispose()
$o = [HeadSwap]::Run($m, $p, $Dx, $Dy, $Cut, $HairTo, $Clear[0], $Clear[1], $Clear[2], $Clear[3], $Keep)
$o.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png); $m.Dispose(); $p.Dispose(); $o.Dispose()
"$([IO.Path]::GetFileName($Out)) done"
