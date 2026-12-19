# Builds the two finishing-effect layers of room R01 from its art (assets/levels/r01_quality_department.webp, 2677 x 892 px):
#   r01_far.webp   DEPTH OF FIELD: only the view OUTSIDE the windows (sky, buildings, palms), very lightly softened (gaussian sigma
#                  1.9 px), with alpha = where it applies. Laid over the sharp art it makes the outside read as far away while the
#                  room, the window frames, the furniture and the characters stay fully sharp. The blur never mixes in the frame
#                  bars (masked blur), so there is no dark halo along them. It fades out towards the bottom of the windows,
#                  where the desks stand in front of the glass, and skips the cabinet + plant that stand in front of it.
#   r01_glow.webp  GLOW: a tight halo around the light sources only (ceiling lamps, the glowing ceiling coves) plus a faint spill of
#                  daylight from the window panes onto the frame bars. Black = nothing; drawn with 'screen' (only ever brightens).
#                  Stored at half size (it is soft anyway).
# Run: python -I tools/r01-fx.py
from PIL import Image
import numpy as np, os, json

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'levels')
a = np.asarray(Image.open(os.path.join(OUT, 'r01_quality_department.webp')).convert('RGB')).astype(np.float64) / 255
H, W = a.shape[:2]

def blur(x, s):                                   # separable gaussian, float, edges clamped
    r = int(s * 3 + 0.5); k = np.exp(-0.5 * (np.arange(-r, r + 1) / s) ** 2); k /= k.sum()
    for ax in (0, 1):
        p = np.pad(x, [(r, r) if i == ax else (0, 0) for i in range(x.ndim)], mode='edge'); o = np.zeros_like(x)
        for i, w in enumerate(k): o += w * np.take(p, range(i, i + x.shape[ax]), axis=ax)
        x = o
    return x

def ramp(v, lo, hi): return np.clip((v - lo) / (hi - lo), 0, 1)

# ---- where the outside view is ----
X0, X1, Y0, Y1 = 466, 1741, 166, 498                       # inside of the window wall (image px)
BARS_X = [(708, 726), (927, 943), (1130, 1148), (1338, 1355), (1545, 1562)]   # vertical frame bars
BARS_Y = [(248, 269)]                                        # the transom
yy, xx = np.mgrid[0:H, 0:W]
glass = (xx > X0) & (xx < X1) & (yy > Y0) & (yy < Y1)
for b0, b1 in BARS_X: glass &= ~((xx >= b0 - 1) & (xx <= b1 + 1))
for b0, b1 in BARS_Y: glass &= ~((yy >= b0 - 1) & (yy <= b1 + 1))
front = (xx >= 1562) & (xx <= 1705) & (yy >= 325)           # the tall cabinet and its plant, in front of the glass
view = glass & ~front
m = view.astype(np.float64)

# ---- depth of field layer ----
S = 1.9
num = blur(a * m[..., None], S); den = blur(m, S)
soft = num / np.maximum(den, 1e-6)[..., None]
alpha = m * (1 - ramp(yy, 420, 468))                         # full strength in the sky and buildings, gone by the desk tops
fx0, fy0 = X0, Y0
crop = np.dstack([soft, alpha])[fy0:Y1, fx0:X1]
Image.fromarray((np.clip(crop, 0, 1) * 255).round().astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'r01_far.webp'), quality=94, method=6)

# ---- glow layer ----
lum = a @ np.array([0.2126, 0.7152, 0.0722])
mx, mn = a.max(2), a.min(2); sat = (mx - mn) / np.maximum(mx, 1e-6)
ceiling = yy < 160
lamps = ceiling & (lum > 0.97) & (sat < 0.08)                # the white lamp tubes and the round ceiling lights
coves = ceiling & (a[..., 2] > 0.9) & (a[..., 1] > 0.7) & (sat > 0.25)   # the glowing cyan coves in the ceiling
emit = a * (lamps * 1.0 + coves * 0.7)[..., None] + a * (view * 0.16)[..., None]
glow = blur(emit, 7) * 1.6 + blur(emit, 2.5) * 0.5
g = Image.fromarray((np.clip(glow, 0, 1) * 255).round().astype(np.uint8), 'RGB').resize((W // 2, H // 2), Image.LANCZOS)
g.save(os.path.join(OUT, 'r01_glow.webp'), quality=90, method=6)

print(json.dumps({'far': {'x': fx0, 'y': fy0, 'w': X1 - fx0, 'h': Y1 - fy0}, 'lamps px': int(lamps.sum()), 'coves px': int(coves.sum())}))
