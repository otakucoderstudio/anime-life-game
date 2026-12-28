# TWO MARKS IN THE HOUSE 4 FRAMES. (1) The thin horizontal line across the back wall in the -z frame: a ray through
# it names the collider and its height, to compare with the frames design reports at Y 1.11..1.16. (2) The bright
# patch in the +z frame: the same pixel is sampled with the directional light at its own energy and at zero, so
# sunlight through the door is separated from any other bright surface.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		if String(d.get("kind", "")) == "et_house_4_int" and dr.is_empty(): dr = d
	m.call("_prebuild_seamless", dr); m.call("_enter_seamless", dr)
	for i: int in 8: await process_frame
	var room: Node3D = m.get("interior") as Node3D
	var org: Vector3 = room.global_position
	var cam := Camera3D.new(); cam.fov = 70.0; root.add_child(cam); cam.current = true
	cam.global_position = Vector3(org.x, 1.60, org.z)
	var sp: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	cam.rotation = Vector3(0, 0, 0)
	for i: int in 6: await process_frame
	for pt in [Vector2(700, 355), Vector2(900, 358), Vector2(1100, 360)]:
		var d: Vector3 = cam.project_ray_normal(pt)
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + d * 12.0)
		q.collide_with_areas = false
		var r := sp.intersect_ray(q)
		if r.is_empty(): print("H4MARKS line %s -> nothing" % str(pt)); continue
		var hp: Vector3 = r.position
		print("H4MARKS line %s -> %s at (%.3f, %.3f, %.3f) dist %.3f normal (%.2f, %.2f, %.2f)" % [str(pt), String((r.collider as Node).name), hp.x, hp.y, hp.z, cam.global_position.distance_to(hp), r.normal.x, r.normal.y, r.normal.z])
	# the bright patch in the +z frame
	cam.rotation = Vector3(0, PI, 0)
	for i: int in 6: await process_frame
	var sun: DirectionalLight3D = null
	for n in m.find_children("*", "DirectionalLight3D", true, false):
		sun = n as DirectionalLight3D; break
	var before := 0.0
	if sun != null: before = sun.light_energy
	await RenderingServer.frame_post_draw
	var a: Image = root.get_viewport().get_texture().get_image()
	var px := a.get_pixel(int(a.get_width() * 0.82), int(a.get_height() * 0.45))
	if sun != null: sun.light_energy = 0.0
	for i: int in 6: await process_frame
	await RenderingServer.frame_post_draw
	var b: Image = root.get_viewport().get_texture().get_image()
	var px2 := b.get_pixel(int(b.get_width() * 0.82), int(b.get_height() * 0.45))
	print("H4MARKS bright patch pixel with sun %.3f -> (%d, %d, %d)   with sun 0 -> (%d, %d, %d)" % [before, px.r * 255, px.g * 255, px.b * 255, px2.r * 255, px2.g * 255, px2.b * 255])
	if sun != null: sun.light_energy = before
	quit()
