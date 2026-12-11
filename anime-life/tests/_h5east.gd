# H5: IS THE SHELL SOLID AT THE EAST WALL LINE AT LEVEL 2? Two separate answers, because they are two different things:
# a RAY answers "is there a collider here" (physics only sees colliders), and a TRIANGLE SCAN of the shell mesh answers
# "is there drawn geometry here". A ray that hits nothing does not mean the wall is missing, and a mesh with no
# triangles does not mean the player walks through - it means the shell never had a wall there to collide with.
extends SceneTree

var iv: Node3D
var frames := 0

func _process(_d: float) -> bool:
	frames += 1
	if frames > 20000:
		print("WATCHDOG"); quit(9)
	return false

func _initialize() -> void:
	Engine.max_physics_steps_per_frame = 1
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 30: await physics_frame
	var ff
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	ff._et_interior(4)
	var spec: Dictionary = ff.et_specs()["et_house_5_int"]
	var it = load("res://world/interior.gd").new()
	it.position = Vector3(0, 0, 1400)
	root.add_child(it)
	if not it.build("et_house_5_int", spec, {}):
		print("BUILD FAILED"); quit(4); return
	iv = it
	for i: int in 8: await physics_frame
	print("=== H5 EAST WALL PROBE ===")
	print("shell node: %s" % (String(it.outer_shell.name) if it.outer_shell != null else "NONE"))
	var space: PhysicsDirectSpaceState3D = it.get_world_3d().direct_space_state
	for y in [6.60, 7.00, 7.40]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(2.40, y, 0.33), Vector3(5.00, y, 0.33))
		var h: Dictionary = space.intersect_ray(q)
		if h.is_empty():
			print("  ray at y %.2f from x 2.40 to 5.00: NO COLLIDER" % y)
		else:
			var pos: Vector3 = h.position
			print("  ray at y %.2f from x 2.40 to 5.00: collider at x %.4f (y %.2f), object %s" % [y, pos.x, pos.y, String(h.collider.get_class()) + " " + String((h.collider as Node).name)])
	# DRAWN GEOMETRY: every triangle of the shell and of the interior whose vertices sit in the east band at level 2
	for pair in [["shell", it.outer_shell], ["interior", it.shell]]:
		var rootn: Node = pair[1]
		if rootn == null:
			print("  %s: none" % String(pair[0])); continue
		var tris := 0
		var xmin := 99.0; var xmax := -99.0
		var ymin := 99.0; var ymax := -99.0
		for mi in rootn.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			if m3.mesh == null: continue
			for si in m3.mesh.get_surface_count():
				var arr: Array = m3.mesh.surface_get_arrays(si)
				var vp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				if vp == null: continue
				for v in vp:
					var w: Vector3 = m3.transform * v
					if w.x < 2.70 or w.x > 3.10: continue
					if w.y < 6.00 or w.y > 8.00: continue
					tris += 1
					xmin = minf(xmin, w.x); xmax = maxf(xmax, w.x)
					ymin = minf(ymin, w.y); ymax = maxf(ymax, w.y)
		if tris == 0:
			print("  %s drawn geometry in x 2.70..3.10, y 6.00..8.00: NONE" % String(pair[0]))
		else:
			print("  %s drawn geometry in that band: %d vertices, x %.4f..%.4f, y %.2f..%.2f" % [String(pair[0]), tris, xmin, xmax, ymin, ymax])
	quit(0)
