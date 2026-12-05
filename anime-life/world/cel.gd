extends Node
# Cel shading pass (Genshin-style lighting) for the High and Ultra tiers.
# Uses StandardMaterial3D's built-in toon diffuse and toon specular, which GL Compatibility supports: no extra draws,
# no extra passes, no new shaders. Economy and Balanced keep their original materials, and a tier change back restores them.
# Materials are changed in place and their first values are remembered so they can be restored.
const SPEC_BOOST := 0.0     # toon specular is left off the base; only the diffuse band is toon
var _orig: Dictionary = {}  # StandardMaterial3D -> [diffuse_mode, specular_mode]
var _queue: Array = []
var active := false
var _hull_mat: ShaderMaterial
# Characters: their own toon + rim ShaderMaterial. StandardMaterial3D's built-in rim and backlight do nothing in the GL
# Compatibility renderer (measured: 0 pixels changed with rim 1.0 and backlight energy 2.0), so the rim has to come from
# a shader. One draw per surface, same as before: the material is swapped, not added as a pass.
const CHAR_SHADER := """shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_tex = true;
uniform bool use_vcol = false;
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.66, 1.0);
uniform float rim_amount = 0.6;
uniform float rim_power = 4.0;
void fragment() {
	vec4 c = vec4(1.0);
	if (has_tex) { c = texture(albedo_tex, UV); }
	c *= albedo_color;
	if (use_vcol) { c.rgb *= COLOR.rgb; }
	ALBEDO = c.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// Weight the rim by how bright the surface is: on near-black cloth a full rim reads as an orange outline along every
	// crease, which looks like a bug. Bright hair, skin and shirt keep the full edge.
	float lum = clamp(dot(ALBEDO, vec3(0.3, 0.6, 0.1)), 0.0, 1.0);
	EMISSION = rim_color.rgb * pow(f, rim_power) * rim_amount * (0.25 + 0.75 * lum);
}
"""
const CHAR_SHADER_A := """shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_disabled, depth_prepass_alpha;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool has_tex = true;
uniform bool use_vcol = false;
uniform float alpha_cut = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.66, 1.0);
uniform float rim_amount = 0.6;
uniform float rim_power = 4.0;
void fragment() {
	vec4 c = vec4(1.0);
	if (has_tex) { c = texture(albedo_tex, UV); }
	c *= albedo_color;
	if (use_vcol) { c.rgb *= COLOR.rgb; }
	ALBEDO = c.rgb;
	ALPHA = c.a;
	if (alpha_cut > 0.0) { ALPHA_SCISSOR_THRESHOLD = alpha_cut; }
	ROUGHNESS = 0.9;
	SPECULAR = 0.05;
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// Weight the rim by how bright the surface is: on near-black cloth a full rim reads as an orange outline along every
	// crease, which looks like a bug. Bright hair, skin and shirt keep the full edge.
	float lum = clamp(dot(ALBEDO, vec3(0.3, 0.6, 0.1)), 0.0, 1.0);
	EMISSION = rim_color.rgb * pow(f, rim_power) * rim_amount * (0.25 + 0.75 * lum);
}
"""
var _char_sh: Shader
var _char_sh_a: Shader
var _char_mat: Dictionary = {}     # StandardMaterial3D -> ShaderMaterial built from it
var _char_swapped: Dictionary = {} # MeshInstance3D -> [[surface, original override material], ...]
const HULLS_PER_FRAME := 3
var _hull_todo: Array = []
var hull_usec := 0              # total time spent building hull meshes (for measuring)
var _hull_cache: Dictionary = {}  # source Mesh -> smoothed hull Mesh
# Outline: inverted hull. The mesh is drawn again with front faces culled, pushed out along SMOOTHED normals (normals
# averaged over vertices that share a position, so hard-edged buildings do not split into cracks). Width grows with
# distance so the line stays about 2 px at any range. Only buildings (under Lots) and characters get it, High and Ultra only.
const HULL_SHADER := """shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
uniform vec4 ink : source_color = vec4(0.09, 0.06, 0.12, 1.0);
uniform float px = 3.0;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	VERTEX += normalize(NORMAL) * px * 0.0016 * max(clip.w, 0.5);
}
void fragment() { ALBEDO = ink.rgb; }
"""

func _ready() -> void:
	var sh := Shader.new(); sh.code = HULL_SHADER
	_hull_mat = ShaderMaterial.new(); _hull_mat.shader = sh
	_char_sh = Shader.new(); _char_sh.code = CHAR_SHADER
	_char_sh_a = Shader.new(); _char_sh_a.code = CHAR_SHADER_A
	Quality.changed.connect(_on_quality)
	get_tree().node_added.connect(_on_added)
	_on_quality.call_deferred()

func _want() -> bool:
	return bool(Quality.cfg().get("cel", false))

func _on_quality() -> void:
	var w := _want()
	if w == active and not w: return
	active = w
	if not w: _char_restore()
	_walk(get_tree().root)

func _on_added(n: Node) -> void:
	if active and n is GeometryInstance3D and n.name != "CelHull": _queue.append(n)

func _process(_dt: float) -> void:
	var built := 0
	while built < HULLS_PER_FRAME and not _hull_todo.is_empty():
		var mi = _hull_todo.pop_front(); built += 1
		if is_instance_valid(mi) and active and mi.get_node_or_null("CelHull") == null: _attach_hull(mi)
	if _queue.is_empty(): return
	var q := _queue; _queue = []
	for n in q:
		if is_instance_valid(n): _geo(n)

