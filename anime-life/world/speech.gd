extends RefCounted
# SPEECH BUBBLES ARE AUTHORED WITH THE CHARACTER'S OWN ROTATION, so a label can end up with its back to the viewer and the
# whole line renders mirrored: measured on the cafe keeper, billboard ENABLED, transform determinant +1.00 on every node in
# the chain up to Main, and the glyphs still came out flipped. Billboard mode does not correct that handedness here, so the
# label is turned to the viewer by hand instead - one rotation for one label, no per-frame cost beyond that.
static func face(l: Label3D, from: Vector3) -> void:
	if l == null: return
	var p: Vector3 = l.global_position
	var d := Vector3(from.x - p.x, 0.0, from.z - p.z)
	if d.length() < 0.05: return
	l.look_at(p + d, Vector3.UP)
	l.rotate_y(PI)      # Label3D draws its text on the +Z face; look_at aims -Z, so turn it round
