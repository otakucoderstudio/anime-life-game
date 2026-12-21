# WHICH MESH OWNS THE BRIGHT SEAM. The bake brightens a thin cream line along the rail base and the level-1 floor
# edge by up to 83 luma, and an occlusion bake may only darken. Before anything is changed, this run says which node
# those pixels belong to: it shoots the baked frame, then hides one mesh at a time and shoots again. A mesh owns the
# seam when hiding it moves those pixels; a mesh that is not there cannot light them.
#
# The last shot is the same camera with the bake directory moved aside, which is the mask: the seam is baked minus
# unbaked. One session, one camera, every frame at the same resolution.
#
#   xvfb-run -a -s '-screen 0 1280x720x24' godot --path . --rendering-driver opengl3 -s tests/_h2owns.gd
extends SceneTree
const AO := "res://assets/models/easttown/interiors/et_house_2_int.ao"
func _shot(p: String) -> void:
	for i: int in 3: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _place(m) -> void:
	var p = m.player
	var org: Vector3 = m.interior.global_position if m.interior != null else Vector3.ZERO
	p.teleport(org + Vector3(2.19, 3.38, 2.05))
	p.yaw = 0.0
	if p.get("pitch") != null: p.set("pitch", -0.22)
	for i: int in 12: await process_frame
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	m.enter("et_house_2_int", Vector3(0, 0, -40))
	for i: int in 30: await process_frame
	await _place(m)
	await _shot("/tmp/own_base.png")
	print("OWN base shot (baked)")
	var meshes: Array = m.interior.find_children("*", "MeshInstance3D", true, false)
	var i := 0
	for mi in meshes:
		var nm := String(mi.name)
		var vis: bool = (mi as MeshInstance3D).visible
		if not vis: continue
		(mi as MeshInstance3D).visible = false
		await _shot("/tmp/own_%02d.png" % i)
		(mi as MeshInstance3D).visible = vis
		var mm: Material = (mi as MeshInstance3D).get_surface_override_material(0) if (mi as MeshInstance3D).get_surface_override_material(0) != null else (mi as MeshInstance3D).material_override
		print("OWN %02d %s" % [i, nm])
		i += 1
	m.exit_interior()
	for i2: int in 20: await process_frame
	var abs_ao := ProjectSettings.globalize_path(AO)
	var dir := DirAccess.open(ProjectSettings.globalize_path("res://assets/models/easttown/interiors/"))
	if dir != null and DirAccess.dir_exists_absolute(abs_ao):
		dir.rename("et_house_2_int.ao", "et_house_2_int.ao.off")
		print("OWN bake moved aside: %s" % str(DirAccess.dir_exists_absolute(abs_ao + ".off")))
	else:
		print("OWN bake directory not found at %s" % abs_ao)
	m.enter("et_house_2_int", Vector3(0, 0, -40))
	for i3: int in 30: await process_frame
	await _place(m)
	await _shot("/tmp/own_unbaked.png")
	print("OWN unbaked shot")
	quit(0)
