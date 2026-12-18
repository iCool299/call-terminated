# Makes Zee's white top and white sneakers really white in every cell of a strip (ChatGPT tints them pink, and the tint is
# the same colour as her skin, so a plain colour swap would also whiten her face). Light warm pixels are grouped into
# connected patches; a patch that contains enough near-white pixels is cloth (top or shoes) and every pixel in it becomes a
# neutral white/grey of the same lightness (shading kept). Skin patches have no white in them and are left alone.
# A second pass also catches the darker pink shading: cloth pinks have blue above green, skin has blue far below green.
# Usage: tools\white-match.ps1 -Strip <png>   (edits in place; prints how many pixels changed)
param([Parameter(Mandatory)][string]$Strip, [double]$WhiteFrac = 0.12, [int]$CellW = 300, [switch]$Report)
Add-Type -AssemblyName System.Drawing
if (-not ('WhiteMatch6' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class WhiteMatch6 { public static System.Text.StringBuilder Report; public static int CellW=300;
  public static int Run(Bitmap b, double frac){ var d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb); int W=b.Width,H=b.Height; var a=new int[W*H]; Marshal.Copy(d.Scan0,a,0,a.Length);
    Func<int,bool> light = p => { int A=(p>>24)&255,R=(p>>16)&255,G=(p>>8)&255,B=p&255; return A>100 && R>175 && G>125 && B>105 && R+G+B>470 && R>=G-6 && R>=B-6; };
    Func<int,bool> white = p => { int R=(p>>16)&255,G=(p>>8)&255,B=p&255; return Math.Min(R,Math.Min(G,B))>218 && Math.Max(R,Math.Max(G,B))-Math.Min(R,Math.Min(G,B))<22; };
    var lab=new int[a.Length]; var st=new Stack<int>(); int id=0, changed=0;
    for(int i=0;i<a.Length;i++){ if(lab[i]!=0||!light(a[i])) continue; id++; var mem=new List<int>(); int nw=0; lab[i]=id; st.Push(i);
      while(st.Count>0){ int q=st.Pop(); mem.Add(q); if(white(a[q])) nw++; int qx=q%W,qy=q/W;
        for(int dy=-1;dy<=1;dy++) for(int dx=-1;dx<=1;dx++){ int xx=qx+dx,yy=qy+dy; if(xx<0||yy<0||xx>=W||yy>=H) continue; int j=yy*W+xx; if(lab[j]==0&&light(a[j])){ lab[j]=id; st.Push(j);} } }
      long sr=0,sg=0,sb=0; int x0=W,x1=0,y0=H,y1=0; foreach(int q in mem){ int p=a[q]; sr+=(p>>16)&255; sg+=(p>>8)&255; sb+=p&255; int qx=q%W,qy=q/W; if(qx<x0)x0=qx; if(qx>x1)x1=qx; if(qy<y0)y0=qy; if(qy>y1)y1=qy; }
      if(Report!=null && mem.Count>25) Report.AppendFormat("cell {0} x{1}-{2} y{3}-{4} n{5} white{6:0.00} rgb {7},{8},{9}\n", x0/CellW, x0%CellW, x1%CellW, y0, y1, mem.Count, nw/(double)mem.Count, sr/mem.Count, sg/mem.Count, sb/mem.Count);
      if(nw < Math.Max(3, mem.Count*frac)) continue;
      foreach(int q in mem){ int p=a[q]; int R=(p>>16)&255,G=(p>>8)&255,B=p&255; if(B<G-15) continue; /* skin touching the top (neck) keeps its colour */ double Y=0.3*R+0.59*G+0.11*B; double v=Y+(255-Y)*0.35; int g=(int)Math.Min(255,v), bb=(int)Math.Min(255,v+3);
        int np=(int)((uint)(p&unchecked((int)0xFF000000))|(uint)(g<<16)|(uint)(g<<8)|(uint)bb); if(np!=p){a[q]=np;changed++;} } }
    // second pass: any light pink pixel (blue at least as strong as green - cloth; skin always has much less blue than green)
    for(int q=0;q<a.Length;q++){ int p=a[q]; int A=(p>>24)&255,R=(p>>16)&255,G=(p>>8)&255,B=p&255; if(A<100) continue;
      if(A>=250 && R>150 && R>G+8 && R-G<=55 && B>=G+3 && R+G+B>430){ double Y=0.3*R+0.59*G+0.11*B; double v=Y+(255-Y)*0.35; int g=(int)Math.Min(255,v), bb=(int)Math.Min(255,v+3);
        a[q]=(int)((uint)(p&unchecked((int)0xFF000000))|(uint)(g<<16)|(uint)(g<<8)|(uint)bb); changed++; } }
    Marshal.Copy(a,0,d.Scan0,a.Length); b.UnlockBits(d); return changed; }
}
"@ }
$path = (Resolve-Path $Strip).Path; $t = New-Object System.Drawing.Bitmap $path; $b = New-Object System.Drawing.Bitmap $t; $t.Dispose()
if ($Report) { [WhiteMatch6]::Report = New-Object System.Text.StringBuilder }; [WhiteMatch6]::CellW = $CellW; $n = [WhiteMatch6]::Run($b, $WhiteFrac); if ($Report) { [WhiteMatch6]::Report.ToString() } $b.Save($path, [System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose(); "$Strip : $n px made white"
