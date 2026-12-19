extends Node
# CAFE INTERIOR PASS - PHASE ONE, ITEMS 1 TO 6. Puts Hotaru's textures and palette on the room's existing shell.
#
# WHY THIS EXISTS AT ALL. interior_cafe_v31 is one mesh, one surface, one material, and it has no texture and no UVs:
# every colour in the room is baked into vertex colours (measured: 765 distinct vertex colours, 43,146 vertices). There
# is nothing to "re-author", so the room is classified, projected and repainted here, at load, on the mesh that is
# already there.
#
# WHAT IT COSTS. Three materials and three draw calls instead of the shell's one, which is inside the ten draw calls of
# headroom on the Economy tier (the room was 30 draws of 40 for the whole scene before this). Her plan was one material
# and one atlas; that needs an atlas packer and a tiled-in-atlas shader for the plaster and the floor, and it is not
# worth the extra machinery while three draw calls are free. Nothing here adds a triangle: the trim mesh and the pool
# decals are separate pieces of work.
#
# VERTEX COLOURS. The surfaces that get a texture are flattened to white, because albedo is texture multiplied by vertex
# colour and the room's existing shading would quietly tint her palette. The surfaces that stay untextured carry their
# palette colour IN the vertex colour, which is why they need no texture and no extra material.
#
# THE FLOOR IS AT y = -0.12 AND THE STREET TERRAIN IS AT y = 0. Measured. Anything that draws the floor on its own has
# to know that, and the floor material has no depth trick to hide behind.
# HOW TO WRITE A CLASS IN THIS ROOM: KEY IT ON GEOMETRY, NEVER ON A TRIANGLE COUNT. This file took three attempts at the
# wall class because each test was checked against how many triangles it caught rather than against the render. The wall is
# a handful of large faces with most of the triangles near it belonging to furniture, so 464 "wall" triangles was the whole
# wall and 2,473 was the wall plus every shelf and chair in front of it. Both numbers looked reasonable and one was wrong.
# Render the room and look at it before believing a count.
const WALL_M := 2.00        # metres per repeat of the wall plaster (Hotaru's scale)
const FLOOR_M := 1.20       # metres per repeat of the floor grid (2x2 of 600 mm tiles, grout on the repeat)
const WALL_EDGE := 0.45     # a wall triangle is one within this of the inner wall plane: chairs and tables are vertical too
const BAND_H := 0.90        # wainscot line, real-world 90 cm
# The four cafe tables, measured: 0.80 x 0.80 m, top at 0.75 m, at these centres. Hotaru's rule is that a horizontal
# surface inside a table footprint at 0.70-0.90 m is a table top and anything else at that height is a seat, which is
# why height alone put the table tops in the seat class.
const TABLES := [Vector2(-2.35, -1.95), Vector2(-0.90, -1.95), Vector2(-2.35, 0.30), Vector2(-0.90, 0.30)]
const TABLE_HALF := 0.40
const TABLE_TOL := 0.02
const WALL_PLANE := 0.09     # metres from the inner wall plane
const WALL_FACE_AREA := 0.003 # m2: a wall face is bigger than this, a bottle on a shelf is not
const PLASTER_LUM := 0.30    # below this a wall triangle is something hung on the wall (board, frame, picture) and keeps its colour

# Hotaru's palette, as specified. Values are hers, not invented.
const PAL := {
	"ceiling": "e3ded3",
	"wall_upper": "dcd5c7",
	"wall_band": "4a3a2e",
	"counter_wood": "6b4a38",
	"counter_top": "c9c2b6",
	"table_top": "6b4a38",   # her furniture walnut: she has no table class, so the tables follow the counter body
	"board": "232b29",
	"seat": "b9868a",
	"seat_frame": "5a4334",
	"pendant_outer": "5c3330",
	"pendant_inner": "d6c3a1",
	"other": "9a938a",       # anything not classified: keep it close to the room's own value so it does not shout
}
const FLOOR_TEX := "res://assets/textures/cafe/floor_var_lifted.png"
const WALL_TEX := "res://assets/textures/cafe/wall_plaster_2m_1024.png"

var built := false
var classes := {}            # class name -> triangle count, for the report and for tuning

