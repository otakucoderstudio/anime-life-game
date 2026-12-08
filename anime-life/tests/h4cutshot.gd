extends SceneTree
# House 4 shot from inside with her original shell and with the derived one, in one session so the pair differs only
# by the cut. Entry follows tests/h4walls.gd, which is the pattern that actually builds this raw room.
#   /downloads/al_h4cut_<view>_<shell>.png
const CUT := "res://assets/models/easttown/et_house_4_green_bungalow_cut.glb"
const ORIG := "res://assets/models/easttown/et_house_4_green_bungalow.glb"

func _initialize() -> void:
	for variant in [["orig", ORIG], ["cut", CUT], ["spec", ""]]:
		var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
		for i in 60: await process_frame
		if String(variant[1]) != "":
			m.interior_specs["et_house_4_int"]["shell_glb"] = String(variant[1])
		m._fading = true
		m.enter("et_house_4_int", Vector3(0, 0, -40))
		for i in 90: await process_frame
		if m.interior == null:
			print("SHOT %s: the room did not build, no frame" % variant[0]); continue
		print("SHOT %s built, shell %s, spec %s" % [variant[0], str(m.interior.outer_shell != null), str(m.interior_specs["et_house_4_int"]["shell_glb"])])
		# the front window: stand in the middle of the room and look at it
		m.player.position = m.interior.global_position + Vector3(0.0, 1.55, 0.8)
		m.player.yaw = deg_to_rad(8.0)
		m.player.pitch = deg_to_rad(-10.0)
		for i in 10: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_h4cut_window_%s.png" % variant[0])
		# the door: back off and look at the front wall square on
		m.player.position = m.interior.global_position + Vector3(0.0, 1.55, 1.6)
		m.player.yaw = 0.0
		m.player.pitch = deg_to_rad(-4.0)
		for i in 10: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/al_h4cut_door_%s.png" % variant[0])
		m.exit_interior()
		for i in 5: await process_frame
		m.queue_free()
		for i in 5: await process_frame
	quit()
