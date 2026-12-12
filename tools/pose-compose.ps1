# Builds a new key pose from a ChatGPT drawing while keeping the approved still's head and legs.
#   -Approved : approved still (1199x1312, green bg)      -Pose : ChatGPT drawing of the new pose (raw)
#   -Legs dx,dy : offset that aligns the pose's legs to the approved still (from face-align.ps1)
#   -Face dx,dy : offset that aligns the pose's face; rows between -Warp y0,y1 blend from Face to Legs offset
#   -Head  : rows above this come from the approved still (except -Keep boxes)
#   -HairTo: down to this row, hair pixels come from the approved still
#   -Waist : rows below this come from the approved still (except -Low boxes)
#   -Keep : shapes where the pose's own pixels win above -HairTo, "poly:x,y,x,y,...;circle:cx,cy,r" (approved-frame coords)
#   -Fixed: shapes (same format) that always come from the approved still unless -Keep covers them (e.g. the neck)
#   -ArmOut: shapes (same format as -Keep) tracing the approved still's hanging arm below -Waist; the pose is used there
#   -Low  : x0,y0,x1,y1 boxes (several, flattened) below -Waist where the pose's own pixels win
param([string]$Approved, [string]$Pose, [string]$Out, [int[]]$Legs = @(0,0), [int[]]$Face = @(), [int[]]$Warp = @(380,480),
      [int]$Head = 368, [int]$HairTo = 440, [int]$Waist = 600, [string]$Keep = '', [string]$Fixed = '', [int[]]$Low = @(), [string]$ArmOut = '', [string]$Debug)
