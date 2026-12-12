# Zee's walk, built as a puppet (parts from tools/rig-parts.ps1) driven by real gait timing, side view facing right.
#  - each leg: 60% stance / 40% swing, the far leg half a cycle later;
#  - stance: heel strike (toes up 15 deg, rolling on the heel) -> foot flat -> heel rises, rolling on the toes, to toe-off;
#    the planted foot moves back at exactly the walking speed, so in game it stays still on the floor;
#  - swing: foot lifts, toes clear the floor, reaches forward, lands heel first;
#  - knee from two-bone IK (bends forward like a human knee); hips as high as the legs allow, so the body is lowest at
#    double support (both feet down) and highest when one leg passes the other - the natural walk bob;
#  - arm: hand drawn (tools/arm-poses.ps1: 8 upper bodies with the arm at 8 swing positions); each frame uses the drawing that
#    matches its swing (opposite the near leg, slightly late), the far arm is the same drawing half a cycle later, darker, behind the body;
#  - far limbs are drawn behind the body and slightly darker.
# Output: assets/characters/zee/zee_walk_right.png (N cells of 300x320, plus the bridge cell from the makeup keys).
param([switch]$Run, [double]$RunST = 0.33, [double]$RunLean = 22, [double]$RunStride = 279.5, [double[]]$RunKeys = @(0, 0.15, 0.30, 0.42), [int]$N = 48, [int]$Cycles = 3, [int[]]$BlinkFrames = @(29, 30), [switch]$Keys, [string]$Out = '',
      [double[]]$KeyP = @(0, 0.08, 0.30, 0.42), [int]$PixelSnap = 1, [double]$Stride = 380, [double]$Lift = 50, [double]$ArmSwing = 13, [double]$Scale = 0.27,
      [int]$CellW = 300, [int]$CellH = 320, [int]$FeetY = 308, [string]$Debug = '')
