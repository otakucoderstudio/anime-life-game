extends Node
# The leaf test itself, against files whose answer is known: the informal and east town kit doors carry a real leaf node,
# the towers carry a painted door merged into the facade surface. Same instrument, same run.
func _ready():
	var s = load("res://world/shells.gd").new()
	for f in ["informal3/inf_door_w100", "easttown/et_door_w100", "towers/tower_g_11m_v1_4", "towers/tower_g_11m_v1_4_s0975", "towers/tower_g_14m_v1_4", "towers/tower_g_14m_v1_4_s0975", "towers/tower_g_17m_v1_4", "towers/tower_g_17m_v1_4_s0975", "towers/tower_g_20m_v1_4", "towers/tower_g_20m_v1_4_s0975", "towers/tower_g_23m_v1_4", "towers/tower_g_23m_v1_4_s0975"]:
		print("LEAFCHECK %-28s facade leaf node: %s" % [f, str(s.facade_leaf("res://assets/models/%s.glb" % f))])
	s.free()
	get_tree().quit(0)
