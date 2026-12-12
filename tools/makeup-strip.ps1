# Builds Zee's "makeup" idle variant, side view (facing right; facing left = mirrored in the game), from the composited
# drawings in sprites/zee/makeup/side/keys (see makeup-side-keys.ps1).
# The strip starts on the approved idle still (breath at rest, eyes open), so it can play right after any idle loop, and its
# length is a multiple of one breath so the breathing ends at rest too.
# Smoothness: 9 drawings (idle + 8) are used out and back; while the lipstick is on her lips the hand slides along the lips
# in code (a sub-drawing motion, eased, tapering to zero at the forearm) so the strokes are continuous, not two poses.
# Output: assets/characters/zee/zee_makeup_right.png + sprites/zee/makeup/makeup_preview.html
param([double]$Fps = 10, [int]$Breath = 24, [double]$Lift = 9, [int[]]$BlinkFrames = @(42, 43),
      [double]$Scale = 0.27, [int]$CellW = 300, [int]$CellH = 320, [int]$FeetY = 308)
Add-Type -AssemblyName System.Drawing
# key, frames held, stroke amplitude (px, full-res; 0 = none), stroke cycles over the hold
$seq = @(
  @('S',2,0,0), @('T',4,0,0),
  @('0',2,0,0), @('A',3,0,0), @('1',4,0,0), @('2',3,0,0), @('3',4,0,0), @('4',3,0,0), @('B',3,0,0), @('5',3,0,0),
  @('6',16,5,2), @('5',3,0,0), @('6',8,5,1),
  @('B',3,0,0), @('4',3,0,0), @('3',3,0,0), @('2',3,0,0), @('1',4,0,0), @('A',3,0,0), @('0',1,0,0),
  @('T',4,0,0), @('S',1,0,0))
