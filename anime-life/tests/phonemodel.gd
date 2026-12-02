extends SceneTree
func _initialize():
	for i in [1, 6, 11]:
		var n: Node = (load("res://assets/phones/models/phone_%02d.glb" % i) as PackedScene).instantiate()
		var bb := AABB(); var first := true
		for c in n.find_children("*", "MeshInstance3D", true, false):
			var a: AABB = (c as MeshInstance3D).get_aabb(); a = (c as Node3D).transform * a
			if first: bb = a; first = false
			else: bb = bb.merge(a)
		print("phone ", i, " aabb ", bb)
	quit()
