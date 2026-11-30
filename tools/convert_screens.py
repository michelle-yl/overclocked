"""
Converts the full-screen PNGs to MIFs (same format as kitchen_background.mif).

    python tools/convert_screens.py

assets/screen_start.png    -> assets/screen_start.mif   (title screen)
assets/screen_timeup.png   -> assets/screen_timeup.mif
assets/screen_meltdown.png -> assets/screen_meltdown.mif

Each MIF: WIDTH=6 (RRGGBB), DEPTH=76800, address = y*320 + x.

Also writes assets/score_digits.mif for src/screen_renderer.v: digits 0-9
in the same blocky font and size as "SCORE:" on the end screens (5x7 font,
scale 3, weight 1 -> 16x22). WIDTH=1, DEPTH=5120,
address = {digit[3:0], row[4:0], col[3:0]} = digit*512 + row*16 + col
(rows 22-31 are padding, always 0).
The PNGs are edited in tools/pixel_editor.html, which only uses the 64 VGA
colours; any other colour (e.g. from another paint program) snaps to the
nearest level per channel.
"""
import os
import sys
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_screens import text_mask   # same font as the screens; no side effects

ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")

for name in ["screen_start", "screen_timeup", "screen_meltdown"]:
    img = Image.open(os.path.join(ASSETS, name + ".png")).convert("RGB")
    assert img.size == (320, 240), f"{name}.png is {img.size}, expected 320x240"
    lv = (np.array(img).astype(int) + 42) // 85          # 0..3 per channel
    code = (lv[..., 0] << 4) | (lv[..., 1] << 2) | lv[..., 2]

    with open(os.path.join(ASSETS, name + ".mif"), "w") as f:
        f.write("WIDTH=6;\nDEPTH=76800;\nADDRESS_RADIX=UNS;\nDATA_RADIX=HEX;\nCONTENT BEGIN\n")
        for addr, c in enumerate(code.ravel()):
            f.write(f"{addr} : {c:02X};\n")
        f.write("END;\n")
    print(f"wrote assets/{name}.mif")

# ---------------- score digits ----------------
DIG_W, DIG_H = 16, 22
bits = np.zeros((10, 32, 16), np.uint8)
for d in range(10):
    m = text_mask(str(d), scale=3, weight=1)
    assert m.shape == (DIG_H, DIG_W), m.shape     # must match screen_renderer.v
    bits[d, :DIG_H, :DIG_W] = m
with open(os.path.join(ASSETS, "score_digits.mif"), "w") as f:
    f.write("WIDTH=1;\nDEPTH=5120;\nADDRESS_RADIX=UNS;\nDATA_RADIX=BIN;\nCONTENT BEGIN\n")
    for addr, b in enumerate(bits.ravel()):
        f.write(f"{addr} : {b};\n")
    f.write("END;\n")
print("wrote assets/score_digits.mif")