# Paint the room. Returns false when there is no shell to paint (a placeholder room, or AL_INTERIOR_TEX=0).
func apply(room: Node3D) -> bool:
	if OS.get_environment("AL_INTERIOR_TEX") == "0": return false
	var shell: MeshInstance3D = null
	for n in room.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name).contains("interior_"):
			shell = n
			break
	if shell == null or shell.mesh == null or shell.mesh.get_surface_count() == 0: return false
	var arr := shell.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	if idx.size() < 3: return false
	var hx: float = room.hx
	var hz: float = room.hz
	# Pass one: classify every triangle and remember what it was. Nothing is written yet, because the wall class needs
	# the wall's own dominant colour before it can tell plaster from a framed picture hung on it.
	var src_col: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr.size() > Mesh.ARRAY_COLOR and arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var tri_cls := PackedStringArray()
	var tri_ctr := PackedVector3Array()
	var tri_nrm := PackedVector3Array()
	var wall_cols: Array = []
	var i := 0
	while i + 2 < idx.size():
		var a := verts[idx[i]]; var b := verts[idx[i + 1]]; var c := verts[idx[i + 2]]
		var nrm := (b - a).cross(c - a).normalized()
		var ctr := (a + b + c) / 3.0
		var area: float = 0.5 * (b - a).cross(c - a).length()
		var cls := _classify(nrm, ctr, hx, hz, area)
		tri_cls.append(cls); tri_ctr.append(ctr); tri_nrm.append(nrm)
		if cls == "wall_upper" and src_col.size() > 0:
			wall_cols.append(src_col[idx[i]])
		i += 3
	# Which wall triangles are plaster, and which are things hung on a wall. Colour statistics over the wall triangles did
	# not settle it: the median came back walnut and the mode came back a dark brown, because a cafe wall carries a lot of
	# brown furniture at the same heights. What separates them is value: the plaster is light and near-neutral, while
	# boards, frames, pictures and shelves are dark or saturated. So the plaster is painted, everything else keeps the
	# colour the shell gave it.
	var st_floor := SurfaceTool.new(); st_floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_wall := SurfaceTool.new(); st_wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_pal := SurfaceTool.new(); st_pal.begin(Mesh.PRIMITIVE_TRIANGLES)
	# THE GLOWING FACES GET THEIR OWN PASS. The pendant and wall-light faces were landing in the palette pass by accident -
	# they are not classified as anything, so they fell through to "own" and kept the shell's bright vertex colour. That
	# made them impossible to separate from the walls when the room needs to dim: one material drew both. They are their own
	# mesh here, with the SAME material and the SAME original colour, so the open room draws exactly as before, and the
	# palette pass is free to take a multiplier without touching a lamp. The test is colour AND height: a bright face at
	# y >= 2.15 is a fixture; the bright faces lower down in this kit are not lamps and stay where they were.
	var st_glow := SurfaceTool.new(); st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glow_tris := 0
	classes.clear()
	var kept_own := 0
	var t := 0
	while t < tri_cls.size():
		var cls: String = tri_cls[t]
		var ctr: Vector3 = tri_ctr[t]
		var nrm: Vector3 = tri_nrm[t]
		var i0 := t * 3
		if cls == "wall_upper" and src_col.size() > 0:
			var sc: Color = src_col[idx[i0]]
			var lum: float = 0.2126 * sc.r + 0.7152 * sc.g + 0.0722 * sc.b
			if lum < PLASTER_LUM:
				cls = "own"
				kept_own += 1
		classes[cls] = int(classes.get(cls, 0)) + 1
		var glow := false
		if src_col.size() > 0 and ctr.y >= 2.15:
			var gc: Color = src_col[idx[i0]]
			glow = gc.r > 0.85 and gc.g > 0.70 and gc.b < 0.78 and (gc.r - gc.b) > 0.20
		var st: SurfaceTool = st_pal
		if cls == "floor": st = st_floor
		elif cls == "wall_upper": st = st_wall
		# ONLY A FACE THE PALETTE PASS WOULD HAVE DRAWN MAY MOVE. A fixture face that the classifier gave to the textured
		# wall pass was being flattened to white and textured there, and moving it here would change how the open room looks -
		# which is the one thing this change must not do. So the split happens after the class decides, and only out of the
		# palette pass.
		if glow and st == st_pal: st = st_glow; glow_tris += 1
		# THE HEX GOES IN UNCONVERTED. Measured, unshaded, on the counter: raw #6B4A38 in the vertex colour reads back as
		# #6B4A37 on screen, while the same hex converted to linear first reads back as #230D04. So the vertex colour path
		# is sRGB in and sRGB out on this renderer, and converting is a double conversion that darkens every palette colour
		# by about 2.2 in linear - which is what made the whole room dark and the counter near black, not the lighting.
		var col: Color = Color(String(PAL.get(cls, PAL["other"])))
		for k in 3:
			var v := verts[idx[i0 + k]]
			var uv := Vector2.ZERO
			if st == st_floor:
				uv = Vector2(v.x / FLOOR_M, v.z / FLOOR_M)
			elif st == st_wall:
				if absf(nrm.z) >= absf(nrm.x): uv = Vector2(v.x / WALL_M, v.y / WALL_M)
				else: uv = Vector2(v.z / WALL_M, v.y / WALL_M)
			st.set_uv(uv)
			st.set_normal(nrm)
			# textured surfaces are flattened to white; a palette surface carries its colour, and a surface that keeps its
			# own colour carries the shell's original vertex colour, because albedo is texture times vertex colour and the
			# props' colour lives there and nowhere else
			if st == st_glow: st.set_color(src_col[idx[i0 + k]] if src_col.size() > 0 else Color(1, 1, 1))
			elif st != st_pal: st.set_color(Color(1, 1, 1))
			elif (cls == "own" or cls == "other") and src_col.size() > 0: st.set_color(src_col[idx[i0 + k]])
			else: st.set_color(col)
			st.add_vertex(v)
		t += 1
	print("kept_own=", kept_own)
	if OS.get_environment("AL_DIAG") == "1":
		var pale := 0
		var zones := {}
		var t2 := 0
		while t2 < tri_cls.size():
			var c2: String = tri_cls[t2]
			var i2 := t2 * 3
			var sc2: Color = src_col[idx[i2]]
			var l2: float = 0.2126 * sc2.r + 0.7152 * sc2.g + 0.0722 * sc2.b
			if l2 > 0.45:
				pale += 1
				var ctr2: Vector3 = tri_ctr[t2]
				var key := "%s y%.2f" % [c2, snappedf(ctr2.y, 0.25)]
				zones[key] = int(zones.get(key, 0)) + 1
			t2 += 1
		print("pale tris=", pale, " zones=", zones)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = load(FLOOR_TEX)
	fm.texture_repeat = true
	fm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wm := StandardMaterial3D.new()
	wm.albedo_texture = load(WALL_TEX)
	wm.texture_repeat = true
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pm := StandardMaterial3D.new()
	pm.vertex_color_use_as_albedo = true
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	# the room floor sits at y = -0.10 and the street terrain at y = 0: lifted to the walk surface so the terrain cannot
	# cover it, which is what the tile test had to do to see the floor at all
	var floor_mesh := st_floor.commit()
	_add(room, "TexFloor", floor_mesh, fm)
	var fi := room.get_node_or_null("TexFloor") as MeshInstance3D
	if fi != null: fi.position = Vector3(0, 0.14, 0)
	_add(room, "TexWall", st_wall.commit(), wm)
	_add(room, "TexPalette", st_pal.commit(), pm)
	_add(room, "TexGlow", st_glow.commit(), pm)
	print("glow tris=", glow_tris)
	shell.visible = false
	built = true
	return true

