// THE reference for every character's walk and run cycle: one 3D skeleton driven by textbook gait data, drawn as a plain mannequin
// from the side, the front and the back, so the three views show EXACTLY the same motion (same phase, same arm swing, same legs).
//
// Basis (Richard Williams' "contact method" + normative gait kinematics):
//   walk: contact -> down -> passing -> up, one foot always on the ground (double support), arms swing opposite to the legs
//   run : the same poses with a flight phase (both feet off the ground twice per cycle), higher knee drive, ~90 deg bent elbows, forward lean
// The right limbs are red and the left limbs blue, so a redrawn character can never swap them.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

namespace Gait
{
    public class Style
    {
        public string Name;
        public double[][] Hip, Knee, Foot;        // phase, degrees (right leg; the left leg is half a cycle later)
        public double ArmSwing, Elbow0, Elbow1;   // shoulder swing amplitude, elbow bend at rest and extra bend when the arm is forward (deg)
        public double Lean, PelvisYaw, ShoulderYaw, Sway, Flight; // forward lean (deg), twist (deg), sideways shift (share of height), flight apex (share of height)
        public double StanceEnd;                  // run: share of the cycle one foot stays on the ground (0 = walk: no flight)
    }

    public static class Ref
    {
        const double THIGH = 0.245, SHANK = 0.245, ANKLE = 0.045, HIPW = 0.085, SHW = 0.125, TORSO = 0.30, UARM = 0.17, FARM = 0.15;
        static readonly double D = Math.PI / 180.0;

        public static Style Walk()
        {
            Style s = new Style(); s.Name = "walk";
            s.Hip = new double[][] { new double[] { 0, 30 }, new double[] { .1, 24 }, new double[] { .2, 12 }, new double[] { .3, 0 }, new double[] { .4, -8 }, new double[] { .5, -12 }, new double[] { .6, -6 }, new double[] { .7, 10 }, new double[] { .8, 24 }, new double[] { .9, 32 } };
            s.Knee = new double[][] { new double[] { 0, 4 }, new double[] { .08, 16 }, new double[] { .2, 13 }, new double[] { .3, 6 }, new double[] { .4, 8 }, new double[] { .5, 22 }, new double[] { .6, 42 }, new double[] { .7, 62 }, new double[] { .8, 44 }, new double[] { .9, 12 } };
            s.Foot = new double[][] { new double[] { 0, 12 }, new double[] { .06, 0 }, new double[] { .3, 0 }, new double[] { .4, -6 }, new double[] { .5, -22 }, new double[] { .56, -34 }, new double[] { .64, -28 }, new double[] { .74, -12 }, new double[] { .85, 0 }, new double[] { .93, 8 } };
            s.ArmSwing = 30; s.Elbow0 = 20; s.Elbow1 = 40; s.Lean = 4; s.PelvisYaw = 5; s.ShoulderYaw = 6; s.Sway = 0.02; s.Flight = 0; s.StanceEnd = 0;
            return s;
        }
        public static Style Run()
        {
            Style s = new Style(); s.Name = "run";
            s.Hip = new double[][] { new double[] { 0, 42 }, new double[] { .1, 25 }, new double[] { .2, 8 }, new double[] { .3, -8 }, new double[] { .38, -18 }, new double[] { .5, 5 }, new double[] { .6, 38 }, new double[] { .7, 62 }, new double[] { .8, 68 }, new double[] { .9, 54 } };
            s.Knee = new double[][] { new double[] { 0, 22 }, new double[] { .08, 42 }, new double[] { .16, 44 }, new double[] { .26, 30 }, new double[] { .38, 24 }, new double[] { .48, 70 }, new double[] { .58, 112 }, new double[] { .68, 124 }, new double[] { .78, 98 }, new double[] { .88, 55 } };
            s.Foot = new double[][] { new double[] { 0, 6 }, new double[] { .1, 0 }, new double[] { .25, -2 }, new double[] { .34, -22 }, new double[] { .4, -35 }, new double[] { .5, -40 }, new double[] { .65, -30 }, new double[] { .8, -10 }, new double[] { .9, 4 } };
            s.ArmSwing = 50; s.Elbow0 = 88; s.Elbow1 = 22; s.Lean = 12; s.PelvisYaw = 8; s.ShoulderYaw = 12; s.Sway = 0.012; s.Flight = 0.04; s.StanceEnd = 0.38;
            return s;
        }

