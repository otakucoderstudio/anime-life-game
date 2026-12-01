# Phones (20 fictional models)

- `models/phone_NN.glb`: one mesh, one material (white PBR, colours from vertex colours), 272-500 triangles. Y up, front faces +Z, real-world metre scale. Vertex colours include a screen/back gradient and a lighter metal rim. The foldable (06), flips (07, 19) and slider (17) ship in their open pose with glTF morph targets (Godot blend shapes) for the moving part: `fold_half` (0 to 90 deg, weight 0..1) then `fold_closed` (90 to 180 deg: keep `fold_half` at 1 and raise `fold_closed` 0..1); the slider has `slide_closed` (0..1). Mid-values are linear blends, exact at 0 and 1. Camera phone (13) has a lens housing, grip and shutter/dial.
- `ui/phone_NN_ui.png` (home screen) and `ui/phone_NN_lock.png` (lock screen), 540x1170, one distinct art style per phone.
- `../../data/phones_catalog.json`: id, brand, name, type, price (JPY), screen_color, body_color, model + UI paths, `ui` theme block, size_mm, triangles. All brands and models are fictional.
- `preview/`: render sheets (software-rendered, not from Godot): `models_front/back`, `models_poses` (fold/slide states), `model_13_camera_detail`, UI sheets.
- `tools/`: generator (`python3 gen_phones.py OUT_DIR [phone_01,...]`) and `make_sheets.py OUT_DIR` (preview renders); need Pillow and numpy. Not used by the game.

Nothing in the game reads these files yet; the phone shop and the buy-to-use logic are wired separately.
