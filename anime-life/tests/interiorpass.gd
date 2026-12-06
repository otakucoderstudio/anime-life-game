extends SceneTree
# INTERIOR PASS, PHASE ONE. Puts Hotaru's floor grid and wall plaster and her palette on the cafe shell through
# world/interior_tex.gd, and renders the same camera before and after so the change can be judged side by side.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/interiorpass.gd
const CAMS := [
	["across", Vector3(1.2, 1.43, -1.6), Vector3(-1.4, 0.9, 2.0)],
	["counter", Vector3(-2.6, 1.43, -1.9), Vector3(0.4, 0.9, 2.2)],
	["corner", Vector3(2.2, 1.43, 1.9), Vector3(-2.4, 1.0, -1.6)],
]
var m
var room
var org: Vector3

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	room = m.interior
	org = room.global_position
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); cam.fov = 60.0; room.add_child(cam); cam.current = true
	var shell: MeshInstance3D = null
	for n in room.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name).contains("interior_cafe"): shell = n
	if shell == null:
		print("NO SHELL"); quit(); return
	for c in CAMS:
		await _shot(cam, c[1], c[2], "res://before_" + c[0] + ".png")
	if OS.get_environment("AL_UNSHADED") == "1":
		pass
	var it = load("res://world/interior_tex.gd").new()
	room.add_child(it)
	var ok: bool = it.apply(room)
	print("applied=", ok, " classes=", it.classes, " shell_visible=", shell.visible)
	if OS.get_environment("AL_UNSHADED") == "1":
		# encoding check: with shading off, a surface shows its albedo. If the palette stores hex-to-linear into a linear
		# field the counter must read as #6B4A38 on screen; if it reads near black, the conversion is being applied twice.
		for nm2 in ["TexFloor", "TexWall", "TexPalette"]:
			var mi2 := room.get_node_or_null(nm2) as MeshInstance3D
			if mi2 != null and mi2.material_override is StandardMaterial3D:
				(mi2.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for c in CAMS:
		await _shot(cam, c[1], c[2], "res://after_" + c[0] + ".png")
	for nm in ["TexFloor", "TexWall", "TexPalette"]:
		var mi := room.get_node_or_null(nm) as MeshInstance3D
		if mi == null:
			print("MISSING ", nm); continue
		var mat := mi.material_override as StandardMaterial3D
		var tx = mat.albedo_texture if mat != null else null
		print(nm, " tris=", mi.mesh.surface_get_array_len(0) / 3, " aabb=", mi.get_aabb(), " pos=", mi.position,
			" tex=", tx.resource_path if tx != null else "NULL", " size=", tx.get_size() if tx != null else "-",
			" repeat=", mat.texture_repeat if mat != null else "-")
	print("done")
	quit()

func _shot(cam: Camera3D, pos: Vector3, at: Vector3, path: String):
	cam.global_position = org + pos
	cam.look_at(org + at, Vector3.UP)
	for k in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(path)
