extends CanvasLayer
# FRAME TIME ON THE PHONE. Quality.perf_overlay is the switch (phone Settings app) and until now nothing read it, so the
# toggle flipped a flag that drew nothing. The tier decision needs milliseconds on the X6c and no headless run produces
# them, so this puts a mean over the last 30 frames, the renderer's draw and primitive counts, and the world hour in the
# top-left corner. Off by default: it costs nothing until the switch is on.
const WINDOW := 30
var _label: Label
var _acc := 0.0
var _n := 0

func _ready() -> void:
	layer = 128
	name = "PerfOverlay"
	# READABLE ON A PHONE, not four-pixel text: the size follows the viewport, so 21 px at 720p becomes about 32 px at 1080p.
	var vh: float = get_viewport().get_visible_rect().size.y
	var px: int = int(maxf(20.0, round(vh * 0.030)))
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", px)
	_label.position = Vector2(round(vh * 0.022), round(vh * 0.018))
	_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 5)
	_label.visible = false
	add_child(_label)
	if OS.get_environment("AL_PERF") != "":
		Quality.perf_overlay = true   # test hook only, so a frame can be shot with the readout on

func _process(delta: float) -> void:
	var on: bool = Quality.perf_overlay
	_label.visible = on
	if not on:
		_acc = 0.0; _n = 0
		return
	_acc += delta
	_n += 1
	if _n < WINDOW: return
	var ms: float = _acc * 1000.0 / float(_n)
	var draws: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var tris: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var hour := -1.0
	var host: Node = get_parent()
	var dn = host.daynight if (host != null and "daynight" in host) else null
	if dn == null and get_tree().current_scene != null: dn = get_tree().current_scene.get_node_or_null("DayNight")
	if dn != null and "hour" in dn: hour = float(dn.hour)
	_label.text = "%.1f ms   %.0f fps   draws %d   tris %d   %s" % [ms, 1000.0 / ms if ms > 0.0 else 0.0, draws, tris, ("%.0f:00" % hour if hour >= 0.0 else "--")]
	_acc = 0.0; _n = 0
