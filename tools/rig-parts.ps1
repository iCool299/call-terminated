# Cuts Zee's puppet parts out of the ChatGPT parts sheet (sprites/zee/rig/parts_raw.png) and scales them to the master still,
# so the puppet has exactly her size and proportions. The torso gets the master's own head (y < -NeckY) so her face/hair
# are exactly the approved ones. Output: sprites/zee/rig/torso.png (1199x1312, same frame as the master), leg.png, shoe.png (transparent, scaled).
param([double]$TorsoScale = 0.77, [int]$TorsoDx = 376, [int]$TorsoDy = 62, [int]$NeckY = 402, [int]$HairTo = 445,
      [double]$LegScale = 0.95, [double]$ShoeScale = 1.0)
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot; $r = Join-Path $root 'sprites\zee\rig'
if (-not ('RigParts' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Drawing.Drawing2D;
public static class RigParts {
  public static bool Green(Color c) { return c.G > 150 && c.G > c.R + 60 && c.G > c.B + 60; }
  // copy a region, green -> transparent, despill the edge
  public static Bitmap Key(Bitmap src, Rectangle r) {
    var o = new Bitmap(r.Width, r.Height, PixelFormat.Format32bppArgb);
    for (int y = 0; y < r.Height; y++) for (int x = 0; x < r.Width; x++) {
      var c = src.GetPixel(r.X + x, r.Y + y);
      if (Green(c)) continue;
      int g = c.G; int m = Math.Max(c.R, c.B); if (g > m + 20) g = m + 20;
      o.SetPixel(x, y, Color.FromArgb(255, c.R, g, c.B)); }
    return o; }
  public static Bitmap Scale(Bitmap b, double s) {
    int w = (int)Math.Round(b.Width * s), h = (int)Math.Round(b.Height * s);
    var o = new Bitmap(w, h, PixelFormat.Format32bppPArgb);
    using (var g = Graphics.FromImage(o)) { g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.PixelOffsetMode = PixelOffsetMode.HighQuality;
      g.DrawImage(b, new Rectangle(0, 0, w, h), 0, 0, b.Width, b.Height, GraphicsUnit.Pixel); }
    return o; }
  public static bool ArmOverHair = false;   // set per drawing: only the arm-back drawings
  public static bool Hair(Color c) { return c.R > c.G + 15 && c.R >= c.B && c.R + c.G + c.B < 380; }
  // torso: scaled ChatGPT torso with its own head removed, then the master's head (rows < neckY, hair down to hairTo)
  public static Bitmap Torso(Bitmap parts, Rectangle ra, Bitmap master, double s, int dx, int dy, int neckY, int hairTo) { return Torso(parts, ra, master, s, dx, dy, neckY, hairTo, false); }
  // keepFist: a fist raised above the neck line (running arm) is kept where it is clear of the master head and its hair
  public static Bitmap Torso(Bitmap parts, Rectangle ra, Bitmap master, double s, int dx, int dy, int neckY, int hairTo, bool keepFist) {
    var a = Key(parts, ra); var sa = Scale(a, s); a.Dispose();
    var o = new Bitmap(master.Width, master.Height, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(o)) g.DrawImage(sa, dx + (int)Math.Round(ra.X * s), dy + (int)Math.Round(ra.Y * s), sa.Width, sa.Height);
    sa.Dispose();
    for (int y = 0; y < neckY; y++) for (int x = 0; x < o.Width; x++) {
      if (keepFist && (x > 560 || ArmOverHair) && o.GetPixel(x, y).A > 0) { bool head = false;
        for (int ey = -14; ey <= 14 && !head; ey += 2) for (int ex = -14; ex <= 14 && !head; ex += 2) { int yy = y + ey, xx = x + ex;
          if (yy >= 0 && xx >= 0 && xx < master.Width && yy < master.Height && !Green(master.GetPixel(xx, yy))) head = true; }
        if (!head) continue; }
      o.SetPixel(x, y, Color.Transparent); }
    if (keepFist) {   // drop small leftovers above the neck (edges of the drawing's own face and hair); arms are big pieces
      var seen = new bool[o.Width, neckY]; var q = new System.Collections.Generic.List<Point>();
      for (int y0 = 0; y0 < neckY; y0++) for (int x0 = 0; x0 < o.Width; x0++) {
        if (seen[x0, y0] || o.GetPixel(x0, y0).A == 0) continue;
        q.Clear(); q.Add(new Point(x0, y0)); seen[x0, y0] = true;
        for (int i = 0; i < q.Count; i++) { var pt = q[i];
          for (int my = -1; my <= 1; my++) for (int mx = -1; mx <= 1; mx++) { int xx = pt.X + mx, yy = pt.Y + my;
            if (xx < 0 || yy < 0 || xx >= o.Width || yy >= neckY || seen[xx, yy] || o.GetPixel(xx, yy).A == 0) continue;
            seen[xx, yy] = true; q.Add(new Point(xx, yy)); } }
        if (q.Count < 1500) foreach (var pt in q) o.SetPixel(pt.X, pt.Y, Color.Transparent); } }
    for (int y = 0; y < hairTo; y++) for (int x = 300; x < 900; x++) {
      var c = master.GetPixel(x, y); if (Green(c)) continue;
      if (y < neckY || Hair(c)) o.SetPixel(x, y, Color.FromArgb(255, c.R, Math.Min((int)c.G, Math.Max(c.R, c.B) + 20), c.B)); }
    if (keepFist && !ArmOverHair)   // a hunched shoulder poking out behind the hair: trim to the master's own outline
      for (int y = 0; y < hairTo; y++) for (int x = 300; x < 560; x++) if (Green(master.GetPixel(x, y))) o.SetPixel(x, y, Color.Transparent);
    if (keepFist && ArmOverHair) {   // an arm swung back high passes in front of the hair: put the drawing's sleeve and skin back on top
      var sa2 = Scale(Key(parts, ra), s); int ox = dx + (int)Math.Round(ra.X * s), oy = dy + (int)Math.Round(ra.Y * s);
      for (int y = neckY - 130; y < hairTo; y++) for (int x = 300; x < 520; x++) { int sx = x - ox, sy = y - oy;
        if (sx < 0 || sy < 0 || sx >= sa2.Width || sy >= sa2.Height) continue; var c = sa2.GetPixel(sx, sy); if (c.A < 128) continue;
        bool blue = c.B > c.R + 30, skin = c.R > 170 && c.G > 100 && c.B < 170 && c.R > c.G + 20;
        if (blue || skin) { o.SetPixel(x, y, c);
          for (int e = 1; e <= 3; e++) foreach (var d in new[] { new Point(e, 0), new Point(-e, 0), new Point(0, e), new Point(0, -e) }) {   // its outline
            int xx = x + d.X, yy = y + d.Y; if (xx - ox < 0 || yy - oy < 0 || xx - ox >= sa2.Width || yy - oy >= sa2.Height) continue;
            var k = sa2.GetPixel(xx - ox, yy - oy); if (k.A > 128 && k.R + k.G + k.B < 200) o.SetPixel(xx, yy, k); } } }
      sa2.Dispose(); }
    return o; }
}
'@ }
$p = New-Object System.Drawing.Bitmap "$r\parts_raw.png"; $m = New-Object System.Drawing.Bitmap (Join-Path $root 'sprites\zee\idle\zee_idle_right.png')
$t = [RigParts]::Torso($p, (New-Object System.Drawing.Rectangle 82, 128, 356, 606), $m, $TorsoScale, $TorsoDx, $TorsoDy, $NeckY, $HairTo); $t.Save("$r\torso.png"); $t.Dispose()
foreach ($e in @(@('leg', 1125, 325, 160, 511, $LegScale), @('shoe', 1324, 740, 187, 106, $ShoeScale))) {
  $k = [RigParts]::Key($p, (New-Object System.Drawing.Rectangle $e[1], $e[2], $e[3], $e[4])); $s = [RigParts]::Scale($k, $e[5]); $k.Dispose()
  $s.Save("$r\$($e[0]).png"); "$($e[0]): $($s.Width)x$($s.Height)"; $s.Dispose() }
$p.Dispose(); $m.Dispose()
