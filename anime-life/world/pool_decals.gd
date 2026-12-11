extends Node3D
# CAFE LIGHT POOL DECALS. Seven quads, 28 vertices, 14 triangles, one surface, one material, one draw call: three pools on
# the service counter and four on the tables, from Hotaru's spec (POOL_DECALS), measured against the room that exists.
#
# WHY QUADS AND NOT LIGHT. Seven extra OmniLight3D would cost far more than seven transparent quads on a phone, and the
# pools have to sit in fixed places on fixed surfaces, which is what a decal is for.
#
# THE NUMBERS ARE MEASURED, NOT ASSUMED. The service counter's collision box is x -3.38..2.15, z 1.57..2.20, top 1.030 m;
# the four table tops are 0.80 x 0.80 at 0.750 m, centred (-2.35,-1.95) (-0.90,-1.95) (-2.35,0.30) (-0.90,0.30). Her
# counter quads span z 1.665..2.105, which is 95 mm clear of both faces, and her table quads are 30 mm inside each table
# edge on purpose: the soft texture reaches zero alpha at the quad edge, so the pool fades out on the top rather than over
# the arris. Do not scale a table quad to 0.80 - that grows the visible pool by the same 30 mm and puts the fade on the edge.
#
# WINDING. Culling is off, so the corner order cannot make a pool disappear whichever way the renderer winds a front face.
const SOFT_TEX := "res://assets/textures/cafe/pool_soft_128.png"
const COUNTER_TOP := 1.030        # measured from the counter's collision box
const TABLE_TOP := 0.750          # measured from the table collision boxes
const LIFT := 0.010               # metres above the surface, so the decal never z-fights the top it lies on
const PEAK_ALPHA := 0.35          # her number

# surface, centre x, centre z, size x, size z
const QUADS := [
	["counter", -2.45, 1.885, 0.90, 0.44],
	["counter", -1.00, 1.885, 0.90, 0.44],
	["counter", 0.45, 1.885, 0.90, 0.44],
	["table", -2.35, -1.95, 0.74, 0.74],
	["table", -0.90, -1.95, 0.74, 0.74],
	["table", -2.35, 0.30, 0.74, 0.74],
	["table", -0.90, 0.30, 0.74, 0.74],
]

func build() -> bool:
	if OS.get_environment("AL_POOLS") == "0": return false
	var tex = load(SOFT_TEX)
	if tex == null: return false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in QUADS:
		var y: float = (COUNTER_TOP if String(q[0]) == "counter" else TABLE_TOP) + LIFT
		var cx: float = float(q[1]); var cz: float = float(q[2])
		var w: float = float(q[3]); var d: float = float(q[4])
		var v0 := Vector3(cx - w * 0.5, y, cz + d * 0.5)
		var v1 := Vector3(cx + w * 0.5, y, cz + d * 0.5)
		var v2 := Vector3(cx + w * 0.5, y, cz - d * 0.5)
		var v3 := Vector3(cx - w * 0.5, y, cz - d * 0.5)
		# her vertex order and UVs, stated in the spec so nobody has to guess
		_vert(st, v0, Vector2(0, 1))
		_vert(st, v1, Vector2(1, 1))
		_vert(st, v2, Vector2(1, 0))
		_vert(st, v0, Vector2(0, 1))
		_vert(st, v2, Vector2(1, 0))
		_vert(st, v3, Vector2(0, 0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(1, 1, 1, PEAK_ALPHA)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# MIX, not premultiplied: with the premultiplied mode the albedo alpha is ignored and the pool came out as a flat white
	# disc. MIX multiplies the texture alpha by the albedo alpha, which is what her 0.35 peak needs.
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED   # a decal never writes depth
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED    # it is light, not a lit surface: the room light must not dim it
	mat.no_depth_test = false
	var mi := MeshInstance3D.new()
	mi.name = "PoolDecals"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return true

func _vert(st: SurfaceTool, v: Vector3, uv: Vector2) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(uv)
	st.add_vertex(v)
