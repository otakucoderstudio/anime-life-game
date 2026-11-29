extends Node
# Quality tiers. Every cost knob lives here so the budget is controlled from one place.
# 0 Economy (target 30 fps phones), 1 Balanced, 2 High. No fps claims: use tests/budget.gd for draws and triangles.
const TIERS := [
	{"name":"Economy","scale":0.6,"shadows":false,"draw_dist":70.0,"outline":false,"cars":3,"npcs":4},
	{"name":"Balanced","scale":0.8,"shadows":true,"draw_dist":110.0,"outline":false,"cars":6,"npcs":8},
	{"name":"High","scale":1.0,"shadows":true,"draw_dist":160.0,"outline":true,"cars":10,"npcs":14},
]
var tier := 0
signal changed
func _ready():
	var t := OS.get_environment("AL_TIER")
	set_tier(int(t) if t != "" else (0 if OS.has_feature("mobile") else 1))
func set_tier(t:int):
	tier = clampi(t, 0, TIERS.size() - 1)
	get_viewport().scaling_3d_scale = float(TIERS[tier].scale)
	changed.emit()
func cfg() -> Dictionary:
	return TIERS[tier]
