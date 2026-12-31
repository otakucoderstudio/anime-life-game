extends Node
# Day/night clock. Interpolates Hotaru's half-hour keyframes (data/daynight_cycle.json) into the sun/moon light, ambient, fog and background,
# and drives the far-field street lamps (FarField.set_lamp_hour). Night sky: a star sphere (stars_night.png) and the moon (moon_real + glow) follow the camera;
# they are hidden by day and indoors, so daytime draw calls are unchanged (at night: +1 stars, +1 moon, +1 glow).
# Energies are scaled to the current daytime look (sun 0.6, ambient 0.45 at noon-ish).
const SUN_SCALE := 0.4
const AMB_SCALE := 0.45
# Night palette. Hotaru's keyframes are a cool blue moonlit night; the street lamps are sodium amber, so the ambient
# and the fog are pulled toward warm at night while the moon light itself stays cool. Day and dusk are untouched.
# The street runs along Z, so a sun near 0 or 180 degrees of azimuth lights it down its length. The keys were built
# with the sun crossing the street at dawn and dusk, and below about 22 degrees of elevation the buildings on the sun
# side put the whole road in shade: at 07:00 and 17:30 there is no direct sun on the road, so the player casts no
# shadow there no matter what the shadow map does (measured: near road 59.0 at 10/15/20 degrees, 92.0 at 25).
# One constant shift of the whole azimuth curve puts 07:00 at -22.5 and 17:30 at -180, so the sun rises at one end of
# the street and sets at the other and the road is lit at both. THE VALUE IS SET BY THE DUSK KEY, NOT THE DAWN ONE:
# 17:30 is only 10.2 degrees up and tolerates almost no off-axis error - an offset of -75 lights 07:00 and loses the
# entire evening (near road unchanged at 51.8). If the dusk keyframe's elevation ever changes, re-derive this, do not
# keep it.
const AZIMUTH_OFFSET := -97.5
const AZIMUTH_AFTERNOON := 90.0
# The sun's share of (sun + ambient) where the ambient was carrying the frame. See the block that uses it.
const SUN_SHARE := 0.58
const NIGHT_AMBIENT := Color(0.27, 0.19, 0.14)   # lifted 2026-12-16: 0.19/0.13/0.10 left the pavement and the shopfronts near-black at 23:00
const NIGHT_FOG := Color(0.10, 0.065, 0.045)
var main: Node
var hour := 9.0
# How much sky is in the air: 1 in full day, 0 at night, taken from the cycle's own ambient key so a room and the street
# outside always agree on what time it is. Interiors read this to decide whether they are lit by the day or by their lamps.
var daylight := 1.0
var hour_seconds := 60.0   # real seconds per game hour (24 min per day)
var rows: Array = []
var _last_lamp := -1.0
const SKY_R := 450.0
var sky: Node3D
var grad: MeshInstance3D   # vertical gradient dome: the day sky, and the band the fog fades into
var grad_mat: ShaderMaterial
var stars_mi: MeshInstance3D
var stars_mat: StandardMaterial3D
var moon: Node3D
var glow: MeshInstance3D

func _make_sky() -> void:
	sky = Node3D.new(); sky.name = "NightSky"; sky.top_level = true; add_child(sky)
	var sm := SphereMesh.new(); sm.radius = SKY_R; sm.height = SKY_R * 2.0; sm.radial_segments = 32; sm.rings = 16
	stars_mat = StandardMaterial3D.new(); stars_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stars_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; stars_mat.cull_mode = BaseMaterial3D.CULL_FRONT
	stars_mat.albedo_texture = load("res://assets/sky/stars_night.png"); stars_mat.fog_enabled = false; stars_mat.no_depth_test = false
	stars_mat.disable_receive_shadows = true
	stars_mi = MeshInstance3D.new(); stars_mi.mesh = sm; stars_mi.material_override = stars_mat; stars_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stars_mi.extra_cull_margin = 16384.0; sky.add_child(stars_mi)
	var moon_ps := load("res://assets/models/daynight/moon_real.glb") as PackedScene
	if moon_ps == null:
		# A resource that is not there yet - a first headless run, before the import has caught up - must not leave a
		# half-built sky behind. Dropping the partial node and clearing `sky` lets the next frame build it again.
		# Keeping it left `grad` null, and the update then wrote to a null every frame, which is what killed every
		# headless probe: "Invalid assignment of property or key 'visible' ... on a base object of type 'Nil'".
		sky.queue_free(); sky = null
		return
	moon = moon_ps.instantiate(); sky.add_child(moon)
	var mm := StandardMaterial3D.new(); mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mm.vertex_color_use_as_albedo = true; mm.fog_enabled = false; mm.albedo_color = Color(1.7, 1.7, 1.6)
	for g in moon.find_children("*", "GeometryInstance3D", true, false):
		g.material_override = mm; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.extra_cull_margin = 16384.0
	moon.scale = Vector3.ONE * (SKY_R * 0.93 * 0.035 / 10.0)
	var q := QuadMesh.new(); q.size = Vector2(1, 1) * SKY_R * 0.035 * 2.0 * 4.0
	var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; gm.albedo_texture = load("res://assets/sky/moon_glow.png"); gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.fog_enabled = false; gm.no_depth_test = false; gm.render_priority = -1
	glow = MeshInstance3D.new(); glow.mesh = q; glow.material_override = gm; glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; glow.extra_cull_margin = 16384.0; sky.add_child(glow)
	# Vertical gradient sky. The environment can only draw one flat colour, which is why the far end of the street had
	# nothing to fade into: the fog ran to the same blue as the wall behind it and stopped. A dome on the same
	# camera-following node as the stars gives the sky two bands instead of one, and the horizon band is written from
	# the cycle's own background colour every frame, so the fog and the sky are the same colour where they meet.
	var gmat := ShaderMaterial.new()
	gmat.shader = Shader.new()
	gmat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
