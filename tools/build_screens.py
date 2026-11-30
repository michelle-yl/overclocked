"""
Draws the game-over screens (layout from assets/drawnbgs.jpg, colours from
assets/color scheme.png, no text outlines per assets/edited meltdown.png).

The title screen is no longer generated: assets/screen_start.png is
hand-edited in the pixel editor and is the source for it.

    python tools/build_screens.py

Writes assets/screen_timeup.png, screen_meltdown.png:
320x240, every pixel one of the 64 VGA colours, so they open unchanged in
tools/pixel_editor.html (Open PNG...). Edit them there, then run
tools/convert_screens.py to make the MIFs.

WARNING: running this again overwrites the PNGs, including any edits made
in the pixel editor. After the first run, edit the PNGs and only rerun
convert_screens.py.

Colours: cream background, amber GAME OVER! with a thin dark outline,
dark-brown (010000) reason and score with no outline. All text is the blocky 5x7 font below.
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ASSETS = os.path.join(ROOT, "assets")
W, H = 320, 240


def c6(r, g, b):
    """2-bit levels (0..3) -> 8-bit RGB, i.e. one of the 64 VGA colours"""
    return (r * 85, g * 85, b * 85)


CREAM = c6(3, 3, 2)      # background (floor tiles)
AMBER = c6(3, 2, 0)      # titles (bun)
WOOD  = c6(2, 1, 0)      # reason and score text (counters)
DARK  = c6(1, 0, 0)      # GAME OVER! outline, reason and score text (010000)


# ------------------------------------------------------------------ 5x7 font
FONT = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10011", "10001", "10001", "01110"],  # from the G in edited meltdown.png
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "J": ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "10101", "01010"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
    "3": ["11111", "00010", "00100", "00010", "00001", "10001", "01110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    "!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    ":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
    "'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
    "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    "_": ["00000", "00000", "00000", "00000", "00000", "00000", "11111"],
    " ": ["00000"] * 7,
}


def advance(scale, weight, gap):
    """screen pixels from one character's left edge to the next"""
    return 5 * scale + weight + gap


def text_mask(s, scale=1, weight=0, gap=2):
    """weight: extra screen pixels added to every stroke (right and down)
    after scaling, so letters get thicker but the gaps inside M, W, G...
    stay open as long as weight < scale.
    gap: screen pixels of space between neighbouring characters."""
    gh = 7 * scale + weight
    adv = advance(scale, weight, gap)
    out = np.zeros((gh, adv * len(s) - gap), bool)
    for i, ch in enumerate(s):
        g = np.array([[c == "1" for c in row] for row in FONT[ch]])
        g = np.kron(g, np.ones((scale, scale), bool))
        x = i * adv
        for dy in range(weight + 1):
            for dx in range(weight + 1):
                out[dy:dy + 7 * scale, x + dx:x + dx + 5 * scale] |= g
    return out


def outline(mask, r=1):
    """mask grown by r pixels in all 8 directions, padded so it fits"""
    h, w = mask.shape
    big = np.zeros((h + 2 * r, w + 2 * r), bool)
    for dy in range(2 * r + 1):
        for dx in range(2 * r + 1):
            big[dy:dy + h, dx:dx + w] |= mask
    return big


def stamp(img, mask, xy, colour, edge=None, r=1):
    """paint mask at xy (top-left of the unoutlined mask); optional outline"""
    a = np.array(img)
    x, y = xy
    layers = []
    if edge is not None:
        layers.append((outline(mask, r), x - r, y - r, edge))
    layers.append((mask, x, y, colour))
    for m, ox, oy, col in layers:
        ys, xs = np.nonzero(m)
        ys, xs = ys + oy, xs + ox
        ok = (ys >= 0) & (ys < H) & (xs >= 0) & (xs < W)
        a[ys[ok], xs[ok]] = col
    img.paste(Image.fromarray(a))


def text(img, s, cx, y, colour=WOOD, scale=1, weight=0, gap=2, edge=None, r=1):
    """centred on cx; returns the text's left and right x"""
    m = text_mask(s, scale, weight, gap)
    x = cx - m.shape[1] // 2
    stamp(img, m, (x, y), colour, edge, r)
    return x, x + m.shape[1]


# ------------------------------------------------------------------ screens
def end_screen(reason):
    img = Image.new("RGB", (W, H), CREAM)
    # same size as OVERCLOCKED! on screen_start.png: scale 4, weight 1,
    # 4 px gap, 1 px dark outline -> 2 px clear between letter outlines.
    # The brown text below has no outline.
    text(img, "GAME OVER!", 160, 24, AMBER, 4, weight=1, gap=4, edge=DARK, r=1)
    text(img, reason, 160, 100, DARK, 3, weight=1, gap=4)
    sc, wt, gp = 3, 1, 4
    x0, _ = text(img, "SCORE:___", 160, 148, DARK, sc, weight=wt, gap=gp)
    # the three "_" are the digit slots, same size as the text
    adv = advance(sc, wt, gp)
    slots = [x0 + (6 + i) * adv for i in range(3)]
    text(img, "PRESS KEY0 TO PLAY AGAIN", 160, 222, AMBER)
    return img, slots, (5 * sc + wt, 7 * sc + wt)


def check_palette(img, name):
    a = np.array(img).reshape(-1, 3)
    bad = np.unique(a[(a % 85).any(1)], axis=0)
    assert not len(bad), f"{name}: non-VGA colours {bad[:5]}"


if __name__ == "__main__":
    tu, xs, (sw, sh) = end_screen("TIME'S UP!")
    md, _, _ = end_screen("MELTDOWN!")
    for img, n in [(tu, "screen_timeup"), (md, "screen_meltdown")]:
        check_palette(img, n)
        img.save(os.path.join(ASSETS, n + ".png"))
        print("wrote assets/" + n + ".png")
    print(f"score digit slots (game-over screens): x = {xs}  y = 148..{148 + sh - 1}, {sw}x{sh} each")
