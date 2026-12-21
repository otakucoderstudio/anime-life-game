# IS H5's RISER VERTICAL, AND IS THE BODY CLIMBING A SLOPE THAT IS NOT THERE? The y trace showed the body settling at
# y 1.5842 on a 33 degree slope and then climbing for six frames, which a vertical riser cannot be. Two questions here:
# what normal the face ahead actually has, and where the body settles when it is placed clear of the geometry rather
# than inside it.
#   AL_ROOM=et_house_5_int xvfb-run -a -s '-screen 0 320x240x24' godot --path . --fixed-fps 60 \
#       --disable-render-loop -s tests/_facenormal.gd
extends SceneTree
func _route(room: String) -> Array:
	var f := FileAccess.open("res://data/east_town_v293/%s.json" % room, FileAccess.READ)
	if f == null: return []
	var d = JSON.parse_string(f.get_as_text())
	var out := []
	for s in d[room]["clear_path"]["route"]["samples"]:
		out.append(Vector3(float(s["x"]), float(s["y"]), float(s["z"])))
	return out
func _initialize() -> void:
	var room: String = OS.get_environment("AL_ROOM")
	if room == "": room = "et_house_5_int"
	var S := _route(room)
	var i := -1
	for k in S.size():
		if absf(S[k].y - 1.43) < 0.01: i = k; break
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for q: int in 60: await process_frame
	m.enter(room, Vector3(0, 0, -40))
	for q: int in 30: await process_frame
	var p = m.player
	var iv: Node3D = m.interior
	var org: Vector3 = iv.global_position
	var space: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	# 1. the face ahead, cast at three heights from a point on the route's own sample
	var base: Vector3 = org + S[i]
	for h in [0.05, 0.10, 0.15]:
		var q2 := PhysicsRayQueryParameters3D.create(base + Vector3(0, h, 0), base + Vector3(0, h, 0) + Vector3(0, 0, -1) * 1.0)
		q2.exclude = [p.get_rid()]
		var hit: Dictionary = space.intersect_ray(q2)
		if hit.is_empty():
			print("FACE %s at +%.2f: nothing within 1.0 m" % [room, h])
		else:
			var lp: Vector3 = iv.to_local(hit.position)
			print("FACE %s at +%.2f: hit (%.4f,%.4f,%.4f) dist %.4f normal %s" % [room, h, lp.x, lp.y, lp.z, (base + Vector3(0, h, 0)).distance_to(hit.position), str(hit.normal)])
	# 2. where the body settles when placed clear of the geometry
	for off in [Vector3(0, 0.05, 0.20), Vector3(0, 0.05, 0.35)]:
		p.teleport(org + S[i] + off)
		for q3: int in 30: await physics_frame
		var g: Vector3 = iv.to_local(p.global_position)
		print("FACE %s placed at z %+.2f: settles (%.4f,%.4f,%.4f) floor %s normal %s" % [room, off.z, g.x, g.y, g.z, str(p.is_on_floor()), str(p.get_floor_normal().snapped(Vector3(0.001,0.001,0.001)))])
	quit(0)
