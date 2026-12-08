extends SceneTree
# Is the keeper's speech label seen from its front or its back? A billboard drawn from behind is the whole texture mirrored,
# which reads as Arabic running the wrong way. Prints, per Label3D, the vector from the label to the camera and the sign of
# its dot with the label's own +Z (Label3D's text faces +Z).
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	m.enter("cafe", Vector3(0, 0.1, 0))
	for i in 20: await physics_frame
	var cam: Camera3D = null
	for c in m.player.find_children("*", "Camera3D", true, false): cam = c; break
	var ts := TextServerManager.get_primary_interface()
	print("SAYDIR textserver=%s bidi=%s shaping=%s" % [ts.get_name(), str(ts.has_feature(TextServer.FEATURE_BIDI_LAYOUT)), str(ts.has_feature(TextServer.FEATURE_SHAPING))])
	var campos: Vector3 = cam.global_position
	print("SAYDIR camera=(%.2f, %.2f, %.2f)" % [campos.x, campos.y, campos.z])
	for lb in m.interior.find_children("*", "Label3D", true, false):
		var l := lb as Label3D
		var p: Vector3 = l.global_position
		var z: Vector3 = l.global_transform.basis.z.normalized()
		var to_cam: Vector3 = (campos - p).normalized()
		var par: Node3D = l.get_parent() as Node3D
		var det: float = l.global_transform.basis.determinant()
		var pdet: float = par.global_transform.basis.determinant() if par != null else 0.0
		print("SAYDIR det_label=%+.4f det_parent=%+.4f parent_scale=%s" % [det, pdet, str(par.scale if par != null else Vector3.ZERO)])
		print("SAYDIR label=%s pos=(%.2f, %.2f, %.2f) billboard=%d front_dot=%+.3f text=%s" % [String(l.name), p.x, p.y, p.z, l.billboard, z.dot(to_cam), l.text])
	quit()
