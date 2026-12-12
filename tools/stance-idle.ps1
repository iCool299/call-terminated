# Zee's fighting idle (side view, facing right), made from one approved stance drawing (sprites/zee/stance/zee_stance.png,
# master head pasted in by head-swap.ps1). Motion is made in code so she never drifts:
#   - a springy knee bounce: everything above the hips sinks by up to -Bob px and rises again; the legs compress smoothly
#     between the feet (fixed on the floor) and the hips, like bending the knees;
#   - two blinks per loop, using the master's closed eye (moved to where the head sits in the stance).
# Output: assets/characters/zee/zee_idle_right.png (Frames cells of 300x320, feet at y 308, legs centred) at -Fps.
param([double]$Fps = 12, [int]$Beat = 12, [int]$Beats = 4, [double]$Bob = 7, [int]$HipY = 660,
      [int[]]$BlinkFrames = @(9, 33), [int[]]$HeadOffset = @(11, 64),
      [double]$Scale = 0.27, [int]$CellW = 300, [int]$CellH = 320, [int]$FeetY = 308)
Add-Type -AssemblyName System.Drawing
if (-not ('StanceIdle' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Drawing.Drawing2D;
public static class StanceIdle {
  static bool Green(Color c){ return c.G > 150 && c.G > c.R + 60 && c.G > c.B + 60; }
  public static Bitmap Key(Bitmap s){
    int W=s.Width,H=s.Height; var o=new Bitmap(W,H,PixelFormat.Format32bppArgb);
    var g=new bool[W,H]; for(int y=0;y<H;y++)for(int x=0;x<W;x++) g[x,y]=Green(s.GetPixel(x,y));
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){ if(g[x,y]) { o.SetPixel(x,y,Color.Transparent); continue; }
      var c=s.GetPixel(x,y); bool edge=false;
      for(int dy=-2;dy<=2&&!edge;dy++)for(int dx=-2;dx<=2;dx++){ int xx=x+dx,yy=y+dy; if(xx>=0&&yy>=0&&xx<W&&yy<H&&g[xx,yy]){edge=true;break;} }
      int G=c.G; if(edge){ int m=Math.Max(c.R,c.B); if(G>m) G=m; }
      o.SetPixel(x,y,Color.FromArgb(255,c.R,G,c.B)); }
    return o; }
  public static int[] Box(Bitmap b){ int top=b.Height,bot=-1,l=b.Width,r=-1;
    for(int y=0;y<b.Height;y++)for(int x=0;x<b.Width;x++){ if(b.GetPixel(x,y).A>0){ if(y<top)top=y; if(y>bot)bot=y; if(x<l)l=x; if(x>r)r=x; } }
    return new int[]{top,bot,l,r}; }
  // knee bend: rows above hipY shift down by d; rows between hipY and the feet shift by a smooth fraction (0 at the feet)
  public static Bitmap Sink(Bitmap k, int bot, int hipY, double d){
    int W=k.Width,H=k.Height; var o=new Bitmap(W,H,PixelFormat.Format32bppArgb);
    for(int y=0;y<H;y++){ double f = y<=hipY?1:(y>=bot?0:(bot-y)/(double)(bot-hipY)); f=f*f*(3-2*f);
      int sy=(int)Math.Round(y-d*f); if(sy<0||sy>=H) continue; for(int x=0;x<W;x++){ var c=k.GetPixel(x,sy); if(c.A>0) o.SetPixel(x,y,c); } }
    return o; }
  public static void Put(Graphics g, Bitmap f, double scale, int cellW, int feetY, double cx, int bot){
    g.InterpolationMode=InterpolationMode.HighQualityBicubic; g.PixelOffsetMode=PixelOffsetMode.HighQuality;
    float dx=(float)(cellW/2.0-cx*scale), dy=(float)(feetY-(bot+1)*scale);
    using(var ia=new ImageAttributes()){ ia.SetWrapMode(WrapMode.TileFlipXY);
      g.DrawImage(f,new Rectangle((int)Math.Round(dx),(int)Math.Round(dy),(int)Math.Round(f.Width*scale),(int)Math.Round(f.Height*scale)),0,0,f.Width,f.Height,GraphicsUnit.Pixel,ia); } }
  public static double LegCentre(Bitmap k, int[] box){ double sx=0; int n=0; int fh=box[1]-box[0]+1;
    for(int y=box[1]-(int)(fh*0.15); y<=box[1]; y++) for(int x=0;x<k.Width;x++) if(k.GetPixel(x,y).A>0){sx+=x;n++;} return sx/n; }
  public static Bitmap Blink(Bitmap b, Bitmap closed, int x0,int y0,int x1,int y1,int dx,int dy){ var o=new Bitmap(b); for(int y=y0;y<=y1;y++) for(int x=x0;x<=x1;x++) o.SetPixel(x+dx,y+dy,closed.GetPixel(x,y)); return o; }
}
"@
}
$root = Split-Path -Parent $PSScriptRoot
$stance = New-Object System.Drawing.Bitmap (Join-Path $root 'sprites\zee\stance\zee_stance.png')
$closed = New-Object System.Drawing.Bitmap (Join-Path $root 'sprites\zee\idle\face\closed_right.png')
$open = [StanceIdle]::Key($stance); $box = [StanceIdle]::Box($open); $cx = [StanceIdle]::LegCentre($open, $box)
$tmp = [StanceIdle]::Blink($stance, $closed, 620, 259, 692, 300, $HeadOffset[0], $HeadOffset[1]); $shut = [StanceIdle]::Key($tmp); $tmp.Dispose()
$Frames = $Beat * $Beats
$strip = New-Object System.Drawing.Bitmap ($CellW * $Frames), $CellH, ([System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
$g = [System.Drawing.Graphics]::FromImage($strip); $g.Clear([System.Drawing.Color]::Transparent); $g.CompositingMode = 'SourceCopy'
for ($i = 0; $i -lt $Frames; $i++) {
  $u = ($i % $Beat) / $Beat; $d = $Bob * (1 - [Math]::Cos(2 * [Math]::PI * $u)) / 2      # sink and rise once per beat
  $src = if ($BlinkFrames -contains $i) { $shut } else { $open }
  $fr = [StanceIdle]::Sink($src, $box[1], $HipY, $d)
  $cell = New-Object System.Drawing.Bitmap $CellW, $CellH, ([System.Drawing.Imaging.PixelFormat]::Format32bppPArgb); $cg = [System.Drawing.Graphics]::FromImage($cell); $cg.Clear([System.Drawing.Color]::Transparent)
  [StanceIdle]::Put($cg, $fr, $Scale, $CellW, $FeetY, $cx, $box[1]); $cg.Dispose(); $fr.Dispose()
  $g.DrawImage($cell, $i * $CellW, 0, $CellW, $CellH); $cell.Dispose() }
$g.Dispose()
$p = Join-Path $root 'assets\characters\zee\zee_idle_right.png'; $strip.Save($p, [System.Drawing.Imaging.ImageFormat]::Png); $strip.Dispose()
$open.Dispose(); $shut.Dispose(); $stance.Dispose(); $closed.Dispose()
"idle -> $p ($Frames frames at $Fps fps, $([Math]::Round($Frames/$Fps,1)) s); figure top $($box[0]) feet $($box[1]) centre $([Math]::Round($cx))"
