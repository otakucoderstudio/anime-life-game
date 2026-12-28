# WHAT IS DRAWN THERE? Colliders do not carry a colour, so this lists the mesh instances whose own world AABB is
# within reach of the two points the fan rays hit on the right of the door view, with their names and bounds.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var doors: Array = m.get("doors"); var dr: Dictionary = {}
	for d in doors:
		if String(d.get("kind", "")) == "et_house_1_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 6: await process_frame
	var pts := [Vector3(268.60, 0.80, -100.90), Vector3(268.75, 0.80, -99.23)]
	for pt in pts:
		print("ROOMGREEN2 --- meshes within 1.5 m of (%.2f, %.2f, %.2f)" % [pt.x, pt.y, pt.z])
		for n in m.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null: continue
			var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
			var c: Vector3 = ab.get_center()
			var d: float = c.distance_to(pt)
			if d < 1.5 or (ab.has_point(pt)):
				print("ROOMGREEN2   '%s'  aabb org (%.3f, %.3f, %.3f) size (%.3f, %.3f, %.3f)  centre dist %.3f" % [
					String(mi.name), ab.position.x, ab.position.y, ab.position.z, ab.size.x, ab.size.y, ab.size.z, d])
	quit()
