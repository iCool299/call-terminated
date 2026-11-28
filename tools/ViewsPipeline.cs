// Extra direction strips (front / back / run) for an enemy whose original side art stays untouched.
// Used together with ZeePipeline.cs (same cut-out, resample and finishing passes). Compiled via Add-Type (C# 5 compatible).
//   size   : every sheet is scaled so the HEAD is as wide as on the reference sprite (never by pose height, which enlarges leaning poses)
//   colour : suit, skin and light pixels are re-coloured by brightness rank onto the original sprite's own colours, then snapped to its palette
//   steady : every frame is lined up on the head, so the body never judders sideways
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;

namespace Zee2
{
    public class Frames
    {
        static int Luma(int c) { return (((c >> 16) & 255) * 30 + ((c >> 8) & 255) * 59 + (c & 255) * 11) / 100; }
        static bool Opaque(int p) { return ((p >> 24) & 255) > 127; }

        // read `count` cells of a finished strip back into frames
        public static int[][] ReadStrip(string path, int count, int cw, int ch)
        {
            Pipe.Src s = Pipe.Load(path);
            int cols = s.W / cw; int[][] f = new int[count][];
            for (int k = 0; k < count; k++)
            {
                f[k] = new int[cw * ch];
                int gx = (k % cols) * cw, gy = (k / cols) * ch;
                for (int y = 0; y < ch; y++) Array.Copy(s.P, (gy + y) * s.W + gx, f[k], y * cw, cw);
            }
            return f;
        }

        public static int Top(int[] f) { for (int y = 0; y < Pipe.CH; y++) for (int x = 0; x < Pipe.CW; x++) if (Opaque(f[y * Pipe.CW + x])) return y; return 0; }
        public static int Bottom(int[] f) { for (int y = Pipe.CH - 1; y >= 0; y--) for (int x = 0; x < Pipe.CW; x++) if (Opaque(f[y * Pipe.CW + x])) return y; return 0; }

        // the head: starting at the topmost row, follow the connected run of pixels downward; width = the widest run in the first `rows` rows
        // (ears / nose-to-back-of-head), centre = the average run centre over the hair rows
        public static double[] Head(int[] f, int rows)
        {
            int W = Pipe.CW, t = Top(f);
            int first = -1, last = -1;
            for (int x = 0; x < W; x++) if (Opaque(f[t * W + x])) { if (first < 0) first = x; last = x; }
            double c = (first + last) / 2.0; double best = 0, sumC = 0; int nC = 0;
            for (int y = t; y < t + rows && y < Pipe.CH; y++)
            {
                int xc = (int)Math.Round(c), l = -1;
                for (int d = 0; d < 10 && l < 0; d++) { if (xc - d >= 0 && Opaque(f[y * W + xc - d])) l = xc - d; else if (xc + d < W && Opaque(f[y * W + xc + d])) l = xc + d; }
                if (l < 0) continue;
                int a = l, b = l;
                while (a > 0 && Opaque(f[y * W + a - 1])) a--;
                while (b < W - 1 && Opaque(f[y * W + b + 1])) b++;
                double w = b - a + 1; if (w > best) best = w;
                if (y < t + rows * 2 / 3) { c = (a + b) / 2.0; sumC += c; nC++; }
            }
            return new double[] { best, nC > 0 ? sumC / nC : c };
        }

        static int Class(int c)
        {
            int r = (c >> 16) & 255, g = (c >> 8) & 255, b = c & 255, l = Luma(c);
            if (l < 22) return 0;                                                                   // outline: left alone
            if (r > 105 && r > g + 22 && r > b + 34 && g >= b - 6) return 1;                        // skin
            if (b > r + 12 && b >= g && l < 135) return 2;                                          // suit
            if (l >= 95 && Math.Max(r, Math.Max(g, b)) - Math.Min(r, Math.Min(g, b)) < 80) return 3; // shirt, tie, cuffs
            return 0;
        }

        // re-colour by brightness rank: the n-th percentile of the sheet's suit takes the n-th percentile colour of the original suit
        public static void ColourMatch(SheetOut o, int[][] reference)
        {
            List<int>[] refs = new List<int>[4], src = new List<int>[4];
            for (int k = 0; k < 4; k++) { refs[k] = new List<int>(); src[k] = new List<int>(); }
            foreach (int[] fr in reference) foreach (int p in fr) if (Opaque(p)) refs[Class(p & 0xFFFFFF)].Add(p & 0xFFFFFF);
            foreach (int[] fr in o.Frames) foreach (int p in fr) if (Opaque(p)) src[Class(p & 0xFFFFFF)].Add(p & 0xFFFFFF);
            Dictionary<int, int>[] map = new Dictionary<int, int>[4];
            for (int k = 1; k < 4; k++)
            {
                map[k] = new Dictionary<int, int>();
                if (src[k].Count == 0 || refs[k].Count == 0) continue;
                int[] rs = refs[k].OrderBy(c => Luma(c) * 100000000L + c).ToArray();
                int[] ss = src[k].OrderBy(c => Luma(c) * 100000000L + c).ToArray();
                int i = 0;
                while (i < ss.Length)
                {
                    int j = i; while (j + 1 < ss.Length && ss[j + 1] == ss[i]) j++;
                    double q = (i + j) / 2.0 / ss.Length;
                    map[k][ss[i]] = rs[Math.Min(rs.Length - 1, (int)(q * rs.Length))];
                    i = j + 1;
                }
            }
            foreach (int[] fr in o.Frames)
                for (int i = 0; i < fr.Length; i++)
                {
                    if (!Opaque(fr[i])) continue;
                    int c = fr[i] & 0xFFFFFF, k = Class(c), v;
                    if (k > 0 && map[k].TryGetValue(c, out v)) fr[i] = unchecked((int)0xFF000000) | v;
                }
        }

        public static int[] Shift(int[] f, int dx, int dy)
        {
            int[] o = new int[f.Length];
            for (int y = 0; y < Pipe.CH; y++)
                for (int x = 0; x < Pipe.CW; x++)
                {
                    int sx = x - dx, sy = y - dy;
                    if (sx >= 0 && sy >= 0 && sx < Pipe.CW && sy < Pipe.CH) o[y * Pipe.CW + x] = f[sy * Pipe.CW + sx];
                }
            return o;
        }

        // a quiet breath from one standing drawing: everything above the belt sinks by `d` pixels, the legs never move
        public static int[] Breathe(int[] f, int waistY, int d)
        {
            int[] o = (int[])f.Clone();
            if (d == 0) return o;
            for (int y = 0; y < waistY + d; y++)
                for (int x = 0; x < Pipe.CW; x++)
                {
                    int p = y - d >= 0 ? f[(y - d) * Pipe.CW + x] : 0;
                    if (y >= waistY && !Opaque(p)) continue;          // never punch holes at the seam
                    o[y * Pipe.CW + x] = p;
                }
            return o;
        }
    }
}