# S = fighting stance (= idle frame 0), T = in-between (guard lowering, feet coming together). These two are placed by their
# own feet and get no breathing lift; the relaxed middle (0..6) breathes, starting and ending at rest.
# the near hand + lipstick in drawing 6 (approved-frame coords): this part slides during the strokes
$strokeShape = 'poly:666,308,694,306,710,342,742,362,746,470,668,470,668,380,676,348'
$strokeTop = 380; $strokeBottom = 470      # full slide above $strokeTop, none below $strokeBottom (the forearm bends)
$eyeBox = @(620, 250, 692, 300)            # copied from the closed-eye still for the blink
if (-not ('MkStrip2' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Drawing.Drawing2D;
public static class MkStrip2 {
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
  static double Prof(double t){ double a=0.33, b=0.56; if(t<=a) return 1; if(t>=b) return 0; double u=(t-a)/(b-a); return 0.5+0.5*Math.Cos(Math.PI*u); }
  public static Bitmap Lift(Bitmap k, int[] box, double lift){
    int W=k.Width,H=k.Height; double fh=box[1]-box[0]+1; var o=new Bitmap(W,H,PixelFormat.Format32bppArgb);
    for(int y=0;y<H;y++){ double t=(y-box[0])/fh; int sy=(int)Math.Round(y+lift*Prof(t));
      if(sy<0||sy>=H) continue; for(int x=0;x<W;x++){ var c=k.GetPixel(x,sy); if(c.A>0) o.SetPixel(x,y,c); } }
    return o; }
  public static void Put(Graphics g, Bitmap f, double scale, int cellX, int cellW, int feetY, double cx, int bot){
    g.InterpolationMode=InterpolationMode.HighQualityBicubic; g.PixelOffsetMode=PixelOffsetMode.HighQuality; g.CompositingMode=CompositingMode.SourceOver;
    float dx=(float)(cellX+cellW/2.0-cx*scale), dy=(float)(feetY-(bot+1)*scale);
    using(var ia=new ImageAttributes()){ ia.SetWrapMode(WrapMode.TileFlipXY);
      g.DrawImage(f,new Rectangle((int)Math.Round(dx),(int)Math.Round(dy),(int)Math.Round(f.Width*scale),(int)Math.Round(f.Height*scale)),0,0,f.Width,f.Height,GraphicsUnit.Pixel,ia); } }
  public static double LegCentre(Bitmap k, int[] box){ double sx=0; int n=0; int fh=box[1]-box[0]+1;
    for(int y=box[1]-(int)(fh*0.4); y<=box[1]; y++) for(int x=0;x<k.Width;x++) if(k.GetPixel(x,y).A>0){sx+=x;n++;} return sx/n; }
  public static double LegCentre15(Bitmap k, int[] box){ double sx=0; int n=0; int fh=box[1]-box[0]+1;
    for(int y=box[1]-(int)(fh*0.15); y<=box[1]; y++) for(int x=0;x<k.Width;x++) if(k.GetPixel(x,y).A>0){sx+=x;n++;} return sx/n; }
  public static Bitmap WithBox(Bitmap b, Bitmap from, int x0,int y0,int x1,int y1){ var o=new Bitmap(b); for(int y=y0;y<=y1;y++) for(int x=x0;x<=x1;x++) o.SetPixel(x,y,from.GetPixel(x,y)); return o; }
  // slide the masked part of 'key' sideways by dx (full above yTop, easing to 0 at yBottom) over 'under' (the approved still)
  public static Bitmap Slide(Bitmap key, Bitmap under, string spec, double dx, int yTop, int yBottom){
    int W=key.Width,H=key.Height; var m=new bool[W,H];
    using(var path=new GraphicsPath()){ foreach(var part in spec.Split(new[]{';'},StringSplitOptions.RemoveEmptyEntries)){ var v=Array.ConvertAll(part.Split(':')[1].Split(','),s=>float.Parse(s));
        var pts=new PointF[v.Length/2]; for(int i=0;i<pts.Length;i++) pts[i]=new PointF(v[2*i],v[2*i+1]); path.AddPolygon(pts); }
      var r=path.GetBounds(); for(int y=(int)r.Top;y<=(int)r.Bottom+1;y++) for(int x=(int)r.Left;x<=(int)r.Right+1;x++) if(path.IsVisible(x+0.5f,y+0.5f)) m[x,y]=true; }
    var o=new Bitmap(key);
    for(int y=0;y<H;y++){ double t = y<=yTop?1:(y>=yBottom?0:(yBottom-y)/(double)(yBottom-yTop)); t=0.5-0.5*Math.Cos(Math.PI*t);
      int s=(int)Math.Round(dx*t); if(s==0) continue;
      for(int x=0;x<W;x++){ if(m[x,y]) o.SetPixel(x,y,under.GetPixel(x,y)); }          // uncover: the approved still lies under the hand
      for(int x=0;x<W;x++){ int sx=x-s; if(sx<0||sx>=W||!m[sx,y]) continue; var c=key.GetPixel(sx,y); if(!Green(c)) o.SetPixel(x,y,c); } }
    return o; }
}
"@
}
$root = Split-Path -Parent $PSScriptRoot
$idle = Join-Path $root 'sprites\zee\idle'; $mk = Join-Path $root 'sprites\zee\makeup'; $outDir = Join-Path $root 'assets\characters\zee'
$Frames = ($seq | ForEach-Object { $_[1] } | Measure-Object -Sum).Sum
$relaxed = ($seq | Where-Object { $_[0] -notin 'S','T' } | ForEach-Object { $_[1] } | Measure-Object -Sum).Sum
if ($relaxed % $Breath -ne 0) { throw "relaxed part is $relaxed frames; it must be a multiple of $Breath" }
$approved = New-Object System.Drawing.Bitmap (Join-Path $idle 'zee_idle_right.png')
$keys = @{ '0' = $approved }
foreach ($n in ($seq | ForEach-Object { $_[0] } | Where-Object { $_ -ne '0' } | Select-Object -Unique)) { $keys[$n] = New-Object System.Drawing.Bitmap (Join-Path $mk "side\keys\sk_$n.png") }
# placement of S exactly as stance-idle.ps1 places idle frame 0 (feet = bottom row, centre of the lowest 15%); T halfway
$place = @{}
foreach ($n in 'S','T') { $kk = [MkStrip2]::Key($keys[$n]); $bb = [MkStrip2]::Box($kk); $place[$n] = @($bb, [MkStrip2]::LegCentre15($kk, $bb)); $kk.Dispose() }
$closedSrc = New-Object System.Drawing.Bitmap (Join-Path $idle 'face\closed_right.png')
$kb = [MkStrip2]::Key($approved); $box = [MkStrip2]::Box($kb); $cx = [MkStrip2]::LegCentre($kb, $box); $kb.Dispose()
$strip = New-Object System.Drawing.Bitmap ($CellW * $Frames), $CellH, ([System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
$g = [System.Drawing.Graphics]::FromImage($strip); $g.Clear([System.Drawing.Color]::Transparent); $g.CompositingMode = 'SourceCopy'
$i = 0; $r = 0
foreach ($s in $seq) {
  for ($h = 0; $h -lt $s[1]; $h++) {
    $own = $s[0] -in 'S','T'
    if ($own) { $lift = 0 } else { $f = $r % $Breath; $lift = $Lift * (1 - [Math]::Cos(2 * [Math]::PI * $f / $Breath)) / 2; $r++ }
    $work = New-Object System.Drawing.Bitmap $keys[$s[0]]
    if ($s[2] -gt 0) {   # lipstick stroke: starts and ends at 0, eased, $s[3] back-and-forth cycles over the hold
      $u = ($h + 0.5) / $s[1]; $dx = $s[2] * [Math]::Sin(2 * [Math]::PI * $s[3] * $u) * [Math]::Sin([Math]::PI * $u)
      $tmp = [MkStrip2]::Slide($work, $approved, $strokeShape, -$dx, $strokeTop, $strokeBottom); $work.Dispose(); $work = $tmp }
    if ($BlinkFrames -contains $i) { $tmp = [MkStrip2]::WithBox($work, $closedSrc, $eyeBox[0], $eyeBox[1], $eyeBox[2], $eyeBox[3]); $work.Dispose(); $work = $tmp }
    $k = [MkStrip2]::Key($work); $work.Dispose()
    $fbox = $box; $fcx = $cx
    if ($s[0] -eq 'S') { $fbox = $place['S'][0]; $fcx = $place['S'][1] }
    if ($s[0] -eq 'T') { $fbox = $place['T'][0]; $fcx = ($place['S'][1] + $cx) / 2 }
    $fr = if ($own) { $k } else { $tmp = [MkStrip2]::Lift($k, $box, $lift); $k.Dispose(); $tmp }
    $cell = New-Object System.Drawing.Bitmap $CellW, $CellH, ([System.Drawing.Imaging.PixelFormat]::Format32bppPArgb); $cg = [System.Drawing.Graphics]::FromImage($cell); $cg.Clear([System.Drawing.Color]::Transparent)
    [MkStrip2]::Put($cg, $fr, $Scale, 0, $CellW, $FeetY, $fcx, $fbox[1]); $cg.Dispose(); $fr.Dispose()
    $g.DrawImage($cell, $i * $CellW, 0, $CellW, $CellH); $cell.Dispose()
    $i++ } }
$g.Dispose()
$p = Join-Path $outDir 'zee_makeup_right.png'; $strip.Save($p, [System.Drawing.Imaging.ImageFormat]::Png); $strip.Dispose()
foreach ($k in $keys.Values) { $k.Dispose() }; $closedSrc.Dispose()
"makeup -> $p ($Frames frames, $([Math]::Round($Frames/$Fps,1)) s)"
# preview: side idle twice, then the makeup, looping; buttons: makeup only, slow motion, zoom, face left (mirrored)
$idleB64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $outDir 'zee_idle_right.png')))
$mkB64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($p))
$html = @"
<!DOCTYPE html><html><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Zee makeup idle preview</title>
<style>body{margin:0;background:#1b1d2a;color:#ccd;font:14px system-ui;text-align:center}main{padding:12px}
canvas{background:linear-gradient(#9fc3ec,#cfe0f3 70%,#8aa6c8 70%);border-radius:8px;width:min(92vw,420px);height:auto}
button{font:inherit;padding:10px 16px;border-radius:8px;border:1px solid #556;background:#2a2d40;color:#dde;margin:4px}p{color:#99a;margin:6px 12px}</style></head>
<body><h3>Zee idle with makeup break (side view)</h3>
<div><button id='m'>Makeup only</button><button id='s'>Slow motion</button><button id='z'>Zoom</button><button id='f'>Face left</button></div>
<main><canvas id='c' width='$CellW' height='$CellH'></canvas><p id='l'></p></main>
<p>Plays the normal idle twice, then the makeup animation ($Frames frames, $([Math]::Round($Frames/$Fps,1)) s at $Fps fps), then repeats. Her lips keep their colour. Facing left is the same art mirrored, as in the game.</p>
<script>{const W=$CellW,H=$CellH,BASE=${Fps},IF=48,MF=${Frames};let fps=BASE,only=false,zoom=false,flip=false;
const a=new Image(),b=new Image();let n=0;a.onload=b.onload=()=>{if(++n===2)requestAnimationFrame(t)};a.src='data:image/png;base64,$idleB64';b.src='data:image/png;base64,$mkB64';
const c=document.getElementById('c'),x=c.getContext('2d'),l=document.getElementById('l');
document.getElementById('s').onclick=e=>{fps=fps===BASE?3:BASE;e.target.textContent=fps===BASE?'Slow motion':'Normal speed'};
document.getElementById('m').onclick=e=>{only=!only;fr=only?2*IF:0;e.target.textContent=only?'Idle + makeup':'Makeup only'};
document.getElementById('z').onclick=e=>{zoom=!zoom;e.target.textContent=zoom?'Whole body':'Zoom'};
document.getElementById('f').onclick=e=>{flip=!flip;e.target.textContent=flip?'Face right':'Face left'};
let acc=0,last=0,fr=0;function t(now){acc+=(now-last)/1000;last=now;if(acc>1)acc=0;
while(acc>=1/fps){acc-=1/fps;fr++;if(fr>=2*IF+MF)fr=only?2*IF:0;}
const mk=fr>=2*IF,i=mk?fr-2*IF:fr%IF,img=mk?b:a;l.textContent=(mk?'makeup ':'idle ')+'frame '+(i+1);
x.setTransform(flip?-1:1,0,0,1,flip?W:0,0);x.imageSmoothingEnabled=!zoom;x.clearRect(0,0,W,H);
if(zoom)x.drawImage(img,i*W+80,20,170,175,0,0,W,H);else x.drawImage(img,i*W,0,W,H,0,0,W,H);requestAnimationFrame(t);}}
</script></body></html>
"@
[IO.File]::WriteAllText((Join-Path $mk 'makeup_preview.html'), $html, (New-Object System.Text.UTF8Encoding($false)))
'preview written'
