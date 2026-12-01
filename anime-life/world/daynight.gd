extends Node
# Day/night clock. Interpolates Hotaru's half-hour keyframes (data/daynight_cycle.json) into the sun/moon light, ambient, fog and background,
# and drives the far-field street lamps (FarField.set_lamp_hour). No sky panorama, stars or moon mesh yet: the background stays a flat colour.
# Energies are scaled to the current daytime look (sun 0.6, ambient 0.45 at noon-ish).
const SUN_SCALE := 0.4
const AMB_SCALE := 0.45
var main: Node
var hour := 9.0
var hour_seconds := 60.0   # real seconds per game hour (24 min per day)
var rows: Array = []
var _last_lamp := -1.0

func _ready() -> void:
	var f := FileAccess.open("res://data/daynight_cycle.json", FileAccess.READ)
	if f != null: rows = JSON.parse_string(f.get_as_text())["rows"]
	if OS.get_environment("AL_HOUR") != "": hour = float(OS.get_environment("AL_HOUR"))
	if OS.get_environment("AL_HSEC") != "": hour_seconds = maxf(0.1, float(OS.get_environment("AL_HSEC")))
	apply()

func _process(delta: float) -> void:
	hour = fposmod(hour + delta / hour_seconds, 24.0)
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
	if main.inside_kind != "": return   # interiors keep their own light and fog
	var sun: DirectionalLight3D = main.sun; var env: Environment = main.env
	var rot := Vector3()
	for k in 3: rot[k] = rad_to_deg(lerp_angle(deg_to_rad(float(a[1][k])), deg_to_rad(float(b[1][k])), t))
	sun.rotation_degrees = rot
	sun.light_color = _col(a[2], b[2], t)
	sun.light_energy = lerpf(float(a[3]), float(b[3]), t) * SUN_SCALE
	env.ambient_light_color = _col(a[4], b[4], t)
	var araw := lerpf(float(a[5]), float(b[5]), t)
	env.ambient_light_energy = araw * lerpf(0.9, AMB_SCALE, clampf((araw - 0.5) / 0.5, 0.0, 1.0))   # night ambient lifted so streets stay readable
	var fc := _col(a[6], b[6], t)
	env.fog_light_color = fc; env.background_color = fc
	env.fog_density = lerpf(float(a[7]), float(b[7]), t)
