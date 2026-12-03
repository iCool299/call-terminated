// Checks a redrawn walk / run sheet against the gait reference mannequin, frame by frame.
// For every frame it measures where the feet are (bottom band) and where the hands are (arm band) relative to the head, in units of the
// figure's own height, and prints the difference to the mannequin. Big numbers = the frame does not match the reference pose.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;

namespace Gait
{
    public static class Check
    {
        class Img { public int W, H; public int[] P; }
        static Img Load(string path)
        {
            using (Bitmap b = new Bitmap(path))
            {
                Img s = new Img(); s.W = b.Width; s.H = b.Height; s.P = new int[s.W * s.H];
                BitmapData d = b.LockBits(new Rectangle(0, 0, s.W, s.H), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                Marshal.Copy(d.Scan0, s.P, 0, s.P.Length); b.UnlockBits(d); return s;
            }
        }
        static bool IsGreen(int p) { int r = (p >> 16) & 255, g = (p >> 8) & 255, b = p & 255; return g > 110 && (g - Math.Max(r, b)) > 55; }
        // the mannequin sheet's light background and its drawn ground line (a plain mid-grey): neither is part of the figure
        static bool IsGrey(int p) { int r = (p >> 16) & 255, g = (p >> 8) & 255, b = p & 255; return Math.Abs(r - g) < 10 && Math.Abs(g - b) < 10 && r > 125; }
        static bool IsLine(int p) { int r = (p >> 16) & 255, g = (p >> 8) & 255, b = p & 255; return Math.Abs(r - g) < 12 && Math.Abs(g - b) < 12 && r > 120 && r < 190 && false; }

        // measures: head x, top, bottom, and for bands the min / max x of the body
        static double[] Measure(Img s, int x0, int y0, int w, int h, bool mannequin)
        {
            int top = int.MaxValue, bot = -1; int[] colMin = new int[h], colMax = new int[h];
            for (int y = 0; y < h; y++) { colMin[y] = int.MaxValue; colMax[y] = -1; }
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                {
                    int p = s.P[(y0 + y) * s.W + x0 + x]; if (((p >> 24) & 255) < 128) continue;
                    bool bg = mannequin ? IsGrey(p) : IsGreen(p); if (bg) continue;
                    if (y < top) top = y; if (y > bot) bot = y;
                    if (x < colMin[y]) colMin[y] = x; if (x > colMax[y]) colMax[y] = x;
                }
            if (bot < 0) return null;
            double H = bot - top + 1;
            // head centre: mid of the topmost 8% rows
            double hx = 0; int hn = 0; for (int y = top; y < top + H * 0.08; y++) if (colMax[y] >= 0) { hx += (colMin[y] + colMax[y]) / 2.0; hn++; }
            hx /= Math.Max(1, hn);
            Func<double, double, double[]> band = (a, b) =>
            {
                int mn = int.MaxValue, mx = -1; for (int y = (int)(top + H * a); y < top + H * b && y < h; y++) { if (colMin[y] < mn) mn = colMin[y]; if (colMax[y] > mx) mx = colMax[y]; }
                return new double[] { (mn - hx) / H, (mx - hx) / H };
            };
            double[] feet = band(0.90, 1.0), shin = band(0.72, 0.90), thigh = band(0.50, 0.72);
            return new double[] { feet[0], feet[1], shin[0], shin[1], thigh[0], thigh[1], H };
        }

        public static string Run(string refPath, string genPath, int cols, int rows)
        {
            Img R = Load(refPath), G = Load(genPath); StringBuilder sb = new StringBuilder();
            int rw = R.W / cols, rh = R.H / rows, gw = G.W / cols, gh = G.H / rows;
            double worst = 0; double sum = 0; int n = 0;
            sb.AppendLine("frame | feet(min,max) ref -> gen | shin ref -> gen | error");
            for (int k = 0; k < cols * rows; k++)
            {
                int cx = k % cols, cy = k / cols;
                double[] a = Measure(R, cx * rw, cy * rh, rw, rh, true), b = Measure(G, cx * gw, cy * gh, gw, gh, false);
                if (a == null || b == null) { sb.AppendLine((k + 1) + " | missing"); continue; }
                double e = (Math.Abs(a[0] - b[0]) + Math.Abs(a[1] - b[1]) + Math.Abs(a[2] - b[2]) + Math.Abs(a[3] - b[3])) / 4;
                worst = Math.Max(worst, e); sum += e; n++;
                sb.AppendLine(string.Format("{0,2} | {1:0.00},{2:0.00} -> {3:0.00},{4:0.00} | {5:0.00},{6:0.00} -> {7:0.00},{8:0.00} | {9:0.000}{10}", k + 1, a[0], a[1], b[0], b[1], a[2], a[3], b[2], b[3], e, e > 0.07 ? "  <-- off" : ""));
            }
            sb.AppendLine(string.Format("mean error {0:0.000}, worst {1:0.000}", sum / Math.Max(1, n), worst));
            return sb.ToString();
        }
    }
}
