#!/usr/bin/env python3
"""Generate placeholder top-down character sprites (32x32 RGBA PNG).

These are only placeholders so the Player scene runs out of the box.
Replace the PNGs with your own art, keeping the file names, or point the
SpriteFrames resource at your own frames.

Usage:
    python3 tools/generate_placeholder_sprites.py

No third-party dependencies: PNGs are written by hand with zlib/struct.
"""

import os
import struct
import zlib

SIZE = 32
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "player")

OUTLINE = (36, 30, 28, 255)
SKIN = (246, 206, 163, 255)
SKIN_SHADE = (216, 172, 130, 255)
HAIR = (104, 68, 46, 255)
HAIR_LIGHT = (138, 94, 62, 255)
TUNIC = (66, 118, 208, 255)
TUNIC_DARK = (44, 82, 152, 255)
BOOTS = (92, 66, 44, 255)
EYE = (30, 26, 24, 255)
SHADOW = (0, 0, 0, 70)

DIRECTIONS = ("down", "up", "left", "right")
FACING = "down"          # the source orientation we draw, others are mirrored/derived
WALK_FRAMES = 4
IDLE_FRAMES = 2


def new_image():
    return [[[0, 0, 0, 0] for _ in range(SIZE)] for _ in range(SIZE)]


def blend(dst, color):
    a = color[3] / 255.0
    dst[0] = int(color[0] * a + dst[0] * (1 - a))
    dst[1] = int(color[1] * a + dst[1] * (1 - a))
    dst[2] = int(color[2] * a + dst[2] * (1 - a))
    dst[3] = max(dst[3], color[3])


def put(img, x, y, color):
    if 0 <= x < SIZE and 0 <= y < SIZE:
        blend(img[y][x], color)


def rect(img, x0, y0, x1, y1, color):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            put(img, x, y, color)


def ellipse(img, cx, cy, rx, ry, color):
    for y in range(int(cy - ry), int(cy + ry) + 1):
        for x in range(int(cx - rx), int(cx + rx) + 1):
            dx = (x - cx) / max(rx, 0.001)
            dy = (y - cy) / max(ry, 0.001)
            if dx * dx + dy * dy <= 1.0:
                put(img, x, y, color)


def circle(img, cx, cy, r, color):
    ellipse(img, cx, cy, r, r, color)


def mirror_h(img):
    return [list(reversed(row)) for row in img]


