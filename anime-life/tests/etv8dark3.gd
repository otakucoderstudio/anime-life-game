extends SceneTree
var m: Node
var org: Vector3
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	org = m.interior.global_position
	var b: Node = m.find_child("@StaticBody3D@5196", true, false)
	if b == null:
		print("DARK3 body not found"); quit(); return
	for cs in b.get_children():
		if cs is CollisionShape3D:
			var sh: Shape3D = cs.shape
			var gp: Vector3 = cs.global_position - org
			print("DARK3 body %s shape %s size (%.4f, %.4f, %.4f) centre local (%.4f, %.4f, %.4f)" % [str(b.name), sh.get_class(), sh.size.x, sh.size.y, sh.size.z, gp.x, gp.y, gp.z])
	# any mesh geometry inside that box?
	var c: Vector3 = (b.get_child(0) as CollisionShape3D).global_position
	var half: Vector3 = ((b.get_child(0) as CollisionShape3D).shape as BoxShape3D).size * 0.5
	var near := 0
	for mi in m.interior.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		if aabb.grow(0.02).has_point(c):
			print("DARK3 mesh %s spans that box, aabb size (%.4f, %.4f, %.4f)" % [str(mi.name), aabb.size.x, aabb.size.y, aabb.size.z])
			near += 1
	print("DARK3 %d mesh nodes overlap the box centre" % near)
	print("DARK3 done")
	quit()
