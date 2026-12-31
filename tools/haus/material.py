#!/usr/bin/env python3
"""Baut die Material-Bögen aus Foto-Texturen von Poly Haven (CC0).

  tools/haus/material.py <Ordner mit den *_diff/_arm/_nor_gl.jpg> <Ziel>

Je Bogen 4 x 5 Felder. farbe: Abweichung von der mittleren Farbe (0.5 = gleich),
Alpha = Rauheit. relief: Normale (xy) und Umgebungsverdeckung.
"""
import sys, glob
import numpy as np
from PIL import Image
src, ziel = sys.argv[1:3]
L = ["beige_wall_002", "brushed_concrete", "red_bricks_04", "oak_veneer_01", "kitchen_wood", "blue_metal_plate", "beige_wall_001", "caban", "curly_teddy_natural", "brown_leather",
     "concrete_floor_01", "clean_pebbles", "forrest_ground_01", "bark_brown_02", "concrete_debris", "cracked_concrete", "brown_mud_dry", "granite_tile", "burned_ground_01", "grass_ground"]
def bild(n, m):
    f = [x for x in glob.glob(f"{src}/{n}_{m}*.jpg")][0]
    im = Image.open(f); im = im.convert("I;16" and "RGB") if im.mode != "RGB" else im
    return im
for N, name in ((1024, "gross"), (512, "klein")):
    a = Image.new("RGBA", (N * 4, N * 5)); b = Image.new("RGB", (N * 4, N * 5))
    for i, n in enumerate(L):
        at = (i % 4 * N, i // 4 * N)
        d = np.asarray(bild(n, "diff").resize((N, N), Image.LANCZOS)).astype(np.float32) / 255
        lin = np.where(d <= .04045, d / 12.92, ((d + .055) / 1.055) ** 2.4); m = lin.reshape(-1, 3).mean(0)
        q = np.clip(np.sqrt(lin / m) * .5, 0, 1)
        arm = np.asarray(bild(n, "arm").resize((N, N), Image.LANCZOS)); nr = np.asarray(bild(n, "nor_gl").resize((N, N), Image.LANCZOS))
        a.paste(Image.fromarray(np.dstack([(q * 255).astype(np.uint8), arm[..., 1]]), "RGBA"), at)
        b.paste(Image.fromarray(np.dstack([nr[..., 0], nr[..., 1], arm[..., 0]])), at)
    a.save(f"{ziel}/farbe_{name}.webp", quality=88, exact=True); b.save(f"{ziel}/relief_{name}.webp", quality=90)
