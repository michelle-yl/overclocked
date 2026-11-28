import os
from PIL import Image

# Assets live in ../assets relative to this script
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")

# Plate sprites, 16x16 each, stacked into one ROM.
# Address = {plate, row, col} = plate * 256 + row * 16 + col (11 bits).
# plate is {lettuce, meat, bun} from interactions.v, so the number in each
# file name is its slot: 1 = bun, 2 = meat, 4 = lettuce, 7 = full burger.
# Each slot is the counter background with the plate pasted on, so the
# hardware writes every pixel and needs no mask. Slot 0 is the empty plate,
# the same picture convert_background.py bakes into the kitchen.
# Run convert_background.py first: this reads its kitchen_preview.png.
SIZE = 16
PLATE_X, PLATE_Y = 160, 128    # top-left of plate tile (10, 8) on screen
SLOTS = ["vga_plate.png",                  # 0 empty
         "vga_plate_1_bun.png",            # 1 bun
         "vga_plate_2_meat.png",           # 2 meat
         "vga_plate_3_bun_meat.png",       # 3 bun + meat
         "vga_plate_4_lettuce.png",        # 4 lettuce
         "vga_plate_5_bun_lettuce.png",    # 5 bun + lettuce
         "vga_plate_6_meat_lettuce.png",   # 6 meat + lettuce
         "vga_plate_7_full.png"]           # 7 bun + meat + lettuce

kitchen = Image.open(os.path.join(ASSETS, "kitchen_preview.png")).convert("RGBA")
base = kitchen.crop((PLATE_X, PLATE_Y, PLATE_X + SIZE, PLATE_Y + SIZE))

colors = []

for name in SLOTS:
    slot = base.copy()
    plate = Image.open(os.path.join(ASSETS, name)).convert("RGBA")
    if plate.size != (SIZE, SIZE):
        raise ValueError(f"{name} must be {SIZE}x{SIZE}, got {plate.size}")
    slot.alpha_composite(plate)

    for y in range(SIZE):
        for x in range(SIZE):
            r, g, b, a = slot.getpixel((x, y))
            # 8-bit channels to 2 bits each, packed as RRGGBB
            colors.append(((r >> 6) << 4) | ((g >> 6) << 2) | (b >> 6))

with open(os.path.join(ASSETS, "plate_sprite.mif"), "w") as f:
    f.write("WIDTH=6;\n")
    f.write(f"DEPTH={len(colors)};\n")
    f.write("ADDRESS_RADIX=UNS;\n")
    f.write("DATA_RADIX=HEX;\n")
    f.write("CONTENT BEGIN\n")
    for address, value in enumerate(colors):
        f.write(f"{address} : {value:X};\n")
    f.write("END;\n")

print("Created plate_sprite.mif (8 slots x 16x16, background baked in)")
