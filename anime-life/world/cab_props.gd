extends RefCounted
# Dashboard + steering wheel props (Hotaru steering round 2): a wheel that turns with the steer angle and a dash, shared by car_drive and bus_enter.
static func add(parent: Node3D, kind: String, origin: Vector3, tilt_axis: Vector3, range_end: float) -> Node3D:
	var pivot := Node3D.new(); pivot.name = "CabProps_" + kind; pivot.position = origin; parent.add_child(pivot)
	var dash: Node3D = (load("res://assets/models/driving_cab/dashboard_%s.glb" % kind) as PackedScene).instantiate(); dash.name = "Dash"; pivot.add_child(dash)
	var wheel: Node3D = (load("res://assets/models/driving_cab/steering_wheel_%s.glb" % kind) as PackedScene).instantiate(); wheel.name = "Wheel"; pivot.add_child(wheel)
	wheel.set_meta("axis", tilt_axis.normalized())
	for g in pivot.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = range_end
	return pivot

static func turn(pivot: Node3D, steer: float, ratio: float) -> void:
	if pivot == null: return
	var w: Node3D = pivot.get_node("Wheel")
	w.basis = Basis(w.get_meta("axis"), -steer * ratio)
