# Measures how big the character is drawn in every cell of a strip compared with idle frame 0, using the HEAD as the ruler
# (face + hair keep their size in every pose; arms, legs and shoes don't). Idle's head (the top -Rows rows of the figure)
# is matched in each cell at scales -Min..-Max; the best scale and its colour error are printed. 1.00 = same size as idle.
# A ChatGPT edit drifts in size by up to ~15%, so run this on every new strip; feed 1/scale into edit-frame.ps1 -Scale.
# Usage: tools\head-scale.ps1 -Strip <png> [-CellW 400] [-Idle <png>]   (prints one line per cell, and "SCALES a,b,c")
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300, [string]$Idle = 'assets\characters\zee\zee_idle_right.png', [int]$Rows = 62, [double]$Min = 0.7, [double]$Max = 1.3, [switch]$Face, [int[]]$Cells = @())
Add-Type -AssemblyName System.Drawing
if (-not ('HeadScale4' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class HeadScale4 {
  static int[] Px(Bitmap b){ var d=b.LockBits(new Rectangle(0,0,b.Width,b.Height),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb); var a=new int[b.Width*b.Height]; Marshal.Copy(d.Scan0,a,0,a.Length); b.UnlockBits(d); return a; }
  public static bool Face=false; public static string Run(Bitmap idle, Bitmap s, int cw, int rows, double mn, double mx){
    int IW=idle.Width, SW=s.Width, SH=s.Height; var I=Px(idle); var S=Px(s);
    int top=-1; for(int y=0;y<320&&top<0;y++) for(int x=0;x<300;x++) if(((I[y*IW+x]>>24)&255)>100){top=y;break;}
    // template: opaque idle pixels in the head rows (skip the guard fists: only columns within the hair/face span of the top rows)
    int l=999,r=-1; for(int y=top;y<top+20;y++) for(int x=0;x<300;x++) if(((I[y*IW+x]>>24)&255)>100){ if(x<l)l=x; if(x>r)r=x; }
    l-=12; r+=4; if(Face){ l=r-46; }   /* -Face: only the front of the head (eye, nose, mouth, chin): ChatGPT redraws hair differently, the face less */ var tx=new System.Collections.Generic.List<int>(); var ty=new System.Collections.Generic.List<int>(); var tc=new System.Collections.Generic.List<int>();
    for(int y=top;y<top+rows;y+=2) for(int x=l;x<=r;x+=2){ int p=I[y*IW+x]; if(((p>>24)&255)>100){ tx.Add(x-l); ty.Add(y-top); tc.Add(p);} }
    var sb=new System.Text.StringBuilder(); int n=SW/cw;
    for(int c=0;c<n;c++){ double best=1e18, bs=1; int bx=0,by=0;
      for(int si=0; si<=(int)Math.Round((mx-mn)/0.01); si++){ double sc=Math.Round(mn+si*0.01,2);
        for(int oy=0; oy<SH-rows*sc; oy+=2) for(int ox=0; ox<cw-(r-l)*sc; ox+=2){ double e=0; int k;
          for(k=0;k<tx.Count;k++){ int xx=c*cw+ox+(int)Math.Round(tx[k]*sc), yy=oy+(int)Math.Round(ty[k]*sc); if(yy>=SH||xx>=SW){e+=400;continue;} int q=S[yy*SW+xx]; int p=tc[k];
            if(((q>>24)&255)<100){ e+=400; } else { e+=Math.Abs(((p>>16)&255)-((q>>16)&255))+Math.Abs(((p>>8)&255)-((q>>8)&255))+Math.Abs((p&255)-(q&255)); }
            if(e>=best) break; }
          if(e<best){best=e;bs=sc;bx=ox;by=oy;} } }
      double cs=bs; int cx0=bx, cy0=by;   // refine: 1 px steps around the coarse best
      for(int si=-2; si<=2; si++){ double sc=Math.Round(cs+si*0.01,2); if(sc<mn-1e-9) continue;
        for(int oy=Math.Max(0,cy0-6); oy<=cy0+6 && oy<SH-rows*sc; oy++) for(int ox=Math.Max(0,cx0-6); ox<=cx0+6 && ox<cw-(r-l)*sc; ox++){ double e=0; int k;
          for(k=0;k<tx.Count;k++){ int xx=c*cw+ox+(int)Math.Round(tx[k]*sc), yy=oy+(int)Math.Round(ty[k]*sc); if(yy>=SH||xx>=SW) {e+=400; continue;} int q=S[yy*SW+xx]; int p=tc[k];
            if(((q>>24)&255)<100){ e+=400; } else { e+=Math.Abs(((p>>16)&255)-((q>>16)&255))+Math.Abs(((p>>8)&255)-((q>>8)&255))+Math.Abs((p&255)-(q&255)); }
            if(e>=best) break; }
          if(e<best){best=e;bs=sc;bx=ox;by=oy;} } }
      sb.AppendFormat("{0} {1:0.00} {2:0} {3} {4}\n", c, bs, best/tx.Count, bx, by); }
    return sb.ToString(); }
}
"@ }
$root = Split-Path -Parent $PSScriptRoot
$i = [System.Drawing.Bitmap]::FromFile((Join-Path $root $Idle)); $s = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Strip).Path)
[HeadScale4]::Face = [bool]$Face
$res = [HeadScale4]::Run($i, $s, $CellW, $Rows, $Min, $Max); $i.Dispose(); $s.Dispose()
$sc = @(); foreach ($ln in ($res.Trim() -split "`n")) { $p = $ln -split ' '; "cell {0,2}: drawn at {1} of idle size (head error {2})" -f $p[0], $p[1], $p[2]; $sc += $p[1] }
"SCALES " + ($sc -join ',')
