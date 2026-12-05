#!/usr/bin/env python3
"""Build player_frames.tres (SpriteFrames) from assets/player/*.png.

Run after adding/replacing frames:
    python3 tools/build_sprite_frames.py assets/player player/player_frames.tres
"""

import os
import sys

DIRECTIONS = ("down", "up", "left", "right")
ANIMATIONS = (
    ("idle", 2, 4.0, True),
    ("walk", 4, 8.0, True),
)


def main():
    src_dir = sys.argv[1] if len(sys.argv) > 1 else "assets/player"
    out_path = sys.argv[2] if len(sys.argv) > 2 else "player/player_frames.tres"
    res_dir = "res://" + src_dir.replace(os.sep, "/").strip("/")

    lines = []
    ext_ids = {}
    counter = 0
    animations = []

    def texture_id(name):
        nonlocal counter
        counter += 1
        key = "%d_%s" % (counter, "".join(c if c.isalnum() else "_" for c in name))
        ext_ids[name] = key
        return 'ExtResource("%s")' % key

    def frame_id(name):
        if name not in ext_ids:
            texture_id(name)
        return 'ExtResource("%s")' % ext_ids[name]

    header_placeholders = None
    for state, count, speed, loop in ANIMATIONS:
        for direction in DIRECTIONS:
            frames = []
            for i in range(count):
                name = "%s_%s_%d.png" % (state, direction, i)
                if not os.path.isfile(os.path.join(src_dir, name)):
                    raise SystemExit("Missing frame: %s" % os.path.join(src_dir, name))
                frames.append(name)
            body = ", ".join(
                '{"duration": 1.0, "texture": %s}' % frame_id(n) for n in frames
            )
            animations.append(
                '{\n"frames": [%s],\n"loop": %s,\n"name": &"%s_%s",\n"speed": %.1f\n}'
                % (body, "true" if loop else "false", state, direction, speed)
            )

    ext_lines = [
        '[ext_resource type="Texture2D" path="%s/%s" id="%s"]' % (res_dir, name, eid)
        for name, eid in ext_ids.items()
    ]

    header = '[gd_resource type="SpriteFrames" load_steps=%d format=3]\n' % (len(ext_ids) + 1)
    out = header + "\n" + "\n".join(ext_lines) + "\n\n[resource]\nanimations = ["
    out += ",\n".join(animations)
    out += "]\n"

    os.makedirs(os.path.dirname(out_path) or ".", exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(out)
    print("Wrote %s (%d animations, %d textures)" % (out_path, len(animations), len(ext_ids)))


if __name__ == "__main__":
    main()
