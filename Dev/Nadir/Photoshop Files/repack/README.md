# Nadir texture repack

`nadir_repack.jsx` turns `../nadir TEXTURE.psd` into a new file,
`../nadir TEXTURE packed.psd`, laid out for the `UVMap_packed` UV map in
`nadir.blend`. The original PSD is never saved.

Run it in Photoshop with File > Scripts > Browse... Keep `unitmasks/` next to
the script. A log is written next to the new PSD.

- Layers inside one UV block are moved whole with Free Transform, so shapes,
  text and smart objects stay editable and layer styles are rescaled.
- Pixel layers covering several blocks are cut per block and merged back into
  the same layer.
- Shapes and smart objects covering several blocks become a group of masked
  copies (smart-object copies share their contents).

`pack.json` holds the transform of every block (source bbox, scale, 90°
rotation, destination) in 2048 px image space, so the same move can be
reproduced in another editor. `unitmasks/uNN.png` is the source-area mask of
block NN.
