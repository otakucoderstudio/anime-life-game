extends Node
# Quality tiers. Every cost knob lives here so the budget is controlled from one place.
# 0 Economy (target 30 fps phones), 1 Balanced, 2 High. No fps claims: use tests/budget.gd for draws and triangles.
const TIERS := [
	{"name":"Economy","fxaa":1,"render_h":720,"shadows":true,"draw_dist":70.0,"outline":false,"int_shadows":false,"int_ambient":0.85,"cars":3,"parked":0,"npcs":4,"water":"lite","shadow_dist":26.0,"shadow_size":2048,"contact_shadow":true},
	{"name":"Balanced","fxaa":1,"render_h":900,"shadows":true,"draw_dist":110.0,"outline":false,"int_shadows":true,"int_ambient":0.7,"cars":6,"parked":0,"npcs":8,"water":"lite","contact_shadow":true},
	{"name":"High","fxaa":1,"render_h":0,"shadows":true,"draw_dist":160.0,"outline":true,"int_shadows":true,"int_ambient":0.6,"cars":10,"parked":0,"npcs":14,"water":"full","bus_v11":true,"contact_shadow":true},
	# Ultra: the top tier (in the Quality cycle since v6). No phone budget, size is no limit. Extra knobs: msaa (0,2,4,8), shadow_size (directional atlas px), shadow_dist (m),
	# splits (1..4), soft (soft shadow filter 0..5), glow, filmic tonemap, colour grade. GL Compatibility has no SSAO/SSR/SDFGI; those are not used.
	{"name":"Ultra","render_h":0,"shadows":true,"draw_dist":240.0,"outline":true,"int_shadows":true,"int_ambient":0.6,"cars":14,"parked":0,"npcs":20,"water":"full","bus_v11":true,"water_foam2":true,
		"fxaa":1,"msaa":4,"shadow_size":4096,"shadow_dist":110.0,"splits":4,"soft":4,"glow":false,"filmic":false,"grade":true},
]
const CYCLE := 4 # tiers the Quality button cycles through
const PROFILE := "user://quality.json"
const FPS_FLOOR := 22.0        # below this for SLOW_S seconds the automatic tier drops one step
const SLOW_S := 4.0
var tier := 0
var manual := false            # the player chose this tier on the Quality button: auto never overrides it
var auto_dropped := 0          # steps the frame-rate fallback took this session
var pinned := false            # AL_TIER set: a test or a screenshot pass owns the tier, the fallback stays out
var _slow_t := 0.0
var _fps_t := 0.0
var _fps_n := 0
signal changed

# How many people the street shows. -1 follows the quality tier; 0 to 3 is the player's own pick, which wins over the
# tier and is what the settings screen changes. Kept here because it is a cost knob and because the phone settings app
# needs it without reaching into the world.
const PEOPLE_LABELS := ["none", "few", "normal", "many"]
var people := -1
var perf_overlay := false      # frame time / draws / triangles line on the HUD, off unless he turns it on
signal people_changed
# How far the third-person camera sits behind the player, in metres of the scene he is walking through. 0 is the
# shipped 2.857. Kept here rather than in player.gd so it survives a relaunch on a phone and can be changed without
# touching code - the point of it is that he can try 3.5 and 4.5 and say which one he wants.
# TEMPORARY, AND LABELLED SO: the Cam button that drives this is a test affordance, not a feature. It exists so the
# distance can be judged on a real phone by the person who has to live with it. A decision is owed once he has
# picked one - either the choice becomes a settings entry, or the button goes and the number is hardcoded. A game
# should not ship a camera-distance button unless the game is about cameras. Do not let this quietly become part of
# the HUD by being left alone.
const CAM_DISTS := [2.857, 3.5, 4.5, 5.5]
var cam := 0
signal cam_changed

func cam_pick(i: int) -> void:
	cam = clampi(i, 0, CAM_DISTS.size() - 1)
	_save_manual()
	cam_changed.emit()

func cam_dist() -> float:
	return float(CAM_DISTS[clampi(cam, 0, CAM_DISTS.size() - 1)])

# Loose props (world/props.gd). They spawn asleep, so the knob is not about frame cost while a room is quiet - it is the
# escape hatch: AL_PROPS=0 removes them from every room if a phone turns out to be unable to afford even a settled body.
func props_on() -> bool:
	return OS.get_environment("AL_PROPS") != "0"

func perf_pick(on: bool) -> void:
	perf_overlay = on
	_save_manual()

func people_pick(n: int) -> void:
	people = clampi(n, 0, PEOPLE_LABELS.size() - 1)
	_save_manual()
	people_changed.emit()

func people_label() -> String:
	return "auto (%s)" % PEOPLE_LABELS[_people_for_tier()] if people < 0 else PEOPLE_LABELS[people]

func _people_for_tier() -> int:
	# A FRESH INSTALL MUST NOT OPEN ON AN EMPTY STREET. Tier 0 (Economy) used to map to PEOPLE_LABELS[0] = "none", so a
	# default install asked for PICK_COUNT[0] = 0 pedestrians and the town shipped looking dead. The lowest tier now asks
	# for "few" (3 bodies): fewer people on a weak phone, not none. "none" is still available as the player's own pick.
	return clampi(maxi(tier, 1), 0, PEOPLE_LABELS.size() - 1)

func _ready():
	_load_manual()
	var t := OS.get_environment("AL_TIER")
	pinned = t != ""
	if t != "":
		set_tier(int(t))                  # a test or a desktop pass pins the tier
	elif manual:
		set_tier(tier)                    # the player's own choice from last time
	elif OS.has_feature("mobile"):
		var mi := OS.get_memory_info()
		_auto_set(auto_tier_for(OS.get_processor_count(), int(int(mi.get("physical", 0)) / (1024 * 1024))))
	else:
		_auto_set(1)                      # desktop: Balanced, as before

