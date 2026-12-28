# WHERE DOES 2.0200 COME FROM? The collider is built from leaf_mesh.get_aabb(), and the mesh is taken out of the door
# GLB without its node transform. This prints, for every mesh node in that GLB: the node's own transform and the
# mesh's raw AABB. If the raw AABB is taller than the placed one, the two numbers are the same mesh in two spaces.
extends SceneTree
func _initialize() -> void:
	var dp = load("res://assets/models/easttown/et_door_w100.glb")
	var inst: Node = dp.instantiate()
	for g in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		var a: AABB = mi.mesh.get_aabb()
		print("LEAFAABB node '%s'  xf %s  raw AABB pos %.4f,%.4f,%.4f size %.4f,%.4f,%.4f  y %.4f..%.4f" % [
			String(mi.name), str(mi.transform), a.position.x, a.position.y, a.position.z,
			a.size.x, a.size.y, a.size.z, a.position.y, a.end.y])
		var w: AABB = mi.transform * a
		print("LEAFAABB   placed by its own node xf: y %.4f..%.4f  height %.4f" % [w.position.y, w.end.y, w.size.y])
	inst.free()
	quit()
