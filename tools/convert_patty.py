import os
from PIL import Image

# Assets live in ../assets relative to this script
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")

# Stove patty sprites, 16x16 each, stacked into one ROM.
# Address = {stove_state, row, col} = state * 256 + row * 16 + col (10 bits).
# Each slot is the stove-top background with the patty pasted on, so the
# hardware writes every pixel and needs no mask. Slot 0 (S_EMPTY) is just
# the background, so taking the patty off restores the stove art.
# Run convert_background.py first: this reads its kitchen_preview.png.
SIZE = 16
STOVE_X, STOVE_Y = 217, 31    # top-left of the 16x16 slot, centred on the front-left burner
                              # (the only lit burner); must match sprite_renderer.v
# The 10x8 held-item patties fit one burner (the 14px vga_patty_* covered all four)
SLOTS = [None, "vga_held_raw.png", "vga_held_cooked.png", "vga_held_burnt.png"]

kitchen = Image.open(os.path.join(ASSETS, "kitchen_preview.png")).convert("RGBA")
base = kitchen.crop((STOVE_X, STOVE_Y, STOVE_X + SIZE, STOVE_Y + SIZE))

colors = []

for name in SLOTS:
    slot = base.copy()
    if name is not None:
        patty = Image.open(os.path.join(ASSETS, name)).convert("RGBA")
        if patty.size != (SIZE, SIZE):
            raise ValueError(f"{name} must be {SIZE}x{SIZE}, got {patty.size}")
        slot.alpha_composite(patty)

    for y in range(SIZE):
        for x in range(SIZE):
            r, g, b, a = slot.getpixel((x, y))
            # 8-bit channels to 2 bits each, packed as RRGGBB
            colors.append(((r >> 6) << 4) | ((g >> 6) << 2) | (b >> 6))

with open(os.path.join(ASSETS, "patty_sprite.mif"), "w") as f:
    f.write("WIDTH=6;\n")
    f.write(f"DEPTH={len(colors)};\n")
    f.write("ADDRESS_RADIX=UNS;\n")
    f.write("DATA_RADIX=HEX;\n")
    f.write("CONTENT BEGIN\n")
    for address, value in enumerate(colors):
        f.write(f"{address} : {value:X};\n")
    f.write("END;\n")

print("Created patty_sprite.mif (4 slots x 16x16, background baked in)")
