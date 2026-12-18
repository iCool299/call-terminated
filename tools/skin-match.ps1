# Matches Zee's skin tone in every cell to idle frame 0: per cell, skin pixels' mean and spread per channel are moved to the
# master's, so shading stays but the tone (not lighter, not pinker, not more orange) matches. Lips, blush and hair are left
# alone (lips/blush: green far below red; hair: green under half of red). Edits in place.
# Usage: tools\skin-match.ps1 -Strip <png> [-CellW 400]
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300)
Add-Type -AssemblyName System.Drawing
if (-not ('SkinMatch2' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class SkinMatch2 {
  public static bool Skin(int r,int g,int b){ return r>150 && g>=r*0.55 && r-g>=25 && r-g<=110 && g-b>=8 && r+g+b>330 && r+g+b<700; }
  static int[] Load(Bitmap b, out BitmapData d){ d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb); int[] p=new int[b.Width*b.Height]; Marshal.Copy(d.Scan0,p,0,p.Length); return p; }
  public static double[] Stats(int[] px,int W,int H,int x0,int cw){ double[] s=new double[7]; for(int y=0;y<H;y++)for(int x=x0;x<x0+cw;x++){int p=px[y*W+x]; if(((p>>24)&255)<128)continue; int r=(p>>16)&255,g=(p>>8)&255,b=p&255; if(!Skin(r,g,b))continue; s[0]++; s[1]+=r;s[2]+=g;s[3]+=b;s[4]+=r*r;s[5]+=g*g;s[6]+=b*b;}
    if(s[0]>0){for(int k=1;k<=3;k++){s[k]/=s[0]; s[k+3]=Math.Sqrt(Math.Max(1,s[k+3]/s[0]-s[k]*s[k]));}} return s; }
  public static string Run(Bitmap master, Bitmap b, int cw){ BitmapData dm; int[] mp=Load(master,out dm); master.UnlockBits(dm); double[] m=Stats(mp,master.Width,master.Height,0,300);
    BitmapData d; int[] px=Load(b,out d); int W=b.Width,H=b.Height,n=W/cw; string log="";
    for(int c=0;c<n;c++){ double[] s=Stats(px,W,H,c*cw,cw); if(s[0]<60){log+=" -";continue;} int ch=0;
      for(int y=0;y<H;y++)for(int x=c*cw;x<c*cw+cw;x++){int i=y*W+x,p=px[i],A=(p>>24)&255; if(A<128)continue; int r=(p>>16)&255,g=(p>>8)&255,bb=p&255; if(!Skin(r,g,bb))continue;
        int[] v={r,g,bb}; for(int k=0;k<3;k++){ double z=(v[k]-s[k+1])/s[k+4]; v[k]=(int)Math.Round(Math.Max(0,Math.Min(255,m[k+1]+z*Math.Min(m[k+4], s[k+4]*1.3)))); }
        px[i]=(A<<24)|(v[0]<<16)|(v[1]<<8)|v[2]; ch++; }
      log+=" "+(int)s[1]+","+(int)s[2]+","+(int)s[3]+">"+ch; }
    Marshal.Copy(px,0,d.Scan0,px.Length); b.UnlockBits(d); return "master "+(int)m[1]+","+(int)m[2]+","+(int)m[3]+" |"+log; } }
'@ }
$root = Split-Path -Parent $PSScriptRoot; $mf = Join-Path $root 'assets\characters\zee\zee_idle_right.png'
$mi = [System.Drawing.Bitmap]::FromFile($mf); $m = New-Object System.Drawing.Bitmap 300, 320, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb); $g = [System.Drawing.Graphics]::FromImage($m); $g.DrawImage($mi, [System.Drawing.Rectangle]::new(0,0,300,320), [System.Drawing.Rectangle]::new(0,0,300,320), 'Pixel'); $g.Dispose(); $mi.Dispose()
$p = (Resolve-Path $Strip).Path; $src = [System.Drawing.Bitmap]::FromFile($p); $b = New-Object System.Drawing.Bitmap $src.Width, $src.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($b); $g.DrawImage($src, 0, 0, $src.Width, $src.Height); $g.Dispose(); $src.Dispose()
[SkinMatch2]::Run($m, $b, $CellW); $b.Save($p); $b.Dispose(); $m.Dispose()
