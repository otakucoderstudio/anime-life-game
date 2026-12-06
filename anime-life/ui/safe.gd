extends RefCounted
# Where the UI may start on a phone. The status bar and the camera cutout sit at the top of the screen, and on a
# landscape phone a cutout can eat the left edge as well, so anything pinned to the top corner has to start below
# whatever the system reserves. DisplayServer reports the safe area in physical window pixels while the UI is laid out
# in logical ones, so the two are scaled by the ratio between them.
# AL_SAFE_TOP / AL_SAFE_LEFT force an inset in logical pixels: a desktop has no notch, so this is how the inset layout
# gets looked at without a phone in hand.
const MIN_MARGIN := 24.0

static func insets(n: Node) -> Vector2:
	var m := Vector2(MIN_MARGIN, MIN_MARGIN)
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if n != null and n.is_inside_tree() and win.x > 0 and win.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var vs: Vector2 = n.get_viewport().get_visible_rect().size
		m.x = maxf(m.x, float(safe.position.x) * vs.x / float(win.x) + 8.0)
		m.y = maxf(m.y, float(safe.position.y) * vs.y / float(win.y) + 8.0)
	var ft := OS.get_environment("AL_SAFE_TOP")
	if ft != "": m.y = maxf(m.y, float(ft))
	var fl := OS.get_environment("AL_SAFE_LEFT")
	if fl != "": m.x = maxf(m.x, float(fl))
	return m