def draw_character(facing, step, bob):
    """step: None for idle, 0..3 for walk cycle."""
    img = new_image()
    oy = bob

    # Shadow on the ground (does not bob).
    shadow_rx = 8 if step in (1, 3) else 7
    ellipse(img, 16, 29, shadow_rx, 2, SHADOW)

    # --- Legs / boots ---
    left_lift = 2 if step == 1 else 0
    right_lift = 2 if step == 3 else 0
    # outline
    rect(img, 10, 22 + oy, 14, 28 - left_lift + oy, OUTLINE)
    rect(img, 17, 22 + oy, 21, 28 - right_lift + oy, OUTLINE)
    # trousers / boots
    rect(img, 11, 22 + oy, 13, 25 - left_lift + oy, TUNIC_DARK)
    rect(img, 18, 22 + oy, 20, 25 - right_lift + oy, TUNIC_DARK)
    rect(img, 11, 25 - left_lift + oy, 13, 28 - left_lift + oy, BOOTS)
    rect(img, 18, 25 - right_lift + oy, 20, 28 - right_lift + oy, BOOTS)

    # --- Arms behind the body for the "up" view ---
    arm_swap = 1 if step == 1 else (-1 if step == 3 else 0)
    if facing == "up":
        rect(img, 7, 14 + oy - arm_swap, 9, 21 + oy - arm_swap, OUTLINE)
        rect(img, 22, 14 + oy + arm_swap, 24, 21 + oy + arm_swap, OUTLINE)
        rect(img, 8, 15 + oy - arm_swap, 9, 21 + oy - arm_swap, TUNIC_DARK)
        rect(img, 22, 15 + oy + arm_swap, 23, 21 + oy + arm_swap, TUNIC_DARK)

    # --- Body ---
    rect(img, 9, 13 + oy, 22, 24 + oy, OUTLINE)
    rect(img, 10, 14 + oy, 21, 23 + oy, TUNIC)
    rect(img, 10, 22 + oy, 21, 23 + oy, TUNIC_DARK)  # belt
    # shoulders
    rect(img, 10, 14 + oy, 11, 15 + oy, TUNIC_DARK)
    rect(img, 20, 14 + oy, 21, 15 + oy, TUNIC_DARK)

    if facing != "up":
        # --- Arms (front) ---
        rect(img, 7, 14 + oy + arm_swap, 9, 21 + oy + arm_swap, OUTLINE)
        rect(img, 22, 14 + oy - arm_swap, 24, 21 + oy - arm_swap, OUTLINE)
        rect(img, 8, 15 + oy + arm_swap, 9, 21 + oy + arm_swap, TUNIC)
        rect(img, 22, 15 + oy - arm_swap, 23, 21 + oy - arm_swap, TUNIC)
        # hands
        rect(img, 8, 21 + oy + arm_swap, 9, 22 + oy + arm_swap, SKIN)
        rect(img, 22, 21 + oy - arm_swap, 23, 22 + oy - arm_swap, SKIN)

    # --- Head ---
    circle(img, 16, 9 + oy, 7, OUTLINE)
    circle(img, 16, 9 + oy, 6, SKIN)

    if facing == "down":
        # Hair fringe + sideburns.
        rect(img, 10, 3 + oy, 22, 6 + oy, HAIR)
        rect(img, 10, 3 + oy, 12, 8 + oy, HAIR)
        rect(img, 20, 3 + oy, 22, 8 + oy, HAIR)
        rect(img, 14, 4 + oy, 18, 5 + oy, HAIR_LIGHT)
        # Eyes.
        rect(img, 12, 9 + oy, 13, 11 + oy, EYE)
        rect(img, 18, 9 + oy, 19, 11 + oy, EYE)
        # Mouth.
        rect(img, 15, 13 + oy, 16, 13 + oy, SKIN_SHADE)
    elif facing == "up":
        circle(img, 16, 9 + oy, 6, HAIR)
        rect(img, 13, 5 + oy, 19, 7 + oy, HAIR_LIGHT)
        rect(img, 14, 14 + oy, 18, 15 + oy, SKIN_SHADE)  # neck
    else:  # left / right
        # Hair covers the back of the head.
        rect(img, 10, 3 + oy, 22, 6 + oy, HAIR)
        rect(img, 10, 3 + oy, 16, 11 + oy, HAIR)
        rect(img, 12, 4 + oy, 16, 5 + oy, HAIR_LIGHT)
        # Ear + eye on the visible side.
        rect(img, 11, 10 + oy, 11, 11 + oy, SKIN_SHADE)
        rect(img, 18, 9 + oy, 19, 11 + oy, EYE)
        rect(img, 20, 9 + oy, 21, 9 + oy, SKIN_SHADE)  # nose
        rect(img, 18, 13 + oy, 19, 13 + oy, SKIN_SHADE)  # mouth

    if facing == "left":
        img = mirror_h(img)
    return img


def write_png(path, img):
    height = len(img)
    width = len(img[0])
    raw = b"".join(b"\x00" + bytes(v for px in row for v in px) for row in img)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    payload = b"\x89PNG\r\n\x1a\n"
    payload += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    payload += chunk(b"IDAT", zlib.compress(raw, 9))
    payload += chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(payload)


def scale(img, factor):
    out = []
    for row in img:
        expanded = []
        for px in row:
            expanded.extend([list(px) for _ in range(factor)])
        for _ in range(factor):
            out.append([list(px) for px in expanded])
    return out


def main():
    os.makedirs(OUT_DIR, exist_ok=True)

    for facing in DIRECTIONS:
        for i in range(IDLE_FRAMES):
            img = draw_character(facing, None, 1 if i == 1 else 0)
            write_png(os.path.join(OUT_DIR, f"idle_{facing}_{i}.png"), img)
        for i in range(WALK_FRAMES):
            bob = 0 if i in (0, 2) else 1
            img = draw_character(facing, i, bob)
            write_png(os.path.join(OUT_DIR, f"walk_{facing}_{i}.png"), img)

    # Optional preview sheet: all walk frames in a row, 4x upscaled.
    preview = new_image()
    cell = SIZE + 2
    sheet_w = cell * WALK_FRAMES * len(DIRECTIONS)
    frames = []
    for facing in DIRECTIONS:
        for i in range(WALK_FRAMES):
            frames.append(draw_character(facing, i, 0 if i in (0, 2) else 1))
    sheet = [[[0, 0, 0, 255] for _ in range(sheet_w)] for _ in range(SIZE)]
    for index, frame in enumerate(frames):
        x0 = index * cell
        for y in range(SIZE):
            for x in range(SIZE):
                sheet[y][x0 + x] = frame[y][x]
    write_png("/tmp/player_sprite_preview.png", scale(sheet, 4))
    print(f"Wrote {len(DIRECTIONS) * (IDLE_FRAMES + WALK_FRAMES)} sprites to {OUT_DIR}")


if __name__ == "__main__":
    main()
