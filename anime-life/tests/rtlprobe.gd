extends SceneTree
# THE SAME STRING THREE WAYS, in one frame, to separate a layout bug from a mirrored billboard:
#   left   - Label3D with billboard ENABLED (what the keeper's bubble uses)
#   right  - Label3D with billboard DISABLED, turned to face the camera by hand
#   bottom - a plain 2D Label on a CanvasLayer
# If left is reversed and right/bottom read correctly, the text server is fine and the billboard is the bug.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	m.enter("cafe", Vector3(0, 0.1, 0))
	for i in 20: await physics_frame
	var say: Label3D = null
	for lb in m.interior.find_children("*", "Label3D", true, false): say = lb; break
	var txt: String = say.text if say != null else String.chr(0x200F) + "test"
	var f: Font = say.font if say != null else ThemeDB.fallback_font
	var cam: Camera3D = null
	for c in m.player.find_children("*", "Camera3D", true, false): cam = c; break
	var fwd: Vector3 = -cam.global_transform.basis.z
	var base: Vector3 = cam.global_position + fwd * 2.0
	for spec in [["A_billboard", true, -0.55], ["B_fixed", false, 0.55]]:
		var l := Label3D.new(); l.text = txt; l.font = f; l.font_size = 64; l.pixel_size = 0.0012; l.outline_size = 20
		l.text_direction = TextServer.DIRECTION_RTL
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if bool(spec[1]) else BaseMaterial3D.BILLBOARD_DISABLED
		l.no_depth_test = true
		m.interior.add_child(l)
		l.global_position = base + cam.global_transform.basis.x * float(spec[2]) + Vector3(0, 0.25, 0)
		if not bool(spec[1]): l.look_at(cam.global_position, Vector3.UP); l.rotate_y(PI)   # face the camera squarely
		l.name = String(spec[0])
	var cl := CanvasLayer.new(); m.add_child(cl)
	var lb2 := Label.new(); lb2.text = txt; lb2.add_theme_font_override("font", f); lb2.add_theme_font_size_override("font_size", 40)
	lb2.text_direction = Control.TEXT_DIRECTION_RTL; lb2.language = "ar"
	lb2.position = Vector2(40, 620); cl.add_child(lb2)
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("/tmp/al/anime-life/rtl_compare.png")
	print("RTLPROBE saved; string length %d" % txt.length())
	quit()
