# Gives the pants exactly idle's colours. Pants are found by WHERE they are, not only by colour (the drawn pants can be
# the same red-brown as the hair): dark warm regions are grouped into connected patches, and a patch is pants when it
# touches the white shoes a lot, or (standing poses) lies in the lower half of the body (30%+ of its white/skin border; hair touches only the face). Pants pixels get idle's pants mean and spread per channel.
# Usage: tools\pants-match.ps1 -Strip <png> [-CellW 400]   (edits in place)
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300)
Add-Type -AssemblyName System.Drawing
if (-not ('PantsMatch6' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class PantsMatch6 {
  static bool Dark(int r,int g,int b){ int s=r+g+b; return s>=60 && s<380 && r>=g && b<r+25 && !(b>r+40); }
  static bool White(int r,int g,int b){ return r+g+b>600 && Math.Abs(r-b)<30; }
  static bool Skin(int r,int g,int b){ return r>150 && r-g>=30 && g-b>=12 && g>80; }
  // marks pants pixels of one cell; returns mask
  public static bool[] Mask(int[] px,int W,int H,int x0,int cw){
    bool[] m=new bool[W*H], seen=new bool[W*H]; int top=H,bot=-1; for(int y=0;y<H;y++)for(int x=x0;x<x0+cw;x++){ if(((px[y*W+x]>>24)&255)>=128){ if(y<top)top=y; if(y>bot)bot=y; } } bool tall=bot-top>200; double mid=top+0.55*(bot-top); var q=new Queue<int>(); var comp=new List<int>();
    for(int y=0;y<H;y++)for(int x=x0;x<x0+cw;x++){int i=y*W+x; if(seen[i])continue; int p=px[i]; if(((p>>24)&255)<128)continue; int r=(p>>16)&255,g=(p>>8)&255,b=p&255; if(!Dark(r,g,b))continue;
      comp.Clear(); int wa=0,sa=0; q.Enqueue(i); seen[i]=true;
      while(q.Count>0){int k=q.Dequeue(); comp.Add(k); int kx=k%W,ky=k/W;
        for(int dy=-1;dy<=1;dy++)for(int dx=-1;dx<=1;dx++){int xx=kx+dx,yy=ky+dy; if(xx<x0||xx>=x0+cw||yy<0||yy>=H)continue; int j=yy*W+xx; int pj=px[j]; if(((pj>>24)&255)<128)continue;
          int rr=(pj>>16)&255,gg=(pj>>8)&255,bb=pj&255; if(White(rr,gg,bb))wa++; else if(Skin(rr,gg,bb))sa++; if(seen[j])continue; if(Dark(rr,gg,bb)){seen[j]=true;q.Enqueue(j);} } }
      double cy=0; foreach(int k in comp) cy+=k/W; cy/=comp.Count;
      if((comp.Count>=150 && wa>=40 && wa*100>=(wa+sa)*30) || (tall && comp.Count>=60 && cy>mid)) foreach(int k in comp) m[k]=true; }
    return m; }
  public static double[] Stats(int[] px,bool[] m,int W,int H,int x0,int cw){ double[] s=new double[7]; for(int y=0;y<H;y++)for(int x=x0;x<x0+cw;x++){int i=y*W+x; if(!m[i])continue; int p=px[i],r=(p>>16)&255,g=(p>>8)&255,b=p&255; s[0]++; s[1]+=r;s[2]+=g;s[3]+=b;s[4]+=r*r;s[5]+=g*g;s[6]+=b*b;}
    if(s[0]>0)for(int k=1;k<=3;k++){s[k]/=s[0]; s[k+3]=Math.Sqrt(Math.Max(1,s[k+3]/s[0]-s[k]*s[k]));} return s; }
  static int[] Load(Bitmap b,out BitmapData d){ d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb); int[] p=new int[b.Width*b.Height]; Marshal.Copy(d.Scan0,p,0,p.Length); return p; }
  public static string Run(Bitmap master,Bitmap b,int cw,Bitmap maskOut){
    BitmapData dm; int[] mp=Load(master,out dm); master.UnlockBits(dm); bool[] mm=Mask(mp,master.Width,master.Height,0,300); double[] ms=Stats(mp,mm,master.Width,master.Height,0,300);
    BitmapData d; int[] px=Load(b,out d); int W=b.Width,H=b.Height,n=W/cw; string log="master "+(int)ms[0]+"px "+(int)ms[1]+","+(int)ms[2]+","+(int)ms[3]+" |"; int[] vis=new int[W*H];
    for(int c=0;c<n;c++){ bool[] m=Mask(px,W,H,c*cw,cw); double[] s=Stats(px,m,W,H,c*cw,cw); log+=" "+(int)s[0]; if(s[0]<200)continue;
      for(int y=0;y<H;y++)for(int x=c*cw;x<c*cw+cw;x++){int i=y*W+x; if(!m[i])continue; vis[i]=unchecked((int)0xFFFF00FF); int p=px[i],A=(p>>24)&255; int[] v={(p>>16)&255,(p>>8)&255,p&255};
        for(int k=0;k<3;k++){double z=(v[k]-s[k+1])/s[k+4]; v[k]=(int)Math.Round(Math.Max(0,Math.Min(255,ms[k+1]+z*ms[k+4])));} px[i]=(A<<24)|(v[0]<<16)|(v[1]<<8)|v[2]; } }
    Marshal.Copy(px,0,d.Scan0,px.Length); b.UnlockBits(d);
    if(maskOut!=null){ var dd=maskOut.LockBits(new Rectangle(0,0,W,H),ImageLockMode.WriteOnly,PixelFormat.Format32bppArgb); Marshal.Copy(vis,0,dd.Scan0,vis.Length); maskOut.UnlockBits(dd); }
    return log; } }
'@ }
$root = Split-Path -Parent $PSScriptRoot; $mi = [System.Drawing.Bitmap]::FromFile((Join-Path $root 'assets\characters\zee\zee_idle_right.png'))
$m = New-Object System.Drawing.Bitmap 300, 320, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb); $g = [System.Drawing.Graphics]::FromImage($m); $g.DrawImage($mi, [System.Drawing.Rectangle]::new(0,0,300,320), [System.Drawing.Rectangle]::new(0,0,300,320), 'Pixel'); $g.Dispose(); $mi.Dispose()
$p = (Resolve-Path $Strip).Path; $src = [System.Drawing.Bitmap]::FromFile($p); $b = New-Object System.Drawing.Bitmap $src.Width, $src.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($b); $g.DrawImage($src, 0, 0, $src.Width, $src.Height); $g.Dispose(); $src.Dispose()
$mask = New-Object System.Drawing.Bitmap $b.Width, $b.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
[PantsMatch6]::Run($m, $b, $CellW, $mask); $b.Save($p); $b.Dispose(); $m.Dispose(); $mask.Save((Join-Path (Split-Path $p) 'pants_mask.png')); $mask.Dispose()
