# Finds where (and at what scale) the approved master's head sits in a new drawing, so the master head can be pasted in.
# Prints the best scale, offset and mean colour error over the face box. Used for poses whose head ChatGPT moved.
param([string]$Master, [string]$Pose, [int[]]$Box = @(575,215,700,345), [double[]]$Scales = @(0.94,0.96,0.98,1.0,1.02,1.04,1.06),
      [int[]]$DxRange = @(-40,60), [int[]]$DyRange = @(-20,80))
Add-Type -AssemblyName System.Drawing
if (-not ('HeadMatch' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class HeadMatch {
  public static byte[] Bytes(Bitmap b, out int stride){ var r=new Rectangle(0,0,b.Width,b.Height); var d=b.LockBits(r,ImageLockMode.ReadOnly,PixelFormat.Format24bppRgb); stride=d.Stride; var a=new byte[stride*b.Height]; Marshal.Copy(d.Scan0,a,0,a.Length); b.UnlockBits(d); return a; }
  public static double[] Best(Bitmap A, Bitmap B, int x0,int y0,int x1,int y1, double[] scales, int dxa,int dxb,int dya,int dyb){
    int sa,sb; var a=Bytes(A,out sa); var b=Bytes(B,out sb); int W=B.Width,H=B.Height; double cx=(x0+x1)/2.0, cy=(y0+y1)/2.0;
    double best=1e18; double bs=1; int bx=0,by=0;
    foreach(var sc in scales) for(int dy=dya;dy<=dyb;dy++) for(int dx=dxa;dx<=dxb;dx++){ double e=0; int n=0;
      for(int y=y0;y<=y1;y+=3) for(int x=x0;x<=x1;x+=3){ int u=(int)Math.Round(cx+(x-cx)*sc)+dx, v=(int)Math.Round(cy+(y-cy)*sc)+dy; if(u<0||v<0||u>=W||v>=H){e+=300;n++;continue;}
        int i=y*sa+x*3, j=v*sb+u*3; e+=Math.Abs(a[i]-b[j])+Math.Abs(a[i+1]-b[j+1])+Math.Abs(a[i+2]-b[j+2]); n++; if(e>best*n/1.0 && false) break; }
      e/=n; if(e<best){best=e;bs=sc;bx=dx;by=dy;} }
    return new double[]{bs,bx,by,best}; }
}
"@
}
$a = New-Object System.Drawing.Bitmap $Master; $b = New-Object System.Drawing.Bitmap $Pose
$r = [HeadMatch]::Best($a, $b, $Box[0], $Box[1], $Box[2], $Box[3], $Scales, $DxRange[0], $DxRange[1], $DyRange[0], $DyRange[1])
"scale $($r[0]) dx $($r[1]) dy $($r[2]) error $([Math]::Round($r[3],1))"
$a.Dispose(); $b.Dispose()
