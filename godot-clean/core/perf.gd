extends CanvasLayer
# Always-on performance overlay: fps, frame time, draw calls, triangles, objects.
# Tap the small "P" button to show/hide. Numbers come from the renderer itself.
var label: Label
var btn: Button
var acc := 0.0
var frames := 0
var worst := 0.0
var shown := true
var rec := false
var rec_t := 0.0
var rec_ms: Array = []
var rec_draws := 0.0
var rec_n := 0
var result := ""

func _ready() -> void:
	layer = 100
	label = Label.new()
	label.position = Vector2(8, 4)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(1, 1, 0.5))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	add_child(label)
	btn = Button.new()
	btn.text = "P"
	btn.custom_minimum_size = Vector2(56, 56)
	btn.position = Vector2(1152 - 64, 648 - 64)
	btn.pressed.connect(func(): shown = not shown; label.visible = shown)
	add_child(btn)

func start_record(sec: float) -> void:
	rec = true; rec_t = sec; rec_ms.clear(); rec_draws = 0.0; rec_n = 0

func _process(dt: float) -> void:
	var ms := dt * 1000.0
	acc += dt; frames += 1; worst = maxf(worst, ms)
	if rec:
		rec_ms.append(ms)
		rec_draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		rec_n += 1
		rec_t -= dt
		if rec_t <= 0.0:
			rec = false
			var sum := 0.0
			for m in rec_ms: sum += m
			var avg := sum / maxf(1.0, float(rec_ms.size()))
			rec_ms.sort()
			var p99: float = rec_ms[int(rec_ms.size() * 0.99)] if rec_ms.size() > 0 else 0.0
			result = "avg %.1f fps | avg %.1f ms | worst 1%% %.1f ms | draws %d | %d frames" % [1000.0 / maxf(avg, 0.01), avg, p99, int(rec_draws / maxf(1.0, float(rec_n))), rec_n]
			print("PERF ", result)
	if acc >= 0.5:
		var r := RenderingServer
		label.text = "%d fps  (worst %.0f ms)\ndraws %d  tris %dk  objs %d\n%s\n%s" % [
			int(frames / acc), worst,
			r.get_rendering_info(r.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			r.get_rendering_info(r.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			r.get_rendering_info(r.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			("TEST RUNNING %.0fs" % rec_t) if rec else "", result]
		acc = 0.0; frames = 0; worst = 0.0