Add-Type -AssemblyName System.Drawing
& (Join-Path $PSScriptRoot 'sprite-fix.ps1') -HairRef $Approved -In $Pose -Out $Out | Out-Null
if (-not ('PoseCompose' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Drawing2D;
public static class PoseCompose {
  static bool Green(Color c){ return c.G > 150 && c.G > c.R + 60 && c.G > c.B + 60; }
  public static bool Hair(Color c){ int s=c.R+c.G+c.B; return c.R>c.G && c.G>=c.B && s>120 && s<420 && !(c.R>190 && c.G>120) && (c.R-c.B)>40; }
  public static bool[,] Mask(string spec,int W,int H){ var m=new bool[W,H]; if(string.IsNullOrEmpty(spec)) return m;
    var path=new GraphicsPath(); path.FillMode=FillMode.Winding;
    foreach(var part in spec.Split(new[]{';'},StringSplitOptions.RemoveEmptyEntries)){ var kv=part.Split(':'); var v=Array.ConvertAll(kv[1].Split(','),s=>float.Parse(s.Trim()));
      if(kv[0].Trim()=="circle") path.AddEllipse(v[0]-v[2],v[1]-v[2],2*v[2],2*v[2]);
      else { var pts=new PointF[v.Length/2]; for(int i=0;i<pts.Length;i++) pts[i]=new PointF(v[2*i],v[2*i+1]); path.AddPolygon(pts); path.CloseFigure(); } }
    var r=path.GetBounds(); for(int y=Math.Max(0,(int)r.Top);y<=Math.Min(H-1,(int)r.Bottom+1);y++) for(int x=Math.Max(0,(int)r.Left);x<=Math.Min(W-1,(int)r.Right+1);x++) if(path.IsVisible(x+0.5f,y+0.5f)) m[x,y]=true;
    return m; }
  static bool In(int[] r,int x,int y){ for(int i=0;i+3<r.Length;i+=4) if(x>=r[i]&&x<=r[i+2]&&y>=r[i+1]&&y<=r[i+3]) return true; return false; }
  static int[] Off(int y,int ldx,int ldy,int fdx,int fdy,int w0,int w1){ double t = y<=w0?0:(y>=w1?1:(y-w0)/(double)(w1-w0)); t=(1-Math.Cos(Math.PI*t))/2;
    return new int[]{(int)Math.Round(fdx*(1-t)+ldx*t),(int)Math.Round(fdy*(1-t)+ldy*t)}; }
  static bool Hairish(Color c){ if(Green(c)) return false; int s=c.R+c.G+c.B; return !(c.B>c.R+10) && s<420 && !(c.R>190&&c.G>120); }
  static bool[,] HairMask(Bitmap B,int ldx,int ldy,int fdx,int fdy,int w0,int w1,int rows,int seedTo){
    int W=B.Width,H=B.Height; var col=new Color[W,rows]; var ok=new bool[W,rows];
    for(int y=0;y<rows;y++){ int[] d=Off(y,ldx,ldy,fdx,fdy,w0,w1); for(int x=0;x<W;x++){ int sx=x+d[0],sy=y+d[1]; col[x,y]=(sx>=0&&sy>=0&&sx<W&&sy<H)?B.GetPixel(sx,sy):Color.FromArgb(0,255,0); } }
    var m=new bool[W,H]; var q=new System.Collections.Generic.Queue<Point>();
    var low=new int[W]; for(int x=0;x<W;x++) low[x]=-1;
    for(int y=0;y<seedTo;y++) for(int x=0;x<W;x++) if(Hair(col[x,y])){ m[x,y]=true; q.Enqueue(new Point(x,y)); low[x]=y; }
    // the fill may reach at most 44 px below the lowest seed of nearby columns (hair tips), so it cannot run down the jacket outlines
    var lim=new int[W]; for(int x=0;x<W;x++){ int b=-1; for(int i=-4;i<=4;i++) if(x+i>=0&&x+i<W) b=Math.Max(b,low[x+i]); lim[x]=b<0?-1:b+44; }
    while(q.Count>0){ var p=q.Dequeue(); for(int j=-1;j<=1;j++) for(int i=-1;i<=1;i++){ int u=p.X+i,v=p.Y+j; if(u<0||v<0||u>=W||v>=rows||m[u,v]||v>lim[u]) continue; if(Hairish(col[u,v])){ m[u,v]=true; q.Enqueue(new Point(u,v)); } } }
    var g=new bool[W,H]; for(int y=0;y<rows;y++) for(int x=0;x<W;x++) if(m[x,y]) for(int j=-2;j<=2;j++) for(int i=-2;i<=2;i++){ int u=x+i,v=y+j; if(u>=0&&v>=0&&u<W&&v<H) g[u,v]=true; }
    return g; }
  public static Bitmap Run(Bitmap A, Bitmap P, int ldx,int ldy, int fdx,int fdy, int w0,int w1, int head,int hairTo,int waist, string keepSpec,string fixedSpec,int[] low,string armSpec){
    int W=A.Width,H=A.Height; var o=new Bitmap(W,H); Color G=Color.FromArgb(0,255,0); var keep=Mask(keepSpec,W,H); var fixd=Mask(fixedSpec,W,H);
    var arm=Mask(armSpec,W,H);
    // hair regions (approved and warped pose): hair-coloured seeds flood-filled through dark/brown pixels, stopping at jacket blue, white and skin
    var hair=HairMask(A,0,0,0,0,0,0,hairTo,head);
    var phair=HairMask(P,ldx,ldy,fdx,fdy,w0,w1,hairTo,head);
    for(int y=0;y<H;y++){
      double t = y<=w0?0:(y>=w1?1:(y-w0)/(double)(w1-w0)); t=(1-Math.Cos(Math.PI*t))/2;
      int dx=(int)Math.Round(fdx*(1-t)+ldx*t), dy=(int)Math.Round(fdy*(1-t)+ldy*t);
      for(int x=0;x<W;x++){
        int sx=x+dx, sy=y+dy; Color p = (sx>=0&&sy>=0&&sx<W&&sy<H)?P.GetPixel(sx,sy):G; if(Green(p)) p=G;
        Color a=A.GetPixel(x,y); if(Green(a)) a=G;
        Color c;
        bool k = keep[x,y] && !Green(p);
        if(y<head || (fixd[x,y] && y<=waist)) c = k ? p : a;
        else if(y>waist) c = (In(low,x,y)||arm[x,y]) ? p : (Green(p)?G:a);
        else if(y<hairTo && (hair[x,y]||phair[x,y])) c = k ? p : a;
        else c=p;
        o.SetPixel(x,y,c); } }
    return o; }
}
"@
}
$a = New-Object System.Drawing.Bitmap $Approved
$p0 = New-Object System.Drawing.Bitmap $Out; $p = New-Object System.Drawing.Bitmap $p0; $p0.Dispose()
if ($Face.Count -ne 2) { $Face = $Legs }
$o = [PoseCompose]::Run($a, $p, $Legs[0], $Legs[1], $Face[0], $Face[1], $Warp[0], $Warp[1], $Head, $HairTo, $Waist, $Keep, $Fixed, [int[]]$Low, $ArmOut)
$o.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
if ($Debug) {   # approved | composite, cropped to the upper body, 2x
  $c = New-Object System.Drawing.Bitmap 1280, 1000; $g = [System.Drawing.Graphics]::FromImage($c); $g.InterpolationMode='NearestNeighbor'; $g.PixelOffsetMode='Half'
  $src = New-Object System.Drawing.Rectangle 380, 150, 420, 650
  $g.DrawImage($a, (New-Object System.Drawing.Rectangle 0,0,640,1000), $src, 'Pixel'); $g.DrawImage($o, (New-Object System.Drawing.Rectangle 640,0,640,1000), $src, 'Pixel')
  $g.Dispose(); $c.Save($Debug, [System.Drawing.Imaging.ImageFormat]::Png); $c.Dispose() }
$a.Dispose(); $p.Dispose(); $o.Dispose()
"$([IO.Path]::GetFileName($Out)) done"
