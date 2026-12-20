# WHAT THE GREEN MASS IN THE PHONE SHOP IS. Per-surface bounds of the room's own mesh, and rays from the player's eye at the
# spot they land on, so the thing has a position and a collider instead of a description.
extends SceneTree

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ret := Vector3(0.0, 0.0, 3.0)
	for d in m.doors:
		if String(d.get("kind", "")) == "phone" and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade("phone", ret)
	for i: int in 20: await process_frame
	var room: Node3D = m.interior
	var origin: Vector3 = room.global_position
	var shell: MeshInstance3D = null
	for n in room.find_children("*", "MeshInstance3D", true, false):
		if String(n.name).begins_with("shop_"): shell = n
	if shell == null:
		print("SHOPGREEN no room mesh"); quit(1); return
	var mesh: Mesh = shell.mesh
	print("SHOPGREEN room mesh surfaces=%d" % mesh.get_surface_count())
	for s in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var lo := Vector3(1e9, 1e9, 1e9); var hi := Vector3(-1e9, -1e9, -1e9)
		for v in verts:
			lo = Vector3(minf(lo.x, v.x), minf(lo.y, v.y), minf(lo.z, v.z))
			hi = Vector3(maxf(hi.x, v.x), maxf(hi.y, v.y), maxf(hi.z, v.z))
		var mat := shell.get_active_material(s)
		var mname := String(mat.resource_name) if mat != null else "?"
		print("SHOPGREEN surface %d mat='%s' verts=%d local_lo=(%.2f, %.2f, %.2f) local_hi=(%.2f, %.2f, %.2f)" % [
			s, mname, verts.size(), lo.x, lo.y, lo.z, hi.x, hi.y, hi.z])
	# RAYS THROUGH THE PIXELS. The horizontal rays found nothing closer than the far wall, so the green mass is not at eye level
	# in front of the camera. Cast through the camera used for the frame, at the pixels the green fills.
	var kn: Node3D = m.mission.keepers["phone"]["node"]
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 68.0
	cam.global_position = m.player.global_position + Vector3(0, 1.55, 0)
	cam.look_at(kn.global_position + Vector3(0, 1.4, 0), Vector3.UP)
	cam.current = true
	for i: int in 3: await process_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	print("SHOPGREEN cam=%s" % str(cam.global_position - origin))
	for px in [Vector2(1000, 200), Vector2(1100, 450), Vector2(950, 650), Vector2(760, 300), Vector2(640, 200)]:
		var o: Vector3 = cam.project_ray_origin(px)
		var dir: Vector3 = cam.project_ray_normal(px)
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * 20.0)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			print("SHOPGREEN px=%s  no hit" % str(px))
		else:
			var p: Vector3 = hit["position"] - origin
			print("SHOPGREEN px=%s dist=%.2f local=(%.2f, %.2f, %.2f) collider=%s" % [
				str(px), o.distance_to(hit["position"]), p.x, p.y, p.z, String(hit["collider"].name) if hit.get("collider") != null else "?"])
	# WHAT IS DRAWN THERE. Walk along the ray through a pixel the green fills and list every mesh in the whole scene whose
	# bounds contain the point - the mass has no collider, so physics cannot name it.
	var px := Vector2(1000, 200)
	var o2: Vector3 = cam.project_ray_origin(px)
	var d2: Vector3 = cam.project_ray_normal(px)
	for step in [1.0, 2.0, 3.0, 4.0, 6.0]:
		var pt: Vector3 = o2 + d2 * step
		var names: Array = []
		for n in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null: continue
			var ab: AABB = mi.global_transform * mi.get_aabb()
			if ab.has_point(pt):
				var mat := mi.get_active_material(0)
				names.append("%s(%s)" % [String(mi.name), String(mat.resource_name) if mat != null else "?"])
		print("SHOPGREEN at %.1f m local=(%.2f, %.2f, %.2f) inside=%s" % [step, pt.x - origin.x, pt.y, pt.z - origin.z, str(names)])
	quit(0)
