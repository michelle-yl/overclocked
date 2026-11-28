import sys
import numpy as np
from PIL import Image
from scipy.ndimage import binary_fill_holes, binary_dilation

SRC, OUT = sys.argv[1], sys.argv[2]
src = Image.open(SRC).convert("RGB")
S = 4 / 7  # source checker is 28px, game tile is 16px

def piece(box):
    """crop from source and scale by S (no stretch: same factor both axes)"""
    c = src.crop(box)
    w, h = c.size
    return c.resize((max(1, round(w * S)), max(1, round(h * S))), Image.Resampling.LANCZOS)

W, H, T = 320, 240, 16
img = Image.new("RGB", (W, H))

def htile(p, y, x0=0, x1=W):
    x = x0
    while x < x1:
        img.paste(p.crop((0, 0, min(p.width, x1 - x), p.height)), (x, y))
        x += p.width

# ---------------- floor: rows 4..10, 16px checker aligned to tile grid ----
LIGHT, DARK = (251, 227, 186), (237, 166, 81)
a = np.zeros((H, W, 3), np.uint8)
for ty in range(H // T):
    for tx in range(W // T):
        a[ty*T:(ty+1)*T, tx*T:(tx+1)*T] = LIGHT if (tx + ty) % 2 == 0 else DARK
img = Image.fromarray(a)

# ---------------- top wall: rows 0..3 (y 0..63) ----------------------------
trim  = piece((100, 0, 128, 13))    # dark top line + dashed trim
panel = piece((128, 42, 156, 72))   # one back-counter cabinet panel = 16px
htile(trim, 0)
# plain yellow wall (source wall is flat 253,211,95), darker just above panels
wy0, wy1 = trim.height, 64 - panel.height
img.paste(Image.new("RGB", (W, wy1 - wy0), (253, 211, 95)), (0, wy0))
img.paste(Image.new("RGB", (W, 2), (240, 190, 88)), (0, wy1 - 2))
htile(panel, wy1)

def cast_shadow(sprite, pos, dx=5, dy=-3):
    """darken wall/panels behind a sprite: its silhouette shifted right/up
    (dark core) plus a lighter outer band for a soft edge. Wall area only."""
    global img
    sil = (np.array(sprite.getchannel("A")) > 0) if sprite.mode == "RGBA"         else np.ones((sprite.height, sprite.width), bool)

    def place(ox, oy):
        m = np.zeros((H, W), bool)
        h, w = sil.shape
        x0, y0 = pos[0] + ox, pos[1] + oy
        ys, xs = np.nonzero(sil)
        X, Y = xs + x0, ys + y0
        ok = (X >= 0) & (X < W) & (Y >= 0) & (Y < 64)
        m[Y[ok], X[ok]] = True
        return m

    core = place(dx, dy)
    soft = place(dx + 2, dy - 1) & ~core
    a = np.array(img).astype(float)
    # warm (red-brown) shadow tint so it stays in the wall's hue family
    a[core] *= (0.72, 0.58, 0.55)
    a[soft] *= (0.86, 0.78, 0.76)
    img = Image.fromarray(a.clip(0, 255).astype(np.uint8))

# fridge (bottom on y=63, centred on tile 5) and stove (centred on tile 14)
fridge = piece((34, 0, 101, 98))
fpos = (5 * T + 8 - fridge.width // 2, 64 - fridge.height)
cast_shadow(fridge, fpos)
img.paste(fridge, fpos)
def masked(box, keep):
    """scale crop with an alpha mask (keep: HxW bool on source pixels)"""
    c = np.array(src.crop(box)).astype(np.uint8)
    d = Image.fromarray(np.dstack([c, keep.astype(np.uint8) * 255]), "RGBA")
    d = d.resize((round(d.width * S), round(d.height * S)), Image.Resampling.LANCZOS)
    m = np.array(d); m[..., 3] = np.where(m[..., 3] > 128, 255, 0)
    return Image.fromarray(m, "RGBA")

# stove: drop floor pixels showing between its feet
box = (177, 28, 231, 110)
c = np.array(src.crop(box)).astype(int)
floorish = (c[..., 0] > 200) & (c[..., 1] > 130)
floorish[:60] = False
stove = masked(box, ~floorish)
spos = (14 * T + 8 - stove.width // 2, 64 - stove.height)
cast_shadow(stove, spos)
img.paste(stove, spos, stove)

# ---------------- bottom counter: rows 11..14 (y 176..239) -----------------
wood  = piece((0, 256, 186, 280))   # counter top, donut excluded
lip   = piece((0, 280, 186, 286))   # bright front edge
cab   = piece((0, 286, 95, 312))    # one pair of cabinet doors
y = 176
wood_rows = 64 - lip.height - cab.height - 4
flip = False
while y < 176 + wood_rows:
    w = wood.transpose(Image.Transpose.FLIP_TOP_BOTTOM) if flip else wood
    h = min(w.height, 176 + wood_rows - y)
    htile(w.crop((0, 0, w.width, h)), y)
    y += h
    flip = not flip
htile(lip, y); y += lip.height
htile(cab, y); y += cab.height
kick = Image.new("RGB", (W, H - y), (96, 37, 34))  # dark kickboard
img.paste(kick, (0, y))

# ---------------- side counters: columns 0 and 19, rows 4..10 --------------
strip = wood.rotate(90, expand=True).crop((0, 0, 14, wood.width))
side = Image.new("RGB", (14, 112))
for yy in range(0, 112, strip.height):
    side.paste(strip, (0, yy))
edge = Image.new("RGB", (2, 112), (126, 48, 32))
img.paste(side, (0, 64)); img.paste(edge, (14, 64))
img.paste(side.transpose(Image.Transpose.FLIP_LEFT_RIGHT), (306, 64))
img.paste(edge, (304, 64))

# soft shadow cast onto floor by wall and side counters
a = np.array(img).astype(float)
for d, k in ((0, np.array((.80, .66, .55))), (1, np.array((.88, .78, .70))),
             (2, np.array((.95, .90, .86)))):  # warm tint, not grey
    a[64 + d, 16:304] *= k
    a[64:176, 16 + d] *= k
    a[64:176, 303 - d] *= k
img = Image.fromarray(a.clip(0, 255).astype(np.uint8))

# ---------------- donut/mat sprite: convex hull of its dark outline -------
from scipy.spatial import ConvexHull
from PIL import ImageDraw
box = (184, 234, 240, 280)
c = np.array(src.crop(box)).astype(int)
ys, xs = np.nonzero(c.sum(2) < 200)
pts = np.stack([xs, ys], 1)
hull = pts[ConvexHull(pts).vertices]
mimg = Image.new("L", (box[2] - box[0], box[3] - box[1]))
ImageDraw.Draw(mimg).polygon([tuple(map(int, p)) for p in hull], fill=255, outline=255)
d = masked(box, np.array(mimg) > 0)
img.paste(d, (17 * T - d.width // 2, 176 + 6), d)

img.save(OUT)
print(img.size)
