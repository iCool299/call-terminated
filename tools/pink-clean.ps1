# Last pink pass: every light pink pixel (bright, red a little above green, blue not below green; the same test as
# frame-audit) becomes neutral grey-white of the same brightness. Skin, lips and blush are far redder and are not touched.
param([Parameter(Mandatory)][string]$Strip)
Add-Type -AssemblyName System.Drawing
if (-not ('PinkClean1' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class PinkClean1 { public static int Run(Bitmap b){ var d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb); int[] px=new int[b.Width*b.Height]; Marshal.Copy(d.Scan0,px,0,px.Length); int n=0;
  for(int i=0;i<px.Length;i++){int p=px[i],A=(p>>24)&255; if(A<128)continue; int r=(p>>16)&255,g=(p>>8)&255,bb=p&255,s=r+g+bb; if(s>480 && r-g>=8 && r-g<=70 && bb>=g-10){ int Y=(int)(0.299*r+0.587*g+0.114*bb); px[i]=(A<<24)|(Y<<16)|(Y<<8)|Math.Min(255,Y+4); n++; }}
  Marshal.Copy(px,0,d.Scan0,px.Length); b.UnlockBits(d); return n; } }
'@ }
$p = (Resolve-Path $Strip).Path; $src = [System.Drawing.Bitmap]::FromFile($p); $b = New-Object System.Drawing.Bitmap $src.Width, $src.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$g = [System.Drawing.Graphics]::FromImage($b); $g.DrawImage($src, 0, 0, $src.Width, $src.Height); $g.Dispose(); $src.Dispose(); "$(Split-Path $p -Leaf): $([PinkClean1]::Run($b)) px"; $b.Save($p); $b.Dispose()
