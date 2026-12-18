# Combo frames made by ChatGPT EDITING idle frame 0 (sprites/zee/combo_c/idle_edit_base.png: idle frame 0 at 3x on a
# 1024x1024 green canvas at 62,40). The edit keeps the canvas layout, so the frame comes back to the strip with the SAME
# fixed mapping for every frame: canvas px / (W/1024) - offset, / 3. No per-frame size guessing: each frame is exactly
# idle's scale. Green keyed out, loose bits dropped, then feet put on y 308 (the edit may drift a few px). -Files in order
# -> a 300x320-cell strip. Run tools/hair-match.ps1 and tools/part-match.ps1 on the result for exact idle colours.
param([Parameter(Mandatory)][string[]]$Files, [Parameter(Mandatory)][string]$Out, [string]$Dir = 'sprites\zee\combo_c', [int]$FeetY = 308, [switch]$NoFeet, [int[]]$Shift = @(), [int]$CellW = 300, [double[]]$Scale = @())   # -Scale: uniform size factor per frame (from tools/head-scale.ps1), about the cell centre; never non-uniform   # -CellW: wider cells (centred like the 300 ones) for poses longer than she is tall, e.g. lying down   # -Shift: whole-pixel x shift per frame (no scaling), for a lunge that would run off the cell edge
Add-Type -AssemblyName System.Drawing
if (-not ('EditFrame1' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class EditFrame1 {
  public static int Clean(Bitmap b){ var d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb); int W=b.Width,H=b.Height; var a=new int[W*H]; Marshal.Copy(d.Scan0,a,0,a.Length);
    for(int i=0;i<a.Length;i++){ int B=a[i]&255,G=(a[i]>>8)&255,R=(a[i]>>16)&255; if(G>140&&G>R+50&&G>B+50) a[i]=0; else if(G>R&&G>B) a[i]=(int)(0xFF000000u|(uint)(R<<16)|(uint)(Math.Max(R,B)<<8)|(uint)B); }
    var lab=new int[a.Length]; var sizes=new List<int>{0}; var st=new Stack<int>();
    for(int i=0;i<a.Length;i++){ if(lab[i]!=0||a[i]==0) continue; int id=sizes.Count,n=0; lab[i]=id; st.Push(i);
      while(st.Count>0){ int q=st.Pop(); n++; int qx=q%W,qy=q/W; for(int dy=-1;dy<=1;dy++) for(int dx=-1;dx<=1;dx++){ int xx=qx+dx,yy=qy+dy; if(xx<0||xx>=W||yy<0||yy>=H) continue; int j=yy*W+xx; if(lab[j]==0&&a[j]!=0){ lab[j]=id; st.Push(j);} } } sizes.Add(n); }
    int big=0; foreach(int z in sizes) if(z>big) big=z; int bot=0;
    for(int i=0;i<a.Length;i++){ if(a[i]!=0&&sizes[lab[i]]<big*0.03) a[i]=0; if(a[i]!=0&&i/W>bot) bot=i/W; }
    Marshal.Copy(a,0,d.Scan0,a.Length); b.UnlockBits(d); return bot; }
}
"@ }
$root = Split-Path -Parent $PSScriptRoot; $o = New-Object System.Drawing.Bitmap ($CellW * $Files.Count), 320; $g = [System.Drawing.Graphics]::FromImage($o); $g.InterpolationMode = 'HighQualityBicubic'; $g.PixelOffsetMode = 'Half'
$k = 0; foreach ($f in $Files) { $src = [System.Drawing.Bitmap]::FromFile((Join-Path $root "$Dir\$f.png")); $b = New-Object System.Drawing.Bitmap $src.Width, $src.Height, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $gg = [System.Drawing.Graphics]::FromImage($b); $gg.DrawImage($src, 0, 0, $src.Width, $src.Height); $gg.Dispose(); $src.Dispose(); $bot = [EditFrame1]::Clean($b)
  $u = $b.Width / 1024 * 3   # canvas px per strip px
  $dx = $k * $CellW + ($CellW - 300) / 2 - (62 * $b.Width / 1024) / $u + $(if ($k -lt $Shift.Count) { $Shift[$k] } else { 0 }); $dy = - (40 * $b.Width / 1024) / $u
  $sc = $(if ($k -lt $Scale.Count) { $Scale[$k] } else { 1.0 }); $cx = $k * $CellW + $CellW / 2; $dx = $cx + ($dx - $cx) * $sc; $u = $u / $sc
  if (-not $NoFeet) { $dy = $FeetY - ($bot + 1) / $u }
  $g.SetClip([System.Drawing.Rectangle]::new($k * $CellW, 0, $CellW, 320)); $g.DrawImage($b, [System.Drawing.RectangleF]::new($dx, $dy, $b.Width / $u, $b.Height / $u)); $g.ResetClip(); $b.Dispose()
  "{0,2} {1}: canvas {2}, feet {3:0.0} -> {4}" -f $k, $f, $b.Width, ((($bot + 1) / $u) + (- (40 * 1) / 3)), $FeetY; $k++ }
$g.Dispose(); $o.Save((Join-Path $root $Out)); $o.Dispose(); "strip -> $Out"
