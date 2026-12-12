# Builds Zee's idle loops from the approved still idles (sprites/zee/idle/zee_idle_<view>.png, green background).
# Every frame is the SAME approved drawing, so the character can never drift:
#  - breathing: the upper body is lifted by a smooth cosine (0 at the hips, full at the chest and head)
#  - mouth: on each out-breath the lower lip drops a few pixels in the middle (corners stay), so the lips part softly
#  - blink: the open eye is replaced by her own eyelid skin plus the closed-lash line taken from a ChatGPT edit
#           (sprites/zee/idle/face/zee_face_<view>.png, aligned by tools/face-align.ps1); nothing else is taken from the edit
# Output: assets/characters/zee/zee_idle_<view>.png (one row of Frames cells, transparent) + sprites/zee/idle/idle_preview.html
param([int]$Breath = 24, [int]$Breaths = 2, [double]$Fps = 10, [double]$Lift = 9, [double]$Mouth = 2, [int[]]$BlinkFrames = @(8, 9, 34, 35),   # two blinks per loop, 2.6 s and 2.2 s apart (uneven, like a real person)

      [double]$Scale = 0.27, [int]$CellW = 300, [int]$CellH = 320, [int]$FeetY = 308, [switch]$Debug, [switch]$FaceOnly)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if (-not ('Breath2' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Drawing.Drawing2D;
public static class Breath2 {
  static bool Green(Color c){ return c.G > 150 && c.G > c.R + 60 && c.G > c.B + 60; }
  static bool Skin(Color c){ return c.R>170 && c.R>c.G && c.G>c.B && c.G>95 && c.B>60 && (c.R-c.B)<150; }
  static bool Dark(Color c){ return c.R+c.G+c.B < 230; }
  public static Bitmap Copy(Bitmap b){ return new Bitmap(b); }
  // BLINK (patch): the closed eye drawn by ChatGPT (patch image, offset ox/oy) is copied into the eye box, its colours shifted so its
  // skin matches the approved skin on the box border, and blended over the last few pixels of the border so no edge shows.
  public static void Patch(Bitmap img, Bitmap patch, int x0,int y0,int x1,int y1, int ox,int oy, int feather){
    double[] a=new double[3], b=new double[3]; int n=0;
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){ int e=Math.Min(Math.Min(x-x0,x1-x),Math.Min(y-y0,y1-y)); if(e>=feather) continue;
      var p=img.GetPixel(x,y); var q=patch.GetPixel(x+ox,y+oy); if(!Skin(p)||!Skin(q)) continue;
      a[0]+=p.R;a[1]+=p.G;a[2]+=p.B; b[0]+=q.R;b[1]+=q.G;b[2]+=q.B; n++; }
    double[] sh=new double[3]; if(n>0) for(int k=0;k<3;k++) sh[k]=(a[k]-b[k])/n;
    // mask: pixels that are eye (not skin) in the approved image or in the patch; weight 1 within 2 px of the mask, fading to 0 by 5 px
    int W=x1-x0+1,H=y1-y0+1; var m=new bool[W,H];
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){ var p=img.GetPixel(x0+x,y0+y); var q=patch.GetPixel(x0+x+ox,y0+y+oy); m[x,y]=!Green(p)&&(!Skin(p)||!Skin(q)); }
    var wt=new double[W,H];
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){ double d=99; for(int dy=-5;dy<=5;dy++)for(int dx=-5;dx<=5;dx++){ int xx=x+dx,yy=y+dy; if(xx<0||yy<0||xx>=W||yy>=H||!m[xx,yy]) continue; double dd=Math.Sqrt(dx*dx+dy*dy); if(dd<d)d=dd; }
      wt[x,y]= d<=2? 1 : (d>=5? 0 : 1-(d-2)/3.0); }
    for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){
      double w=wt[x-x0,y-y0]; if(w<=0) continue;
      var p=img.GetPixel(x,y); var q=patch.GetPixel(x+ox,y+oy); if(Green(p)) continue;
      if(!Dark(q)){ // eyelid skin: median of the nearby non-lash pixels, which removes thin crease lines but keeps the shading
        var rs=new List<int>(); var gs=new List<int>(); var bs=new List<int>();
        for(int dy=-4;dy<=4;dy++)for(int dx=-4;dx<=4;dx++){ var s=patch.GetPixel(x+ox+dx,y+oy+dy); if(Dark(s)||Green(s)) continue; rs.Add(s.R); gs.Add(s.G); bs.Add(s.B); }
        if(rs.Count>0){ rs.Sort(); gs.Sort(); bs.Sort(); int md=rs.Count/2; q=Color.FromArgb(rs[md],gs[md],bs[md]); } }
      int r=(int)Math.Round(p.R*(1-w)+Math.Max(0,Math.Min(255,q.R+sh[0]))*w);
      int g=(int)Math.Round(p.G*(1-w)+Math.Max(0,Math.Min(255,q.G+sh[1]))*w);
      int bb=(int)Math.Round(p.B*(1-w)+Math.Max(0,Math.Min(255,q.B+sh[2]))*w);
      img.SetPixel(x,y,Color.FromArgb(r,g,bb)); } }
  // best offset of b against a over a box (sum of colour differences), searched +-S
  public static int[] Match(Bitmap a, Bitmap b, int x0,int y0,int x1,int y1,int S){
    double best=double.MaxValue; int bx=0,by=0;
    for(int dy=-S;dy<=S;dy++)for(int dx=-S;dx<=S;dx++){ double e=0;
      for(int y=y0;y<=y1;y++)for(int x=x0;x<=x1;x++){ var p=a.GetPixel(x,y); var q=b.GetPixel(x+dx,y+dy); e+=Math.Abs(p.R-q.R)+Math.Abs(p.G-q.G)+Math.Abs(p.B-q.B); }
      if(e<best){best=e;bx=dx;by=dy;} }
    return new int[]{bx,by}; }
  public static Bitmap FlipX(Bitmap b){ var o=new Bitmap(b); o.RotateFlip(RotateFlipType.RotateNoneFlipX); return o; }
  // (old method, unused) column fill + lash line
  public static void Blink(Bitmap img, Bitmap edit, int x0,int y0,int x1,int y1){
    for(int x=x0;x<=x1;x++){
      for(int y=y0;y<=y1;y++){ var c=img.GetPixel(x,y); if(Green(c)||Skin(c)) continue;
        Color up=Color.Empty, dn=Color.Empty; int du=999, dd=999;
        for(int k=1;k<=40;k++){ if(y-k>=y0-6){ var u=img.GetPixel(x,y-k); if(Skin(u)){up=u;du=k;break;} } }
        for(int k=1;k<=40;k++){ if(y+k<=y1+6){ var d=img.GetPixel(x,y+k); if(Skin(d)){dn=d;dd=k;break;} } }
        if(du==999&&dd==999) continue;
        img.SetPixel(x,y, du<=dd? up: dn); } }
    // dark lash pixels of the edit in the box
    int W=x1-x0+1,H=y1-y0+1; var dark=new bool[W,H];
    for(int y=0;y<H;y++)for(int x=0;x<W;x++) dark[x,y]=Dark(edit.GetPixel(x0+x,y0+y));
    // keep the biggest connected stroke
    var lab=new int[W,H]; int best=0,bestN=0,id=0;
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){ if(!dark[x,y]||lab[x,y]!=0) continue; id++; int n=0; var q=new Queue<int>(); q.Enqueue(y*W+x); lab[x,y]=id;
      while(q.Count>0){ int p=q.Dequeue(); int px=p%W,py=p/W; n++;
        for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){ int nx=px+dx,ny=py+dy; if(nx<0||ny<0||nx>=W||ny>=H) continue; if(dark[nx,ny]&&lab[nx,ny]==0){lab[nx,ny]=id;q.Enqueue(ny*W+nx);} } }
      if(n>bestN){bestN=n;best=id;} }
    // per-column thickness, trimmed to 1.5x the median (removes stray vertical lines)
    var th=new List<int>(); var lo=new int[W]; var hi=new int[W];
    for(int x=0;x<W;x++){ lo[x]=-1; hi[x]=-1; for(int y=0;y<H;y++) if(lab[x,y]==best){ if(lo[x]<0)lo[x]=y; hi[x]=y; } if(lo[x]>=0) th.Add(hi[x]-lo[x]+1); }
    th.Sort(); int med=th.Count>0? th[th.Count/2]:0; int maxT=(int)Math.Ceiling(med*1.5);
    for(int x=0;x<W;x++){ if(lo[x]<0) continue; int top=Math.Max(lo[x], hi[x]-maxT+1);
      for(int y=top;y<=hi[x];y++) if(lab[x,y]==best) img.SetPixel(x0+x,y0+y, edit.GetPixel(x0+x,y0+y)); }
  }
  // MOUTH: in the box, the lower lip moves down by p(x) pixels (0 at the corner end(s), full at the middle or the front of the lips),
  // the gap is filled with the darkest lip-line colour of that column. front: +1 = lips open toward the right end, -1 = left end, 0 = middle.
  public static void Part(Bitmap img, int x0,int y0,int x1,int y1, double P, int front){
    if(P<0.5) return; var src=new Bitmap(img);
    for(int x=x0;x<=x1;x++){
      double u=(x-x0)/(double)(x1-x0); double w = front==0? Math.Sin(Math.PI*u) : (front>0? Math.Sin(Math.PI/2*u) : Math.Sin(Math.PI/2*(1-u)));
      int p=(int)Math.Round(P*w); if(p<=0) continue;
      // the lip line: darkest non-green pixel of the column in the box
      int seam=-1; int sv=9999; for(int y=y0;y<=y1;y++){ var c=src.GetPixel(x,y); if(Green(c)) continue; int s=c.R+c.G+c.B; if(s<sv){sv=s;seam=y;} }
      if(seam<0||seam+p+2>=y1) continue; var sc=src.GetPixel(x,seam);
      // rows seam+1..seam+p = the gap; rows below are the lower lip and chin, stretched so they still end exactly at y1 (no step)
      for(int y=seam+1;y<=y1;y++){
        Color from;
        if(y<=seam+p) from=sc;
        else { double t=(y-(seam+p+1))/(double)(y1-(seam+p+1)); int sy=(int)Math.Round(seam+1+t*(y1-seam-1)); from=src.GetPixel(x,sy); }
        img.SetPixel(x,y,from); } }
    src.Dispose(); }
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
}
"@
}
$root = Split-Path -Parent $PSScriptRoot
$idle = Join-Path $root 'sprites\zee\idle'
$outDir = Join-Path $root 'assets\characters\zee'; New-Item -ItemType Directory -Force $outDir | Out-Null
# face boxes in the approved stills: eyes = x0,y0,x1,y1 (one or two), mouth = x0,y0,x1,y1,front
$face = @{
  front = @{ eyes = @(@(534,258,602,298), @(608,258,676,298)); mouth = @(572,312,636,342,0) }
  right = @{ eyes = @(,@(626,256,686,296));                   mouth = @(656,308,702,334,1) }    # the leading comma keeps a one-eye list nested
  left  = @{ eyes = @(,@(506,256,572,296));                   mouth = @(500,308,544,334,-1) }
  back  = $null
}
$views = 'front','right','back','left'
$Frames = $Breath * $Breaths
$data = @{}
foreach ($v in $views) {
  $base = New-Object System.Drawing.Bitmap (Join-Path $idle "zee_idle_$v.png")
  $closed = $null
  if ($face[$v]) {
    $closed = [Breath2]::Copy($base)
    if ($v -eq 'left') {
      # the left profile blinks with the right profile's closed eye, mirrored and aligned on the open eye (both profiles then match)
      $rb = New-Object System.Drawing.Bitmap (Join-Path $idle 'zee_idle_right.png'); $rbf = [Breath2]::FlipX($rb); $rb.Dispose()
      $re = New-Object System.Drawing.Bitmap (Join-Path $idle 'face\zee_face_right.png'); $edit = [Breath2]::FlipX($re); $re.Dispose()
      $e = $face[$v].eyes[0]; $off = [Breath2]::Match($base, $rbf, $e[0], $e[1], $e[2], $e[3], 24); $rbf.Dispose()
      "left blink: mirrored right eye offset $($off[0]),$($off[1])"
    } else {
      $edit = New-Object System.Drawing.Bitmap (Join-Path $idle "face\zee_face_$v.png"); $off = @(0, 0)
    }
    foreach ($e in $face[$v].eyes) { [Breath2]::Patch($closed, $edit, $e[0], $e[1], $e[2], $e[3], $off[0], $off[1], 9) }
    $edit.Dispose()
    if ($Debug -or $FaceOnly) { $closed.Save((Join-Path $idle "face\closed_$v.png"), [System.Drawing.Imaging.ImageFormat]::Png) }
    if ($FaceOnly) { $mo = [Breath2]::Copy($base); $m = $face[$v].mouth; [Breath2]::Part($mo, $m[0], $m[1], $m[2], $m[3], $Mouth, $m[4]); $mo.Save((Join-Path $idle "face\mouth_$v.png"), [System.Drawing.Imaging.ImageFormat]::Png); $mo.Dispose() }
  }
  if ($FaceOnly) { $base.Dispose(); if ($closed) { $closed.Dispose() }; continue }
  $kb = [Breath2]::Key($base); $box = [Breath2]::Box($kb); $cx = [Breath2]::LegCentre($kb, $box); $kb.Dispose()
  $strip = New-Object System.Drawing.Bitmap ($CellW * $Frames), $CellH, ([System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
  $g = [System.Drawing.Graphics]::FromImage($strip); $g.Clear([System.Drawing.Color]::Transparent)
  for ($i = 0; $i -lt $Frames; $i++) {
    $f = $i % $Breath
    $lift = $Lift * (1 - [Math]::Cos(2 * [Math]::PI * $f / $Breath)) / 2          # rises on the in-breath (first half), falls on the out-breath
    $half = $Breath / 2
    $mouthP = 0; if ($f -gt $half) { $mouthP = $Mouth * [Math]::Sin([Math]::PI * ($f - $half) / $half) }   # lips part during the out-breath
    $src = if ($closed -and ($BlinkFrames -contains $i)) { $closed } else { $base }
    $work = [Breath2]::Copy($src)
    if ($face[$v]) { $m = $face[$v].mouth; [Breath2]::Part($work, $m[0], $m[1], $m[2], $m[3], $mouthP, $m[4]) }
    if ($Debug -and $i -eq [int]($Breath*0.75)) { $work.Save((Join-Path $idle "face\mouth_$v.png"), [System.Drawing.Imaging.ImageFormat]::Png) }
    $k = [Breath2]::Key($work); $work.Dispose()
    $fr = [Breath2]::Lift($k, $box, $lift); $k.Dispose()
    [Breath2]::Put($g, $fr, $Scale, $i * $CellW, $CellW, $FeetY, $cx, $box[1]); $fr.Dispose()
  }
  $g.Dispose(); $base.Dispose(); if ($closed) { $closed.Dispose() }
  $p = Join-Path $outDir "zee_idle_$v.png"; $strip.Save($p, [System.Drawing.Imaging.ImageFormat]::Png); $strip.Dispose()
  $data[$v] = [Convert]::ToBase64String([IO.File]::ReadAllBytes($p))
  "$v -> $p ($Frames frames)"
}
$cells = ($views | ForEach-Object { "<figure><canvas data-v='$_' width='$CellW' height='$CellH'></canvas><figcaption>$_</figcaption></figure>" }) -join ''
$imgs = ($views | ForEach-Object { "'$_':'data:image/png;base64,$($data[$_])'" }) -join ','
$secs = [Math]::Round($Frames / $Fps, 1)
$html = @"
<!DOCTYPE html><html><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>Zee idle preview</title>
<style>body{margin:0;background:#1b1d2a;color:#ccd;font:14px system-ui;text-align:center}main{display:flex;flex-wrap:wrap;justify-content:center;gap:8px;padding:12px}
figure{margin:0}canvas{background:linear-gradient(#9fc3ec,#cfe0f3 70%,#8aa6c8 70%);border-radius:8px;width:min(44vw,300px);height:auto}
.zoom canvas{width:min(92vw,600px)}button{font:inherit;padding:10px 16px;border-radius:8px;border:1px solid #556;background:#2a2d40;color:#dde;margin:4px}p{color:#99a;margin:6px 12px}</style></head>
<body><h3>Zee idle: $Frames frames at $Fps fps ($secs s loop, seamless)</h3>
<div><button id='z'>Zoom faces</button><button id='s'>Slow motion</button></div><main>$cells</main>
<p>Breathing in lifts the chest and shoulders; breathing out the lips part slightly. She blinks once per loop.</p>
<script>{const src={$imgs};const F=$Frames,W=$CellW,H=$CellH;const BASE=${Fps};let fps=BASE,zoom=false;const cv=[...document.querySelectorAll('canvas')];const im={};
let n=0;for(const k in src){im[k]=new Image();im[k].onload=()=>{if(++n===4)requestAnimationFrame(t)};im[k].src=src[k];}
document.getElementById('s').onclick=e=>{fps=fps===BASE?3:BASE;e.target.textContent=fps===BASE?'Slow motion':'Normal speed'};
document.getElementById('z').onclick=e=>{zoom=!zoom;document.body.classList.toggle('zoom',zoom);e.target.textContent=zoom?'Whole body':'Zoom faces'};
let acc=0,last=0,fr=0;function t(now){acc+=(now-last)/1000;last=now;if(acc>1)acc=0;while(acc>=1/fps){acc-=1/fps;fr=(fr+1)%F;}
for(const c of cv){const x=c.getContext('2d');x.imageSmoothingEnabled=!zoom;x.clearRect(0,0,W,H);
if(zoom)x.drawImage(im[c.dataset.v],fr*W+95,25,110,80,0,0,W,H*0.73*1.0);else x.drawImage(im[c.dataset.v],fr*W,0,W,H,0,0,W,H);}requestAnimationFrame(t);}}
</script></body></html>
"@
[IO.File]::WriteAllText((Join-Path $idle 'idle_preview.html'), $html, (New-Object System.Text.UTF8Encoding($false)))
'preview written'
