# Second pink pass: magenta/pink LINES and shading on white cloth (shoe seams, top folds) -> neutral grey of the
# same brightness. A pixel is changed only if it is pink-magenta (R>G+30, B>G+12), sits within 3 px of near-white
# cloth, and is NOT within 4 px of skin (keeps lips, lipstick, blush, makeup items held in the hand).
# Usage: tools\seam-fix.ps1 -Strip <png> [-Report]   (edits in place)
param([Parameter(Mandatory)][string]$Strip, [switch]$Report)
Add-Type -AssemblyName System.Drawing
if (-not ('SeamFix2' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class SeamFix2 {
  public static int Run(Bitmap b) {
    int W=b.Width,H=b.Height; var d=b.LockBits(new Rectangle(0,0,W,H),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb);
    int[] px=new int[W*H]; Marshal.Copy(d.Scan0,px,0,px.Length);
    bool[] white=new bool[W*H], skin=new bool[W*H];
    for(int i=0;i<px.Length;i++){int p=px[i],A=(p>>24)&255; if(A<128)continue; int R=(p>>16)&255,G=(p>>8)&255,B=p&255,s=R+G+B;
      white[i]= s>660 && Math.Abs(R-B)<22 && R-G<22;
      skin[i]= R>150 && R-G>=30 && G-B>=12 && G>80; }
    int n=0; int[] o=(int[])px.Clone();
    for(int y=0;y<H;y++)for(int x=0;x<W;x++){int i=y*W+x,p=px[i],A=(p>>24)&255; if(A<128)continue; int R=(p>>16)&255,G=(p>>8)&255,B=p&255;
      if(!(R>G+30 && B>G+12 && R+G+B>250)) continue;
      int wc=0; bool nearSkin=false;
      for(int dy=-4;dy<=4&&!nearSkin;dy++)for(int dx=-4;dx<=4;dx++){int xx=x+dx,yy=y+dy; if(xx<0||yy<0||xx>=W||yy>=H)continue; int j=yy*W+xx;
        if(skin[j]){nearSkin=true;break;} if(Math.Abs(dx)<=3&&Math.Abs(dy)<=3&&white[j])wc++;}
      if(nearSkin||wc<3)continue;
      int Y=(int)(0.299*R+0.587*G+0.114*B); Y=Math.Min(255,Y+10); o[i]=(A<<24)|(Y<<16)|(Y<<8)|Math.Min(255,Y+5); n++; }
    Marshal.Copy(o,0,d.Scan0,o.Length); b.UnlockBits(d); return n; } }
'@ }
$p = (Resolve-Path $Strip).Path; $src = [System.Drawing.Bitmap]::FromFile($p); $b = New-Object System.Drawing.Bitmap $src.Width, $src.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($b); $g.DrawImage($src, 0, 0, $src.Width, $src.Height); $g.Dispose(); $src.Dispose()
$n = [SeamFix2]::Run($b); $b.Save($p); $b.Dispose(); if ($Report) { "$p : $n seam px made grey" }
