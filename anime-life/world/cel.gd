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
	Quality.changed.connect(_on_quality)
	get_tree().node_added.connect(_on_added)
	_on_quality.call_deferred()

func _want() -> bool:
	return bool(Quality.cfg().get("cel", false))

func _on_quality() -> void:
	var w := _want()
	if w == active and not w: return
	active = w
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
	_mat(g.material_override)
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh == null or mi.name == "CelHull": return
		_outline_set(mi, active and bool(Quality.cfg().get("outline", false)))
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