func _add(room: Node3D, nm: String, mesh: ArrayMesh, mat: Material) -> void:
	if mesh == null or mesh.get_surface_count() == 0: return
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	room.add_child(mi)

# One triangle, one class. Order matters: the board and the counter are inside the room and would otherwise be called
# walls or seats.
func _classify(nrm: Vector3, ctr: Vector3, hx: float, hz: float, area: float) -> String:
	# horizontal surfaces
	if nrm.y > 0.75:
		if ctr.y > 2.90: return "ceiling"
		if ctr.y < 0.20: return "floor"
		if absf(ctr.y - 1.03) < 0.06: return "counter_top"
		if absf(ctr.y - 0.95) < 0.06: return "counter_top"
		if ctr.y > 0.70 and ctr.y < 0.90:
			for t in TABLES:
				if absf(ctr.x - t.x) <= TABLE_HALF + TABLE_TOL and absf(ctr.z - t.y) <= TABLE_HALF + TABLE_TOL:
					return "table_top"
			return "seat"
		return "other"
	# downward-facing: only the room's own ceiling is up there. Everything below it is the underside of furniture, and
	# painting those cream is what turned the chairs and the stool frames pale grey.
	if nrm.y < -0.75: return "ceiling" if ctr.y > 2.90 else "own"
	# vertical surfaces
	var near_wall: bool = absf(ctr.x) > hx - WALL_EDGE or absf(ctr.z) > hz - WALL_EDGE
	# Plaster is a wall face: on the inner wall plane (hx and hz ARE the inner clear face, measured) and big enough to be
	# wall rather than a bottle standing on a shelf. Anything else inside the band is something in front of the wall and
	# keeps the colour the shell gave it.
	var on_plane: bool = absf(hx - absf(ctr.x)) < WALL_PLANE or absf(hz - absf(ctr.z)) < WALL_PLANE
	if near_wall and ctr.y > BAND_H and not (on_plane and area > WALL_FACE_AREA): return "own"
	if near_wall:
		if ctr.y < BAND_H: return "wall_band"
		return "wall_upper"
	# the counter body, by footprint
	if ctr.z > 1.50 and ctr.z < 2.25 and ctr.x > -3.45 and ctr.x < 2.20 and ctr.y < 1.10: return "counter_wood"
	return "other"