# The tier a phone gets on its own: measured from the device, never from the name of the model.
# Four cores or under 2.6 GB is the floor the game runs on; eight cores with a 6 GB phone reaches High.
# Android reports less than the nominal RAM, so a 6 GB phone measures about 5.5 GB: the bar is 4 GB, not 6.
func auto_tier_for(cores: int, ram_mb: int) -> int:
	var c := maxi(cores, 1)
	var low_ram := ram_mb > 0 and ram_mb < 2600   # 0 = the platform would not tell us, so cores decide alone
	if c <= 4 or low_ram: return 0
	if c <= 6 or (ram_mb > 0 and ram_mb < 4000): return 1
	return 2

func _auto_set(t: int) -> void:
	set_tier(t)

# The Quality button: the player may pick any tier on any device, including High and Ultra on a weak phone.
# On a phone the choice is saved so the automatic pick does not undo it on the next launch. A desktop run keeps
# starting at Balanced, which is what every desktop test and screenshot pass expects.
func pick(t: int) -> void:
	manual = true
	if OS.has_feature("mobile"): _save_manual()
	set_tier(t)

func _load_manual() -> void:
	if not FileAccess.file_exists(PROFILE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
	if d is Dictionary and d.has("people"):
		people = clampi(int(d["people"]), -1, PEOPLE_LABELS.size() - 1)
	if d is Dictionary and d.has("perf"):
		perf_overlay = bool(d["perf"])
	if d is Dictionary and d.has("cam"):
		cam = clampi(int(d["cam"]), 0, CAM_DISTS.size() - 1)
	if d is Dictionary and d.has("tier") and bool(d.get("manual", false)):
		tier = clampi(int(d["tier"]), 0, TIERS.size() - 1); manual = true

func _save_manual() -> void:
	var f := FileAccess.open(PROFILE, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify({"tier": tier, "manual": manual, "people": people, "perf": perf_overlay, "cam": cam}))

# Frame-rate fallback: an automatic tier that cannot hold FPS_FLOOR for SLOW_S seconds drops one step, twice at
# most, and never below Economy. A tier the player picked is left alone.
func note_fps(dt: float) -> void:
	_fps_t += dt; _fps_n += 1
	if _fps_t < 1.0: return
	var fps: float = float(_fps_n) / _fps_t
	_fps_t = 0.0; _fps_n = 0
	if manual or pinned or tier <= 0 or auto_dropped >= 2: return
	if fps < FPS_FLOOR:
		_slow_t += 1.0
		if _slow_t >= SLOW_S:
			_slow_t = 0.0; auto_dropped += 1
			set_tier(tier - 1)
	else:
		_slow_t = 0.0

func _process(dt: float) -> void:
	note_fps(dt)
func set_tier(t:int):
	tier = clampi(t, 0, TIERS.size() - 1)
	var c := cfg()
	# GL Compatibility (Godot 4.3) has no 3D resolution scale, so the tier sets the render height through the
	# viewport stretch: the whole frame is drawn at render_h and scaled up (0 = native resolution).
	var rh: int = int(c.render_h)
	var win := get_window()
	if win != null: win.content_scale_size = Vector2i(int(round(rh * 16.0 / 9.0)), rh) if rh > 0 else Vector2i.ZERO
	var vp := get_viewport()
	if vp != null: vp.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}.get(int(c.get("msaa", 0)), Viewport.MSAA_DISABLED)
	# FXAA on every tier, including Economy: it is one fullscreen pass and it is the only thing that resolves the
	# stair balusters' thin vertical edges in this renderer (gl_compatibility has no TAA). Measured on the street with
	# traffic, llvmpipe: +2.90 ms mean, +4.59 ms worst. Explicit key per tier so any tier can turn it off in the table.
	if vp != null: vp.screen_space_aa = int(c.get("fxaa", 0))
	var ss: int = int(c.get("shadow_size", 2048))
	RenderingServer.directional_shadow_atlas_set_size(ss, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(int(c.get("soft", 2)) as RenderingServer.ShadowQuality)
	changed.emit()
# High on a phone: the same look, at a phone's cost. Shadows, outlines and full water stay, but the shadow map drops
# from a 2048 atlas to 1024 (4x fewer shadow texels, and the shadow pass is the one pass that redraws the whole street)
# and its reach from 40 m to 30 m, the frame is drawn at 720p (for a 720x1600 phone in landscape that is its own pixel
# count, 1600x720, so it is not an upscale), and the moving traffic is cut to what the Honor X6c holds.
# Desktop High is untouched: native resolution, 2048 atlas, 40 m shadows, 10 cars, 14 NPCs.
# AL_MOBILE lets a desktop test walk the phone path, the same way AL_TIER pins a tier.
const MOB_HIGH := {"render_h": 720, "cars": 6, "npcs": 8, "shadow_size": 1024, "shadow_dist": 30.0}
func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.get_environment("AL_MOBILE") == "1"
func cfg() -> Dictionary:
	var c: Dictionary = TIERS[tier]
	if tier == 2 and is_mobile():
		var m := c.duplicate()
		for k in MOB_HIGH: m[k] = MOB_HIGH[k]
		return m
	return c

# Debug labels: the red "PLACEHOLDER: <area>" signs the far field and the generated interiors put in the world while
# the real content is missing. They are for my own desktop passes only. Nothing sets AL_PLACEHOLDERS on a phone, so a
# release APK never shows one.
func debug_labels() -> bool:
	return OS.has_environment("AL_PLACEHOLDERS")
