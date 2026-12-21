# WHERE EACH PIECE OF THE STREET ACTUALLY STARTS AND ENDS. AABBs of the meshes the road builder committed, plus the ground.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	for n in m.district.find_children("*", "MeshInstance3D", true, false):
		var mn := String(n.name)
		if mn in ["EastAsphalt", "Sidewalks", "Asphalt", "Ground", "Markings"]:
			var ab: AABB = (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
			print("EMESH %-14s x %.2f .. %.2f  y %.3f .. %.3f  z %.2f .. %.2f" % [mn, ab.position.x, ab.end.x, ab.position.y, ab.end.y, ab.position.z, ab.end.z])
	quit(0)
