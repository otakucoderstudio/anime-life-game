extends Node
# Quality tiers. Every cost knob lives here so the budget is controlled from one place.
# 0 Economy (target 30 fps phones), 1 Balanced, 2 High. No fps claims: use tests/budget.gd for draws and triangles.
const TIERS := [
	{"name":"Economy","render_h":720,"shadows":false,"draw_dist":70.0,"outline":false,"int_shadows":false,"int_ambient":0.85,"cars":3,"parked":0,"npcs":4,"water":"lite"},
	{"name":"Balanced","render_h":900,"shadows":true,"draw_dist":110.0,"outline":false,"int_shadows":true,"int_ambient":0.7,"cars":6,"parked":0,"npcs":8,"water":"lite"},
	{"name":"High","render_h":0,"shadows":true,"draw_dist":160.0,"outline":true,"int_shadows":true,"int_ambient":0.6,"cars":10,"parked":0,"npcs":14,"water":"full","bus_v11":true},
	# Ultra: opt-in only (AL_TIER=3), not in the Quality button cycle. Desktop use, over the phone budget.
	{"name":"Ultra","render_h":0,"shadows":true,"draw_dist":240.0,"outline":true,"int_shadows":true,"int_ambient":0.6,"cars":14,"parked":0,"npcs":20,"water":"full","bus_v11":true,"water_foam2":true},
]
const CYCLE := 3 # tiers the Quality button cycles through (Ultra excluded)
var tier := 0
signal changed
func _ready():
	var t := OS.get_environment("AL_TIER")
	set_tier(int(t) if t != "" else (0 if OS.has_feature("mobile") else 1))
func set_tier(t:int):
	tier = clampi(t, 0, TIERS.size() - 1)
	# GL Compatibility (Godot 4.3) has no 3D resolution scale, so the tier sets the render height through the
	# viewport stretch: the whole frame is drawn at render_h and scaled up (0 = native resolution).
	var rh: int = int(TIERS[tier].render_h)
	var win := get_window()
	if win != null: win.content_scale_size = Vector2i(int(round(rh * 16.0 / 9.0)), rh) if rh > 0 else Vector2i.ZERO
	changed.emit()
func cfg() -> Dictionary:
	return TIERS[tier]
