# Builds room R01 (Quality Department) for the game from the ChatGPT redraws in sprites/levels/r01.
#   old_full.png  the previous art (2000 x 667, soft): the composition everything was redrawn from
#   hq_a.png      sharp redraw of old x 0-855 (padded with green on the left to a 3:2 canvas)
#   hq_b.png      sharp redraw of old x 855-2000 (padded with green at the top and bottom)
# The two pieces meet on a window frame bar (old x 855) where no furniture crosses; measured features (window top, sill, floor
# line) give one uniform scale 0.8699 from piece A to piece B and a 1.5 px vertical offset. Only the ceiling and the floor are
# blended across 52 px at the join (the windows meet on the bar). The room keeps the old composition, so it is 1560 world
# units wide like before (0.5833 world units per px) and the old furniture boxes still fit.
# Output: assets/levels/r01_quality_department.webp.  Run: python -I tools/r01-build.py
from PIL import Image
import numpy as np, os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC, OUT = os.path.join(ROOT, 'sprites', 'levels', 'r01'), os.path.join(ROOT, 'assets', 'levels')

a = Image.open(os.path.join(SRC, 'hq_a.png')).convert('RGB').crop((222, 0, 1535, 1024))
b = Image.open(os.path.join(SRC, 'hq_b.png')).convert('RGB').crop((0, 64, 1535, 956))
K = 0.8699
a = a.resize((round(a.width * K), round(a.height * K)), Image.LANCZOS)
H, S = 892, a.width
room = Image.new('RGB', (a.width + b.width, H)); room.paste(a, (0, 2)); room.paste(b, (S, 0))
o = np.asarray(room).astype(float); src = o.copy(); R = 26
for x in range(S - R, S + R):                     # ceiling and floor: blend the two sides (each mirrored past the join)
    w = (x - (S - R)) / (2 * R)
    L = src[:, x] if x < S else src[:, 2 * S - 1 - x]
    Rt = src[:, x] if x >= S else src[:, 2 * S - x]
    for y0, y1 in ((0, 160), (655, H)): o[y0:y1, x] = (1 - w) * L[y0:y1] + w * Rt[y0:y1]
g = (o[..., 1] > o[..., 0] + 60) & (o[..., 1] > o[..., 2] + 20)            # green padding fringe on the top / bottom rows
for y in (3, 2, 1, 0): o[y][g[y]] = o[y + 1][g[y]]
for y in range(H - 4, H): o[y][g[y]] = o[y - 1][g[y]]
Image.fromarray(o.round().astype(np.uint8)).save(os.path.join(OUT, 'r01_quality_department.webp'), quality=92, method=6)
U = 1560 / room.width
print('room', room.width, 'x', H, 'px, scale', round(U, 5))
