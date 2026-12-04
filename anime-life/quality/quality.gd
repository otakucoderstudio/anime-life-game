extends Node
# Quality tiers. Every cost knob lives here so the budget is controlled from one place.
# 0 Economy (target 30 fps phones), 1 Balanced, 2 High. No fps claims: use tests/budget.gd for draws and triangles.
const TIERS := [
	{"name":"Economy","render_h":720,"shadows":false,"draw_dist":70.0,"outline":false,"int_shadows":false,"int_ambient":0.85,"cars":3,"parked":0,"npcs":4,"water":"lite"},
	{"name":"Balanced","render_h":900,"shadows":true,"draw_dist":110.0,"outline":false,"int_shadows":true,"int_ambient":0.7,"cars":6,"parked":0,"npcs":8,"water":"lite"},
	{"name":"High","render_h":0,"shadows":true,"draw_dist":160.0,"outline":true,"int_shadows":true,"int_ambient":0.6,"cars":10,"parked":0,"npcs":14,"water":"full","bus_v11":true},
	# Ultra: the top tier (in the Quality cycle since v6). No phone budget, size is no limit. Extra knobs: msaa (0,2,4,8), shadow_size (directional atlas px), shadow_dist (m),
	# splits (1..4), soft (soft shadow filter 0..5), glow, filmic tonemap, colour grade. GL Compatibility has no SSAO/SSR/SDFGI; those are not used.
	{"name":"Ultra","render_h":0,"shadows":true,"draw_dist":240.0,"outline":true,"int_shadows":true,"int_ambient":0.6,"cars":14,"parked":0,"npcs":20,"water":"full","bus_v11":true,"water_foam2":true,
		"msaa":4,"shadow_size":4096,"shadow_dist":110.0,"splits":4,"soft":4,"glow":false,"filmic":false,"grade":true},
]
const CYCLE := 4 # tiers the Quality button cycles through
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
	var vp := get_viewport()
	if vp != null: vp.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}.get(int(TIERS[tier].get("msaa", 0)), Viewport.MSAA_DISABLED)
	var ss: int = int(TIERS[tier].get("shadow_size", 2048))
	RenderingServer.directional_shadow_atlas_set_size(ss, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(TIERS[tier].get("soft", 2)) as RenderingServer.ShadowQuality)
	changed.emit()
func cfg() -> Dictionary:
	return TIERS[tier]

# Debug labels: the red "PLACEHOLDER: <area>" signs the far field and the generated interiors put in the world while
# the real content is missing. They are for my own desktop passes only. Nothing sets AL_PLACEHOLDERS on a phone, so a
# release APK never shows one.
func debug_labels() -> bool:
	return OS.has_environment("AL_PLACEHOLDERS")
