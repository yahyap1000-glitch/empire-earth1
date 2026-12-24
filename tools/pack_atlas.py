#!/usr/bin/env python3
"""Packs the rendered 3D frames (units + props) into one atlas per quality tier.
usage: pack_atlas.py ARTWORK_DIR OUT_DIR     (ARTWORK_DIR has frames/ and props/, rendered with ss=3)"""
import sys, os, json, math
import numpy as np
from PIL import Image, ImageFilter

ART, OUT = sys.argv[1], sys.argv[2]
SS = 3
PPM0 = 30.0
COS45 = math.cos(math.radians(45)); SIN45 = math.sin(math.radians(45))
TIERS = {"high": 1.0, "balanced": 2.0 / 3.0, "performance": 0.5}
MAXW = 4096
OUTLINE = (26, 20, 16)

UNIT_FRAME = {0: (3.2, 1.05), 1: (3.2, 1.05), 2: (4.4, 1.25)}
PROPS = {  # name: (ortho, hc, outline)
    "pine_0": (9.0, 3.6, 1), "pine_1": (9.0, 3.6, 1), "oak_0": (8.0, 3.2, 1), "oak_1": (8.0, 3.2, 1), "oak_2": (8.0, 3.2, 1),
    "bush_0": (3.4, 0.5, 1), "bush_1": (3.4, 0.5, 1), "rock_0": (5.0, 0.9, 1), "rock_1": (5.0, 0.9, 1), "rock_2": (5.0, 0.9, 1),
    "wall_h": (6.0, 1.1, 1), "wall_v": (6.0, 1.1, 1), "tower": (7.0, 2.6, 1),
    "tuft_0": (1.4, 0.2, 0), "tuft_1": (1.4, 0.2, 0), "tuft_2": (1.4, 0.2, 0),
    "flower_0": (1.4, 0.2, 0), "flower_1": (1.4, 0.2, 0), "stump": (2.0, 0.4, 1),
}
WALL_TOP = 2.35


def downscale(im, f):
    w, h = im.size
    nw, nh = max(1, round(w * f)), max(1, round(h * f))
    p = im.convert("RGBa").resize((nw, nh), Image.LANCZOS if f < 0.9 else Image.BICUBIC)
    return p.convert("RGBA")


def outline(im):
    a = np.array(im)
    al = a[..., 3] > 40
    pad = np.pad(al, 1)
    dil = np.zeros_like(al)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx == 0 and dy == 0: continue
            dil |= pad[1 + dy:1 + dy + al.shape[0], 1 + dx:1 + dx + al.shape[1]]
    edge = dil & ~al & (a[..., 3] < 255)
    # keep semi-transparent pixels, but darken them; add outline on empty neighbours
    out = a.copy()
    soft = (a[..., 3] > 0) & (a[..., 3] <= 40)
    out[edge | soft] = (*OUTLINE, 235)
    # darken the silhouette rim slightly (anti-aliased pixels)
    rim = al & (a[..., 3] < 230)
    out[rim, :3] = (out[rim, :3] * 0.7).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def trim(im, ax, ay):
    bb = im.getchannel("A").point(lambda v: 255 if v > 3 else 0).getbbox()
    if bb is None:
        return Image.new("RGBA", (1, 1)), 0, 0
    pad = 1
    l, t, r, b = max(0, bb[0] - pad), max(0, bb[1] - pad), min(im.width, bb[2] + pad), min(im.height, bb[3] + pad)
    return im.crop((l, t, r, b)), ax - l, ay - t


def process(path, ortho, hc, f, ol, name):
    im = Image.open(path).convert("RGBA")
    H = im.height
    ax = im.width / 2.0
    ay = H / 2.0 + hc * COS45 * H / ortho
    ppm_src = H / ortho
    if name == "wall_h":
        half = 1.0 * ppm_src
        im = im.crop((round(ax - half), 0, round(ax + half), H)); ax = half
    elif name == "wall_v":
        top = ay - (1.0 * SIN45 + WALL_TOP * COS45) * ppm_src
        hgt = 2.0 * SIN45 * ppm_src
        im = im.crop((0, round(top), im.width, round(top + hgt)))
        ay = (WALL_TOP * COS45 + SIN45) * ppm_src
    sm = downscale(im, f / SS)
    k = sm.width / im.width
    ax *= k; ay *= k
    if ol:
        sm = outline(sm)
    return trim(sm, ax, ay)


def shelf_pack(items, maxw):
    items = sorted(items, key=lambda it: -it[1].height)
    x = y = rowh = 0
    pos = {}
    for name, im, ax, ay in items:
        w, h = im.size
        w += 1; h += 1
        if x + w > maxw:
            x = 0; y += rowh; rowh = 0
        pos[name] = (x, y)
        x += w; rowh = max(rowh, h)
    return pos, y + rowh


def main():
    os.makedirs(OUT, exist_ok=True)
    for tier, f in TIERS.items():
        items = []
        for civ in range(3):
            for ut in range(3):
                o, hc = UNIT_FRAME[ut]
                for d in range(8):
                    for fr in range(14):
                        n = f"u_{civ}_{ut}_{d}_{fr}"
                        im, ax, ay = process(f"{ART}/frames/{n}.png", o, hc, f, 1, "unit")
                        items.append((n, im, ax, ay))
        for n, (o, hc, ol) in PROPS.items():
            im, ax, ay = process(f"{ART}/props/{n}.png", o, hc, f, ol, n)
            items.append((n, im, ax, ay))
        pos, hh = shelf_pack(items, MAXW)
        H = 1
        while H < hh: H *= 2
        W = MAXW
        # shrink width if possible
        maxx = max(pos[n][0] + im.width + 1 for n, im, _, _ in items)
        W2 = 1
        while W2 < maxx: W2 *= 2
        W = min(W, W2)
        atlas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        meta = {}
        for n, im, ax, ay in items:
            x, y = pos[n]
            atlas.paste(im, (x, y))
            meta[n] = [x, y, im.width, im.height, round(ax, 2), round(ay, 2)]
        # bleed colour into transparent pixels (avoids dark fringes with linear/mip filtering)
        a = np.array(atlas)
        atlas.save(f"{OUT}/atlas_{tier}.png", optimize=True)
        json.dump({"ppm": PPM0 * f, "w": W, "h": H, "s": meta}, open(f"{OUT}/atlas_{tier}.json", "w"), separators=(",", ":"))
        print(tier, W, H, len(items), os.path.getsize(f"{OUT}/atlas_{tier}.png") // 1024, "KB")


main()
