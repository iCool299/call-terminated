# Matches the jacket (denim) and pants colours of every cell in a strip to Zee's master colours (idle strip frame 0):
# per cell and per part, each channel's mean and spread are shifted to the master's, so shading is kept but the hue,
# brightness and saturation match. Hair has its own tool (hair-match.ps1); skin and shoes already match.
# Usage: tools\part-match.ps1 -Strip <png> [-CellW 300]
param([string]$Strip, [int]$CellW = 300)
Add-Type -AssemblyName System.Drawing
if (-not ('PartMatch' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class PartMatch {
  /* 1 = denim, 2 = pants, 0 = other */
  static int Part(int r,int g,int b){ if(b>r+40&&b>100) return 1; if(r>40&&r<120&&Math.Abs(r-b)<35&&g<r&&!(r>70&&r>b+35&&g<r*0.5)) return 2; return 0; }
  static byte[] Load(Bitmap bm,out int stride){ var d=bm.LockBits(new Rectangle(0,0,bm.Width,bm.Height),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb); stride=d.Stride; var a=new byte[d.Stride*bm.Height]; Marshal.Copy(d.Scan0,a,0,a.Length); bm.UnlockBits(d); return a; }
  static double[] Stats(byte[] a,int stride,int x0,int w,int h,int part){ double[] s=new double[7];
    for(int y=0;y<h;y++) for(int x=x0;x<x0+w;x++){ int i=y*stride+x*4; if(a[i+3]<200) continue; if(Part(a[i+2],a[i+1],a[i])!=part) continue;
      for(int c=0;c<3;c++){ s[c]+=a[i+2-c]; s[3+c]+=a[i+2-c]*(double)a[i+2-c]; } s[6]++; }
    double[] m=new double[6]; if(s[6]<1) return null; for(int c=0;c<3;c++){ m[c]=s[c]/s[6]; m[3+c]=Math.Sqrt(Math.Max(1,s[3+c]/s[6]-m[c]*m[c])); } return m; }
  public static string Run(Bitmap master,Bitmap strip,int cw){
    int ms; var ma=Load(master,out ms); int ss; var sa=Load(strip,out ss); string rep="";
    for(int part=1;part<=2;part++){ var M=Stats(ma,ms,0,cw,master.Height,part); int n=strip.Width/cw;
      for(int c=0;c<n;c++){ var S=Stats(sa,ss,c*cw,cw,strip.Height,part); if(S==null) continue; int k=0;
        for(int y=0;y<strip.Height;y++) for(int x=c*cw;x<c*cw+cw;x++){ int i=y*ss+x*4; if(sa[i+3]<100) continue; if(Part(sa[i+2],sa[i+1],sa[i])!=part) continue;
          for(int ch=0;ch<3;ch++){ double v=(sa[i+2-ch]-S[ch])/S[3+ch]*M[3+ch]+M[ch]; sa[i+2-ch]=(byte)Math.Max(0,Math.Min(255,Math.Round(v))); } k++; }
        rep+=(part==1?" d":" p")+k; } }
    var d=strip.LockBits(new Rectangle(0,0,strip.Width,strip.Height),ImageLockMode.WriteOnly,PixelFormat.Format32bppArgb); Marshal.Copy(sa,0,d.Scan0,sa.Length); strip.UnlockBits(d); return rep; }
}
"@ }
$root = Split-Path -Parent $PSScriptRoot
$m0 = New-Object System.Drawing.Bitmap (Join-Path $root 'assets\characters\zee\zee_idle_right.png')
$path = (Resolve-Path $Strip).Path; $tmp = New-Object System.Drawing.Bitmap $path; $s = New-Object System.Drawing.Bitmap $tmp; $tmp.Dispose()
$r = [PartMatch]::Run($m0, $s, $CellW); $s.Save($path); $s.Dispose(); $m0.Dispose(); "recoloured px per cell:$r"
