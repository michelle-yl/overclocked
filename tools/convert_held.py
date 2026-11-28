import os
from PIL import Image

# Assets live in ../assets relative to this script
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")

# Held-item sprites drawn on top of the chef, 16x16 each, stacked into one ROM.
# Address = {held, row, col} = held * 256 + row * 16 + col (11 bits).
# Slot order follows the held codes in src/defs.vh. Empty hands and the
# unused codes 6-7 are all transparent, so they need no special case.
# In sprite_renderer the 16x16 item sits at offset (8, 15) inside the chef's 32x32 box.
SIZE = 16
SLOTS = [None,                      # 0 H_EMPTY
         "vga_held_bun.png",        # 1 H_BUN
         "vga_held_lettuce.png",    # 2 H_LETTUCE
         "vga_held_raw.png",        # 3 H_RAW
         "vga_held_cooked.png",     # 4 H_COOKED
         "vga_held_burnt.png",      # 5 H_BURNT
         None, None]                # 6-7 unused

colors = []
mask = []

for name in SLOTS:
    if name is None:
        sprite = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    else:
        sprite = Image.open(os.path.join(ASSETS, name)).convert("RGBA")
        if sprite.size != (SIZE, SIZE):
            raise ValueError(f"{name} must be {SIZE}x{SIZE}, got {sprite.size}")

    for y in range(SIZE):
        for x in range(SIZE):
            r, g, b, a = sprite.getpixel((x, y))

            # 1 means visible, 0 means transparent
            mask.append(1 if a >= 128 else 0)

            # 8-bit channels to 2 bits each, packed as RRGGBB
            colors.append(((r >> 6) << 4) | ((g >> 6) << 2) | (b >> 6))

def write_mif(filename, data, width):
    with open(filename, "w") as f:
        f.write(f"WIDTH={width};\n")
        f.write(f"DEPTH={len(data)};\n")
        f.write("ADDRESS_RADIX=UNS;\n")
        f.write("DATA_RADIX=HEX;\n")
        f.write("CONTENT BEGIN\n")
        for address, value in enumerate(data):
            f.write(f"{address} : {value:X};\n")
        f.write("END;\n")

write_mif(os.path.join(ASSETS, "held_sprite.mif"), colors, 6)
write_mif(os.path.join(ASSETS, "held_mask.mif"), mask, 1)

print("Created held_sprite.mif and held_mask.mif (8 slots x 16x16)")
