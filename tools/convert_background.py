
import os
from PIL import Image

# Assets live in ../assets relative to this script
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")

img = Image.open(os.path.join(ASSETS, "kitchen.png")).convert("RGB")
img = img.resize((320, 240), Image.Resampling.NEAREST)

# ---------------- Station tiles ----------------
# Each station is a 16x16 vga_*.png pasted on its tile. Tile (tx, ty) covers
# pixels x = 16*tx .. 16*tx+15, y = 16*ty .. 16*ty+15.
# Must match the chef tiles in src/stations.v (chef stands one tile below
# the crates, beside the island, above the trash).
# Transparent pixels (plate corners) let the art underneath show through.
# The stove has no tile: its patty is drawn live by the hardware.

TILE = 16

COUNTER = (170, 85, 0)     # 100100 brown: plain island counter (not a station)

# Island counter, row 8, x 6..13 (chef can't walk here, see chef_mvmt.v floor)
for tx in range(6, 14):
    for y in range(8 * TILE, 9 * TILE):
        for x in range(tx * TILE, (tx + 1) * TILE):
            img.putpixel((x, y), COUNTER)

# Island wood texture, matching the side counters (columns 0 and 19):
# their 14px-wide vertical wood strip, turned on its side and repeated
# along the island, with the same 2px dark edge underneath (floor side)
# and a 1px dark edge on each end.
IX0, IX1, IY0 = 6 * TILE, 14 * TILE, 8 * TILE      # x 96..223, y 128..143
side = img.crop((0, 4 * TILE, 14, 11 * TILE))       # left counter, 14x112
wood = side.transpose(Image.Transpose.ROTATE_270)   # 112x14, grain runs along x
EDGE = img.getpixel((14, 5 * TILE))                 # side counter's edge colour
for x in range(IX0, IX1):
    for y in range(14):
        img.putpixel((x, IY0 + y), wood.getpixel(((x - IX0) % wood.width, y)))
    img.putpixel((x, IY0 + 14), EDGE)
    img.putpixel((x, IY0 + 15), EDGE)
for y in range(IY0, IY0 + TILE):
    img.putpixel((IX0, y), EDGE)
    img.putpixel((IX1 - 1, y), EDGE)

def tile(name, tx, ty):
    # Bottom-aligned on tile (tx, ty): a 16x32 image also covers the tile above
    t = Image.open(os.path.join(ASSETS, name)).convert("RGBA")
    img.paste(t, (tx * TILE, (ty + 1) * TILE - t.height), t)

tile("vga_crate_bun.png",     2, 4)    # chef stands at (2,5)
tile("vga_crate_lettuce.png", 4, 4)    # chef stands at (4,5)
tile("vga_crate_meat.png",    6, 4)    # chef stands at (6,5)
tile("vga_plate.png",        10, 8)    # chef stands at (10,7) or (10,9)
tile("vga_trash.png",         3, 11)   # chef stands at (3,10)

# ---------------- 6-bit colour reduction ----------------
# 6-bit colour = 64 colours (each channel 0/85/170/255). Pick, per pixel,
# the palette colour closest in CIELAB (perceptual) space instead of
# rounding each channel on its own: keeps hues (yellow wall stays yellow,
# shadows stay warm) and avoids the harsh look of the old >> 6 truncation.
# Station colours above are already palette colours, so they map to
# themselves.
import numpy as np

def to_lab(rgb):
    c = np.asarray(rgb, float) / 255
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193],
                        [0.3576, 0.7152, 0.1192],
                        [0.1805, 0.0722, 0.9505]])
    xyz /= [0.95047, 1.0, 1.08883]
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16,
                     500 * (f[..., 0] - f[..., 1]),
                     200 * (f[..., 1] - f[..., 2])], -1)

LEVELS = np.array([(i >> 4 & 3, i >> 2 & 3, i & 3) for i in range(64)])
PAL_LAB = to_lab(LEVELS * 85)
pix_lab = to_lab(np.array(img))                               # 240x320x3
dist = ((pix_lab[:, :, None, :] - PAL_LAB[None, None]) ** 2).sum(-1)
INDEX = dist.argmin(-1)                                       # 6-bit code

def reduce(x, y):
    return tuple(LEVELS[INDEX[y, x]])

with open(os.path.join(ASSETS, "kitchen_background.mif"), "w") as f:
    f.write("WIDTH=6;\n")
    f.write("DEPTH=76800;\n")
    f.write("ADDRESS_RADIX=UNS;\n")
    f.write("DATA_RADIX=HEX;\n")
    f.write("CONTENT BEGIN\n")

    for y in range(240):
        for x in range(320):
            r, g, b = reduce(x, y)

            colour = (r << 4) | (g << 2) | b
            address = y * 320 + x

            f.write(f"{address} : {colour:02X};\n")

    f.write("END;\n")
preview = Image.new("RGB", (320, 240))

for y in range(240):
    for x in range(320):
        r, g, b = (c * 85 for c in reduce(x, y))

        preview.putpixel((x, y), (r, g, b))

preview.save(os.path.join(ASSETS, "kitchen_preview.png"))