func _walk(n: Node) -> void:
	if n is GeometryInstance3D: _geo(n)
	for c in n.get_children(): _walk(c)

func _geo(g: GeometryInstance3D) -> void:
	# Toon shading only for buildings and characters. Sea, sky, glass, cars and everything else keep their own materials.
	if not _toon_scope(g): return
	var ch := _is_character(g)
	_mat(g.material_override)
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh == null or mi.name == "CelHull": return
		_outline_set(mi, active and bool(Quality.cfg().get("outline", false)))
		if ch and active: _char_apply(mi); return   # the character material is the rim shader, not toon on the source
		for i in mi.mesh.get_surface_count():
			_mat(mi.get_surface_override_material(i))
			_mat(mi.mesh.surface_get_material(i))

func _mat(m: Material) -> void:
	if not (m is StandardMaterial3D): return
	var s := m as StandardMaterial3D
	if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return   # glass, decals, foliage cards
	if active:
		if not _orig.has(s): _orig[s] = [s.diffuse_mode, s.specular_mode]
		s.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		s.specular_mode = BaseMaterial3D.SPECULAR_TOON
	elif _orig.has(s):
		var o: Array = _orig[s]
		s.diffuse_mode = o[0]; s.specular_mode = o[1]
		_orig.erase(s)

# A character is any mesh under an actors/ script (the player body and the NPCs): those get the rim shader.
func _is_character(n: Node) -> bool:
	var p := n
	while p != null:
		var sc = p.get_script()
		if sc != null and String(sc.resource_path).begins_with("res://actors/"): return true
		p = p.get_parent()
	return false

# Swap a character's surfaces to the rim shader, remembering what each surface had so a tier change back can undo it.
func _char_apply(mi: MeshInstance3D) -> void:
	if _char_swapped.has(mi) or mi.mesh == null: return
	var orig: Array = []
	for i in mi.mesh.get_surface_count():
		var src := mi.get_surface_override_material(i)
		if src == null: src = mi.mesh.surface_get_material(i)
		if not (src is StandardMaterial3D): continue
		orig.append([i, mi.get_surface_override_material(i)])
		mi.set_surface_override_material(i, _char_mat_for(src as StandardMaterial3D))
	if orig.is_empty(): return
	_char_swapped[mi] = orig

func _char_mat_for(s: StandardMaterial3D) -> ShaderMaterial:
	if _char_mat.has(s): return _char_mat[s]
	var sm := ShaderMaterial.new()
	sm.shader = _char_sh_a if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else _char_sh
	sm.set_shader_parameter("albedo_tex", s.albedo_texture)
	sm.set_shader_parameter("albedo_color", s.albedo_color)
	sm.set_shader_parameter("has_tex", s.albedo_texture != null)
	sm.set_shader_parameter("use_vcol", s.vertex_color_use_as_albedo)
	sm.set_shader_parameter("alpha_cut", s.alpha_scissor_threshold if s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0)
	_char_mat[s] = sm
	return sm

func _char_restore() -> void:
	for mi in _char_swapped:
		if not is_instance_valid(mi): continue
		for e in _char_swapped[mi]:
			mi.set_surface_override_material(e[0], e[1])
	_char_swapped.clear()

func _toon_scope(n: Node) -> bool:
	return _wants_outline(n) or String(n.name).begins_with("Blocks_")

func _wants_outline(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p.name == "Lots": return true
		var sc = p.get_script()
		if sc != null and String(sc.resource_path).begins_with("res://actors/"): return true
		p = p.get_parent()
	return false

func _hull_for(mesh: Mesh) -> Mesh:
	if _hull_cache.has(mesh): return _hull_cache[mesh]
	var out := ArrayMesh.new()
	for si in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES: continue
		var a: Array = mesh.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		if v.size() == 0 or nrm.size() != v.size(): continue
		var sum := {}
		for i in v.size():
			var k := Vector3i((v[i] * 1000.0).round())
			sum[k] = (sum[k] if sum.has(k) else Vector3.ZERO) + nrm[i]
		var sn := PackedVector3Array(); sn.resize(v.size())
		for i in v.size():
			sn[i] = (sum[Vector3i((v[i] * 1000.0).round())] as Vector3).normalized()
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = sn; arr[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_hull_cache[mesh] = out
	return out

func _outline_set(mi: MeshInstance3D, on: bool) -> void:
	var h := mi.get_node_or_null("CelHull")
	if not on:
		if h != null: h.queue_free()
		return
	if h != null or mi.mesh == null or not _wants_outline(mi): return
	# Skinned characters: the hull copies vertices but not the skeleton, so it would stay in bind pose while the body animates.
	if mi.skin != null or not mi.skeleton.is_empty(): return
	if not _hull_cache.has(mi.mesh):
		# building a hull is CPU work per source mesh: spread it over frames (HULLS_PER_FRAME) instead of one load hitch
		if not _hull_todo.has(mi): _hull_todo.append(mi)
		return
	_attach_hull(mi)

func _attach_hull(mi: MeshInstance3D) -> void:
	var t0 := Time.get_ticks_usec()
	var hm := _hull_for(mi.mesh)
	hull_usec += Time.get_ticks_usec() - t0
	if hm.get_surface_count() == 0: return
	var o := MeshInstance3D.new(); o.name = "CelHull"; o.mesh = hm; o.material_override = _hull_mat
	o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(o)
