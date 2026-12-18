# Audits every frame of a strip against idle frame 0: colour of skin/hair/jacket/pants, light-pink pixels
# (pink top/shoes), and body build (opaque area, bounding box). Prints one line per frame; '!' marks problems.
# Usage: tools\frame-audit.ps1 -Strip <png> [-CellW 400] [-Csv out.csv]
param([Parameter(Mandatory)][string]$Strip, [int]$CellW = 300, [string]$Csv = '')
Add-Type -AssemblyName System.Drawing
if (-not ('FrameAudit3' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class FrameAudit3 {
  // returns: area, w, h, pink, skinN,skinR,skinG,skinB, hairN,hairR,hairG,hairB, jacN,jacR,jacG,jacB, panN,panR,panG,panB, whiteN
  public static double[] Cell(Bitmap b, int x0, int cw) {
    var d = b.LockBits(new Rectangle(0,0,b.Width,b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    int[] px = new int[b.Width*b.Height]; Marshal.Copy(d.Scan0, px, 0, px.Length); b.UnlockBits(d);
    double[] r = new double[21]; int minx=9999,maxx=-1,miny=9999,maxy=-1;
    for (int y=0;y<b.Height;y++) for (int x=x0;x<x0+cw && x<b.Width;x++) { int p=px[y*b.Width+x]; int A=(p>>24)&255; if (A<128) continue;
      int R=(p>>16)&255,G=(p>>8)&255,B=p&255; r[0]++; if(x<minx)minx=x; if(x>maxx)maxx=x; if(y<miny)miny=y; if(y>maxy)maxy=y; int s=R+G+B;
      if (s>480 && R-G>=8 && R-G<=70 && B>=G-10) r[3]++;                     // light pink (top / shoes)
      if (s>690 && Math.Abs(R-G)<8 && Math.Abs(G-B)<10) r[20]++;            // near white
      if (R>170 && R-G>=35 && R-G<=95 && G-B>=12 && G>100 && s>380 && s<640) { r[4]++; r[5]+=R; r[6]+=G; r[7]+=B; }   // skin
      else if (R>=70 && R<=190 && R-G>=30 && G-B>=0 && s<380 && s>150) { r[8]++; r[9]+=R; r[10]+=G; r[11]+=B; }      // hair (red-brown)
      else if (B>R+40 && B>110) { r[12]++; r[13]+=R; r[14]+=G; r[15]+=B; }                                              // jacket
      else if (s<200 && R>=G && G>=B-6 && R-B<60 && s>60) { r[16]++; r[17]+=R; r[18]+=G; r[19]+=B; } }                // pants
    r[1]=maxx-minx+1; r[2]=maxy-miny+1;
    for (int k=4;k<=16;k+=4) if (r[k]>0) { r[k+1]/=r[k]; r[k+2]/=r[k]; r[k+3]/=r[k]; }
    return r; } }
'@ }
$root = Split-Path -Parent $PSScriptRoot
$i = [System.Drawing.Bitmap]::FromFile((Join-Path $root 'assets\characters\zee\zee_idle_right.png')); $ref = [FrameAudit3]::Cell($i, 0, 300); $i.Dispose()
$s = [System.Drawing.Bitmap]::FromFile((Resolve-Path $Strip).Path); $n = [int]($s.Width / $CellW); $rows = @()
function D($a, $b) { [math]::Round([math]::Sqrt(($a[0]-$b[0])*($a[0]-$b[0]) + ($a[1]-$b[1])*($a[1]-$b[1]) + ($a[2]-$b[2])*($a[2]-$b[2]))) }
for ($c = 0; $c -lt $n; $c++) { $r = [FrameAudit3]::Cell($s, $c * $CellW, $CellW); if ($r[0] -lt 200) { continue }
  $sk = D @($r[5],$r[6],$r[7]) @($ref[5],$ref[6],$ref[7]); $ha = D @($r[9],$r[10],$r[11]) @($ref[9],$ref[10],$ref[11])
  $ja = D @($r[13],$r[14],$r[15]) @($ref[13],$ref[14],$ref[15]); $pa = D @($r[17],$r[18],$r[19]) @($ref[17],$ref[18],$ref[19])
  $area = [math]::Round($r[0] / $ref[0], 2); $flag = ''
  if ($r[3] -gt 40) { $flag += " PINK($($r[3]))" }; if ($r[4] -gt 30 -and $sk -gt 22) { $flag += ' SKIN' }; if ($r[8] -gt 50 -and $ha -gt 25) { $flag += ' HAIR' }
  if ($r[12] -gt 50 -and $ja -gt 25) { $flag += ' JACKET' }; if ($r[16] -gt 50 -and $pa -gt 22) { $flag += ' PANTS' }; if ($area -gt 1.18 -or $area -lt 0.8) { $flag += " AREA" }
  $line = "{0,3} area {1,4} pink {2,4} skin {3,3} hair {4,3} jacket {5,3} pants {6,3} skinRGB {7},{8},{9}{10}" -f $c, $area, $r[3], $sk, $ha, $ja, $pa, [int]$r[5], [int]$r[6], [int]$r[7], $(if ($flag) { "  !$flag" } else { '' })
  $line; $rows += [pscustomobject]@{ cell=$c; area=$area; pink=$r[3]; skin=$sk; hair=$ha; jacket=$ja; pants=$pa; flag=$flag } }
$s.Dispose(); "REF idle0 area $($ref[0]) skin $([int]$ref[5]),$([int]$ref[6]),$([int]$ref[7]) hair $([int]$ref[9]),$([int]$ref[10]),$([int]$ref[11]) pink $($ref[3])"
if ($Csv) { $rows | Export-Csv $Csv -NoTypeInformation }
