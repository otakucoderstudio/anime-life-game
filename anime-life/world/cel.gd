# CEL SHADING APPLIER. Walks the scene once and replaces each opaque StandardMaterial3D surface with a ShaderMaterial
# built from shaders/cel.gdshader, carrying that surface's own albedo colour and texture across. Nothing in the assets
# changes and nothing that already has a custom shader is touched.
#
# THE GROUND IS LEFT ALONE ON PURPOSE: #595's ground shader is a ShaderMaterial already, and the applier skips anything
# that is not a StandardMaterial3D, so the ground, the fog, the sky and the building-base darkening are untouched.
extends Node

const SHADER := preload("res://shaders/cel.gdshader")

var applied := 0          # surfaces converted, for the log

static func enabled_for_tier(t: int) -> bool:
	# OFF ON THE BOTTOM TWO TIERS. Cel shading is a per-fragment cost on every lit surface in the street, and the two
	# tiers a weak phone actually runs must keep the look they were measured with. Ultra and High get it.
	return t >= 2

func apply_to(root: Node, env: Environment = null) -> int:
	if root == null: return 0
	var n := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null: continue
		for s in mesh.get_surface_count():
			var m: Material = mesh.surface_get_material(s)
			if m == null or not (m is StandardMaterial3D): continue          # custom shaders stay as they are
			var std := m as StandardMaterial3D
			if std.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue   # glass, foliage cards, decals
			if std.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: continue   # already flat by intent
			var sm := ShaderMaterial.new()
			sm.shader = SHADER
			sm.set_shader_parameter("albedo", std.albedo_color)
			sm.set_shader_parameter("has_tex", std.albedo_texture != null)
			if std.albedo_texture != null: sm.set_shader_parameter("albedo_tex", std.albedo_texture)
			(mi as MeshInstance3D).set_surface_override_material(s, sm)
			n += 1
	if env != null:
		# THE RAMP NEEDS THE SUN TO CARRY THE FRAME. With the environment's flat ambient at its normal energy the sun's
		# contribution is a small part of what a wall receives, and a stepped sun over a dominant flat ambient is a
		# no-op the eye cannot see (measured: 19% of pixels moved, the look did not). The ambient is dropped here, not
		# in main.gd, so it travels with the pass and turns off with it.
		env.ambient_light_energy = minf(env.ambient_light_energy, 0.22)
	applied = n
	print("CEL: %d surfaces cel-shaded under %s" % [n, root.name])
	return n
