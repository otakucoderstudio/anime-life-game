# WHAT THE BODY ACTUALLY MEETS AT G2'S DOOR. Rays straight down along the stoop's run, in front of the opening, so the
# answer is the collision surface rather than the intent of the builder. AL_X / AL_Z0 override the door centre.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 240: await physics_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var x: float = float(OS.get_environment("AL_X")) if OS.get_environment("AL_X") != "" else -51.7
	var z0: float = float(OS.get_environment("AL_Z0")) if OS.get_environment("AL_Z0") != "" else -0.05
	print("STOOP probe x=%.3f door_z=%.3f" % [x, z0])
	for k in range(0, 11):
		var z: float = z0 - float(k) * 0.125
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 3.0, z), Vector3(x, -1.0, z))
		var hit: Dictionary = space.intersect_ray(q)
		var y := -99.0
		if not hit.is_empty(): y = float((hit.position as Vector3).y)
		print("STOOP z=%.3f  surface y=%.3f  %s" % [z, y, "hit" if not hit.is_empty() else "NOTHING"])
	quit(0)
