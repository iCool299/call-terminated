# Gives the hair in a ChatGPT-drawn strip (run, jump) exactly the master hair colours, so her hair doesn't change colour
# when the animation changes. Hair = red-brown pixels (green under half of red, so not skin) above the jacket's middle; each one
# takes the master hair colour at the same brightness rank (dark stays dark, highlights stay highlights).
# Master = idle strip frame 0. Edits the strip in place.
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300, [int[]]$Full = @(), [switch]$Pocket)   # -Pocket: also paints ChatGPT's on-and-off reddish pants pocket patch in the pants colour   # -Full 3,4,5: frames (1-based) searched top to bottom, for upside-down poses
Add-Type -AssemblyName System.Drawing
if (-not ('HairMatch4' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class HairMatch4 {
  static bool Hair(int r,int g,int b){ return r>70 && r>b+35 && g<r*0.58; }   /* dark wine-brown hair (master ~108,23,34; drawings ~150,60,50); skin has g >= 0.6 r */
  static bool Denim(int r,int g,int b){ return b>r+40 && b>100; }
  static byte[] Get(Bitmap bm,out BitmapData d){ d=bm.LockBits(new Rectangle(0,0,bm.Width,bm.Height),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb); var a=new byte[d.Stride*bm.Height]; Marshal.Copy(d.Scan0,a,0,a.Length); return a; }
  // hair pixel list of one cell: (index, luminance)
  static List<int[]> Cell(byte[] a,int st,int x0,int w,int h,bool full){
    double sy=0,n=0; for(int y=0;y<h;y++) for(int x=x0;x<x0+w;x++){ int i=y*st+x*4; if(a[i+3]>200&&Denim(a[i+2],a[i+1],a[i])){sy+=y;n++;} }
    int lim=(n>0&&!full)?(int)(sy/n):h; var L=new List<int[]>();
    for(int y=0;y<lim;y++) for(int x=x0;x<x0+w;x++){ int i=y*st+x*4; if(a[i+3]<128) continue; int r=a[i+2],g=a[i+1],b=a[i]; if(Hair(r,g,b)) L.Add(new int[]{i,r*3+g*6+b}); }
    return L; }
  public static string Run(Bitmap master,Bitmap strip,int cw,int[] full,bool pocket){
    BitmapData dm; var am=Get(master,out dm); var ml=Cell(am,dm.Stride,0,cw,master.Height,false);
    ml.Sort((p,q)=>p[1].CompareTo(q[1])); var pal=new int[ml.Count][]; for(int k=0;k<ml.Count;k++){ int i=ml[k][0]; pal[k]=new int[]{am[i+2],am[i+1],am[i]}; }
    master.UnlockBits(dm);
    BitmapData ds; var a=Get(strip,out ds); int cells=strip.Width/cw; string rep="master hair px "+pal.Length+"; cells:";
    for(int c=0;c<cells;c++){ var L=Cell(a,ds.Stride,c*cw,cw,strip.Height,Array.IndexOf(full,c+1)>=0); L.Sort((p,q)=>p[1].CompareTo(q[1]));
      for(int k=0;k<L.Count;k++){ var col=pal[(int)((k+0.5)*pal.Length/L.Count)]; int i=L[k][0]; a[i+2]=(byte)col[0]; a[i+1]=(byte)col[1]; a[i]=(byte)col[2]; }
      rep+=" "+L.Count;
      if(pocket){ double sy=0,n=0; for(int y=0;y<strip.Height;y++) for(int x=c*cw;x<c*cw+cw;x++){ int i=y*ds.Stride+x*4; if(a[i+3]>200&&a[i]>a[i+2]+40&&a[i]>100){sy+=y;n++;} }
        int top=n>0?(int)(sy/n)+10:strip.Height; int pk=0;
        for(int y=top;y<strip.Height;y++) for(int x=c*cw;x<c*cw+cw;x++){ int i=y*ds.Stride+x*4; if(a[i+3]<128) continue; int r=a[i+2],g=a[i+1],b=a[i];
          if(r>105&&r-g>45&&r-b>40&&g<95){ double k=(r+g+b)/255.0; a[i+2]=(byte)Math.Min(255,91*k);a[i+1]=(byte)Math.Min(255,57*k);a[i]=(byte)Math.Min(255,64*k); pk++; } }
        rep+="/p"+pk; } }
    Marshal.Copy(a,0,ds.Scan0,a.Length); strip.UnlockBits(ds); return rep; }
}
"@ }
$root = Split-Path -Parent $PSScriptRoot
$m = New-Object System.Drawing.Bitmap (Join-Path $root 'assets\characters\zee\zee_idle_right.png')
$m0 = $m.Clone((New-Object System.Drawing.Rectangle 0, 0, $CellW, $m.Height), [System.Drawing.Imaging.PixelFormat]::Format32bppArgb); $m.Dispose()
$src = New-Object System.Drawing.Bitmap $Strip; $s = New-Object System.Drawing.Bitmap $src.Width, $src.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($s); $g.DrawImage($src, 0, 0, $src.Width, $src.Height); $g.Dispose(); $src.Dispose()
[HairMatch4]::Run($m0, $s, $CellW, [int[]]$Full, [bool]$Pocket); $s.Save($Strip); $s.Dispose()
