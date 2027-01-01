# Third-party assets

## Chess pieces

The sculpted piece set is **"Chess Set" by Rico Cilliers**, published on
Poly Haven (https://polyhaven.com/a/chess_set) under **CC0 1.0** (public
domain). `tools/import_polyhaven_set.gd` converts the glTF into
`assets/pieces/*.res` (one mesh per kind) and the original textures ship as
`assets/pieces/*.jpgdata`. Every theme re-colours this sculpt in
`src/render/piece.gdshader`.

## Board and frame

Board, frame and capture-tray geometry is generated at runtime by
`src/render/titan_set.gd` and drawn by the project's own shaders.

## Font

**Vazirmatn** by Saber Rastikerdar (https://github.com/rastikerdar/vazirmatn),
SIL Open Font License 1.1 — see `assets/fonts/OFL.txt`. Shipped as
`assets/fonts/*.fontdata` (the unmodified TTF files).

## Interface pictures

`assets/ui/*.jpgdata` are renders of the game itself, made with
`tools/capture_preview.gd`.

## Godot Engine

Godot Engine is distributed under the MIT License. See the engine's official license documentation at https://godotengine.org/license/.

## Wood and leather textures

`assets/wood/*.jpgdata` are resized from ambientCG materials Wood066, Wood026,
Wood027 and Leather030 (https://ambientcg.com), **CC0 1.0**.

## Title font

**Cinzel** by Natanael Gama (https://github.com/google/fonts/tree/main/ofl/cinzel),
SIL Open Font License 1.1, shipped as `assets/fonts/Cinzel.fontdata`.
