# Nadir textures

`nadir TEXTURE.psd` is the source for all capsule textures, in the packed UV layout
that `nadir.blend` and `nadir.fbx` use. It opens in Photoshop or PhotoCraft.

| Top-level group | Becomes | Shipped in |
|---|---|---|
| Diffuse White (RGB + its alpha = specular) | `nadir.png` | GameData + Blender Textures |
| Emission | `nadire.png` | GameData + Blender Textures |
| Height | `nadirh.png`, and from it `nadirn.png` (DXT5nm normal map) | `nadirn.png`: GameData + Blender Textures |
| Specular, nadirCapsuleMapGrid | not exported (work layers) | |

Keep Height, Emission and nadirCapsuleMapGrid hidden when you save, so the PSD's own
preview shows the diffuse texture. The export composites each group on its own anyway.

## Export (Linux, no Photoshop)

```bash
python3 -m venv ~/.venvs/nadir && ~/.venvs/nadir/bin/pip install psd-tools aggdraw scipy
~/.venvs/nadir/bin/python "Dev/Nadir/Photoshop Files/export_textures.py"
```

Then rebuild `nadir.mu` with PartTools in Unity (the model's FBX is already in the packed layout).

## legacy/

The old PSD and its source images in the original UV layout, plus `repack/`: the
scripts and data that converted it to the packed layout and tidied the layer names.
Kept for reference only; nothing reads from it.
