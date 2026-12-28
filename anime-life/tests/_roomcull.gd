# SINGLE-SIDED OR CLOSED? A material's cull_mode says which faces are dropped. Back (0) drops the face whose normal
# points away, so a wall built from outward-facing quads disappears from inside. Disabled (2) draws both sides and a
# wall that still vanishes is geometry that was never built. Also counts the room mesh's surfaces and triangles.
extends SceneTree
func _initialize() -> void:
	var want := OS.get_environment("KIT")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == want and dr.is_empty(): dr = d
	if dr.is_empty(): print("ROOMCULL %s -> no such door" % want); quit(); return
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	if room == null: print("ROOMCULL %s -> no interior" % want); quit(); return
	for n in room.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var tri := 0
		for s in mi.mesh.get_surface_count(): tri += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3 if mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] != null else 0
		var mat := mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null
		var cull := -1
		if mat is StandardMaterial3D: cull = (mat as StandardMaterial3D).cull_mode
		print("ROOMCULL %-20s mesh '%s' surfaces %d triangles %d  cull_mode %d  (0=back 1=front 2=disabled)  mat %s" % [
			want, String(mi.name), mi.mesh.get_surface_count(), tri, cull, str(mat)])
	quit()
