# Phones (20 fictional models)

- `models/phone_NN.glb`: one mesh, one material (white PBR, colours from vertex colours), 228-492 triangles. Y up, front faces +Z, real-world metre scale. Folding/flip/slider phones are static poses.
- `ui/phone_NN_ui.png` (home screen) and `ui/phone_NN_lock.png` (lock screen), 540x1170, one distinct art style per phone.
- `../../data/phones_catalog.json`: id, brand, name, type, price (JPY), screen_color, body_color, model + UI paths, `ui` theme block, size_mm, triangles. All brands and models are fictional.
- `preview/`: render sheets (software-rendered, not from Godot).
- `tools/`: generator (`python3 gen_phones.py OUT_DIR [phone_01,...]`, needs Pillow and numpy). Not used by the game.

Nothing in the game reads these files yet; the phone shop and the buy-to-use logic are wired separately.
