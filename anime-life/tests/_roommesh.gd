# WHICH ASSET EACH MESH IN THE ROOM CAME FROM, and its bounds in room-local space.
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
	for mi in room.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		var lo: Vector3 = ab.position - room.global_position
		var hi: Vector3 = ab.end - room.global_position
		print("MESH name='%s' path='%s' surf=%d lo=(%.2f, %.2f, %.2f) hi=(%.2f, %.2f, %.2f)" % [
			String(mi.name), mesh.resource_path if mesh != null else "?", mesh.get_surface_count() if mesh != null else 0,
			lo.x, lo.y, lo.z, hi.x, hi.y, hi.z])
	quit(0)
