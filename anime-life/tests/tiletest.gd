extends SceneTree
# TILE TEST. Projects Hotaru's real wall plaster and floor grid onto the cafe shell with generated UVs, then renders from
# player eye height so the seams can be judged: one frame across the room, one looking down at the floor-to-wall grout
# line, which is where a planar projection either lines up or does not.
# This is a test, not the pipeline: it splits the shell into two meshes (floor, walls) so each can take its own texture,
# which is the two-material route. The one-material route is the same UV code with an atlas instead of two textures.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/tiletest.gd
const WALL_M := 2.00      # metres per repeat of the wall plaster (Hotaru's scale)
const FLOOR_M := 1.20     # metres per repeat of the floor grid (2x2 of 600 mm tiles)
var m
var room

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	room = m.interior
	var org: Vector3 = room.global_position
	var shell: MeshInstance3D = null
	for n in room.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name).contains("interior_cafe"): shell = n
	if shell == null:
		print("NO SHELL"); quit(); return
	var arr := shell.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var st_floor := SurfaceTool.new(); st_floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wall := SurfaceTool.new(); st_wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nf := 0
	var nw := 0
	var i := 0
	while i + 2 < idx.size():
		var a := verts[idx[i]]; var b := verts[idx[i + 1]]; var c := verts[idx[i + 2]]
		var nrm := (b - a).cross(c - a).normalized()
		var ctr := (a + b + c) / 3.0
		var target: SurfaceTool = null
		if nrm.y > 0.85 and ctr.y < 0.2: target = st_floor
		elif absf(nrm.y) < 0.35 and (absf(ctr.x) > room.hx - 0.45 or absf(ctr.z) > room.hz - 0.45): target = st_wall
		if target != null:
			for v in [a, b, c]:
				var uv: Vector2
				if target == st_floor:
					uv = Vector2(v.x / FLOOR_M, v.z / FLOOR_M)
				elif absf(nrm.z) >= absf(nrm.x):
					uv = Vector2(v.x / WALL_M, v.y / WALL_M)
				else:
					uv = Vector2(v.z / WALL_M, v.y / WALL_M)
				target.set_uv(uv)
				target.set_normal(nrm)
				target.add_vertex(v)
			if target == st_floor: nf += 1
			else: nw += 1
		i += 3
	print("floor tris=", nf, " wall tris=", nw)
	for t in ["floor_grid_1200_2048", "wall_plaster_2m_1024"]:
		var tx = load("res://assets/textures/cafe/" + t + ".png")
		print("tex ", t, " loaded=", tx != null, " size=", tx.get_size() if tx != null else Vector2.ZERO, " path=", tx.resource_path if tx != null else "-")
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = load("res://assets/textures/cafe/floor_grid_1200_2048.png")
	fm.texture_repeat = true
	if OS.get_environment("AL_UNSHADED") == "1": fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	if OS.get_environment("AL_PLAIN") == "1":
		fm.albedo_texture = null
		fm.albedo_color = Color(0.8, 0.15, 0.15)
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = load("res://assets/textures/cafe/wall_plaster_2m_1024.png")
	wm.texture_repeat = true
	if OS.get_environment("AL_UNSHADED") == "1": wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	if OS.get_environment("AL_PLAIN") == "1":
		wm.albedo_texture = null
		wm.albedo_color = Color(0.15, 0.3, 0.85)
	var f := MeshInstance3D.new(); f.mesh = st_floor.commit(); f.material_override = fm; f.name = "TileFloor"
	f.position = Vector3(0, 0.12, 0)   # the room floor is 0.1 m below the street terrain; the test mesh is lifted clear of it
	var w := MeshInstance3D.new(); w.mesh = st_wall.commit(); w.material_override = wm; w.name = "TileWall"
	room.add_child(f); room.add_child(w)
	shell.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); cam.fov = 60.0; room.add_child(cam); cam.current = true
	# 1. across the room from standing eye height, looking at the counter side
	cam.global_position = org + Vector3(1.2, 1.43, -1.6)
	cam.look_at(org + Vector3(-1.4, 0.9, 2.0), Vector3.UP)
	for k in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://tile_room.png")
	# 2. down at the floor-to-wall grout line on the left wall
	cam.global_position = org + Vector3(-1.6, 1.43, 0.2)
	cam.look_at(org + Vector3(-3.38, 0.0, 0.2), Vector3.UP)
	for k2 in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("res://tile_grout.png")
	print("done")
	quit()