        // periodic Catmull-Rom through (phase, value) points
        static double Curve(double[][] p, double t)
        {
            t = t - Math.Floor(t); int n = p.Length, i = 0;
            while (i < n - 1 && t >= p[i + 1][0]) i++;
            int i0 = (i - 1 + n) % n, i1 = i, i2 = (i + 1) % n, i3 = (i + 2) % n;
            double t1 = p[i1][0], t2 = p[i2][0]; if (i2 <= i1) t2 += 1.0;
            double u = (t - t1) / (t2 - t1); if (u < 0) u += 1.0 / (t2 - t1);
            double v0 = p[i0][1], v1 = p[i1][1], v2 = p[i2][1], v3 = p[i3][1];
            return 0.5 * ((2 * v1) + (-v0 + v2) * u + (2 * v0 - 5 * v1 + 4 * v2 - v3) * u * u + (-v0 + 3 * v1 - 3 * v2 + v3) * u * u * u);
        }

        public class Pose
        {
            public double[] Pelvis, ShL, ShR, HipL, HipR, KneeL, KneeR, AnkL, AnkR, HeelL, HeelR, ToeL, ToeR, ElbL, ElbR, HandL, HandR, Head, Nose;
        }

        static double[] Add(double[] a, double[] b) { return new double[] { a[0] + b[0], a[1] + b[1], a[2] + b[2] }; }
        static double[] Mul(double[] a, double k) { return new double[] { a[0] * k, a[1] * k, a[2] * k }; }
        // rotation about the vertical axis: positive turns the right side (+z) forward (+x)
        static double[] RotY(double[] v, double a) { double c = Math.Cos(a), s = Math.Sin(a); return new double[] { v[0] * c + v[2] * s, v[1], -v[0] * s + v[2] * c }; }

        // one leg: returns knee, ankle, heel, toe for a pelvis frame
        static void Leg(Style st, double phase, double[] hip, double yaw, out double[] knee, out double[] ank, out double[] heel, out double[] toe)
        {
            double th1 = Curve(st.Hip, phase) * D, fl = Curve(st.Knee, phase) * D, pitch = Curve(st.Foot, phase) * D;
            double[] f = RotY(new double[] { 1, 0, 0 }, yaw), up = new double[] { 0, 1, 0 };
            Func<double, double[]> dir = a => Add(Mul(f, Math.Sin(a)), Mul(up, -Math.Cos(a)));
            knee = Add(hip, Mul(dir(th1), THIGH));
            ank = Add(knee, Mul(dir(th1 - fl), SHANK));
            double[] d = Add(Mul(f, Math.Cos(pitch)), Mul(up, Math.Sin(pitch)));
            double[] nrm = Add(Mul(f, -Math.Sin(pitch)), Mul(up, Math.Cos(pitch)));
            double[] sole = Add(ank, Mul(nrm, -ANKLE));
            heel = Add(sole, Mul(d, -0.03)); toe = Add(sole, Mul(d, 0.10));
        }

