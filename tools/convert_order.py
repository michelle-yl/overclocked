import os
from PIL import Image

# Assets live in ../assets relative to this script
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")

# Order icons for src/order_display.v, 16x16 each, stacked into one ROM.
# Address = {not_needed, ingredient, row, col} (11 bits):
#   not_needed = 0: icon (ingredient is in the order)
#   not_needed = 1: plain wall, no icon (ingredient is not in the order)
#   ingredient 0 = bun, 1 = meat, 2 = lettuce, 3 = unused (wall only)
# Icons come from assets/order_icons.png (hand-edited, 64x16 or taller):
# box i is the 16x16 square at x = 16*i, y = 0, drawn on the teal wall.
# Its wall-coloured pixels are treated as see-through.
# Each slot is the wall background with the icon pasted on, so the hardware
# writes every pixel and needs no mask.
# Run convert_background.py first: this reads its kitchen_preview.png.
SIZE = 16
ORDER_Y = 10                      # must match order_display.v
ORDER_X = [128, 152, 176, 200]    # box x for each ingredient, 24px apart
ICON_SHEET = "order_icons.png"
WALL = (85, 170, 170)            # wall colour in the sheet = transparent
ICON_COUNT = 3                   # bun, meat, lettuce; box 3 is unused

kitchen = Image.open(os.path.join(ASSETS, "kitchen_preview.png")).convert("RGBA")


sheet = Image.open(os.path.join(ASSETS, ICON_SHEET)).convert("RGBA")


def icon_art(i):
    """Box i from the icon sheet, with wall pixels made see-through."""
    icon = sheet.crop((i * SIZE, 0, (i + 1) * SIZE, SIZE))
    for y in range(SIZE):
        for x in range(SIZE):
            if icon.getpixel((x, y))[:3] == WALL:
                icon.putpixel((x, y), (0, 0, 0, 0))
    return icon


colors = []
preview = Image.new("RGB", (4 * SIZE, 2 * SIZE))

for not_needed in (0, 1):
    for i in range(4):
        slot = kitchen.crop((ORDER_X[i], ORDER_Y, ORDER_X[i] + SIZE, ORDER_Y + SIZE))
        if i < ICON_COUNT and not not_needed:
            slot.alpha_composite(icon_art(i))

        preview.paste(slot.convert("RGB"), (i * SIZE, not_needed * SIZE))
        for y in range(SIZE):
            for x in range(SIZE):
                r, g, b, a = slot.getpixel((x, y))
                # 8-bit channels to 2 bits each, packed as RRGGBB
                colors.append(((r >> 6) << 4) | ((g >> 6) << 2) | (b >> 6))

with open(os.path.join(ASSETS, "order_sprite.mif"), "w") as f:
    f.write("WIDTH=6;\n")
    f.write(f"DEPTH={len(colors)};\n")
    f.write("ADDRESS_RADIX=UNS;\n")
    f.write("DATA_RADIX=HEX;\n")
    f.write("CONTENT BEGIN\n")
    for address, value in enumerate(colors):
        f.write(f"{address} : {value:X};\n")
    f.write("END;\n")

preview.save(os.path.join(ASSETS, "order_preview.png"))
print("Created order_sprite.mif (icons + empty wall slots, 16x16 each)")
