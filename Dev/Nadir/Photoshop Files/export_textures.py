#!/usr/bin/env python3
"""Export the Nadir game textures from "nadir TEXTURE.psd" (no Photoshop needed).

    nadir.png   <- "Diffuse White" group (RGB + its own alpha, used as specular)
    nadire.png  <- "Emission" group
    nadirh.png  <- "Height" group (kept next to the PSD, not shipped)
    nadirn.png  <- normal map made from the height map, in KSP's DXT5nm layout
                   (R = 1, G = B = Y, A = X), Sobel filter, strength 5

Each group is composited on its own, whether it is visible in the PSD or not.
nadir.png, nadire.png and nadirn.png go to GameData/Nadir/Parts/Command/ and to
Dev/Nadir/Blender Files/Blender Textures/.

Setup once:   python3 -m venv ~/.venvs/nadir && ~/.venvs/nadir/bin/pip install psd-tools aggdraw scipy
Run:          ~/.venvs/nadir/bin/python "Dev/Nadir/Photoshop Files/export_textures.py"
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from psd_tools import PSDImage
from scipy import ndimage

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
PSD = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "nadir TEXTURE.psd"
OUT = [REPO / "GameData/Nadir/Parts/Command", REPO / "Dev/Nadir/Blender Files/Blender Textures"]
NORMAL_STRENGTH = 5.0


def group(psd, name):
    for layer in psd:
        if layer.name == name:
            was = layer.visible
            layer.visible = True
            img = layer.composite(viewport=(0, 0, psd.width, psd.height))
            layer.visible = was
            return img.convert("RGBA")
    raise SystemExit(f'No top-level group "{name}" in {PSD}')


def normal_map(height):
    h = np.asarray(height.convert("RGB"), float).mean(2) / 255
    x = -NORMAL_STRENGTH * ndimage.sobel(h, 1) / 8
    y = NORMAL_STRENGTH * ndimage.sobel(h, 0) / 8
    z = np.sqrt(np.clip(1 - x * x - y * y, 0, 1))
    length = np.sqrt(x * x + y * y + z * z)
    x, y = x / length, y / length
    to8 = lambda v: np.clip(np.round((v * 0.5 + 0.5) * 255), 0, 255).astype(np.uint8)
    X, Y = to8(x), to8(y)
    return Image.fromarray(np.dstack([np.full_like(X, 255), Y, Y, X]), "RGBA")


def main():
    print(f"Reading {PSD}")
    psd = PSDImage.open(PSD)
    diffuse, emission, height = group(psd, "Diffuse White"), group(psd, "Emission"), group(psd, "Height")
    height.save(HERE / "nadirh.png")
    textures = {"nadir.png": diffuse, "nadire.png": emission, "nadirn.png": normal_map(height)}
    for folder in OUT:
        for name, img in textures.items():
            img.save(folder / name)
            print("Wrote", folder / name)
    print("Wrote", HERE / "nadirh.png")


if __name__ == "__main__":
    main()