        public static Pose At(Style st, double phase)
        {
            Pose p = new Pose();
            double c = Math.Cos(2 * Math.PI * phase), sn = Math.Sin(2 * Math.PI * phase);
            double yp = st.PelvisYaw * D * c, ys = -st.ShoulderYaw * D * c;
            double sway = st.Sway * sn;
            double[] P = new double[] { 0, 0, sway };
            double[] hR = Add(P, RotY(new double[] { 0, 0, HIPW }, yp)), hL = Add(P, RotY(new double[] { 0, 0, -HIPW }, yp));
            Leg(st, phase, hR, yp, out p.KneeR, out p.AnkR, out p.HeelR, out p.ToeR);
            Leg(st, phase + 0.5, hL, yp, out p.KneeL, out p.AnkL, out p.HeelL, out p.ToeL);
            p.HipR = hR; p.HipL = hL;
            // pelvis height: the lowest foot point rests on the ground; in the run's flight phases the body follows a short arc instead
            double lowest = Math.Min(Math.Min(p.HeelR[1], p.ToeR[1]), Math.Min(p.HeelL[1], p.ToeL[1]));
            double yGround = -lowest;
            double py = yGround;
            if (st.StanceEnd > 0)
            {
                double e = st.StanceEnd, q = phase - Math.Floor(phase), q2 = q < 0.5 ? q : q - 0.5;     // each foot: stance 0..e, the other 0.5..0.5+e
                if (q2 > e)                                                                                  // flight
                {
                    double u = (q2 - e) / (0.5 - e);
                    double yEnd = StanceY(st, e), yStart = StanceY(st, 0.0);
                    py = yEnd + (yStart - yEnd) * u + 4 * st.Flight * u * (1 - u);
                }
            }
            double dy = py - 0; p.Pelvis = new double[] { 0, py, sway };
            Func<double[], double[]> lift = v => new double[] { v[0], v[1] + py, v[2] };
            p.HipR = lift(p.HipR); p.HipL = lift(p.HipL); p.KneeR = lift(p.KneeR); p.KneeL = lift(p.KneeL);
            p.AnkR = lift(p.AnkR); p.AnkL = lift(p.AnkL); p.HeelR = lift(p.HeelR); p.HeelL = lift(p.HeelL); p.ToeR = lift(p.ToeR); p.ToeL = lift(p.ToeL);
            // torso, shoulders, head
            double lean = st.Lean * D;
            double[] ut = RotY(new double[] { Math.Sin(lean), Math.Cos(lean), 0 }, yp * 0.4 + ys * 0.6);
            double[] S = Add(p.Pelvis, Mul(ut, TORSO));
            p.ShR = Add(S, RotY(new double[] { 0, 0, SHW }, ys)); p.ShL = Add(S, RotY(new double[] { 0, 0, -SHW }, ys));
            p.Head = Add(S, Mul(ut, 0.115)); p.Nose = Add(p.Head, new double[] { 0.065, -0.01, 0 });
            // arms: opposite to the legs (right arm is back while the right leg is forward)
            double A = st.ArmSwing * D;
            double sR = -A * c, sL = A * c;
            double[] fs = RotY(new double[] { 1, 0, 0 }, ys);
            double eR = (st.Elbow0 + st.Elbow1 * Math.Max(0, sR / A)) * D, eL = (st.Elbow0 + st.Elbow1 * Math.Max(0, sL / A)) * D;
            p.ElbR = Add(p.ShR, Add(Add(Mul(fs, Math.Sin(sR) * UARM), new double[] { 0, -Math.Cos(sR) * UARM, 0 }), new double[] { 0, 0, 0.025 }));
            p.ElbL = Add(p.ShL, Add(Add(Mul(fs, Math.Sin(sL) * UARM), new double[] { 0, -Math.Cos(sL) * UARM, 0 }), new double[] { 0, 0, -0.025 }));
            p.HandR = Add(p.ElbR, Add(Add(Mul(fs, Math.Sin(sR + eR) * FARM), new double[] { 0, -Math.Cos(sR + eR) * FARM, 0 }), new double[] { 0, 0, 0.01 }));
            p.HandL = Add(p.ElbL, Add(Add(Mul(fs, Math.Sin(sL + eL) * FARM), new double[] { 0, -Math.Cos(sL + eL) * FARM, 0 }), new double[] { 0, 0, -0.01 }));
            // seen from the front or back an arm swing is mostly depth, so it must show in the width too (as a real walker's does): the arm swinging
            // FORWARD bends more and its hand comes in across the body toward the belt; the arm swinging BACK trails out a little to the side
            double fR = Math.Max(0, sR / A), bR = Math.Max(0, -sR / A), fL = Math.Max(0, sL / A), bL = Math.Max(0, -sL / A);
            p.ElbR[2] += -0.035 * fR + 0.022 * bR; p.HandR[2] += -0.11 * fR + 0.04 * bR;
            p.ElbL[2] += 0.035 * fL - 0.022 * bL; p.HandL[2] += 0.11 * fL - 0.04 * bL;
            return p;
        }

        // pelvis height while a foot is planted, at a given share of its stance
        static double StanceY(Style st, double q)
        {
            Pose tmp = AtGround(st, q); return tmp.Pelvis[1];
        }
        static Pose AtGround(Style st, double phase)
        {
            Style s2 = new Style(); s2.Hip = st.Hip; s2.Knee = st.Knee; s2.Foot = st.Foot; s2.ArmSwing = st.ArmSwing; s2.Elbow0 = st.Elbow0; s2.Elbow1 = st.Elbow1;
            s2.Lean = st.Lean; s2.PelvisYaw = st.PelvisYaw; s2.ShoulderYaw = st.ShoulderYaw; s2.Sway = st.Sway; s2.StanceEnd = 0; s2.Flight = 0;
            return At(s2, phase);
        }

        // ---------- drawing ----------
        class Item { public double Depth; public int Seq; public Action<Graphics> Draw; static int n; public Item() { Seq = n++; } }

