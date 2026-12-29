extends RefCounted
# ONE WAY TO TURN A PIXEL INTO A RAY, because two probes built their own on 29 Dec and both were wrong.
#
# Camera3D.project_ray_normal() did not return the direction of the camera that rendered the frame. On a camera made
# current and confirmed as the viewport's camera, it returned a direction with a constant y of 0.402 and a 45 degree
# yaw offset against that same camera's -basis.z. Every ray built on it described something else, and two rounds of
# measurements were taken on rays that were not describing the picture.
#
# So: the direction is built from the camera's own basis, the camera is asserted to be the one the viewport renders
# through, and a caller can print the direction beside the expected axis before it trusts anything.

# TRUE WHEN THIS CAMERA IS THE ONE THE VIEWPORT RENDERS THROUGH. A probe must check this before it reports a pixel.
static func renders(cam: Camera3D) -> bool:
	if cam == null or not cam.is_inside_tree(): return false
	var vp := cam.get_viewport()
	return vp != null and vp.get_camera_3d() == cam

# The direction through a normalised device coordinate, from the camera's basis and its own fov and aspect.
static func direction(cam: Camera3D, ndc: Vector2) -> Vector3:
	var b := cam.global_transform.basis
	var half_h := tan(deg_to_rad(cam.fov) * 0.5)
	var vp := cam.get_viewport()
	var aspect := 1.0
	if vp != null:
		var sz := vp.get_visible_rect().size
		if sz.y > 0.0: aspect = sz.x / sz.y
	var half_w := half_h * aspect
	return (-b.z + b.x * (ndc.x * half_w) + b.y * (ndc.y * half_h)).normalized()

# The ray through a normalised device coordinate. Empty when nothing is hit within `far` metres.
static func cast(cam: Camera3D, ndc: Vector2, space: PhysicsDirectSpaceState3D, far := 12.0) -> Dictionary:
	var from: Vector3 = cam.global_position
	var dir: Vector3 = direction(cam, ndc)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * far)
	return space.intersect_ray(q)

# The sentence a probe should print before it reports a hit, so a reader can see the ray and the camera agree.
static func report_line(cam: Camera3D, ndc: Vector2) -> String:
	var b := cam.global_transform.basis
	var dir := direction(cam, ndc)
	return "ray ndc (%.2f, %.2f) from %s dir (%.3f, %.3f, %.3f) camera -basis.z (%.3f, %.3f, %.3f) renders=%s" % [
		ndc.x, ndc.y, str(cam.global_position), dir.x, dir.y, dir.z, -b.z.x, -b.z.y, -b.z.z, str(renders(cam))]