Add-Type -AssemblyName System.Drawing
if ($Run) { $Stride = $RunStride; $Lift = 70; $KeyP = $RunKeys }
$root = Split-Path -Parent $PSScriptRoot; $r = Join-Path $root 'sprites\zee\rig'
if (-not ('WalkRig' -as [type])) { Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Drawing.Drawing2D;
public class WalkRig {
  public Bitmap Torso, ArmUp, ArmLow, Thigh, Shin, Shoe;
  // hand-drawn upper bodies (arm-poses.ps1) used for the arm, ordered back -> forward, with how far forward the hand is
  // (hand x in the 384-px sheet cell); each frame takes the drawing nearest to where the arm should be
  public static string Prefix = "upper";
  public static int[] Use = { 3, 4, 5, 6 };
  public static double[] HandX = { 0, 1, 2, 3 };   // evenly spaced: same choice as before
  public Bitmap[] Upper, Over, FarArm, FarRun, ArmTop;
  // pivots in part-image pixels
  public PointF HipP = new PointF(76, 28), KneeP = new PointF(82, 255), AnkleP = new PointF(72, 468);
  public PointF ShP = new PointF(40, 22), ElP = new PointF(45, 185), El2P = new PointF(33, 115), HandP = new PointF(36, 250);
  public PointF ShoeAnk = new PointF(60, 22), Heel = new PointF(6, 104), Toe = new PointF(178, 104);
  public double Ground = 1146, HipX = 600, HipY0 = 620, ShX = 578, ShY = 420;
  public double BeltY = 582, MaxDip = 0;
  public Bitmap Head, HeadShut; public int NeckY = 402; public double NeckX0 = 606, NeckY0 = 398;
  public double HeadBack = 0, Lean = 1.8, LeanSway = 1.4, Nod = 2.0;
  public double SnapPx = 0;   // > 0: size of one strip pixel in master pixels
  public double Snap(double v) { return SnapPx > 0 ? Math.Round(v / SnapPx) * SnapPx : v; }
  public double BobAmp = 0, Surge = 0, HairSwing = 0, HairLift = 0;   // 0 = off (the version the user preferred)   // body wave (px), push-and-settle (px), hair lag
  public Bitmap HairBack, HeadFront, HeadShutFront; public double HairPX = 596, HairPY = 232;
  static bool HairC(Color c) { return c.A > 0 && c.R > c.G + 15 && c.R >= c.B && c.R + c.G + c.B < 380; }
  double[] hipTab; double hipC;
  // FarArm: the arm part of each drawing (outside the torso every drawing shares), for the far side
  static Bitmap Rows(Bitmap b, int y0, int y1) { var o = new Bitmap(b.Width, b.Height, PixelFormat.Format32bppArgb);
    for (int y = y0; y < y1; y++) for (int x = 0; x < b.Width; x++) { var c = b.GetPixel(x, y); if (c.A > 0) o.SetPixel(x, y, c); } return o; }
  void Unhair(Bitmap b) { for (int y = NeckY; y < NeckY + 48; y++) for (int x = 300; x < (int)HairPX + 4; x++) if (HairC(b.GetPixel(x, y))) b.SetPixel(x, y, Color.Transparent); }
  static Bitmap Minus(Bitmap a, Bitmap m) { var o = new Bitmap(a); for (int y = 0; y < o.Height; y++) for (int x = 300; x < 590; x++) if (m.GetPixel(x, y).A > 0) o.SetPixel(x, y, Color.Transparent); return o; }   // the last ~10 px overlap: no seam
  Bitmap HeadMask;   // run: a fist raised above the neck line is kept where it is not over the head or hair
  void Cut(Bitmap b) { if (Run) return;   // run drawings are already cut by arm-poses (raised arms kept)
    for (int y = 0; y < NeckY; y++) for (int x = 0; x < b.Width; x++) {
      if (Run && HeadMask != null && y > NeckY - 130 && x > 560) { var c = b.GetPixel(x, y);
        bool head = false; for (int dy = -3; dy <= 3 && !head; dy++) for (int dx = -3; dx <= 3 && !head; dx++) { int yy = y + dy, xx = x + dx;
          if (yy >= 0 && xx >= 0 && xx < b.Width && HeadMask.GetPixel(xx, yy).A > 0) head = true; }
        if (!head && !HairC(c)) continue; }
      b.SetPixel(x, y, Color.Transparent); } }
  public double Stride = 340, Lift = 38, Arm = 11;
  // gait shape: walk = 60% stance with a heel strike; run = short stance (flight phase), midfoot landing, high heel kick
  public double ST = 0.60, HeelUp = 15, ToeOff = -34, ArmLag = 0.06, FootFwd = 0.5;   // FootFwd: share of the stance travel ahead of the hip at landing
  public double[] SwT = { 12, 24 }, SwK = { 62, 28 };
  public bool Run = false; public double RunDip = 60, RunUp = 15;
  double Thl, Shl;
  static double D2R = Math.PI / 180;

  public WalkRig(string dir) : this(dir, false) { }
  public WalkRig(string dir, bool run) {
    Run = run; if (run) { var m0 = new Bitmap(dir + "\\" + Prefix + Use[0] + ".png"); HeadMask = Rows(m0, 0, NeckY); m0.Dispose(); }
    Torso = new Bitmap(dir + "\\torso.png");
    Shoe = new Bitmap(dir + "\\shoe.png");
    int n = Use.Length; Upper = new Bitmap[n]; Over = new Bitmap[n]; FarArm = new Bitmap[n];
    for (int i = 0; i < n; i++) { Upper[i] = new Bitmap(dir + "\\" + Prefix + Use[i] + ".png"); Over[i] = Front(Upper[i]); Cut(Upper[i]); Cut(Over[i]); }
    for (int i = 0; i < n; i++) {
      var f = new Bitmap(Upper[i].Width, Upper[i].Height, PixelFormat.Format32bppArgb);
      for (int y = NeckY; y < f.Height; y++) for (int x = 300; x < 900; x++) {
        var c = Upper[i].GetPixel(x, y); if (c.A == 0) continue;
        bool shared = true; for (int j = 0; j < n && shared; j++) if (Upper[j].GetPixel(x, y).A == 0) shared = false;
        if (!shared) f.SetPixel(x, y, c); }
      FarArm[i] = f; }
    // head layer (the master head; same in every drawing): open eyes and the master's closed eyes for blinks
    var u0 = new Bitmap(dir + "\\" + (run ? "upper3" : Prefix + Use[0]) + ".png");   // run: the head from a walk drawing (same master head, no raised arm painted over the hair)
    if (run) {   // head layer only from the master head's own pixels (a raised arm in the drawing must not stick to the head)
      var ms = new Bitmap(dir + "\\..\\idle\\zee_idle_right.png");
      for (int y = 0; y < NeckY + 48; y++) for (int x = 0; x < u0.Width; x++) { var c = ms.GetPixel(x, y); if (c.G > 150 && c.G > c.R + 60 && c.G > c.B + 60) u0.SetPixel(x, y, Color.Transparent); }
      ms.Dispose(); }
    Head = Rows(u0, 0, NeckY + 10);   // overlaps the body a little: no seam when the head nods
    // the hair behind the face (down to where it rests on the shoulders) is its own layer, so it can bounce and sway
    HairBack = new Bitmap(u0.Width, u0.Height, PixelFormat.Format32bppArgb);
    for (int y = 0; y < NeckY + 48; y++) for (int x = 300; x < (int)HairPX + 4; x++) { var c = u0.GetPixel(x, y); if (HairC(c)) HairBack.SetPixel(x, y, c); }
    u0.Dispose();
    foreach (var b in Upper) Unhair(b); foreach (var b in Over) Unhair(b);
    if (run) { ArmTop = new Bitmap[n];   // a raised back arm passes in front of the hair: drawn after the head
      for (int i = 0; i < n; i++) { var t = new Bitmap(Upper[i].Width, Upper[i].Height, PixelFormat.Format32bppArgb);
        // any arm part above the neck (not the master head itself) goes over the head: a fist driving forward passes in front of the chin
        for (int y = 0; y < NeckY + 10; y++) for (int x = 300; x < 900; x++) { var c = Upper[i].GetPixel(x, y);
          if (c.A > 0 && Head.GetPixel(x, y).A == 0) t.SetPixel(x, y, c); }
        ArmTop[i] = t; }
      FarRun = new Bitmap[n]; for (int i = 0; i < n; i++) FarRun[i] = Upper[i]; }
    HeadShut = new Bitmap(Head); var cl = new Bitmap(dir + "\\..\\idle\\face\\closed_right.png");
    for (int y = 259; y <= 300; y++) for (int x = 620; x <= 692; x++) { var c = cl.GetPixel(x, y); if (!(c.G > 150 && c.G > c.R + 60 && c.G > c.B + 60)) HeadShut.SetPixel(x, y, c); }
    cl.Dispose();
    HeadFront = Minus(Head, HairBack); HeadShutFront = Minus(HeadShut, HairBack);
    var leg = new Bitmap(dir + "\\leg.png");
    double r = 62;   // knee disc radius: thigh keeps rows above the knee + a disc round it, shin rows below + the disc
    Thigh = Mask(leg, KneeP, r, true); Shin = Mask(leg, KneeP, r, false); leg.Dispose();
    Thl = Dist(HipP, KneeP); Shl = Dist(KneeP, AnkleP);
  }
  static Bitmap Mask(Bitmap b, PointF k, double r, bool above) {
    var o = new Bitmap(b.Width, b.Height, PixelFormat.Format32bppArgb);
    for (int y = 0; y < b.Height; y++) for (int x = 0; x < b.Width; x++) {
      bool keep = above ? y <= k.Y : y >= k.Y;
      if (!keep) keep = (x - k.X) * (x - k.X) + (y - k.Y) * (y - k.Y) <= r * r;
      if (keep) o.SetPixel(x, y, b.GetPixel(x, y)); }
    return o; }
  // front layer of an upper body: everything above the belt, and below it everything but the pants (the arm and hand)
  Bitmap Front(Bitmap u) {
    var o = new Bitmap(u.Width, u.Height, PixelFormat.Format32bppArgb);
    for (int y = 0; y < u.Height; y++) for (int x = 300; x < 900; x++) {
      var c = u.GetPixel(x, y); if (c.A == 0) continue;
      bool pants = c.R < 125 && c.G < 95 && c.B < 95 && c.R >= c.G;
      if (y < BeltY || !pants) o.SetPixel(x, y, c); }
    // the drawing is cut flat at the hips: drop that cut edge (its outline) where it lies on the pants
    for (int x = 300; x < 900; x++) {
      int low = -1; for (int y = u.Height - 1; y > BeltY; y--) if (u.GetPixel(x, y).A > 0) { low = y; break; }
      if (low < 0) continue; var a = u.GetPixel(x, low - 9);
      if (a.A > 0 && a.R < 125 && a.G < 95 && a.B < 95 && a.R >= a.G) for (int y = low - 8; y <= low; y++) o.SetPixel(x, y, Color.Transparent); }
    return o; }
  static double Dist(PointF a, PointF b) { return Math.Sqrt((a.X - b.X) * (a.X - b.X) + (a.Y - b.Y) * (a.Y - b.Y)); }
  static double Smooth(double t) { t = Math.Max(0, Math.Min(1, t)); return t * t * (3 - 2 * t); }

  // foot pitch (deg, toes up +) over the cycle
  public double Pitch(double p) {
    double a = ST / 6, b = ST * 0.7;
    if (p < a) return HeelUp * (1 - Smooth(p / a));                       // heel strike (or midfoot) -> foot flat
    if (p < b) return 0;                                                  // flat, weight on it
    if (p < ST) { double t = (p - b) / (ST - b); return ToeOff * t * t; } // heel rises, rolls on the toes
    double s = (p - ST) / (1 - ST);                                       // swing
    if (s < 0.35) return ToeOff + (-ToeOff - 4) * Smooth(s / 0.35);       // toes come up to clear the floor
    return -4 + (HeelUp + 4) * Smooth((s - 0.35) / 0.65);                 // reaching, toes up for the landing
  }
  // rotate a shoe-relative vector by the pitch (toes up = counter-clockwise on screen)
  static void Rot(double x, double y, double deg, out double ox, out double oy) {
    double a = deg * D2R; ox = x * Math.Cos(a) + y * Math.Sin(a); oy = -x * Math.Sin(a) + y * Math.Cos(a); }
  // ankle position (relative to the hip x) and pitch for leg phase p
  public void Foot(double p, out double ax, out double ay, out double pitch) {
    p = p - Math.Floor(p);
    if (p < ST) { StanceFoot(p, out ax, out ay, out pitch); return; }
    double s = (p - ST) / (1 - ST), x0, y0, x1, y1, q;
    StanceFoot(ST - 0.0001, out x0, out y0, out q); StanceFoot(0, out x1, out y1, out q);
    double e = Smooth(s);
    ax = x0 + (x1 - x0) * e; ay = y0 + (y1 - y0) * s - Lift * Math.Sin(Math.PI * Math.Pow(s, 0.75));
    pitch = Pitch(p);
  }
  void StanceFoot(double p, out double ax, out double ay, out double pitch) {
    pitch = Pitch(p);
    double fx = Stride * FootFwd - Stride * p / ST;           // where the ankle is when the foot is flat (moves back steadily)
    double hx = Heel.X - ShoeAnk.X, hy = Heel.Y - ShoeAnk.Y, tx = Toe.X - ShoeAnk.X, ty = Toe.Y - ShoeAnk.Y, rx, ry;
    if (pitch > 0) { Rot(hx, hy, pitch, out rx, out ry); ax = fx + hx - rx; ay = Ground - ry; }        // on the heel
    else if (pitch < 0) { Rot(tx, ty, pitch, out rx, out ry); ax = fx + tx - rx; ay = Ground - ry; }  // on the toes
    else { ax = fx; ay = Ground - hy; }
  }
  public double SurgeX(double p) { return Surge * Math.Sin(4 * Math.PI * (p - 0.06)); }
  // smooth body wave: lowest just after each heel strike, highest at mid-stance, never higher than the legs allow
  public double HipY(double p) {
    if (Run) {   // run: lowest at mid-stance (knee soaks up the landing), highest in the air
      double hh = 2 * p - Math.Floor(2 * p), base0 = Ground - (Heel.Y - ShoeAnk.Y) - (Thl + Shl) * 0.975;
      double want = base0 - RunUp + RunDip * (0.5 + 0.5 * Math.Cos(2 * Math.PI * (hh - ST))); return Math.Max(want, RawHipY(p)); }
    if (BobAmp == 0) return RawHipY(p);
    if (hipTab == null) { double c = double.MinValue;
      for (int i = 0; i < 400; i++) { double q = i / 400.0; c = Math.Max(c, RawHipY(q) - BobAmp * Math.Cos(4 * Math.PI * (q - 0.06))); }
      hipC = c; hipTab = new double[0]; }
    return hipC + BobAmp * Math.Cos(4 * Math.PI * (p - 0.06)); }
  public double RawHipY(double p) {
    double lmax = (Thl + Shl) * 0.992, best = Ground - (Heel.Y - ShoeAnk.Y) - (Thl + Shl) * 0.975;
    foreach (double q0 in new double[] { p, p + 0.5 }) {
      double q = q0 - Math.Floor(q0); if (q >= ST) continue;          // only feet on the floor hold the hips up
      double ax, ay, pt; Foot(q, out ax, out ay, out pt);
      double sx = ax - SurgeX(p); double need = ay - Math.Sqrt(Math.Max(0, lmax * lmax - sx * sx));
      if (need > best) best = need; }
    return best; }

  // draw an image so that its pivot a lands on A and its pivot b points towards B
  static void Limb(Graphics g, Bitmap img, PointF a, PointF b, double Ax, double Ay, double Bx, double By, ImageAttributes ia) {
    double src = Math.Atan2(b.X - a.X, b.Y - a.Y), dst = Math.Atan2(Bx - Ax, By - Ay);
    var st = g.Save(); g.TranslateTransform((float)Ax, (float)Ay); g.RotateTransform((float)(-(dst - src) / D2R));
    g.DrawImage(img, new Rectangle((int)-a.X, (int)-a.Y, img.Width, img.Height), 0, 0, img.Width, img.Height, GraphicsUnit.Pixel, ia);
    g.Restore(st); }

  // stance leg: two-bone IK from the hip to the planted ankle -> thigh angle and shin angle (radians, forward +, from vertical)
  void IK(double p, double hy, out double tA, out double sA) {
    double ax, ay, pitch; Foot(p, out ax, out ay, out pitch);
    double dx = ax - SurgeX(p), dy = ay - hy, d0 = Math.Sqrt(dx * dx + dy * dy), d = Math.Min(d0, Thl + Shl - 0.5), a = Thl, b = Shl;
    double ux = dx / d0, uy = dy / d0;
    double ca = (a * a + d * d - b * b) / (2 * a * d); ca = Math.Max(-1, Math.Min(1, ca)); double sa = Math.Sqrt(1 - ca * ca);
    double nx = uy, ny = -ux;                                  // forward side of the hip-ankle line: the knee bends forward
    double kx = a * (ca * ux + sa * nx), ky = a * (ca * uy + sa * ny);
    tA = Math.Atan2(kx, ky); sA = Math.Atan2(dx - kx, ay - hy - ky); }
  // swing leg: joint angles like real gait (thigh ~20 deg forward, knee ~60 deg bent at the start of the swing, the foot
  // trailing behind the knee, then the shin whips forward and the knee straightens for the heel strike)
  void Swing(double p, out double tA, out double sA) {
    double s = (p - ST) / (1 - ST), t0, s0, t1, s1;
    IK(ST - 0.0001, HipY(ST - 0.0001), out t0, out s0); IK(0, HipY(0), out t1, out s1);
    double k0 = t0 - s0, k1 = t1 - s1;                         // knee flexion at toe-off and at heel strike
    double[] ks = { 0, 0.35, 0.72, 1 };
    double[] th = { t0, SwT[0] * D2R, SwT[1] * D2R, t1 };
    double[] kn = { k0, SwK[0] * D2R, SwK[1] * D2R, k1 };
    int i = s < ks[1] ? 0 : s < ks[2] ? 1 : 2; double u = Smooth((s - ks[i]) / (ks[i + 1] - ks[i]));
    tA = th[i] + (th[i + 1] - th[i]) * u; double kf = kn[i] + (kn[i + 1] - kn[i]) * u; sA = tA - kf; }
  void Leg(Graphics g, double p, double hy, ImageAttributes ia) {
    p = p - Math.Floor(p);
    double tA, sA; if (p < ST) IK(p, hy, out tA, out sA); else Swing(p, out tA, out sA);
    double pitch = Pitch(p), hx = HipX + SurgeX(p);
    double kx = hx + Thl * Math.Sin(tA), ky = hy + Thl * Math.Cos(tA), ex = kx + Shl * Math.Sin(sA), ey = ky + Shl * Math.Cos(sA);
    // swing: keep the toes and heel above the floor
    if (p >= ST) { double rx, ry, low = 0;
      foreach (var q in new PointF[] { Heel, Toe }) { Rot(q.X - ShoeAnk.X, q.Y - ShoeAnk.Y, pitch, out rx, out ry); low = Math.Max(low, ey + ry - Ground); }
      if (low > MaxDip) MaxDip = low;
      if (low > 0) ey -= low; }                                // never through the floor
    // shoe (under the cuff), shin, thigh
    var st = g.Save(); g.TranslateTransform((float)ex, (float)ey); g.RotateTransform((float)(-pitch));
    g.DrawImage(Shoe, new Rectangle((int)-ShoeAnk.X, (int)-ShoeAnk.Y, Shoe.Width, Shoe.Height), 0, 0, Shoe.Width, Shoe.Height, GraphicsUnit.Pixel, ia);
    g.Restore(st);
    Limb(g, Shin, KneeP, AnkleP, kx, ky, ex, ey, ia);
    Limb(g, Thigh, HipP, KneeP, hx, hy, kx, ky, ia);
  }
  public int Pose(double p) {
    double c = -Math.Cos(2 * Math.PI * (p - ArmLag));          // +1 = near arm fully forward (near leg back)
    double t = HandX[0] + (c + 1) / 2 * (HandX[HandX.Length - 1] - HandX[0]); int best = 0;
    for (int i = 1; i < HandX.Length; i++) if (Math.Abs(HandX[i] - t) < Math.Abs(HandX[best] - t)) best = i;
    return best; }
  // body leans forward a little and sways with each step (more at push-off), shoulders and arm riding on it; the head
  // follows a beat later with a small nod, so it doesn't move like one stiff block
  public Bitmap Render(double p, bool blink) {
    var o = new Bitmap(Torso.Width, Torso.Height, PixelFormat.Format32bppArgb);
    double hy = HipY(p); int k = Pose(p);
    if (SnapPx > 0) hy = HipY0 + Snap(hy - HipY0);   // the body moves in whole strip pixels: crisp outlines, no shimmer
    double lean = Lean + LeanSway * Math.Sin(4 * Math.PI * (p - 0.12));
    double nod = Nod * Math.Sin(4 * Math.PI * (p - 0.22));
    var dark = new ImageAttributes(); dark.SetColorMatrix(new ColorMatrix(new float[][] {
      new float[] {0.72f,0,0,0,0}, new float[] {0,0.72f,0,0,0}, new float[] {0,0,0.76f,0,0}, new float[] {0,0,0,1,0}, new float[] {0,0,0,0,1} }));
    var norm = new ImageAttributes();
    using (var g = Graphics.FromImage(o)) {
      g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.PixelOffsetMode = PixelOffsetMode.HighQuality; g.SmoothingMode = SmoothingMode.HighQuality;
      Leg(g, p + 0.5, hy, dark);                     // far leg, half a cycle later (far arm hidden behind the body)
      // far arm: the same hand-drawn arm, half a cycle later, darker, on the same shoulder line (it is hidden where the body covers it)
      double sx = SurgeX(p);
      var st0 = g.Save(); g.TranslateTransform((float)(sx - 2), -2); if (!Run || Pose(p + 0.5) < 3) Body(g, FarArm[Pose(p + 0.5)], hy, lean, dark);   // run: the far arm shows only while it swings back (forward, it is behind the chest)   // run: far arm never shown swung back high (it would stick out behind the hair)   // run: the whole drawing below the shoulders (the arm swings across the body; above, the head and body hide it) g.Restore(st0);
      var st1 = g.Save(); g.TranslateTransform((float)sx, 0); Body(g, Upper[k], hy, lean); g.Restore(st1);
      Leg(g, p, hy, norm);                           // near leg
      st1 = g.Save(); g.TranslateTransform((float)sx, 0); Body(g, Over[k], hy, lean); g.Restore(st1);                    // jacket and the hand-drawn arm over it
      // neck point after the lean, then the head with its own nod
      double a = lean * D2R, nx = NeckX0 - HipX, ny = NeckY0 - HipY0;
      double wx = HipX + sx + nx * Math.Cos(a) - ny * Math.Sin(a), wy = hy + nx * Math.Sin(a) + ny * Math.Cos(a);
      var st = g.Save(); g.TranslateTransform((float)wx, (float)wy); g.RotateTransform((float)(lean + nod - HeadBack)); g.TranslateTransform((float)-NeckX0, (float)-NeckY0);
      // hair: follows the head a beat late - lifts as the body drops, swings back as the body pushes forward
      double hairA = HairSwing * Math.Sin(4 * Math.PI * (p - 0.30)), hairDy = HairLift * Math.Sin(4 * Math.PI * (p - 0.26));
      if (HairSwing == 0) g.DrawImage(HairBack, 0, (float)Snap(hairDy), HairBack.Width, HairBack.Height);   // whole-pixel trail, no stretching
      else { var hw = Warp(HairBack, hairA, hairDy); g.DrawImage(hw, 0, 0, hw.Width, hw.Height); hw.Dispose(); }
      g.DrawImage(blink ? HeadShutFront : HeadFront, 0, 0, Head.Width, Head.Height); g.Restore(st);
      if (Run) { st1 = g.Save(); g.TranslateTransform((float)sx, 0); Body(g, ArmTop[k], hy, lean); g.Restore(st1); }
    }
    return o; }
  // soft hair bend: nothing moves where the hair meets the face; the further back and lower, the more it swings and lifts
  Bitmap Warp(Bitmap src, double swing, double lift) {
    var o = new Bitmap(src.Width, src.Height, PixelFormat.Format32bppArgb);
    for (int y = 120; y < NeckY + 60; y++) for (int x = 360; x < (int)HairPX + 4; x++) {
      double w = Math.Max(0, Math.Min(1, (HairPX + 4 - x) / 110.0)), v = Math.Max(0, Math.Min(1, (y - 170) / 230.0));
      int sx = (int)Math.Round(x + w * v * swing), sy = (int)Math.Round(y + w * lift * (0.4 + 0.6 * v));
      if (sx < 0 || sy < 0 || sx >= src.Width || sy >= src.Height) continue;
      var c = src.GetPixel(sx, sy); if (c.A > 0) o.SetPixel(x, y, c); }
    return o; }
  void Body(Graphics g, Bitmap b, double hy, double lean) { Body(g, b, hy, lean, null); }
  void Body(Graphics g, Bitmap b, double hy, double lean, ImageAttributes ia) {
    var st = g.Save(); g.TranslateTransform((float)HipX, (float)hy); g.RotateTransform((float)lean); g.TranslateTransform((float)-HipX, (float)-HipY0);
    if (ia == null) g.DrawImage(b, 0, 0, b.Width, b.Height); else g.DrawImage(b, new Rectangle(0, 0, b.Width, b.Height), 0, 0, b.Width, b.Height, GraphicsUnit.Pixel, ia);
    g.Restore(st); }
}
'@ }
if ($Run) { [WalkRig]::Prefix = 'run_upper'; [WalkRig]::Use = 3..8; [WalkRig]::HandX = 0..5 }   # drawings 1-2 (elbow up high) stick out behind like a wing once leaned   # run_upper1..8 (tools/run-arms.ps1): drawn leaning, turned upright; the rig leans them back by RunLean   # with the 25 deg lean, drawing 4 (arm down) becomes the back swing and 7 the forward drive; 1-3 point up behind the head, 8 runs into the face
$rig = New-Object WalkRig $r, ([bool]$Run); $rig.Stride = $Stride; $rig.Lift = $Lift; $rig.Arm = $ArmSwing
if ($Keys) {
  # hand-animation style: 8 strong poses per cycle (contact, down, passing, up for each leg), no rotation of the body or
  # head (no lean sway, no nod), body and hair moving in whole pixels, hair tip trailing one pixel
  $rig.Lean = 0; $rig.LeanSway = 0; $rig.Nod = 0; $rig.SnapPx = 1 / $Scale; $rig.HairLift = 0   # shifting the back hair opened light gaps behind it and at the ear
  $ps = @(); for ($c = 0; $c -lt $Cycles; $c++) { foreach ($half in 0, 0.5) { foreach ($k in $KeyP) { $ps += $c + $half + $k } } }
} else { $ps = @(); for ($i = 0; $i -lt $N; $i++) { $ps += $i * $Cycles / $N } }
if ($Run) {
  # running: 35% stance (both feet in the air between steps), midfoot landing, strong toe push, heel kicks high behind,
  # knee drives forward, body leaning forward
  # charge, not jog: foot lands under the hips and claws back, back leg pushes off long and straight, heel snaps up
  # to the seat, knee drives to hip height, hips low and level (little bounce), whole body thrown forward
  $rig.ST = $RunST; $rig.FootFwd = 0.04; $rig.HeelUp = 0; $rig.ToeOff = -50; $rig.ArmLag = 0.02
  $rig.SwT = [double[]](20, 80); $rig.SwK = [double[]](130, 88)
  $rig.Run = $true; $rig.RunUp = -10; $rig.RunDip = 20; $rig.Lean = $RunLean; $rig.HeadBack = 8 }   # head turned back up a little: eyes on the enemy, not the floor
$N = $ps.Count
$strip = New-Object System.Drawing.Bitmap ($CellW * ($N + 1)), $CellH, ([System.Drawing.Imaging.PixelFormat]::Format32bppPArgb)
$sg = [System.Drawing.Graphics]::FromImage($strip); $sg.Clear([System.Drawing.Color]::Transparent); $sg.InterpolationMode = 'HighQualityBicubic'; $sg.PixelOffsetMode = 'HighQuality'
for ($i = 0; $i -lt $N; $i++) {
  $f = $rig.Render($ps[$i], $BlinkFrames -contains $i)
  if ($Debug) { $f.Save((Join-Path $Debug ("f{0:d2}.png" -f $i))) }
  $sg.DrawImage($f, (New-Object System.Drawing.RectangleF ([float]($i * $CellW + $CellW / 2 - 600 * $Scale)), ([float]($FeetY - 1146 * $Scale)), ([float]($f.Width * $Scale)), ([float]($f.Height * $Scale))))
  $f.Dispose() }
# bridge cell: the in-between of the makeup (guard lowering), unchanged from the walk strip before
$old = New-Object System.Drawing.Bitmap (Join-Path $root 'assets\characters\zee\zee_walk_right.png')
$sg.DrawImage($old, (New-Object System.Drawing.Rectangle ($N * $CellW), 0, $CellW, $CellH), (New-Object System.Drawing.Rectangle ($old.Width - $CellW), 0, $CellW, $CellH), 'Pixel'); $old.Dispose()
$sg.Dispose(); $p = if ($Out) { $Out } else { Join-Path $root 'assets\characters\zee\zee_walk_right.png' }; $strip.Save($p, [System.Drawing.Imaging.ImageFormat]::Png); $strip.Dispose()
$speed = $Stride / $rig.ST * $Scale * (132 / 267.3)
"swing foot below floor by up to $([Math]::Round($rig.MaxDip,1)) px; walk -> $p ($N frames); ground travel per cycle = $([Math]::Round($speed,1)) game units"

