# THE ROOM'S TRANSFORM AND WHAT THE CENTRE OF THE FRAME HITS. A kit that renders correctly on its own but not in the room is
# either placed wrong or has something else inside it.
extends SceneTree
func _initialize() -> void:
	var kind := OS.get_environment("AL_KIND")
	if kind == "": kind = "konbini"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ret := Vector3(0.0, 0.0, 3.0)
	for d in m.doors:
		if String(d.get("kind", "")) == kind and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(kind, ret)
	for i: int in 20: await process_frame
	var room: Node3D = m.interior
	print("XF room=%s xf=%s scale=%s" % [String(room.name), str(room.global_transform.basis), str(room.global_transform.basis.get_scale())])
	var cam: Camera3D = m.player.cam
	print("XF cam_pos_local=%s cam_fwd=%s" % [str(cam.global_position - room.global_position), str(-cam.global_transform.basis.z)])
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	for px in [Vector2(640, 360), Vector2(400, 300), Vector2(900, 500), Vector2(640, 150), Vector2(640, 650)]:
		var o: Vector3 = cam.project_ray_origin(px)
		var dir: Vector3 = cam.project_ray_normal(px)
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * 30.0)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			print("XF px=%s no hit" % str(px))
		else:
			var p: Vector3 = hit["position"] - room.global_position
			print("XF px=%s dist=%.2f local=(%.2f, %.2f, %.2f)" % [str(px), o.distance_to(hit["position"]), p.x, p.y, p.z])
	quit(0)
