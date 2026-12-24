#!/usr/bin/env python3
"""Seamless ground textures (grass, dirt, noise) for the 2.5D ground shader."""
import numpy as np, sys
from scipy.ndimage import gaussian_filter
from PIL import Image
out = sys.argv[1]
S = 512
rng = np.random.default_rng(12)

def noise(sig, shape=(S, S)):
    n = gaussian_filter(rng.standard_normal(shape), sig, mode="wrap")
    return (n - n.mean()) / (n.std() + 1e-6)

def blades(img, n, light, dark, ln):
    for _ in range(n):
        x, y = rng.integers(0, S, 2)
        c = light if rng.random() < 0.5 else dark
        a = rng.uniform(-0.5, 0.5)
        for t in range(ln):
            xx = int(x + a * t) % S; yy = int(y - t) % S
            img[yy, xx] = img[yy, xx] * 0.45 + np.array(c) * 0.55

def tex(base, v_low, v_mid, v_hi):
    low, mid, hi = noise(60), noise(7), noise(1.2)
    img = np.zeros((S, S, 3))
    for k in range(3):
        img[..., k] = base[k] * (1 + v_low * low * 0.5 + v_mid * mid * 0.5 + v_hi * hi * 0.5)
    return np.clip(img, 0, 1)

g = tex((0.30, 0.52, 0.20), 0.10, 0.09, 0.07)
blades(g, 9000, (0.45, 0.68, 0.28), (0.17, 0.36, 0.13), 5)
Image.fromarray((np.clip(g, 0, 1) * 255).astype(np.uint8)).save(out + "/grass.png")
d = tex((0.48, 0.38, 0.25), 0.12, 0.10, 0.10)
for _ in range(900):
    x, y = rng.integers(0, S, 2); r = rng.integers(1, 3)
    c = rng.uniform(0.35, 0.65)
    d[max(0,y-r):y+r, max(0,x-r):x+r] = (c, c * 0.92, c * 0.8)
Image.fromarray((np.clip(d, 0, 1) * 255).astype(np.uint8)).save(out + "/dirt.png")
n = np.stack([noise(30, (256, 256)), noise(10, (256, 256)), noise(3, (256, 256))], -1)
n = np.clip(n * 0.22 + 0.5, 0, 1)
Image.fromarray((n * 255).astype(np.uint8)).save(out + "/noise.png")
