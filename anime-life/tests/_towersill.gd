# THE TOWER DOORWAY'S THRESHOLD. How high does the opening start? The player's step limit is 0.22 m, so a doorway whose
# clear opening begins at 0.50 m cannot be walked into however open the leaf is.
# Reads the tower through GLTFDocument (no import cache, no renderer) and counts wall crossings along a ray at the door
# centre, one per 0.05 m of height: 1 crossing means the wall is open there, 3 means it is closed.
#   xvfb-run -a godot --path . -s tests/_towersill.gd
extends SceneTree
func _initialize() -> void:
	var path := "res://assets/models/towers/tower_g_20m_v1_4.glb"
	if OS.get_environment("SILL_TOWER") != "": path = OS.get_environment("SILL_TOWER")
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK: print("SILL load failed"); quit(1); return
	var sc: Node3D = doc.generate_scene(st)
	var tris := []
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D)
		if m.mesh == null: continue
		var a := m.get_aabb().size
		var wide: float = maxf(a.x, a.z); var thin: float = minf(a.x, a.z)
		if a.y >= 1.85 and a.y <= 2.10 and wide >= 0.85 and wide <= 1.15 and thin <= 0.20: continue
		for s in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix = arr[Mesh.ARRAY_INDEX]
			if ix == null:
				for i in range(0, v.size(), 3): tris.append([m.transform*v[i], m.transform*v[i+1], m.transform*v[i+2]])
			else:
				for k in range(0, ix.size(), 3): tris.append([m.transform*v[ix[k]], m.transform*v[ix[k+1]], m.transform*v[ix[k+2]]])
	var hits := []
	for y10 in range(24, 49):
		var y: float = float(y10) * 0.05
		var o := Vector3(0.0, y, -5.5); var d := Vector3(0, 0, 1)
		var n := 0
		for t in tris:
			if Geometry3D.ray_intersects_triangle(o, d, t[0], t[1], t[2]) != null: n += 1
		hits.append("y %.2f:%d" % [y, n])
	print("SILL %s door centre, crossings by height: %s" % [path.get_file(), " ".join(hits)])
	quit()
