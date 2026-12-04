extends Node
# Cel shading pass (Genshin-style lighting) for the High and Ultra tiers.
# Uses StandardMaterial3D's built-in toon diffuse and toon specular, which GL Compatibility supports: no extra draws,
# no extra passes, no new shaders. Economy and Balanced keep their original materials, and a tier change back restores them.
# Materials are changed in place and their first values are remembered so they can be restored.
const SPEC_BOOST := 0.0     # toon specular is left off the base; only the diffuse band is toon
var _orig: Dictionary = {}  # StandardMaterial3D -> [diffuse_mode, specular_mode]
var _queue: Array = []
var active := false

func _ready() -> void:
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
	if active and n is GeometryInstance3D: _queue.append(n)

func _process(_dt: float) -> void:
	if _queue.is_empty(): return
	var q := _queue; _queue = []
	for n in q:
		if is_instance_valid(n): _geo(n)

func _walk(n: Node) -> void:
	if n is GeometryInstance3D: _geo(n)
	for c in n.get_children(): _walk(c)

func _geo(g: GeometryInstance3D) -> void:
	_mat(g.material_override)
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh == null: return
		for i in mi.mesh.get_surface_count():
			_mat(mi.get_surface_override_material(i))
			_mat(mi.mesh.surface_get_material(i))

func _mat(m: Material) -> void:
	if not (m is StandardMaterial3D): return
	var s := m as StandardMaterial3D
	if active:
		if not _orig.has(s): _orig[s] = [s.diffuse_mode, s.specular_mode]
		s.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		s.specular_mode = BaseMaterial3D.SPECULAR_TOON
	elif _orig.has(s):
		var o: Array = _orig[s]
		s.diffuse_mode = o[0]; s.specular_mode = o[1]
		_orig.erase(s)
