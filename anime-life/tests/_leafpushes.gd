# THE LEAF, ISOLATED. With the trigger off, a push from the street stops on the sill's own bevel before it ever reaches
# the leaf, so this harness starts the body on the stoop's top tread (found by a downward ray, not assumed) and pushes it
# at the doorway twice: leaf open, leaf shut. Same collider means the leaf is not what blocks; a different one means it is.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_leafpushes.gd
extends SceneTree
const LOT := "G2"
const FRAMES := 160

var m
var p
var dr := {}

func _push(tag: String) -> void:
	var dx := float(dr.p[0])
	var dz := float(dr.p[2])
	# the stoop's top tread, measured: a ray down at the door centre from just above head height
	var q := PhysicsRayQueryParameters3D.create(Vector3(dx, 1.20, dz + 0.10), Vector3(dx, -1.0, dz + 0.10))
	q.exclude = [p.get_rid()]
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty(): print("LEAF %s no floor under the doorway" % tag); return
	var top: Vector3 = hit.position
	p.teleport(Vector3(dx, top.y + 0.08, dz - 0.60))   # outside the wall plane, on the stoop, NOT past the leaf
	for i: int in 10: await process_frame
	p.yaw = PI    # face +z, into the doorway
	var li: MeshInstance3D = m.district.leaf_slots[LOT]["node"]
	print("LEAF %s start leaf node z %.4f, children %d, player start z %.4f" % [tag, li.global_position.z, li.get_child_count(), p.global_position.z])
	Input.action_press("ui_up")
	var zmax := -1e9
	for i: int in FRAMES:
		await physics_frame
		zmax = maxf(zmax, p.global_position.z)
		if i % 12 == 0: print("LEAF %s f%03d z %.4f y %.4f leaf z %.4f" % [tag, i, p.global_position.z, p.global_position.y, li.global_position.z])
	Input.action_release("ui_up")
	var verdict := "through the aperture" if zmax > 0.60 else "blocked outside the wall plane"
	print("LEAF %s stoop top y %.4f at z %.3f; push zmax %.4f final (%.3f, %.3f, %.3f) -> %s" % [tag, top.y, top.z, zmax, p.global_position.x, p.global_position.y, p.global_position.z, verdict])
	for i in p.get_slide_collision_count():
		var c: KinematicCollision3D = p.get_slide_collision(i)
		var col: Object = c.get_collider()
		var path := "null"
		if col is Node: path = String((col as Node).get_path())
		print("LEAF %s   contact [%d] %s normal (%.3f, %.3f, %.3f) at (%.3f, %.3f, %.3f)" % [tag, i, path, c.get_normal().x, c.get_normal().y, c.get_normal().z, c.get_position().x, c.get_position().y, c.get_position().z])

func _initialize() -> void:
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	if dr.is_empty(): print("LEAF lot %s has no door" % LOT); quit(1); return
	p = m.player
	m.set_physics_process(false)
	print("LEAF trigger off, interior %s, leaf nodes %s" % [("built" if m.interior != null else "none"), str(m.district.leaf_slots.keys() if m.district.get("leaf_slots") != null else "?")])
	m.district.leaf_slide(LOT, true)
	for i: int in 30: await process_frame
	await _push("OPEN")
	m.district.leaf_slide(LOT, false)
	for i: int in 30: await process_frame
	await _push("SHUT")
	quit(0)