        public static Bitmap Sheet(Style st, string view, int frames, int cols, int cw, int ch)
        {
            int rows = (frames + cols - 1) / cols;
            Bitmap bmp = new Bitmap(cols * cw, rows * ch);
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.Clear(Color.FromArgb(236, 236, 236)); g.SmoothingMode = SmoothingMode.AntiAlias;
                for (int k = 0; k < frames; k++)
                {
                    int ox = (k % cols) * cw, oy = (k / cols) * ch;
                    Pose p = At(st, (double)k / frames);
                    DrawDoll(g, p, view, ox + cw / 2, oy + (int)(ch * 0.93), ch * 0.82);
                }
            }
            return bmp;
        }

        static void DrawPose(Graphics g, Pose p, string view, double cx, double ground, double H)
        {
            Func<double[], PointF> pr = v =>
            {
                double sx = view == "side" ? v[0] : view == "front" ? -v[2] : v[2], y = v[1];
                if (view != "side")                      // a camera 3 body-heights away at chest height: what comes toward it grows and drops a little
                {
                    double dd = view == "front" ? v[0] : -v[0], f = 2.2 / (2.2 - dd);
                    sx *= f; y = 0.6 + (y - 0.6) * f;
                }
                return new PointF((float)(cx + sx * H), (float)(ground - y * H));
            };
            Func<double[], double> depth = v => view == "side" ? v[2] : view == "front" ? v[0] : -v[0];
            Color R = Color.FromArgb(214, 60, 60), L = Color.FromArgb(50, 110, 210), T = Color.FromArgb(96, 96, 108), S = Color.FromArgb(205, 190, 170);
            List<Item> items = new List<Item>();
            Action<double[], double[], Color, double> limb = (a, b, col, w) =>
            {
                PointF pa = pr(a), pb = pr(b);
                items.Add(new Item { Depth = (depth(a) + depth(b)) / 2, Draw = gr =>
                {
                    using (Pen pen = new Pen(Color.FromArgb(40, 40, 40), (float)(w * H) + 3f)) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, pa, pb); }
                    using (Pen pen = new Pen(col, (float)(w * H))) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, pa, pb); }
                } });
            };
            limb(p.HipR, p.KneeR, R, 0.062); limb(p.KneeR, p.AnkR, R, 0.050); limb(p.HeelR, p.ToeR, R, 0.032);
            limb(p.HipL, p.KneeL, L, 0.062); limb(p.KneeL, p.AnkL, L, 0.050); limb(p.HeelL, p.ToeL, L, 0.032);
            limb(p.ShR, p.ElbR, R, 0.046); limb(p.ElbR, p.HandR, R, 0.038);
            limb(p.ShL, p.ElbL, L, 0.046); limb(p.ElbL, p.HandL, L, 0.038);
            // torso: shoulders and hips as one polygon (thin from the side, wide from the front / back)
            PointF[] tor = new PointF[] { pr(p.ShL), pr(p.ShR), pr(p.HipR), pr(p.HipL) };
            double sideThick = (view == "side") ? 0.045 * H : 0;
            items.Add(new Item { Depth = (view == "side" ? 0 : (view == "front" ? p.Pelvis[0] : -p.Pelvis[0])), Draw = gr =>
            {
                using (Brush br = new SolidBrush(T)) using (Pen pen = new Pen(Color.FromArgb(40, 40, 40), 3f)) { pen.LineJoin = LineJoin.Round; gr.FillPolygon(br, tor); gr.DrawPolygon(pen, tor); }
                if (view == "side") using (Pen pen = new Pen(T, (float)(0.11 * H))) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, pr(new double[] { (p.ShL[0] + p.ShR[0]) / 2, (p.ShL[1] + p.ShR[1]) / 2, 0 }), pr(new double[] { (p.HipL[0] + p.HipR[0]) / 2, (p.HipL[1] + p.HipR[1]) / 2, 0 })); }
            } });
            PointF ph = pr(p.Head), pn = pr(p.Nose);
            items.Add(new Item { Depth = 0.0, Draw = gr =>
            {
                float r = (float)(0.07 * H);
                gr.FillEllipse(new SolidBrush(S), ph.X - r, ph.Y - r, 2 * r, 2 * r); gr.DrawEllipse(new Pen(Color.FromArgb(40, 40, 40), 3f), ph.X - r, ph.Y - r, 2 * r, 2 * r);
                if (view == "side") { gr.FillEllipse(Brushes.DarkRed, pn.X - 4, pn.Y - 4, 8, 8); }              // the nose points the way she runs
                else if (view == "front") { gr.FillEllipse(Brushes.DarkRed, ph.X - 4, ph.Y + 2, 8, 8); }
            } });
            items.Sort((a, b) => { int c = Math.Round(a.Depth, 4).CompareTo(Math.Round(b.Depth, 4)); return c != 0 ? c : a.Seq.CompareTo(b.Seq); });
            foreach (Item it in items) it.Draw(g);
            using (Pen gp = new Pen(Color.FromArgb(150, 150, 150), 2f)) g.DrawLine(gp, (float)(cx - 0.35 * H), (float)ground, (float)(cx + 0.35 * H), (float)ground);
        }

        // The same skeleton dressed as a plain flat-colour figure (shirt, trousers, shoes, hair): an image model follows a clothed figure's
        // poses far more exactly than a stick mannequin. Red wristband + red sock = her RIGHT arm / leg, blue = her LEFT arm / leg.
        static void DrawDoll(Graphics g, Pose p, string view, double cx, double ground, double H)
        {
            Func<double[], PointF> pr = v =>
            {
                double sx = view == "side" ? v[0] : view == "front" ? -v[2] : v[2], y = v[1];
                if (view != "side") { double dd = view == "front" ? v[0] : -v[0], f = 2.2 / (2.2 - dd); sx *= f; y = 0.6 + (y - 0.6) * f; }
                return new PointF((float)(cx + sx * H), (float)(ground - y * H));
            };
            Func<double[], double> depth = v => view == "side" ? v[2] : view == "front" ? v[0] : -v[0];
            Color shirt = Color.FromArgb(118, 132, 160), pants = Color.FromArgb(58, 58, 68), skin = Color.FromArgb(222, 188, 152), shoe = Color.FromArgb(28, 28, 34), hair = Color.FromArgb(48, 38, 34), ink = Color.FromArgb(30, 30, 34);
            Color red = Color.FromArgb(220, 40, 40), blue = Color.FromArgb(40, 90, 230);
            List<Item> items = new List<Item>();
            Func<Color, bool, Color> shade = (c, far) => far ? Color.FromArgb((int)(c.R * 0.78), (int)(c.G * 0.78), (int)(c.B * 0.78)) : c;
            Func<double[], double[], double, double[]> along = (a, b, t) => new double[] { a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t };
            Action<double[], double[], Color, double, bool, double> seg = (a, b, col, w, far, bias) =>
            {
                PointF pa = pr(a), pb = pr(b);
                items.Add(new Item { Depth = (depth(a) + depth(b)) / 2 + bias + (far ? -0.001 : 0), Draw = gr =>
                {
                    using (Pen pen = new Pen(ink, (float)(w * H) + 4f)) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, pa, pb); }
                    using (Pen pen = new Pen(shade(col, far), (float)(w * H))) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, pa, pb); }
                } });
            };
            Action<double[], double[], double[], double[], double[], double[], double[], Color, bool> leg = (hip, knee, ank, heel, toe, dummy, dummy2, sock, far) =>
            {
                seg(hip, knee, pants, 0.078, far, 0); seg(knee, ank, pants, 0.062, far, 0.004);
                seg(along(knee, ank, 0.62), ank, sock, 0.064, far, 0.008);                      // sock: the left / right marker
                seg(heel, toe, shoe, 0.050, far, 0.012);
            };
            bool farL = view == "side";
            leg(p.HipR, p.KneeR, p.AnkR, p.HeelR, p.ToeR, null, null, red, false);
            leg(p.HipL, p.KneeL, p.AnkL, p.HeelL, p.ToeL, null, null, blue, farL);
            Action<double[], double[], double[], Color, bool> arm = (sh, el, hand, band, far) =>
            {
                seg(sh, el, shirt, 0.058, far, 0); seg(el, hand, skin, 0.046, far, 0.004);
                seg(along(el, hand, 0.62), hand, band, 0.052, far, 0.008);                      // wristband: the left / right marker
                PointF ph2 = pr(hand);
                items.Add(new Item { Depth = depth(hand) + 0.012 + (far ? -0.001 : 0), Draw = gr => { float r = (float)(0.034 * H); using (Brush br = new SolidBrush(shade(skin, far))) { gr.FillEllipse(br, ph2.X - r, ph2.Y - r, 2 * r, 2 * r); } gr.DrawEllipse(new Pen(ink, 2f), ph2.X - r, ph2.Y - r, 2 * r, 2 * r); } });
            };
            arm(p.ShR, p.ElbR, p.HandR, red, false);
            arm(p.ShL, p.ElbL, p.HandL, blue, farL);
            // torso (shirt) and hips (trousers)
            PointF[] tor = new PointF[] { pr(p.ShL), pr(p.ShR), pr(p.HipR), pr(p.HipL) };
            double[] sc = new double[] { (p.ShL[0] + p.ShR[0]) / 2, (p.ShL[1] + p.ShR[1]) / 2, (p.ShL[2] + p.ShR[2]) / 2 }, hc = new double[] { (p.HipL[0] + p.HipR[0]) / 2, (p.HipL[1] + p.HipR[1]) / 2, (p.HipL[2] + p.HipR[2]) / 2 };
            PointF psc = pr(sc), phc = pr(hc);
            items.Add(new Item { Depth = view == "side" ? 0 : (view == "front" ? p.Pelvis[0] : -p.Pelvis[0]), Draw = gr =>
            {
                using (Brush br = new SolidBrush(shirt)) using (Pen pen = new Pen(ink, 4f)) { pen.LineJoin = LineJoin.Round; gr.FillPolygon(br, tor); gr.DrawPolygon(pen, tor); }
                if (view == "side") { using (Pen pen = new Pen(ink, (float)(0.125 * H) + 4f)) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, psc, phc); } using (Pen pen = new Pen(shirt, (float)(0.125 * H))) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, psc, phc); } }
                float hw = (float)(0.10 * H); PointF hp = phc;
                using (Pen pen = new Pen(ink, (float)(0.085 * H) + 4f)) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, new PointF(hp.X - (view == "side" ? 0 : hw * 0.5f), hp.Y + 3), new PointF(hp.X + (view == "side" ? 0 : hw * 0.5f), hp.Y + 3)); }
                using (Pen pen = new Pen(pants, (float)(0.085 * H))) { pen.StartCap = pen.EndCap = LineCap.Round; gr.DrawLine(pen, new PointF(hp.X - (view == "side" ? 0 : hw * 0.5f), hp.Y + 3), new PointF(hp.X + (view == "side" ? 0 : hw * 0.5f), hp.Y + 3)); }
            } });
            PointF ph = pr(p.Head);
            items.Add(new Item { Depth = 0.0005, Draw = gr =>
            {
                float r = (float)(0.075 * H);
                using (Brush br = new SolidBrush(skin)) gr.FillEllipse(br, ph.X - r, ph.Y - r, 2 * r, 2 * r);
                using (Brush br = new SolidBrush(hair))
                {
                    if (view == "back") gr.FillEllipse(br, ph.X - r, ph.Y - r, 2 * r, 2 * r);
                    else if (view == "front") gr.FillPie(br, ph.X - r, ph.Y - r, 2 * r, 2 * r, 180, 180);
                    else gr.FillPie(br, ph.X - r, ph.Y - r, 2 * r, 2 * r, 90, 270);          // hair covers the top and back of the head, the face looks right
                }
                gr.DrawEllipse(new Pen(ink, 3f), ph.X - r, ph.Y - r, 2 * r, 2 * r);
                if (view == "side") gr.FillEllipse(Brushes.Black, ph.X + r * 0.45f, ph.Y - r * 0.05f, 6, 6);
                else if (view == "front") { gr.FillEllipse(Brushes.Black, ph.X - r * 0.5f, ph.Y, 6, 6); gr.FillEllipse(Brushes.Black, ph.X + r * 0.3f, ph.Y, 6, 6); }
            } });
            items.Sort((a, b) => { int c = Math.Round(a.Depth, 4).CompareTo(Math.Round(b.Depth, 4)); return c != 0 ? c : a.Seq.CompareTo(b.Seq); });
            foreach (Item it in items) it.Draw(g);
            using (Pen gp = new Pen(Color.FromArgb(150, 150, 150), 2f)) g.DrawLine(gp, (float)(cx - 0.35 * H), (float)ground, (float)(cx + 0.35 * H), (float)ground);
        }

        public static void Save(string dir)
        {
            System.IO.Directory.CreateDirectory(dir);
            foreach (Style st in new Style[] { Walk(), Run() })
                foreach (string v in new string[] { "side", "front", "back" })
                    using (Bitmap b = Sheet(st, v, 12, 4, 360, 520)) b.Save(System.IO.Path.Combine(dir, st.Name + "_" + v + ".png"), ImageFormat.Png);
        }
    }
}