uniform vec3 horizon_color : source_color = vec3(0.72, 0.84, 0.95);
uniform vec3 zenith_color : source_color = vec3(0.37, 0.55, 0.87);
uniform float band = 1.00;
void fragment() {
	float h = clamp(normalize(VERTEX).y, 0.0, 1.0);
	ALBEDO = mix(horizon_color, zenith_color, pow(h, band));
}
"""
	grad_mat = gmat
	var gsm := SphereMesh.new(); gsm.radius = SKY_R * 0.97; gsm.height = SKY_R * 1.94; gsm.radial_segments = 32; gsm.rings = 24
	grad = MeshInstance3D.new(); grad.name = "SkyGradient"; grad.mesh = gsm; grad.material_override = gmat
	grad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; grad.extra_cull_margin = 16384.0
	grad.visible = false
	sky.add_child(grad)
	sky.visible = false

func _sky_update() -> void:
	if sky == null: _make_sky()
	if sky == null: return   # the sky is not there yet; writing to it would error every frame
	var night := hour >= 18.0 or hour < 6.0
	var a := 0.0
	if hour >= 19.8 or hour < 4.5: a = 1.0
	elif hour >= 18.5: a = (hour - 18.5) / 1.3
	elif hour < 5.5: a = (5.5 - hour)
	a = clampf(a, 0.0, 1.0)
	var cam: Camera3D = main.player.cam if main.player != null else null
	sky.visible = cam != null and main.inside_kind == ""
	if not sky.visible: return
	grad.visible = true
	sky.global_position = cam.global_position
	var night_only := a > 0.01 or night
	stars_mi.visible = false; moon.visible = false; glow.visible = false
	if not night_only: return
	stars_mat.albedo_color = Color(1, 1, 1, a)
	stars_mi.visible = a > 0.01 and Quality.tier >= 1
	var dir: Vector3 = main.sun.global_transform.basis.z   # direction to the light source (the light looks along -Z)
	var up := night and dir.y > 0.05
	moon.visible = up and Quality.tier >= 2   # the 5k-tri moon mesh only at High and Ultra; lower tiers keep the glow disc
	glow.visible = up
	if up:
		moon.position = dir * SKY_R * 0.93; glow.position = dir * SKY_R * 0.92
		moon.look_at(moon.global_position + dir, Vector3.UP if absf(dir.y) < 0.999 else Vector3.RIGHT)

func _ready() -> void:
	var f := FileAccess.open("res://data/daynight_cycle.json", FileAccess.READ)
	if f != null: rows = JSON.parse_string(f.get_as_text())["rows"]
	if OS.get_environment("AL_HOUR") != "": hour = float(OS.get_environment("AL_HOUR"))
	if OS.get_environment("AL_HSEC") != "": hour_seconds = maxf(0.1, float(OS.get_environment("AL_HSEC")))
	apply()

var _acc := 0.0   # apply() writes the sun and ~10 Environment properties, and every write marks the environment dirty:
                  # at 60 s per game hour a frame changes the hour by 1/3600, so 10 Hz looks the same and costs a sixth
func _process(delta: float) -> void:
	hour = fposmod(hour + delta / hour_seconds, 24.0)
	_acc += delta
	if _acc < 0.1: return
	_acc = 0.0
	apply()

func _col(a: Array, b: Array, t: float) -> Color:
	return Color(a[0], a[1], a[2]).lerp(Color(b[0], b[1], b[2]), t)

func apply() -> void:
	if rows.is_empty() or main == null: return
	var i: int = int(floor(hour * 2.0)) % rows.size()
	var j: int = (i + 1) % rows.size()
	var t: float = hour * 2.0 - floor(hour * 2.0)
	var a: Array = rows[i]; var b: Array = rows[j]
	if main.far_field != null and absf(hour - _last_lamp) > 0.02:
		_last_lamp = hour; main.far_field.set_lamp_hour(hour)
	if main.night_lights != null: main.night_lights.set_hour(hour)
	_sky_update()
	var araw := lerpf(float(a[5]), float(b[5]), t)
	daylight = clampf((araw - 0.50) / 0.50, 0.0, 1.0)   # the cycle's ambient key is 0.50 all night and 1.00 at noon
	if main.inside_kind != "":   # interiors keep their own fog, but not their own hour
		if main.has_method("apply_interior_light"): main.apply_interior_light()
		return
	var sun: DirectionalLight3D = main.sun; var env: Environment = main.env
	var rot := Vector3()
	for k in 3: rot[k] = rad_to_deg(lerp_angle(deg_to_rad(float(a[1][k])), deg_to_rad(float(b[1][k])), t))
	# THE AFTERNOON SUN CROSSES THE STREET. The approved look puts the 16:30 sun at 29.85 deg elevation, which the
	# cycle already gives it, and -75 deg azimuth instead of -165. Rotating the whole path by that +90 also moves
	# dawn, and the street crop shows the cost: 07:00 falls 95.6 -> 61.9, because the morning sun then sits behind
	# the buildings on the other side of the road. So the rotation ramps in over the late morning, where the sun is
	# high enough that azimuth does not matter (12:00 measured 97.7 -> 95.9), and holds through the evening, which
	# improves 16:30 89.7 -> 99.9 and 18:00 47.1 -> 55.8. Sunrise stays exactly where it was.
	rot.y += AZIMUTH_OFFSET + AZIMUTH_AFTERNOON * clampf((hour - 9.0) / 4.0, 0.0, 1.0)
	sun.rotation_degrees = rot
	sun.light_color = _col(a[2], b[2], t)
	sun.light_energy = lerpf(float(a[3]), float(b[3]), t) * SUN_SCALE
	env.ambient_light_color = _col(a[4], b[4], t)
	env.ambient_light_energy = araw * lerpf(3.2, AMB_SCALE, clampf((araw - 0.5) / 0.5, 0.0, 1.0))
	# THE SUN LEADS WHERE THE AMBIENT WAS CARRYING THE FRAME. At 16:30 the ambient was 1.084 against a sun of 0.552, so
	# nothing in the street could be in shade: a shadow only removes the sun's share, and the sun was the smaller term.
	# The total is held and only the share moves - the sun takes 0.58 of it where the ambient was ahead - and the share
	# eases back to the cycle's own by 18:00, so sunrise and sunset are untouched. Measured at 16:30: the shadow side of
	# the left facade 135 -> 121, road 94 -> 95, sky 96 -> 96; 12:00 and 18:00 unchanged to the unit.
	var total: float = sun.light_energy + env.ambient_light_energy
	var own: float = sun.light_energy / maxf(total, 0.000001)
	var w: float = clampf((18.0 - hour) / 1.0, 0.0, 1.0)
	var share: float = lerpf(own, maxf(own, SUN_SHARE), w)
	sun.light_energy = total * share
	env.ambient_light_energy = total * (1.0 - share)   # night ambient lifted so streets stay readable
	var fc := _col(a[6], b[6], t)
	var night_w := clampf((0.75 - araw) / 0.45, 0.0, 1.0)   # 0 by day, 1 at night: the ambient key is 0.5 at night
	if night_w > 0.001:
		env.ambient_light_color = env.ambient_light_color.lerp(NIGHT_AMBIENT, night_w * 0.85)
		env.background_color = fc.lerp(NIGHT_FOG, night_w * 0.35)   # the sky keeps most of its blue; only its horizon warms
		fc = fc.lerp(NIGHT_FOG, night_w * 0.85)
		# The 3.2 -> 4.0 night lift rides on night_w so it is EXACTLY 1.0 at any hour the old curve called day. Putting 4.0
		# straight into the lerp above leaked into the 13:00 frame (+1.9 mean, 48% of pixels +3..8): the lerp weight only
		# reaches 1.0 when araw hits 1.0, so a midday araw just under 1.0 kept a slice of the night multiplier.
		env.ambient_light_energy *= lerpf(1.0, 4.0 / 3.2, night_w)
	# The fog colour is the sky's own horizon colour, not a separate keyframe: distance then desaturates into what is
	# actually behind it instead of into a second, slightly different blue. In daylight that is the background colour
	# itself; at night the warm horizon blend is already in it, so fog and sky stay one colour through the whole cycle.
	env.fog_light_color = Color(lerp(env.background_color.r, 0.93, 0.55), lerp(env.background_color.g, 0.95, 0.55), lerp(env.background_color.b, 0.97, 0.45))
	# The dome's two bands: the horizon is the same colour the fog ends in, the zenith is that colour with the red
	# pulled down and the blue kept, so the sky deepens with altitude without a second palette to keep in sync.
	if grad_mat != null:
		var horizon: Color = env.background_color
		var hc := Vector3(lerp(horizon.r, 0.76, 0.42), lerp(horizon.g, 0.70, 0.42), lerp(horizon.b, 0.58, 0.42))
		grad_mat.set_shader_parameter("horizon_color", hc)
		env.fog_light_color = Color(hc.x, hc.y, hc.z)
		# 0.34/0.36/0.80 left the zenith almost as pale as the horizon, so at eye level the sky was one wash. Pulling
		# the red and green down further and keeping the blue gives the dome a range the camera can actually see.
		grad_mat.set_shader_parameter("zenith_color", Vector3(horizon.r * 0.26, horizon.g * 0.30, horizon.b * 0.72))
	env.fog_density = lerpf(float(a[7]), float(b[7]), t)
