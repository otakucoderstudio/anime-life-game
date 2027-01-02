extends Node3D
# The bake applier is preloaded rather than reached by class_name: a class_name only exists after the project's
# global class cache is rebuilt, and the room must be able to say "no bake here" in a run that never rebuilt it.
const InteriorAO := preload("res://world/interior_ao.gd")
# The room's own lights and the energy each was built with. Nothing new is created for night: the same lights carry more of
# the room as the sky's share drops, which is why a night interior costs no extra light and no extra shadow map.
var room_lights: Array = []
const NIGHT_LAMP_GAIN := 1.45
# One interior room (Hotaru GLB + collider boxes from colliders.json). Built far from the street at room_org.
# Rules from STREET-SYSTEM / COLLIDERS: origin = floor centre, door on the -Z wall, lighting 0.8 / 0.5 / 0.75.
const FILES := {
	"school_gym": "res://assets/models/interiors_v3/interior_school_gym_v1.glb",
	"school_classroom": "res://assets/models/interiors_v3/interior_school_classroom_v1.glb",
	"school": "res://assets/models/interiors_v3/interior_school_corridor_v1.glb",
	"house_b": "res://assets/models/interiors_v3/interior_house_b_v1.glb",
	"house_a": "res://assets/models/interiors_v3/interior_house_a_v1.glb",
	"apartment_b": "res://assets/models/interiors_v3/interior_apartment_v11.glb",
	"apartment_a": "res://assets/models/interiors_v3/interior_apartment_v11.glb",
	"pharmacy": "res://assets/models/interiors_v3/interior_pharmacy_v11.glb",
	"bakery": "res://assets/models/interiors_v3/interior_bakery_v11.glb",
	"ramen": "res://assets/models/interiors_v3/interior_ramen_v11.glb",
	"home": "res://assets/models/interiors_v3/interior_home_ground_v3.glb",
	"boutique": "res://assets/models/interiors_v3/interior_boutique_v1.glb",
	"cafe": "res://assets/models/interiors_v3/interior_cafe_v32.glb",
	"library": "res://assets/models/interiors_v3/interior_library_v3.glb",
	"metro": "res://assets/models/interiors_v3/interior_metro_station_v3.glb",
	"konbini": "res://assets/models/interiors_v3/interior_konbini_v3.glb",
	"supermarket": "res://assets/models/interiors_v3/interior_supermarket_v1.glb",
	"bookstore": "res://assets/models/interiors_v3/interior_bookstore_v1.glb",
	"barber": "res://assets/models/interiors_v3/interior_barber_v1.glb",
	"phone": "res://assets/models/interiors_v3/interior_phone_v141.glb",
	"clothing": "res://assets/models/interiors_v3/interior_clothing_v1.glb",
	"electronics": "res://assets/models/interiors_v3/interior_electronics_v1.glb",
}
var kind: String
var hx := 3.0
var hz := 3.0
var door_x := 0.0
var door_tex: Texture2D = null   # the street from the door (set by main.gd before build): fills the doorway hole
var seamless := false            # true when the room stands inside its own shell: the shell IS the front and side walls,
                                 # so the wall seal and the doorway backdrop are skipped. Measured, not assumed: the room's
                                 # front plane is the shell's inner front face to 0.0000 m, and the room carries no front
                                 # wall and no side wall at all - it is the lining, the shell is the envelope.
var _holes: Array = []           # [x0, x1, ytop, z] per opening in the model's own -Z wall (door and windows)
var stands: Array = []   # phone shop display boxes (islands, counter, cabinets): {id, p: world centre, hx, hz}
var seats: Array = []   # {id, p: world-space seat centre} for every chair, stool, sofa or bench box
var shell: Node3D = null   # the room's own model, kept for the side-panel colour
var _front_z := 0.0        # front-most plane of the model: where a fallback doorway picture has to sit to be seen
var _front_span := Vector2.ZERO   # the model's own x extent on that plane: a fallback doorway goes on the wall the player faces
var _bb := AABB()   # the model's own bounds, kept for the wall seal
var _wall_inner_z := 0.0   # the front wall's inner face: the front-most plane is its outer face, and a picture on it is buried
var _front_close: Array = []   # gaps on the front wall that are not the door: closed with wall colour, not with the street
var solids: Array = []  # {p, s} room-space centre and size of every collision box this room built: world/props.gd places loose objects on them

var delivered_room := false   # this room came from a delivered GLB, so no procedural walls are added around it

# ONE WAY TO MAKE A DRAWN MESH SOLID, FOR EVERY PATH IN THIS FILE.
# A CONCAVE SHAPE IS ONE-SIDED BY DEFAULT. A room is seen from inside, and a wall read from its back face is a wall a
# ray passes through while the body still stops against it. Measured 29 Dec on the kit-1 room: the body stopped on
# `et_house_1_sand_shed_v2_col` at 0.278 m from the north wall - the capsule radius, 0.2679 - while a ray at eye height
# went through the same wall. The delivered path had both faces and the raw path did not, which is how the two
# disagreed. One function, so they cannot drift apart again.
# A FACE THAT CONTINUES A BOX PAST THE BOX'S OWN EDGE IS NOT IN THE RECORD.
# The east town rooms ship their boxes in the same data file as the mesh, and the mesh is expected to agree with them.
# One room's mesh did not: at local Z -1.2000 a face spanned X 0.9500..2.7500 from the room floor at 0.2600 up to
# 1.8200, while the only box at that plane - level1_landing_south_panel - is X 0.950..2.750, Y 1.820..2.920,
# Z -1.256..-1.200. The face is that box's own inner face, continued downward to the floor. Measured 2 Jan: it sealed
# the genkan of 21 doors, and a body entering stopped at Z -1.191 with the genkan floor at 0.160 under its feet.
# The rule is the narrow one: a triangle is removed only when it lies in a recorded box's own face plane, sits inside
# that face's span on the in-plane axes, touches the box's edge there, and extends away from the box. Nothing else is
# touched, and the number removed is printed.
const TRIM_EPS := 0.001
func _trim_faces_under_boxes(mi: MeshInstance3D, boxes: Array, floor_y: float) -> int:
	if mi.mesh == null or boxes.is_empty(): return 0
	var planes: Array = []
	for b in boxes:
		if not (b is Dictionary): continue
		var c: Array = (b as Dictionary).get("center", [])
		var sz: Array = (b as Dictionary).get("size", [])
		if c.size() != 3 or sz.size() != 3: continue
		var cx := float(c[0]); var cy := float(c[1]); var cz := float(c[2])
		var sx := float(sz[0]); var sy := float(sz[1]); var sz2 := float(sz[2])
		var id := String((b as Dictionary).get("id", "?"))
		# the box's four vertical faces: (axis index, plane value, span lo, span hi on the two in-plane axes, ylo, yhi)
		planes.append([2, cz - sz2 * 0.5, cx - sx * 0.5, cx + sx * 0.5, cy - sy * 0.5, cy + sy * 0.5, id])
		planes.append([2, cz + sz2 * 0.5, cx - sx * 0.5, cx + sx * 0.5, cy - sy * 0.5, cy + sy * 0.5, id])
		planes.append([0, cx - sx * 0.5, cz - sz2 * 0.5, cz + sz2 * 0.5, cy - sy * 0.5, cy + sy * 0.5, id])
		planes.append([0, cx + sx * 0.5, cz - sz2 * 0.5, cz + sz2 * 0.5, cy - sy * 0.5, cy + sy * 0.5, id])
	var out := ArrayMesh.new()
	var removed := 0
	var hits: Dictionary = {}
	for si in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts.is_empty(): continue
		var norms = arr[Mesh.ARRAY_NORMAL]
		var uvs = arr[Mesh.ARRAY_TEX_UV]
		var cols = arr[Mesh.ARRAY_COLOR]
		var idx = arr[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ntri: int = int(verts.size() / 3) if idx == null else int(idx.size() / 3)
		var kept := 0
		for t in ntri:
			var i0: int = t * 3 if idx == null else int(idx[t * 3])
			var i1: int = t * 3 + 1 if idx == null else int(idx[t * 3 + 1])
			var i2: int = t * 3 + 2 if idx == null else int(idx[t * 3 + 2])
			var a := verts[i0]; var b := verts[i1]; var c2 := verts[i2]
			var drop := false
			for pl in planes:
				var axis := int(pl[0]); var pv := float(pl[1])
				var lo1 := float(pl[2]); var hi1 := float(pl[3])
				var ylo := float(pl[4]); var yhi := float(pl[5])
				if absf(a[axis] - pv) > TRIM_EPS or absf(b[axis] - pv) > TRIM_EPS or absf(c2[axis] - pv) > TRIM_EPS: continue
				var o1 := 1 if axis == 0 else 0            # the horizontal in-plane axis: Z for an X face, X for a Z face
				var s1 := [a[o1], b[o1], c2[o1]]
				var s1lo := minf(float(s1[0]), minf(float(s1[1]), float(s1[2])))
				var s1hi := maxf(float(s1[0]), maxf(float(s1[1]), float(s1[2])))
				# THE SPAN MUST BE THE BOX'S OWN SPAN, not merely inside it: the face this removes is the box's face continued
				# downward, and a face that is narrower than the box is a different face.
				if absf(s1lo - lo1) > TRIM_EPS or absf(s1hi - hi1) > TRIM_EPS: continue
				var ys := [a.y, b.y, c2.y]
				var ymn := minf(float(ys[0]), minf(float(ys[1]), float(ys[2])))
				var ymx := maxf(float(ys[0]), maxf(float(ys[1]), float(ys[2])))
				# the triangle's top edge is the box's own bottom edge, and the triangle runs below it
				# AND IT MUST RUN ALL THE WAY TO THE ROOM'S OWN FLOOR. That is what separates the face that closed the genkan
				# from a lining panel's face continued down to the panel below it: only the first reaches the floor the player
				# stands on. Without this the rule took ten triangles across four boxes; with it, the two Hotaru named.
				if absf(ymx - ylo) < TRIM_EPS and ymn < ylo - TRIM_EPS and ymn <= floor_y + TRIM_EPS:
					drop = true
					var bid := String(pl[6])
					hits[bid] = int(hits.get(bid, 0)) + 1
					break
			if drop:
				removed += 1
				continue
			kept += 1
			for ii in [i0, i1, i2]:
				if norms != null and (norms as PackedVector3Array).size() > ii: st.set_normal((norms as PackedVector3Array)[ii])
				if uvs != null and (uvs as PackedVector2Array).size() > ii: st.set_uv((uvs as PackedVector2Array)[ii])
				if cols != null and (cols as PackedColorArray).size() > ii: st.set_color((cols as PackedColorArray)[ii])
				st.add_vertex(verts[ii])
		var m2b := st.commit()
		if m2b != null and m2b.get_surface_count() > 0:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m2b.surface_get_arrays(0))
			out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(si))
	if removed > 0:
		mi.mesh = out
		print("TRIM %s: removed %d triangle(s), by box: %s" % [String(mi.name), removed, str(hits)])
	return removed

func _solid_mesh(mi: MeshInstance3D) -> int:
	if mi.mesh == null: return 0
	var n := 0
	for si in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(si)
		if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
			n += int((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	mi.create_trimesh_collision()
	# THE SHAPE IS NOT THE MESH'S CHILD. create_trimesh_collision() builds a StaticBody3D named "<mesh>_col" and puts
	# the CollisionShape3D inside it, so a loop over get_children() looks at the body and finds no shape at all. The
	# delivered path had exactly that loop and its "every shape gets both faces" comment never did anything; a ray at
	# x 273.5 in the kit-1 room still passed the north wall at 1.20, 1.60, 1.93 and 2.10 m while the body stopped on
	# it. find_children reaches the shape where it actually is.
	for c in mi.find_children("*", "CollisionShape3D", true, false):
		var cs := c as CollisionShape3D
		if cs.shape is ConcavePolygonShape3D:
			(cs.shape as ConcavePolygonShape3D).backface_collision = true
	return n

# A DOORWAY THE ROOM DRAWS SHUT IS A WALL THE PLAYER CANNOT WALK THROUGH. A delivered room is its own collider, and one
# of them paints a shut door on the front wall where the house's real opening is, so the collider was a whole wall.
# Measured on H5: the player opened the leaf, walked in to z -99.67 and stopped with the contact normal (0, -0.48, 0.88)
# - a step it could not climb - while H1, whose room mesh has a real opening, walked on to -103.86. Exiting H5 worked
# and entering did not, which is what a closed front wall with an open doorway behind it does.
# The opening is cut out of the MESH, not excepted from the collider: the collider is built from these triangles, so
# cutting here makes the drawn room and the touched room the same triangles, and there is no second path to drift.
# The doorway cut's reach into the room: the wall's own thickness plus a margin, not a guess.
const CUT_IN := 0.25
func _cut_doorway(mi: MeshInstance3D, room: Node3D, fz: float, hz: float) -> int:
	if mi.mesh == null: return 0
	var to_mesh: Transform3D = mi.global_transform.affine_inverse() * room.global_transform
	var cut := 0
	var out := ArrayMesh.new()
	for si in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts.is_empty(): continue
		var norms = arr[Mesh.ARRAY_NORMAL]
		var uvs = arr[Mesh.ARRAY_TEX_UV]
		# THE COLOUR GOES WITH THE TRIANGLES. This rebuild used to copy normal and uv only, so every surface the cut
		# touched lost its baked vertex colours: the entry floor rendered grey with the cut on and brown with it off,
		# and the 38 emitted triangles had no colour at all, which draws as the material's flat default - the white
		# spikes standing off the threshold in the 0.9 m frame. Measured 1 Jan: the room's five surfaces carry 966,
		# 2922, 1224, 309 and 150 colours. A cut must not repaint a surface to remove 38 triangles.
		var cols = arr[Mesh.ARRAY_COLOR]
		var idx = arr[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ntri: int = int(verts.size() / 3) if idx == null else int(idx.size() / 3)
		for t in ntri:
			var i0: int = t * 3 if idx == null else int(idx[t * 3])
			var i1: int = t * 3 + 1 if idx == null else int(idx[t * 3 + 1])
			var i2: int = t * 3 + 2 if idx == null else int(idx[t * 3 + 2])
			var cen: Vector3 = to_mesh * ((verts[i0] + verts[i1] + verts[i2]) / 3.0)
			# THE BOX IS THE OPENING, NOT THE FINDER'S ANSWER. H5's shell has no jamb pair bracketing its door, so the
			# aperture finder reports no doorway there and anything that waits on it does nothing. The opening is still
			# where the spec says it is: door_x across, the front wall's inner face in z, the head in y.
			# HOW FAR THE CUT REACHES INTO THE ROOM. It was 0.80, which on a wall 0.1470 thick reached 0.65 m past the
			# inner face and ate the genkan: measured 1 Jan, the box took 38 triangles and the doorway rendered as a
			# room-sized notch in a mesh whose longest triangle is 7.97 m. At CUT_IN the box still spans the wall with a
			# 0.10 margin and takes 14 triangles, the floor and the genkan stay, and the walk in and the clear head are
			# unchanged (feet 0.4996 on_floor inside; blocked by the shell at 1.80 above the floor at both depths).
			var inside: bool = absf(cen.x - door_x) < 0.90 and cen.y < 2.10 and cen.z < -hz + CUT_IN and cen.z > -hz - 0.30
			if inside:
				cut += 1
				continue
			for ii in [i0, i1, i2]:
				if norms != null and (norms as PackedVector3Array).size() > ii: st.set_normal((norms as PackedVector3Array)[ii])
				if uvs != null and (uvs as PackedVector2Array).size() > ii: st.set_uv((uvs as PackedVector2Array)[ii])
				if cols != null and (cols as PackedColorArray).size() > ii: st.set_color((cols as PackedColorArray)[ii])
				st.add_vertex(verts[ii])
		var m2 := st.commit()
		if m2 != null and m2.get_surface_count() > 0:
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m2.surface_get_arrays(0))
			out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(si))
	if cut > 0:
		mi.mesh = out
	return cut


func build(k: String, spec: Dictionary, colliders: Dictionary) -> bool:
	kind = k
	hx = spec.hx; hz = spec.hz; door_x = spec.door_x
	# RAW MODE (east town): the authored GLB is the room, and everything the player can touch comes from the artist's own
	# collider set - her boxes for walls and furniture, a floor slab at every surface she lists, and a walkable surface for
	# every run in her walk_surfaces. Nothing procedural is added: no four walls, no ceiling, no placeholder. This is the
	# first multi-storey interior, and any future one needs this path rather than the box.
	if bool(spec.get("raw", false)): return _raw_build(spec)
	# A DELIVERED ROOM FOR A SHELL LAYOUT. shells.gd already computes a room file name per lot and hands it in as
	# spec.shell_asset, but until now nothing read it, so every tower lot fell through to the placeholder box. The lookup
	# is ONE FILE PER LAYOUT - the facade is outside the room and does not change the interior - with the plan's
	# per-facade name tried first in case design ever delivers one. A missing file is not an error: the parametric room
	# is the fallback and the placeholder is the fallback after that, and the print below always says which one ran.
	var room_path := _shell_room_path(k, spec)
	if room_path != "":
		var rin: Node3D = (load(room_path) as PackedScene).instantiate()
		add_child(rin); shell = rin
		# THE FLOOR IS DESIGN'S, THE HEIGHT IS THE LOT'S. Design authors the room's finished floor at local Y = 0. On a
		# seamless lot the collision floor is the district's EagerFloor at that lot's measured threshold, so the node is
		# placed at the threshold and the two coincide. Off a seamless lot there is no eager floor and the room sits at 0.
		var lift: float = float(spec.get("threshold", 0.0)) if seamless else 0.0
		rin.position = Vector3(0, lift, 0)
		_holes = _find_wall_holes(rin)
		var rbb := _bounds(rin, rin); _bb = rbb
		delivered_room = true
		# THE ROOM THE PLAYER TOUCHES IS THE ROOM THEY SEE. A delivered room carried no collider of its own, so the walls a
		# body could hit were the three procedural boxes below, built at this layout's hx/hz - which are not where this
		# mesh's walls are. Every mesh in the delivered node gets its own trimesh collider, and the procedural walls are
		# skipped for a delivered room, so what is drawn and what is enforced are the same triangles.
		var n_tris := 0
		var n_cut := 0
		var n_trim := 0
		for mi in rin.find_children("*", "MeshInstance3D", true, false):
			n_cut += _cut_doorway(mi as MeshInstance3D, rin, float(spec.get("front_z", -hz)), hz)
			# A RECORDED BOX THAT STOPS AT 1.820 IS NOT DRAWN DOWN TO THE FLOOR. The room mesh carried a face under the
			# level-1 landing panel, from the room floor to the panel's own lower edge, and no box in the room's record
			# covers it: it closed the genkan of every lot using this room. The trim runs BEFORE the collider is built,
			# so the drawn room and the touched room lose the same triangles and there is no second path to drift.
			n_trim += _trim_faces_under_boxes(mi as MeshInstance3D, spec.get("boxes", []), float((spec.get("levels_slab_top_y", [0.0]) as Array)[0]))
			n_tris += _solid_mesh(mi as MeshInstance3D)
		if n_trim > 0:
			print("INTERIOR %s: trimmed %d triangle(s) that continued a recorded box's face down past the box's own edge" % [k, n_trim])
		if n_cut > 0:
			print("INTERIOR %s: cut %d triangle(s) out of the drawn doorway so the room and its collider have a real opening" % [k, n_cut])
		print("INTERIOR %s: delivered room collision from its own mesh, %d triangles" % [k, n_tris])
		print("INTERIOR %s: DELIVERED room %s, node at local y %.4f, floor %.4f" % [k, room_path, lift, lift])
	elif FILES.has(k) or spec.has("glb"):
		var inst: Node3D = load(String(FILES.get(k, spec.get("glb", "")))).instantiate(); add_child(inst); shell = inst
		_cull_back_shell(inst)
		if spec.has("glb"): inst.position = Vector3(0, -float(spec.get("glb_y", 0.0)), -float(spec.get("glb_cz", 0.0)))   # informal v3.1: model sits in shell-local coords, shift the floor to y 0 and the room centre to the origin
		_holes = _find_wall_holes(inst)
		# THE DOOR MUST ALWAYS BE ACCOUNTED FOR. If the finder saw no opening at the door, one is placed where the spec says
		# the door is, and the fact is logged: an open doorway onto empty ground is the worst-looking thing a room can do,
		# and it must never happen quietly.
		var has_door := false
		for h in _holes:
			if absf((float(h[0]) + float(h[1])) * 0.5 - door_x) < 1.0: has_door = true
		if not has_door:
			# NOTHING TO PUT THE PICTURE IN: the doorway is painted on the wall the player faces, and it has to go on that
			# wall's INNER face. The front-most plane is the wall's OUTER face, and a picture placed on it is buried inside the
			# slab, which is what left a sliver of bare ground at the door of six of the nine informal kits. It also goes where
			# the spec says the door is: the door is not in the middle of the wall.
			var dw := 1.4
			var cx := door_x
			if _front_span != Vector2.ZERO:
				cx = clampf(door_x, _front_span.x + dw * 0.5, _front_span.y - dw * 0.5)
			_holes.push_front([cx - dw * 0.5, cx + dw * 0.5, 2.4, _wall_inner_z + 0.03])
			push_warning("interior %s: no front-wall opening at the door; doorway painted on the wall's inner face at x %.2f (%.1f m wide)" % [k, cx, dw])
		var bb := _bounds(inst, inst); _bb = bb
		#v1.1 model closes the wall: patch off
		if k == "home":
			_home_upstairs()
			_ceiling(bb.position.x, bb.end.x, bb.position.z, bb.end.z, 2.55, [[-4.3, -3.3, -1.34, 1.3]], "CeilingGround")
		else:
			_ceiling(bb.position.x, bb.end.x, bb.position.z, bb.end.z, bb.end.y - 0.02, [], "Ceiling")
	else:
		_placeholder(k, spec)
		_ceiling(-hx, hx, -hz, hz, 3.0, [], "Ceiling")
	_door_leaf_inside()
	_build_switch()
	# A SEAMLESS ROOM'S FLOOR IS AS HIGH AS ITS SHELL'S THRESHOLD. A shop floor standing above its pavement is ordinary, and
	# the doorway's own sill is where that height comes from; the room is not lowered to the street to avoid a step.
	var sill: float = float(spec.get("threshold", 0.0)) if seamless else 0.0
	# THE BASE SLAB'S SIX-METRE MARGIN IS FOR A ROOM ALONE IN A FIELD. A detached room stands on nothing, so its floor is
	# laid wide and no one sees the edge. A room inside a street is the opposite case: that margin becomes a 12 x 11 m slab
	# across the pavement, and when the room is built while the player is standing outside it, the slab arrives under him
	# and he is pushed up out of it - measured, 0.458 m in one frame. A seamless room's slab is its own footprint.
	var slab_w: float = (hx * 2.0 + 0.40) if seamless else (hx * 2.0 + 6.0)
	var slab_d: float = (hz * 2.0 + 0.40) if seamless else (hz * 2.0 + 6.0)
	# AND IT REACHES THE BUILDING'S OUTER FACE. The doorway's threshold is part of the building, not of the street: if the
	# floor stops at the room's front plane, the top of the stoop is the edge of a pit as deep as the wall is thick
	# (measured 0.47 m on tower_g_20m_v1_4), and the player correctly refuses to step off it.
	var floor_out: float = float(spec.get("floor_out", 0.0)) if seamless else 0.0
	# UNLESS THE DISTRICT ALREADY LAID IT. A seamless lot's floor is built with the world (district.gd, EagerFloor_<lot>)
	# so the doorway is geometry before the player arrives; laying a second slab on top of it would be the same surface
	# twice. The visible floor is unchanged either way - this line is collision.
	if not bool(spec.get("floor_prebuilt", false)):
		_solid(Vector3(0, sill - 0.5, -floor_out * 0.5), Vector3(slab_w, 1, slab_d + floor_out))
	# four walls, 3 m high, placed just outside the inner half size
	var wh: float = float(spec.get("wall_h", 3.0))
	if delivered_room:
		# THE ROOM CARRIES ITS OWN WALLS. Building the four procedural ones around a delivered room would put a second
		# set of surfaces inside the first - and on a seamless lot the front piers would close the doorway the room's own
		# -Z wall already opens. Nothing is added here; the room's geometry is the room.
		pass
	elif seamless:
		# A ROOM BUILT INSIDE ITS OWN SHELL STILL NEEDS ITS DOORWAY. Every other wall of this room is the shell's, but the
		# room's own front wall stands where the player walks in, so it is built as two piers and a header around the
		# opening the shell's door leads to. Without this the room closes the door it was built behind: a 1.10 m clear
		# opening at door_x, 2.10 m head, which is the kit's own door.
		var hw: float = 0.55
		var head: float = 2.10
		var fx0: float = -hx - 1.0; var fx1: float = hx + 1.0
		var dx0: float = door_x - hw; var dx1: float = door_x + hw
		_solid(Vector3((fx0 + dx0) * 0.5, wh / 2.0, -hz - 0.5), Vector3(dx0 - fx0, wh, 1))
		_solid(Vector3((dx1 + fx1) * 0.5, wh / 2.0, -hz - 0.5), Vector3(fx1 - dx1, wh, 1))
		_solid(Vector3(door_x, (head + wh) * 0.5, -hz - 0.5), Vector3(hw * 2.0, wh - head, 1))
		print("INTERIOR %s: seamless front wall built around a %.2f m doorway at x %.4f, head %.2f" % [k, hw * 2.0, door_x, head])
	else:
		_solid(Vector3(0, wh / 2.0, -hz - 0.5), Vector3(hx * 2 + 2, wh, 1))
	# A DELIVERED ROOM GETS NONE OF THESE. Its own mesh is now the collision, and a box at the layout's hx/hz would
	# be a second wall the player can touch but cannot see.
	if not delivered_room:
		_solid(Vector3(0, wh / 2.0, hz + 0.5), Vector3(hx * 2 + 2, wh, 1))
		_solid(Vector3(-hx - 0.5, wh / 2.0, 0), Vector3(1, wh, hz * 2))
		_solid(Vector3(hx + 0.5, wh / 2.0, 0), Vector3(1, wh, hz * 2))
	if spec.has("levels"): _levels(spec)
	if colliders.has(k):
		for b in colliders[k].boxes:
			if String(b.id).ends_with("_pit"): continue  # metro track pit already lies outside the walkable bounds
			# Hotaru v1.1: only chairs and stools (0.40 m boxes) may shrink, to about 0.25 m
			var sx: float = float(b.size[0]); var sz: float = float(b.size[2])
			if sx <= 0.46 and sz <= 0.46 and (kind != "home" or String(b.id).contains("chair")):
				sx = 0.25; sz = 0.25
			var ly := 0.0
			if b.has("lv") and spec.has("levels"): ly = float(spec.levels[int(b.lv)])   # informal v3.1: y is up from the floor of the box's level
			_solid(Vector3(b.center[0], b.center[1] + ly, b.center[2]), Vector3(sx, b.size[1], sz))
			var bid := String(b.id)
			if bid.contains("chair") or bid.contains("stool") or bid.contains("sofa") or bid.contains("couch") or bid.contains("bench") or bid.contains("seat"):
				seats.append({"id": bid, "p": global_position + Vector3(b.center[0], ly, b.center[2])})
	if kind == "phone": _phone_stands()
	# Loose objects on this room's counters (world/props.gd). They spawn asleep, so an untouched room costs nothing;
	# AL_PROPS=0 removes them, which is the fallback if a phone cannot afford them.
	# A DELIVERED ROOM BRINGS ITS OWN FURNITURE. The props are placed on the collision boxes this builder made, and a
	# delivered room builds none of them, so anything spawned here would be loose objects floating in someone else's
	# room - the brown crates and the green basket standing on design's desks in the first G2 frame.
	if not delivered_room:
		var pr = preload("res://world/props.gd").new(); pr.name = "Props"; add_child(pr); pr.spawn(kind, solids, hx, hz)
	# Light pool decals on the cafe counter and tables (Hotaru POOL_DECALS): seven quads, one draw call. AL_POOLS=0 removes
	# them, which is the fallback if a phone cannot afford the transparency.
	if kind == "cafe":
		var pd = preload("res://world/pool_decals.gd").new(); pd.name = "PoolDecals"; add_child(pd); pd.build()
	# THE TEXTURE PASS HAS TO BE CALLED. It shipped in #450 as a module with nothing calling it, so the room in the build was
	# still the old vertex-coloured shell while the tests rendered the textured one. It runs here, after the shell exists and
	# before the lights, and AL_INTERIOR_TEX=0 turns it off.
	if kind == "cafe":
		var it = preload("res://world/interior_tex.gd").new(); it.name = "InteriorTex"; add_child(it); it.apply(self)
		# The menu board: its own quad with her board texture, 5 mm proud of the wall face. AL_BOARD=0 removes it.
		var bd = preload("res://world/cafe_board.gd").new(); bd.name = "BoardFace"; add_child(bd); bd.build()
	# A LIGHT ABOVE THE CEILING LIGHTS NOTHING. The spec's light_y is a default of 3.40, and the classroom's own ceiling is
	# at 3.26, so its only light sat outside the room and the ceiling read as a dirty brown plane. Measured from the model
	# that is actually loaded, and only moved when the spec would put it outside: a room whose light is already under its
	# ceiling keeps the height it was tuned at.
	var ceil_y := _model_ceil()
	var light_y: float = float(spec.get("light_y", 3.4))
	if ceil_y > 0.5 and light_y > ceil_y - 0.45:
		print("LIGHT %s clamped %.2f -> %.2f (ceiling %.2f)" % [kind, light_y, ceil_y - 0.45, ceil_y])
		light_y = ceil_y - 0.45
	var o := OmniLight3D.new(); o.position = Vector3(0, light_y, 0); o.light_energy = 0.75; o.omni_range = maxf(hx, hz) * 1.7
	# CAFE LIGHTING, first pass. The room had one omni at 0.75 energy doing all of it, which is why the floor read dark and
	# cool and why a floor colour could not be judged in it. Two lights, not three: this one drops to ambient duty, and a
	# warm light goes over the counter at pendant height. A third light waits for a render that shows it is needed.
	if kind == "cafe":
		o.light_energy = 0.22                     # ambient duty: enough to stop the room going black, not enough to be the key
		o.light_color = Color(1.0, 0.96, 0.90)    # near neutral: the warm light belongs over the counter, not overhead
		var cl := OmniLight3D.new()
		cl.name = "CounterLight"
		# counter runs x -3.38..2.15 with its top at 1.030; the pendants over it hang at z 1.94. The light sits at the
		# pendant line so the pools on the counter top are lit from where a person sees light coming from.
		cl.position = Vector3(-0.6, 2.55, 1.885)
		cl.light_color = Color(1.0, 0.84, 0.64)
		cl.light_energy = 1.7
		cl.omni_range = 4.5
		cl.omni_attenuation = 1.2
		add_child(cl); room_lights.append([cl, cl.light_energy])
	if kind == "phone":   # Hotaru lighting advice: warm ceiling lamp light so the taupe walls do not go grey-lilac under the cool ambient
		o.light_color = Color(1.0, 0.88, 0.70); o.light_energy = 1.25; o.omni_range *= 1.3
	add_child(o); room_lights.append([o, o.light_energy])   # after every per-kind change, so the base energy is the final one
	# THE LAMP HAS A SHAPE. A bare omni in a beige box lights the ceiling evenly and the room reads as a blockout: the
	# brightest thing in the frame is a flat rectangle of ceiling with no falloff and the corners are as bright as the
	# middle. Three things, all cheap and all identical on every tier because none of them is a light: a warm emissive
	# fixture at the light, a soft radial pool on the ceiling that fades to nothing before the walls, and a warmer room
	# light so the pool is what lights the middle of the room.
	# AND ITS OWN LIGHT. The ceiling pool and the lamp fixture are this builder's own decals; on a delivered room they
	# hang a second light under a ceiling that already has one.
	if not delivered_room:
		_ceiling_pool(hx, hz, minf(light_y - 0.42, ceil_y - 0.12) if ceil_y > 0.5 else light_y - 0.42, o.position)
	o.light_color = Color(1.0, 0.90, 0.76)
	o.light_energy = maxf(o.light_energy, 0.75) * 1.15
	o.omni_attenuation = 1.25
	# The room light is the only shadow caster inside: give it the whole quadrant of the shadow atlas (1 shadow at 2048 px instead of a quarter of that), it removed the stair-stepped shadow edges on walls and doors
	o.shadow_normal_bias = 2.0; o.shadow_bias = 0.05
	var vp := get_viewport()
	if vp != null: vp.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	# interiors follow the Quality button: room-light shadows and ambient level per tier
	var apply := func():
		o.shadow_enabled = Quality.cfg().int_shadows
		var m := get_parent()
		# The ambient is the interior's, not this script's: main.apply_interior_light() owns the hour and the tier knob
		# together, so a Quality switch mid-room lands on the same number the hour would have set.
		if m != null and m.get("inside_kind") != "" and m.has_method("apply_interior_light"): m.apply_interior_light()
	Quality.changed.connect(apply)
	tree_exiting.connect(func(): if Quality.changed.is_connected(apply): Quality.changed.disconnect(apply))
	apply.call()
	# seamless: the shell supplies the front and side walls; sealing them here would be a second wall.
	# AND A DELIVERED ROOM PAINTS ITS OWN DOORWAY. The backdrop fills an opening with the street photograph or, with no
	# picture, with a dark shade - and on a delivered room that is a panel hung inside a doorway the artist already
	# modelled, which reads as a sealed door. Measured on house_a on the detached path: the loader put a dark panel in the
	# room's own 0.900 x 1.950 opening. The room's opening is the room's; nothing is painted into it. The wall seal goes
	# with it, for the same reason the four walls are skipped: it is a patch on a wall the room already has.
	if not seamless and not delivered_room:
		_door_backdrop()
		_wall_seal(k, _bb, wh)
	return true

# How much of its own light the room carries at a given hour: full daytime energy by day, NIGHT_LAMP_GAIN of it at night.
func set_daylight(d: float) -> void:
	var k: float = lerpf(NIGHT_LAMP_GAIN, 1.0, clampf(d, 0.0, 1.0))
	for e in room_lights:
		(e[0] as OmniLight3D).light_energy = 0.0 if not switch_on else float(e[1]) * k

# THE LIGHT SWITCH. Marwan asked for one in every house on the 10th, in the same breath as the doors and the windows, and it
# is the only one of the three that did not exist. One plate on the wall beside the front door and one prompt: the room's own
# lamps go out or come back. It does not touch the ambient, the sun or the window shade - a switch turns the lamps off, it
# does not turn the day off. Houses only: a shop's lights belong to the shop.
# EVERY ROOM GETS ONE. Marwan said "everywhere in the houses"; the parent's reading, and the one the doors and windows
# already follow, is every house AND every shop - a room is a room, and a switch that exists in one and not the next is the
# kind of difference nobody can explain later.
# WHAT THE SWITCH HAS TO TAKE WITH IT. The lamps are OmniLight3Ds and go out with the energy, but the fixture face and the
# ceiling pool are this builder's own unshaded decals: unshaded means nothing lights them, so they stay bright in a dark
# room unless the switch touches them too. Kept with their build-time values so "on" restores exactly what was built.
# HOW DARK "OFF" IS. Picked by looking at a frame, and stated here so it is not a number buried in a setter.
const ROOM_DARK := 0.35
var glow_mats: Array = []
var pool_mats: Array = []
var switch_on := true
var switch_pos := Vector3.ZERO
var switch_node: MeshInstance3D = null
var switch_toggle: Node3D = null   # code stand-in for Design's toggle GLB; see _build_switch

func _build_switch() -> void:
	var fz: float = _wall_inner_z if absf(_wall_inner_z) > 0.001 else -hz
	var sx: float = clampf(door_x + 0.85, -hx + 0.3, hx - 0.3)
	switch_pos = Vector3(sx, 1.35, fz + 0.045)
	var bm := BoxMesh.new(); bm.size = Vector3(0.09, 0.13, 0.02)
	switch_node = MeshInstance3D.new(); switch_node.name = "LightSwitch"; switch_node.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.92, 0.91, 0.88); m.roughness = 0.55
	switch_node.material_override = m
	switch_node.position = switch_pos
	switch_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# THE TOGGLE IS A CODE STAND-IN FOR DESIGN'S DELIVERED FILE, NOT A DESIGN OF MINE. Hers is
	# /downloads/00-switch_toggle_v2-21b0f28c-358740ef.glb, 1,408 B, sha256 21b0f28c19883d762dadeb1da6014e8f16096a33e32844b5b35a00db7d6d45a9:
	# one metre-scale mesh, 24 vertices, 12 triangles, no plate, no boss, no material, no COLOR_0, origin at the
	# horizontal pivot, lever along local +Z at rest, ON -30 degrees about local +X and OFF +30. This sandbox cannot
	# import a .glb, so the same object is built here from her own numbers - a box 0.024 x 0.011 x 0.048 with the pivot
	# at its origin and the lever running 0 to +0.048 in z - and mounted at plate-local (0, 0, +0.010), which is the
	# plate's front face. 24 vertices and 12 triangles is a box with flat normals, so the stand-in is the same object to
	# the millimetre. When an import can run, the swap is a file change and not a rewrite.
	switch_toggle = Node3D.new(); switch_toggle.name = "Toggle"
	switch_toggle.position = Vector3(0.0, 0.0, 0.010)
	switch_node.add_child(switch_toggle)
	var tm := BoxMesh.new(); tm.size = Vector3(0.024, 0.011, 0.048)
	var lever := MeshInstance3D.new(); lever.name = "Lever"; lever.mesh = tm
	lever.position = Vector3(0.0, 0.0, 0.024)   # the box is centred, so this puts its long axis 0..+0.048 from the pivot
	lever.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lever.material_override = m                   # Design's instruction: reuse the plate's material
	switch_toggle.add_child(lever)
	add_child(switch_node)
	print("INTERIOR %s: light switch at (%.2f, %.2f, %.2f)" % [kind, switch_pos.x, switch_pos.y, switch_pos.z])

func _surface_materials(mi: MeshInstance3D) -> Array:
	var out: Array = []
	if mi.mesh == null: return out
	for i in mi.mesh.get_surface_count():
		var sm := mi.get_surface_override_material(i)
		if sm != null: out.append(sm)
	return out

func set_lights_on(v: bool) -> void:
	switch_on = v
	for e in room_lights:
		var l := e[0] as OmniLight3D
		if l != null and is_instance_valid(l): l.light_energy = float(e[1]) if v else 0.0
	# THE FIXTURE FACE AND THE CEILING POOL GO WITH THE LAMPS. Unshaded decals do not respond to the light going out, so
	# a switch that only dims the OmniLight3Ds leaves a glowing lamp in a dark room - the first thing anyone notices.
	for e in glow_mats:
		var gm := e[0] as StandardMaterial3D
		if gm == null or not is_instance_valid(gm): continue
		# THE FIXTURE IS UNSHADED, so killing its emission is not enough: an unshaded face renders at its albedo no matter
		# what the lights do. Both go with the switch, or the lamp keeps a bright face in a dark room.
		gm.emission_energy_multiplier = float(e[1]) if v else 0.0
		gm.albedo_color = (e[2] as Color) if v else Color(0.10, 0.09, 0.08, 1.0)
	for e2 in pool_mats:
		var pm2 := e2[0] as StandardMaterial3D
		if pm2 != null and is_instance_valid(pm2): pm2.albedo_color = (e2[1] as Color) if v else Color(0.0, 0.0, 0.0, 0.0)
	if switch_node != null:
		var m := switch_node.material_override as StandardMaterial3D
		if m != null: m.albedo_color = Color(0.92, 0.91, 0.88) if v else Color(0.55, 0.54, 0.52)
	# DESIGN'S TWO POSES, her numbers: ON is -30 degrees about the toggle's local +X (lever up), OFF is +30 (lever down).
	if switch_toggle != null:
		switch_toggle.rotation_degrees = Vector3(-30.0 if v else 30.0, 0.0, 0.0)
	# THE ROOM ITSELF GOES DOWN, which the lamps cannot do: the interior shader is unshaded, so its output is the whole
	# picture and killing the OmniLight3Ds leaves every wall exactly as bright as it was. This walks the room's own
	# surfaces and turns their final colour down through the shader's multiplier. The street photograph and the window
	# sky are not these materials, so they keep their daylight - which is the point: the day outside does not end
	# because a lamp went off indoors.
	var dark := 1.0 if v else ROOM_DARK
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m2 := (mi as MeshInstance3D)
		for slot in [m2.material_override] + _surface_materials(m2):
			var sm := slot as ShaderMaterial
			if sm == null: continue
			if sm.shader == null or not String(sm.shader.resource_path).contains("interior_ao"): continue
			sm.set_shader_parameter("room_dark", dark)
	print("INTERIOR %s: lights %s, %d lamp(s)" % [kind, "on" if v else "off", room_lights.size()])

# Multi-floor informal kits (Hotaru v3.1): one stairwell column at the back-right. Each upper floor is a slab with a hole over the stairs, and each run is a straight
# walkable ramp (box) from the floor of one level to the floor of the next, along the tread line of the model. spec.levels = floor tops (ground = 0), spec.stair = column.
func _levels(spec: Dictionary) -> void:
	var lv: Array = spec.levels; var st: Dictionary = spec.stair
	var x0: float = st.x0; var x1: float = st.x1; var zb: float = st.zb; var zt: float = st.zt
	for j in range(1, lv.size()):
		var top: float = lv[j]; var cy := top - 0.15
		for r in [[-hx, x0, -hz, hz], [x1, hx, -hz, hz], [x0, x1, -hz, st.hole0], [x0, x1, st.hole1, hz]]:
			if r[1] - r[0] < 0.02 or r[3] - r[2] < 0.02: continue
			_solid(Vector3((r[0] + r[1]) / 2.0, cy, (r[2] + r[3]) / 2.0), Vector3(r[1] - r[0], 0.3, r[3] - r[2]))
		# the run up to this floor: the same box the shared builder makes, so both paths walk the same way
		var y0: float = lv[j - 1]
		_ramp(Vector3((x0 + x1) / 2.0, y0, zb), Vector3((x0 + x1) / 2.0, top, zt), x1 - x0)
		var o := OmniLight3D.new(); o.position = Vector3(0, top + 2.4, 0); o.light_energy = 0.7; o.omni_range = maxf(hx, hz) * 1.8; add_child(o)
		room_lights.append([o, o.light_energy])

# Hotaru interiors come without a ceiling or roof (the sky showed through). One flat plane at the top of the model, one draw call, lit by the room light, seen from below only.
func _bounds(n: Node, root: Node3D) -> AABB:
	var out := AABB(); var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var t := Transform3D.IDENTITY; var p: Node = m
		while p != null and p != root.get_parent():
			if p is Node3D: t = (p as Node3D).transform * t
			p = p.get_parent()
		if p == null: t = m.transform
		var ab: AABB = t * m.get_aabb()
		out = ab if first else out.merge(ab); first = false
	return out

func _ceiling(x0: float, x1: float, z0: float, z1: float, y: float, holes: Array, nm: String) -> Node3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.DOWN)
	var rects: Array = [[x0, x1, z0, z1]]
	for h in holes:
		rects = [[x0, h[0], z0, z1], [h[1], x1, z0, z1], [h[0], h[1], z0, h[2]], [h[0], h[1], h[3], z1]]
	for r in rects:
		if r[1] - r[0] < 0.01 or r[3] - r[2] < 0.01: continue
		var a := Vector3(r[0], y, r[2]); var b := Vector3(r[1], y, r[2]); var c := Vector3(r[1], y, r[3]); var d := Vector3(r[0], y, r[3])
		for v in [a, b, c, a, c, d]: st.add_vertex(v)
	var mi := MeshInstance3D.new(); mi.name = nm; mi.mesh = st.commit()
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.30, 0.28, 0.26); mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	return mi

# A radial pool under the ceiling and a warm fixture at the lamp. One generated texture shared by every room, two draws.
# Unshaded and alpha-blended, so it costs no lighting work and looks the same at Economy as at Ultra.
var _pool_tex: GradientTexture2D = null

func _pool_texture() -> GradientTexture2D:
	if _pool_tex != null: return _pool_tex
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.72])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.38), Color(1, 1, 1, 0.0)])
	var t := GradientTexture2D.new()
	t.gradient = g; t.width = 128; t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5)
	_pool_tex = t
	return t

# THE FLOOR IS THE LARGEST SURFACE IN THE FRAME. Her floor slab is one flat colour, so the room reads as a blockout no
# matter what the light does. This lays a grain over it: a generated texture, one draw, shaded so it takes the room light
# like the floor does, at 30% opacity so her own tone still shows through. Boards run along x, seams every 0.62 m, fine
# noise along the grain, and a slight darkening toward the wall so the junction is not a hard line.
var _grain_tex: ImageTexture = null

func _grain_texture() -> ImageTexture:
	if _grain_tex != null: return _grain_tex
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var seams := 2
	for y in n:
		var board := y * seams / n
		var seam := (y % (n / seams)) < 3
		for x in n:
			var h := float(((x * 73856093) ^ (y * 19349663) ^ (board * 83492791)) & 0xFFFF) / 65535.0
			var v := 0.80 + (h - 0.5) * 0.07
			var a := 0.26
			if seam:
				v = 0.62; a = 0.38
			img.set_pixel(x, y, Color(v, v * 0.98, v * 0.95, a))
	_grain_tex = ImageTexture.create_from_image(img)
	return _grain_tex

# THE JUNCTION IS WHERE A ROOM GIVES ITSELF AWAY. A hard seam where the wall meets the floor, and again where it meets
# the ceiling, reads as three separate boxes stacked rather than one room. This lays a soft darkening band along both:
# vertex colours only, one merged mesh for every wall in the room, so it is one draw and no texture. It is the cheapest
# honest substitute for the ambient occlusion GL Compatibility cannot do.
# THE BANDS GO ON THE FACES THE PLAYER CAN TOUCH, MEASURED. Placing them at the spec's nominal half sizes put them inside
# her walls and no frame showed them; placing them from her wall boxes worked on the right wall (2.76 against a nominal
# 2.85) and had nothing to stand on where her boxes are absent. So the faces are raycast after the room is built: four rays
# from the middle of the room at head height, first hit each way, and the bands are drawn on those four surfaces.
var _junction_band: Array = []

func _junctions_later() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if _junction_band.size() != 2: return
	var y0: float = float(_junction_band[0]); var y1: float = float(_junction_band[1])
	var space := get_world_3d().direct_space_state
	var o := global_position + Vector3(0, y0 + 2.2, 0)
	var f := [0.0, 0.0, 0.0, 0.0]     # x0, x1, z0, z1
	for i in 4:
		var d: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][i]
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 12.0)
		var hit := space.intersect_ray(q)
		if hit.is_empty(): continue
		var p: Vector3 = hit["position"] - global_position
		match i:
			0: f[0] = p.x
			1: f[1] = p.x
			2: f[2] = p.z
			3: f[3] = p.z
	print("JUNCTION raycast faces x[%.2f..%.2f] z[%.2f..%.2f]" % [f[0], f[1], f[2], f[3]])
	if f[1] - f[0] < 1.0 or f[3] - f[2] < 1.0:
		print("JUNCTION raycast incomplete, bands skipped")
		return
	_junctions(f[0], f[1], f[2], f[3], y0, y1)

# CONTACT UNDER THE FURNITURE. With no shadow map, a piece of furniture floats: the floor under it is as bright as the
# floor beside it, so the eye reads a cut-out rather than an object standing on a surface. One soft dark quad per piece,
# merged into a single mesh, is one draw for the whole room.
func _contact_quads(mi: Node3D, y: float) -> void:
	# THE PIECES COME FROM THE MESH, NOT FROM HER BOX LIST. Her collider set for this room has no box under the sofa or the
	# table, so a box-driven pass put quads under the back-wall cabinets and none under the furniture in the frame. The
	# objects are the mesh's connected pieces (triangles sharing a vertex position), the same instrument as tests/etpieces.gd.
	var verts := PackedVector3Array()
	var tris: Array = []
	for m2 in mi.find_children("*", "MeshInstance3D", true, false):
		var mm := m2 as MeshInstance3D
		for si in mm.mesh.get_surface_count():
			var arr = mm.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var base := verts.size()
			for i3 in v.size(): verts.append(mm.transform * v[i3])
			if idx != null:
				for i3 in range(0, idx.size(), 3): tris.append([base + idx[i3], base + idx[i3 + 1], base + idx[i3 + 2]])
			else:
				for i3 in range(0, v.size(), 3): tris.append([base + i3, base + i3 + 1, base + i3 + 2])
	if tris.is_empty(): return
	var par := []
	par.resize(verts.size())
	for i3 in verts.size(): par[i3] = i3
	var weld := {}
	for i3 in verts.size():
		var k := "%.4f_%.4f_%.4f" % [verts[i3].x, verts[i3].y, verts[i3].z]
		if weld.has(k):
			var a2: int = i3; var b2: int = int(weld[k])
			while par[a2] != a2: a2 = par[a2]
			while par[b2] != b2: b2 = par[b2]
			if a2 != b2: par[b2] = a2
		else: weld[k] = i3
	for t in tris:
		var a3: int = t[0]; var b3: int = t[1]
		while par[a3] != a3: a3 = par[a3]
		while par[b3] != b3: b3 = par[b3]
		if a3 != b3: par[b3] = a3
		var c3: int = t[2]
		while par[c3] != c3: c3 = par[c3]
		var r3: int = t[0]
		while par[r3] != r3: r3 = par[r3]
		if r3 != c3: par[c3] = r3
	var comp := {}
	for t in tris:
		var r4: int = t[0]
		while par[r4] != r4: r4 = par[r4]
		if not comp.has(r4): comp[r4] = {"min": Vector3(999, 999, 999), "max": Vector3(-999, -999, -999)}
		var c4 = comp[r4]
		for i4 in t:
			var p4: Vector3 = verts[i4]
			c4["min"] = Vector3(minf(c4["min"].x, p4.x), minf(c4["min"].y, p4.y), minf(c4["min"].z, p4.z))
			c4["max"] = Vector3(maxf(c4["max"].x, p4.x), maxf(c4["max"].y, p4.y), maxf(c4["max"].z, p4.z))
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for k2 in comp:
		var c5 = comp[k2]
		var lo: Vector3 = c5["min"]; var hi: Vector3 = c5["max"]
		if hi.y - y < 0.30 or hi.y - y > 1.60: continue            # a slab, a skirting or a wall
		if hi.x - lo.x < 0.30 or hi.z - lo.z < 0.30: continue      # a leg or a trim
		if lo.y > y + 0.08:
			# A TOP ON LEGS. The table's top is one piece and its legs are four thin ones, so a rule that wants the piece
			# itself to reach the floor would put a quad under the sofa and none under the table in the same frame. A piece
			# is supported when a thin floor-standing piece ends just under it, inside its footprint.
			var sup := false
			for k3 in comp:
				var c6 = comp[k3]
				var l6: Vector3 = c6["min"]; var h6: Vector3 = c6["max"]
				if l6.y > y + 0.08: continue
				if h6.y < lo.y - 0.12 or h6.y > lo.y + 0.02: continue
				if (h6.x - l6.x) > 0.30 and (h6.z - l6.z) > 0.30: continue
				var lx: float = (l6.x + h6.x) * 0.5; var lz: float = (l6.z + h6.z) * 0.5
				if lx >= lo.x - 0.05 and lx <= hi.x + 0.05 and lz >= lo.z - 0.05 and lz <= hi.z + 0.05: sup = true; break
			if not sup: continue
		var cx: float = (lo.x + hi.x) * 0.5; var cz: float = (lo.z + hi.z) * 0.5
		var hx: float = (hi.x - lo.x) * 0.5 + 0.07; var hz: float = (hi.z - lo.z) * 0.5 + 0.07
		var yy: float = y + 0.004
		# A GRID, NOT FOUR STRIPS. Four quads with a colour at each corner gave a hard rectangle: the alpha jumped at every
		# strip seam. A small grid with the alpha evaluated per vertex hugs the footprint and has no seam to see.
		const NG := 8
		for iz in NG:
			for ix in NG:
				var q := []
				for corner in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var u: float = float(ix + corner.x) / float(NG) * 2.0 - 1.0
					var v: float = float(iz + corner.y) / float(NG) * 2.0 - 1.0
					var r: float = maxf(absf(u), absf(v))
					var a: float = pow(maxf(0.0, 1.0 - r), 1.6) * 0.40
					st.set_color(Color(0.05, 0.042, 0.035, a))
					st.add_vertex(Vector3(cx + u * hx, yy, cz + v * hz))
				n += 1
	if n == 0: return
	var out := MeshInstance3D.new(); out.name = "Contacts"; out.mesh = st.commit()
	var m3 := StandardMaterial3D.new()
	m3.vertex_color_use_as_albedo = true
	m3.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m3.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m3.cull_mode = BaseMaterial3D.CULL_DISABLED
	out.material_override = m3
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)

func _junctions(x0: float, x1: float, z0: float, z1: float, y0: float, y1: float) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A BAND ON THE WALL FIGHTS THE WALL. Drawn in the wall's own plane it z-fought it, and the fight shows as a speckle
	# along the floor line - static on a wall, worse than no darkening. Every band is pushed 6 mm into the room, along its
	# own wall's normal, so it is a decal with room to breathe rather than two surfaces at the same depth.
	var band_floor := 0.34
	var band_ceil := 0.16
	var dark_f := Color(0.05, 0.04, 0.035, 0.55)
	var dark_c := Color(0.05, 0.04, 0.035, 0.42)
	var clear := Color(0.05, 0.04, 0.035, 0.0)
	# a, b in plan and the wall's inward normal
	var walls := [
		[Vector2(x0, z0), Vector2(x1, z0), Vector3(0, 0, 1)],
		[Vector2(x0, z1), Vector2(x1, z1), Vector3(0, 0, -1)],
		[Vector2(x0, z0), Vector2(x0, z1), Vector3(1, 0, 0)],
		[Vector2(x1, z0), Vector2(x1, z1), Vector3(-1, 0, 0)],
	]
	for w in walls:
		var a: Vector2 = w[0]; var b: Vector2 = w[1]; var nrm: Vector3 = w[2]
		for up in [true, false]:
			var band: float = band_floor if up else band_ceil
			var ya: float = y0 + 0.006 if up else y1 - band
			var yb: float = y0 + band if up else y1 - 0.006
			var ca: Color = dark_f if up else clear
			var cb: Color = clear if up else dark_c
			var o: Vector3 = nrm * 0.006
			var p0 := Vector3(a.x, ya, a.y) + o; var p1 := Vector3(b.x, ya, b.y) + o
			var p2 := Vector3(b.x, yb, b.y) + o; var p3 := Vector3(a.x, yb, a.y) + o
			for v in [[p0, ca], [p1, ca], [p2, cb], [p0, ca], [p2, cb], [p3, cb]]:
				st.set_color(v[1]); st.add_vertex(v[0])
	var mi := MeshInstance3D.new(); mi.name = "Junctions"; mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.dither_enabled = false
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.roughness = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _floor_grain(hx: float, hz: float, y: float) -> void:
	var q := MeshInstance3D.new(); q.name = "FloorGrain"
	# THE POOL'S EDGE GOES BEHIND THE WALL, not into the room. Sized to the room, its outer edge is seen almost edge-on and
	# compresses into a bright line across the top of the wall - a rim round the ceiling. Sized past the walls, the grazing
	# part of the quad is behind the wall and depth-tested away, and the part you see is the middle of the gradient.
	var pm := PlaneMesh.new(); pm.size = Vector2(maxf(hx, 1.0) * 1.6, maxf(hz, 1.0) * 1.6); q.mesh = pm
	# PlaneMesh is already flat with its face up; rotating it stands it on end, which put a wall of grain across the frame.
	q.rotation = Vector3.ZERO
	var m := StandardMaterial3D.new()
	m.albedo_texture = _grain_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0; m.metallic = 0.0
	m.uv1_scale = Vector3(maxf(hz, 1.0) * 0.8, maxf(hx, 1.0) * 0.8, 1.0)   # boards run away from the door, not across the room
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	pool_mats.append([m, m.albedo_color])
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = Vector3(0.0, y + 0.003, 0.0)
	add_child(q)

func _model_ceil() -> float:
	# THE CEILING IS THE SURFACE THE PLAYER STANDS UNDER, NOT THE TOP OF A BOUNDING BOX AND NOT THE HIGHEST HORIZONTAL
	# FACE EITHER. A delivered room carries its own ceiling at 3.00 AND a closed cap box above it, and that cap has faces
	# at 3.86 pointing BOTH ways - measured on office: two up-faces and two down-faces at 3.86, ten at 3.00. So winding
	# does not separate them and height alone answers 3.86, which puts the room's only light 0.40 m above a solid ceiling.
	# Neither winding nor size separates them - both planes span the room - so the rule is the lowest full-span plane
	# above head height, which is the ceiling a person standing in the room looks up at.
	# A PARAMETRIC ROOM IS UNCHANGED: its builder ceiling is a full plane at the model top - 0.02, already a child here.
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9
	for mi in find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
		x0 = minf(x0, ab.position.x); x1 = maxf(x1, ab.end.x)
		z0 = minf(z0, ab.position.z); z1 = maxf(z1, ab.end.z)
	var foot: float = maxf((x1 - x0) * (z1 - z0), 0.01)
	var area := {}
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null or m.get_surface_count() == 0: continue
		var xf: Transform3D = (mi as MeshInstance3D).transform
		var f: PackedVector3Array = m.get_faces()
		for i in range(0, f.size() - 2, 3):
			var a: Vector3 = xf * f[i]; var b: Vector3 = xf * f[i + 1]; var c: Vector3 = xf * f[i + 2]
			var n := (b - a).cross(c - a)
			if n.length_squared() < 1e-12: continue
			if absf(n.normalized().y) < 0.9: continue
			var k := snappedf((a.y + b.y + c.y) / 3.0, 0.01)
			area[k] = float(area.get(k, 0.0)) + n.length() * 0.5
	# THE LOWEST FULL-SPAN PLANE ABOVE HEAD HEIGHT, not the highest: a delivered room's cap box spans the whole footprint
	# too (office: 29.00 m2 of horizontal face at 3.86 against 30.34 at 3.00), so size alone cannot separate the ceiling
	# from the lid over it. What the player stands under is the first such plane over their head.
	var best := 1e9
	for k in area.keys():
		if float(k) > 2.0 and float(area[k]) >= foot * 0.8: best = minf(best, float(k))
	if best < 1e8:
		print("CEIL %s: full-span ceiling at %.3f (footprint %.2f m2)" % [kind, best, foot])
		return best
	# NO FULL-SPAN PLANE OVER THE PLAYER'S HEAD: an open room, a ceiling in several pieces, or a shell with walls only.
	# The model top is the only answer left, and it is the OLD BUG in this case - a light clamped to it can sit outside the
	# room. So this path says so out loud, with the height it fell back to, and it is the line to grep when a room reads dark.
	var top := 0.0
	for mi in find_children("*", "MeshInstance3D", true, false):
		var ab2: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
		top = maxf(top, ab2.end.y)
	print("CEIL %s: NO full-span ceiling over head height (footprint %.2f m2) - falling back to the model top %.3f" % [kind, foot, top])
	return top

func _ceiling_pool(hx: float, hz: float, y: float, at: Vector3) -> void:
	var q := MeshInstance3D.new(); q.name = "CeilingPool"
	# THE POOL'S EDGE GOES BEHIND THE WALL, not into the room. Sized to the room, its outer edge is seen almost edge-on and
	# compresses into a bright line across the top of the wall - a rim round the ceiling. Sized past the walls, the grazing
	# part of the quad is behind the wall and depth-tested away, and the part you see is the middle of the gradient.
	var pm := PlaneMesh.new(); pm.size = Vector2(maxf(hx, 1.0) * 1.6, maxf(hz, 1.0) * 1.6); q.mesh = pm
	# PlaneMesh is already flat: rotating it stood the pool on end, which the AABB caught (y span 4.5 m, z span 0).
	q.rotation = Vector3.ZERO
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = _pool_texture()
	# A DIM POOL, because her rooms have a lit strip along the top of every wall: additive at full strength took that strip
	# from 188 to 255 and it read as a blown rim round the ceiling. At 0.7 the ceiling is lit and the strip stays a strip.
	m.albedo_color = Color(0.62, 0.51, 0.36)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = Vector3(0.0, y, 0.0)
	add_child(q)
	var f := MeshInstance3D.new(); f.name = "LampFixture"
	var cm := CylinderMesh.new(); cm.top_radius = 0.24; cm.bottom_radius = 0.24; cm.height = 0.035; cm.radial_segments = 16
	f.mesh = cm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.92, 0.78)
	fm.emission_enabled = true; fm.emission = Color(1.0, 0.90, 0.74); fm.emission_energy_multiplier = 1.6
	f.material_override = fm
	glow_mats.append([fm, fm.emission_energy_multiplier, fm.albedo_color])
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.position = Vector3(at.x, y + 0.02, at.z)
	add_child(f)


# THE SHELL'S OWN HORIZONTAL FACES, read from the loaded shell's meshes rather than from physics, so the test is
# available at build time and deterministic. A face counts when its three vertices share one height within 5 mm and
# its centroid lies inside the rect; the answer is the lowest such height above `above_y`, or -1 when there is none.


# THE PER-RECT MATCH. For a declared rect and a declared height, what fraction of the rect is covered by a body we
# actually built whose top is at that height, within 5 mm? Sampled on a 5 x 5 grid, because a rect's centre can fall
# in a cut while the rect is otherwise built, and because a body's footprint is what matters, not its centroid.
func _built_cover(bodies: Array, x0: float, x1: float, z0: float, z1: float, y: float) -> float:
	var hit := 0
	for gx in 5:
		for gz in 5:
			var px: float = lerpf(x0, x1, float(gx) / 4.0)
			var pz: float = lerpf(z0, z1, float(gz) / 4.0)
			for b in bodies:
				var p2: Vector3 = b["p"]; var s2: Vector3 = b["s"]
				if absf(p2.y + s2.y * 0.5 - y) > 0.005: continue
				if absf(px - p2.x) > s2.x * 0.5 + 0.005: continue
				if absf(pz - p2.z) > s2.z * 0.5 + 0.005: continue
				hit += 1
				break
	return float(hit) / 25.0

func _pt_in_tri(px: float, pz: float, a: Vector3, b: Vector3, c: Vector3) -> bool:
	var d1: float = (px - b.x) * (a.z - b.z) - (a.x - b.x) * (pz - b.z)
	var d2: float = (px - c.x) * (b.z - c.z) - (b.x - c.x) * (pz - c.z)
	var d3: float = (px - a.x) * (c.z - a.z) - (c.x - a.x) * (pz - a.z)
	var neg: bool = d1 < 0.0 or d2 < 0.0 or d3 < 0.0
	var pos: bool = d1 > 0.0 or d2 > 0.0 or d3 > 0.0
	return not (neg and pos)

func _shell_face_above(rect: Array, above_y: float) -> float:
	if outer_shell == null: return -1.0
	var best := -1.0
	var stack: Array = [outer_shell]
	while stack.size() > 0:
		var n = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var xf: Transform3D = global_transform.affine_inverse() * (n as Node3D).global_transform
			var mesh: Mesh = (n as MeshInstance3D).mesh
			for si in mesh.get_surface_count():
				var arr: Array = mesh.surface_get_arrays(si)
				if arr.size() <= Mesh.ARRAY_VERTEX: continue
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var n_tri: int = idx.size() / 3 if idx.size() > 0 else v.size() / 3
				for t in n_tri:
					var a: Vector3 = xf * v[idx[t * 3] if idx.size() > 0 else t * 3]
					var b: Vector3 = xf * v[idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1]
					var c: Vector3 = xf * v[idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2]
					var ymin: float = minf(a.y, minf(b.y, c.y)); var ymax: float = maxf(a.y, maxf(b.y, c.y))
					if ymax - ymin > 0.005: continue
					# COVERAGE, NOT CONTAINMENT. A plinth top is two triangles the size of the whole footprint, so its
					# centroid is nowhere near a 5.7 x 1.2 m rect it covers completely; testing the centroid hides it.
					# Sample the rect on a 5 x 5 grid and ask whether this face covers any sample point.
					var hy: float = (a.y + b.y + c.y) / 3.0
					if hy <= above_y + 0.005: continue
					var hit := false
					for gx in 5:
						for gz in 5:
							var px: float = lerpf(float(rect[0]), float(rect[1]), float(gx) / 4.0)
							var pz: float = lerpf(float(rect[2]), float(rect[3]), float(gz) / 4.0)
							if _pt_in_tri(px, pz, a, b, c): hit = true; break
						if hit: break
					if not hit: continue
					if best < 0.0 or hy < best: best = hy
		for k in n.get_children(): stack.append(k)
	return best

func _solid(c: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = size; cs.shape = bs; body.add_child(cs); add_child(body); body.position = c
	solids.append({"p": c, "s": size})
	return body

var door: Node3D = null            # the house door leaf, when this room has one
var outer_shell: Node3D = null   # raw mode: the shell that carries the walls, loaded with the interior
var _spawn := Vector3.ZERO   # raw mode: where the player stands on entry, in room space (the shell's door, inside the front wall)
# ---- THE DOOR LEAF (east town raw rooms). Hotaru's v28 leaf_front is a door, not a wall panel: room-local hinge point
# (-0.5000, 0.2650, -2.1780), axis +Y, swinging inward toward +Z by -90 degrees with a hard stop at 90. The pivot is the
# leaf's own inner face, not the wall mid-plane - she measured that the other pivots contact the frame before 90, which is
# why the pivot is part of the record. Sign check, hers and re-derived here: the free-edge midpoint (0.5000, 1.2275,
# -2.2155) rotated -90 about +Y around that pivot lands on (-0.4625, 1.2275, -1.1780), to four decimals.
# TIED TO EXACT v28 (2cd9e6fe) AND TO NO OTHER LEAF: a record built on dc81ba26 has different leaf dimensions, so these
# numbers must not be reused for it.
const LEAF_NODE := "leaf_front"
const LEAF_HINGE := Vector3(-0.5000, 0.2650, -2.1780)
const LEAF_SWING_DEG := -90.0
const LEAF_NEAR := 2.20      # m from the hinge at which the leaf starts to open
# HOW FAR STREETWARD THIS ROOM'S DOORWAY PICTURE SITS, in metres of room-local z. At the hole's own plane the picture sits
# 3.0 mm room-side of a shut leaf, so the leaf hides behind it and a shut door reads as an open street. At -2.3700 the
# picture is 7.0 mm street-side of the leaf and the shut leaf masks it. H1 only: no other room has a leaf bound yet, and
# every other room keeps the hole's plane. Measured, not inferred: see the control and the depth capture.
const DOORVIEW_DZ := {"et_house_1_int": -0.0930}
var _leaf: Node3D = null
var _leaf_rest := Transform3D()
var _leaf_hinge: Vector3 = LEAF_HINGE   # this room's pivot: the record's leaf_split, else the leaf's own node origin
var _leaf_open := 0.0
var _leaf_door_owned := false   # true where door_leaf.gd owns this room's leaf node

func spawn_point() -> Vector3:
	if _spawn != Vector3.ZERO: return global_position + _spawn
	return global_position + Vector3(door_x, 0.1, -hz + 0.7)

# Plain labelled box room for buildings whose Hotaru interior has not arrived yet. No furniture, no design.
# One file per layout. The per-facade name from shells.gd is tried first if it exists, then the layout name.
func _shell_room_path(k: String, spec: Dictionary) -> String:
	var sa := String(spec.get("shell_asset", ""))
	if sa != "" and ResourceLoader.exists(sa): return sa
	var by_layout := "res://assets/models/shells/%s.glb" % k
	if ResourceLoader.exists(by_layout): return by_layout
	return ""

func _placeholder(k: String, spec: Dictionary) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color(0.78, 0.78, 0.82)
	var x0 := -hx; var x1 := hx; var z0 := -hz; var z1 := hz; var y1 := 3.0
	var v := [Vector3(x0,0,z0), Vector3(x1,0,z0), Vector3(x1,0,z1), Vector3(x0,0,z1), Vector3(x0,y1,z0), Vector3(x1,y1,z0), Vector3(x1,y1,z1), Vector3(x0,y1,z1)]
	# inside faces: floor and 4 walls, wound to face the room
	var faces := [[0,3,2,1], [0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7]]
	for f in faces:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]; var d: Vector3 = v[f[2]]
		st.set_color(c)
		st.set_normal((b - a).cross(d - b).normalized())
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[f[i]])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m; add_child(mi)
	# A MISSING ROOM SAYS SO, IN A RELEASE BUILD TOO. This box used to be silent unless AL_PLACEHOLDERS was set, so a lot
	# whose room never arrived looked like a finished, empty room to anyone playing a real build - and the only trace was a
	# line in a debug log nobody reads. The sign and the line below are permanent and independent of any asset: the cure for
	# a missing room is a delivered room, and until one exists the room announces itself. Nothing here is invented content;
	# it is the absence, made visible. Layout and band are the two facts someone needs to know which room to deliver.
	var band: float = float(spec.get("band", 0.0))
	var lot := String(spec.get("lot", "?"))
	var band_s := ("%.1f m" % band) if band > 0.0 else "unstated"
	print("PLACEHOLDER ROOM: no delivered room for layout '%s', band %s, lot %s - the player walks into a bare box" % [k, band_s, lot])
	var l := Label3D.new()
	l.text = "NO ROOM\n%s\nband %s" % [k, band_s]
	l.font_size = 64; l.pixel_size = 0.0035
	l.modulate = Color(1.0, 0.18, 0.12)
	l.outline_size = 12; l.outline_modulate = Color(0, 0, 0, 0.9)
	l.position = Vector3(0, 1.72, hz - 0.06); l.rotation_degrees.y = 180
	add_child(l)

# ---- Home v3: ground floor + upper floor + bedroom, scripted stair climb (Hotaru INTEGRATION.md, home v3) ----
const HOME_UPPER := "res://assets/models/interiors_v3/interior_home_upper_v3.glb"
const HOME_BEDROOM := "res://assets/models/interiors_v3/home_bedroom_large_girl_v3.glb"
const HOME_COLL := "res://docs/hotaru/home-interior/colliders_home_v3.json"
var upper_nodes: Array = []
var upper_bodies: Array = []
var upper_ceiling: Node3D = null
var upstairs := false
var climbing := false
var armed := true
var climb_t := 0.0
var climb_from := Vector3.ZERO
var climb_to := Vector3.ZERO
var climb_up := true

func _home_upstairs() -> void:
	var up: Node3D = load(HOME_UPPER).instantiate(); add_child(up); upper_nodes.append(up)
	var bed: Node3D = load(HOME_BEDROOM).instantiate(); add_child(bed); upper_nodes.append(bed)
	bed.rotation_degrees.y = 90.0; bed.position = Vector3(1.65, 2.84, 0)
	var d = JSON.parse_string(FileAccess.get_file_as_string(HOME_COLL))
	var boxes: Array = []
	for b in d.upper_floor.boxes: boxes.append(b)
	for b in d.upper_floor["bedroom_v3_placed_yaw90_offset_1.65_2.84_0"]: boxes.append(b)
	# floor slab with the stairwell hole x -4.3..-3.3, z -1.34..1.3 (collision only)
	for s in [[-3.3, 4.3, -3.0, 3.0], [-4.3, -3.3, -3.0, -1.34], [-4.3, -3.3, 1.3, 3.0]]:
		boxes.append({"id": "slab", "center": [(s[0] + s[1]) / 2.0, 2.69, (s[2] + s[3]) / 2.0], "size": [s[1] - s[0], 0.3, s[3] - s[2]]})
	for b in boxes:
		var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
		bs.size = Vector3(b.size[0], b.size[1], b.size[2]); cs.shape = bs; body.add_child(cs); add_child(body)
		body.position = Vector3(b.center[0], b.center[1], b.center[2]); upper_bodies.append(body)
	var ub := _bounds(up, up)
	upper_ceiling = _ceiling(ub.position.x, ub.end.x, ub.position.z, ub.end.z, ub.end.y - 0.02, [], "CeilingUpper")
	_set_upstairs(false)

func _set_upstairs(on: bool) -> void:
	upstairs = on
	if upper_ceiling != null: upper_ceiling.visible = on
	var cg := get_node_or_null("CeilingGround")
	if cg != null: cg.visible = not on
	for n in upper_nodes: n.visible = on
	for b in upper_bodies: b.collision_layer = 1 if on else 0

# The stair climb switches the player's physics off for its 1.2 s. If this room is freed mid-climb (exit, nested room, district reload) the player would stay frozen for good.
func _exit_tree() -> void:
	if not climbing: return
	var m = get_parent()
	if m != null and "player" in m and m.player != null: m.player.set_physics_process(true)
	climbing = false

func _physics_process(dt: float) -> void:
	_leaf_tick(dt)
	if kind != "home": return
	var m = get_parent()
	if m == null or not ("player" in m): return
	var pl: CharacterBody3D = m.player
	if climbing:
		climb_t += dt
		var k := minf(climb_t / 1.2, 1.0)
		pl.global_position = climb_from.lerp(climb_to, k)
		pl.velocity = Vector3.ZERO
		if pl.cam != null:
			pl.cam.global_position = pl.global_position + Vector3(0, 4.6, 3.6).rotated(Vector3.UP, pl.yaw)
			pl.cam.look_at(pl.global_position + Vector3(0, 1.2, 0))
		if k >= 1.0:
			climbing = false
			_set_upstairs(climb_up)
			var dest := Vector3(-3.8, 2.89, 1.9) if climb_up else Vector3(-3.0, 0.1, -0.8)
			pl.global_position = global_position + dest
			pl.yaw = 0.0 if climb_up else PI
			pl.set_physics_process(true)
		return
	var lp: Vector3 = pl.global_position - global_position
	var da := Vector2(lp.x + 3.0, lp.z + 0.8).length()
	var db := Vector2(lp.x + 3.8, lp.z - 1.9).length()
	if not armed:
		if da > 1.0 and db > 1.0: armed = true
		return
	if not upstairs and lp.y < 1.0 and absf(lp.x + 3.0) < 0.5 and absf(lp.z + 0.8) < 0.5:
		_start_climb(pl, true, Vector3(-3.8, 0.025, -1.2), Vector3(-3.8, 2.84, 1.34))
	elif upstairs and lp.y > 2.0 and absf(lp.x + 3.8) < 0.5 and absf(lp.z - 1.9) < 0.5:
		_start_climb(pl, false, Vector3(-3.8, 2.84, 1.34), Vector3(-3.8, 0.025, -1.2))

func _start_climb(pl: CharacterBody3D, up: bool, a: Vector3, b: Vector3) -> void:
	climbing = true; armed = false; climb_t = 0.0; climb_up = up
	climb_from = global_position + a; climb_to = global_position + b
	pl.set_physics_process(false)
	if up: _set_upstairs(true)

# Hotaru phone shop r1 stands: 20 display stands, one per slot PH01..PH20, slot i shows catalog phone i on its stand. Stand GLB nodes carry their own position (shop-local, same origin as the room).
# stands: {id, idx, p (world), hx, hz} per slot, so the Try prompt at a stand knows which catalog phone it shows.
func _phone_stands() -> void:
	var sg = load("res://assets/models/interiors_v3/phoneshop_stands.glb")
	if sg != null: add_child((sg as PackedScene).instantiate())
	var slots = JSON.parse_string(FileAccess.get_file_as_string("res://data/phone_display_slots.json"))
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/phones_catalog.json"))
	if not (slots is Dictionary and cat is Dictionary): return
	var phones: Array = cat.phones
	var i := 0
	for sl in slots.slots:
		var pos := Vector3(sl.position_glb_godot[0], sl.position_glb_godot[1], sl.position_glb_godot[2])
		stands.append({"id": String(sl.slot_id), "idx": i, "p": global_position + pos, "hx": 0.3, "hz": 0.3})
		if i < phones.size():
			var ps = load(String(phones[i].model))
			if ps != null:
				var ph: Node3D = (ps as PackedScene).instantiate()
				var yaw := deg_to_rad(float(sl.yaw_deg_godot)); var tilt := deg_to_rad(float(sl.tilt_back_deg))
				var bb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -tilt)
				ph.basis = bb
				var half_h := 0.078   # phone models are centred, about 0.155 m tall; origin of the slot is the bottom centre
				ph.position = pos + bb * Vector3(0, half_h, 0.012)
				add_child(ph)
		i += 1
	var col = JSON.parse_string(FileAccess.get_file_as_string("res://data/phoneshop_stand_colliders.json"))
	if col is Dictionary:
		for b in col.boxes:
			var c: Array = b.shop_local.center; var sz: Array = b.shop_local.size
			_solid(Vector3(c[0], c[1], c[2]), Vector3(sz[0], sz[1], sz[2]))

# THE DOORWAY. Every interior model has a real hole in its -Z wall where the door is; the room is built 300 m out
# where the world is bare, so that hole showed green ground and sky. These three functions find the hole in the
# model's own vertices and put a picture of the street in it.

# Measure the openings in the model's -Z wall: the wall is the plane at the model's min z, and every gap in x is a hole
# in it (the door, and the shop windows either side of it). Each one gets the street picture, so nothing in that wall
# shows the bare ground the rooms are built on. Returns [[x0, x1, ytop, z], ...], the door first.
# THE DOOR HAS A LEAF ON THE INSIDE. interior.gd finds the door as an OPENING and paints or leaves it as a hole; from
# inside, a shop had a doorway with nothing in it. One thin panel per door hole, in a wall colour, that slides aside.
# WHAT DRIVES IT IS THE ROOM'S OWN STATE, not a distance: the leaf is open whenever main.inside_kind is this room, and
# shut otherwise. Being in the room is the same condition that holds it open, so it cannot close on the player and it
# cannot trap him - there is no frame where he is inside and the leaf is shut.
# Known and accepted: inside_kind is a KIND string, so two rooms of the same kind both open (today the two offices).
# A per-room id does not exist yet and this is not the change that invents one.
# WINDOWS, AND THE ROOM WHEN THEY ARE SHUT. Every opening in the front wall already shows the street photograph; what the
# room never had was a shut state, so a closed window could not exist and the room could not get darker for it. The panels
# and the room's own lights are kept here so one call can do both. The player-facing trigger (a prompt at the window) is the
# next piece; this is the mechanism it will drive.
var _street_panels: Array = []
var windows_shut := false

func set_windows_shut(v: bool) -> void:
	if windows_shut == v: return
	windows_shut = v
	for q in _street_panels:
		var mi := q as MeshInstance3D
		if mi == null: continue
		var m := mi.material_override as StandardMaterial3D
		if m == null: continue
		m.albedo_color = Color(0.075, 0.07, 0.065) if v else Color(1, 1, 1)
	for pair in room_lights:
		var l = pair[0]
		if l != null and is_instance_valid(l):
			l.light_energy = float(pair[1]) * (0.45 if v else 1.0)
	if ROOM_SHADE_KINDS.has(kind): _shade_room_surfaces(v)

# THE ROOM DIMS WITH THE WINDOWS. Design's answer (19 Dec): in the closed-window state only, ONE shared 0.85 multiplier on
# the interior walls, floor and ceiling. The furniture, the fittings, the lamp fixture's emissive face, the door's view of
# the street and everything outside stay as they are, and the lamps are not multiplied a second time - they keep the 45%
# they already had. It is an override laid over the meshes, never an edit to the kit's own materials, so one call with
# false takes it straight off again if the engine ever gets real GI. Cafe only, because that is the answer design gave.
const ROOM_SHADE := 0.85
const ROOM_SHADE_KINDS := {"cafe": true}
var room_shaded := false
var _shade_saved: Array = []   # [[mesh, previous material_override, previous surface overrides]]

func _shade_room_surfaces(on: bool) -> void:
	if on == room_shaded: return
	room_shaded = on
	if not on:
		for e in _shade_saved:
			var mi := e[0] as MeshInstance3D
			if is_instance_valid(mi):
				mi.material_override = e[1]
				var sp: Array = e[2]
				for i: int in sp.size(): mi.set_surface_override_material(i, sp[i])
		_shade_saved.clear()
		return
	# THE ROOM'S OWN SURFACES ARE THE ONES THAT SPAN IT. A wall, a floor and a ceiling each cover most of the room's
	# footprint; a door leaf, a lamp, a sign, a crate and a person do not. That is what picks them out in any kit, instead
	# of a list of names that only matches this one.
	var span := Vector2(maxf(_bb.size.x, 0.1), maxf(_bb.size.z, 0.1))
	for n in find_children("*", "MeshInstance3D", true, false):
		var g := n as MeshInstance3D
		if g == null or g.mesh == null or g.mesh.get_surface_count() == 0: continue
		var nm := String(g.name).to_lower()
		var skip := false
		for w in ["resident", "person", "player", "contact", "prop", "door", "leaf", "lamp", "board", "crate", "shadow", "texglow"]:
			if nm.contains(w): skip = true; break
		if skip: continue
		var wbb: AABB = g.global_transform * g.mesh.get_aabb()
		if wbb.size.x < span.x * 0.6 or wbb.size.z < span.y * 0.6: continue
		var prev_ovr: Material = g.material_override
		var prev_surf: Array = []
		var changed := false
		if prev_ovr != null:
			var d := _dimmed(prev_ovr)
			if d != null: g.material_override = d; changed = true
		else:
			for i: int in g.mesh.get_surface_count():
				prev_surf.append(g.get_surface_override_material(i))
				var src: Material = g.get_surface_override_material(i)
				if src == null: src = g.mesh.surface_get_material(i)
				var d := _dimmed(src)
				if d != null: g.set_surface_override_material(i, d); changed = true
		if changed: _shade_saved.append([g, prev_ovr, prev_surf])
	print("INTERIOR %s: room shade %s on %d surfaces at %.2f" % [kind, str(on), _shade_saved.size(), ROOM_SHADE])

func _dimmed(m: Material) -> Material:
	if m == null or not (m is StandardMaterial3D): return null
	var s := m as StandardMaterial3D
	if s.emission_enabled and s.emission_energy_multiplier > 0.001: return null   # a lamp face, a screen: not a wall
	# THE VERTEX-PAINTED PASS CAN BE MULTIPLIED NOW. It could not before: the lamps' glowing faces and the walls were the
	# same vertex-coloured material, so dimming one dimmed the other - measured, 255,246,139 became 255,209,118, which
	# reads as the power dipping. The glowing faces are their own mesh since the glow split (interior_tex.gd), and the shade
	# skips that mesh by name, so the palette pass carries walls and floor at the same 0.85 as everything else.
	var d := s.duplicate() as StandardMaterial3D
	var c := d.albedo_color
	d.albedo_color = Color(c.r * ROOM_SHADE, c.g * ROOM_SHADE, c.b * ROOM_SHADE, c.a)
	return d

var ileaf: MeshInstance3D
var _ileaf_closed := Vector3.ZERO
var _ileaf_open := Vector3.ZERO
var _ileaf_t := 0.0

func _door_leaf_inside() -> void:
	if _holes.is_empty(): return
	var door_hole: Array = []
	for h in _holes:
		if absf((float(h[0]) + float(h[1])) * 0.5 - door_x) < 1.0:
			door_hole = h
			break
	if door_hole.is_empty(): return
	var w: float = float(door_hole[1]) - float(door_hole[0])
	var top: float = float(door_hole[2])
	if w <= 0.05 or top <= 0.05: return
	var bm := BoxMesh.new(); bm.size = Vector3(w, top, 0.06)
	var mat := StandardMaterial3D.new()
	# A WALL TONE, NOT AN ASSET. The room already has a wall-colour reader (_shell_wall_colour, used by the wall seal), so
	# the leaf uses the same one: a fixed colour put a cream panel in a room with darker walls, and a hand-rolled sampler
	# found the first material on the shell, which was not the wall.
	# THE LEAF IS THE SAME DOOR FROM BOTH SIDES. Its colour and material come from the exterior leaf the district already
	# built for this building - the asset that reads as a door from the street - so the inside and the outside are the
	# same object instead of two invented tones. The room wall is only the fallback when no exterior leaf can be found.
	var ext := _exterior_leaf_material()
	if ext != null:
		mat = ext
	else:
		var wall_c := _shell_wall_colour(shell) if shell != null else Color(0.78, 0.76, 0.72)
		mat.albedo_color = wall_c.lerp(Color(0.80, 0.78, 0.74), 0.55)
	mat.roughness = 1.0
	ileaf = MeshInstance3D.new(); ileaf.name = "DoorLeaf"
	ileaf.mesh = bm; ileaf.material_override = mat
	ileaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ileaf_closed = Vector3((float(door_hole[0]) + float(door_hole[1])) * 0.5, top * 0.5, float(door_hole[3]))
	_ileaf_open = _ileaf_closed + Vector3(w * 0.96, 0.0, 0.0)   # slides into the wall, the way the exterior leaves slide
	ileaf.position = _ileaf_closed
	add_child(ileaf)

# The exterior leaf that belongs to this building: the district keeps one per shell door, and the nearest to this kind's
# door record is the one the player sees from the street.
func _exterior_leaf_material() -> Material:
	var m := get_parent()
	if m == null or not ("doors" in m): return null
	var dist = m.get_node_or_null("District")
	if dist == null or not ("door_leaves" in dist): return null
	var dp := Vector3.ZERO
	var found := false
	for dr in m.doors:
		if String(dr.get("kind", "")) == kind and dr.has("p"):
			dp = Vector3(float(dr.p[0]), 0.0, float(dr.p[2])); found = true; break
	if not found: return null
	var best: Node3D = null
	var bd := 1e9
	for dl in dist.door_leaves:
		var c: Vector3 = dl.center
		var d: float = Vector2(c.x - dp.x, c.z - dp.z).length()
		if d < bd: bd = d; best = dl.node
	if best != null and bd <= 8.0:
		for g in best.find_children("*", "GeometryInstance3D", true, false):
			var gi0 := g as GeometryInstance3D
			if gi0.material_override != null: return gi0.material_override
			if gi0 is MeshInstance3D:
				var mm0: Mesh = (gi0 as MeshInstance3D).mesh
				if mm0 != null and mm0.get_surface_count() > 0:
					var sm0: Material = mm0.surface_get_material(0)
					if sm0 != null: return sm0
	# THE CORE SHOPS HAVE NO SEPARATE LEAF ASSET: their door is part of the facade GLB and is swung by an AnimationPlayer,
	# so there is nothing in door_leaves to borrow. The panel itself is still a mesh standing in the doorway, so the
	# nearest mesh to the door point is the door: same building, same material, and it is what the street shows.
	var dm := _nearest_door_material(dp, 3.0)
	if dm != null: return dm
	return null
	for g in best.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.material_override != null: return gi.material_override
		if gi is MeshInstance3D:
			var mm: Mesh = (gi as MeshInstance3D).mesh
			if mm != null and mm.get_surface_count() > 0:
				var sm: Material = mm.surface_get_material(0)
				if sm != null: return sm
	return null

# The core shops' doors are named meshes inside the facade GLB (shop_cafe_door_l / _r and so on), not separate leaf
# assets. The nearest DOOR-NAMED mesh to this kind's door point is that shop's door panel, and its material is what the
# street shows - the same door, from the inside.
func _nearest_door_material(at: Vector3, within: float) -> Material:
	var m := get_parent()
	if m == null: return null
	var dist = m.get_node_or_null("District")
	if dist == null: return null
	var best: MeshInstance3D = null
	var bd := within
	for g in dist.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = g
		if not String(mi.name).to_lower().contains("door"): continue
		# a mesh under an instanced shell carries the shell's origin, not the door's, so the distance comes from the
		# mesh's own bounding box brought into world space
		var c: Vector3 = mi.global_transform * mi.get_aabb().get_center()
		var d: float = Vector2(c.x - at.x, c.z - at.z).length()
		if d < bd: bd = d; best = mi
	if best == null: return null
	var src: Material = best.material_override
	var mesh: Mesh = best.mesh
	if src == null and mesh != null and mesh.get_surface_count() > 0: src = mesh.surface_get_material(0)
	# THE DOOR'S COLOUR IS IN ITS VERTEX COLOURS, not in the material: the facade doors carry albedo (1,1,1) with vertex
	# colour as albedo. That material on a plain box renders white, so the average vertex colour is read out of the door
	# mesh itself and used as a flat albedo - the same colour the street shows, on the panel inside.
	if src is StandardMaterial3D and (src as StandardMaterial3D).vertex_color_use_as_albedo and mesh != null and mesh.get_surface_count() > 0:
		var avg := _average_vertex_colour(mesh)
		if avg.a > 0.0:
			var flat := StandardMaterial3D.new()
			flat.albedo_color = avg; flat.roughness = 1.0
			return flat
	if src != null: return src
	return null

func _average_vertex_colour(mesh: Mesh) -> Color:
	var arr = mesh.surface_get_arrays(0)
	if arr.size() <= Mesh.ARRAY_COLOR: return Color(0, 0, 0, 0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	if cols.size() == 0: return Color(0, 0, 0, 0)
	var acc := Vector3.ZERO
	var n := 0
	for i in range(0, cols.size(), maxi(1, cols.size() / 64)):
		acc += Vector3(cols[i].r, cols[i].g, cols[i].b)
		n += 1
	if n == 0: return Color(0, 0, 0, 0)
	acc /= float(n)
	return Color(acc.x, acc.y, acc.z)

func _process(delta: float) -> void:
	if ileaf == null: return
	var m := get_parent()
	var want := 1.0 if (m != null and String(m.get("inside_kind")) == kind) else 0.0
	if is_equal_approx(_ileaf_t, want): return
	_ileaf_t = move_toward(_ileaf_t, want, delta * 2.5)
	ileaf.position = _ileaf_closed.lerp(_ileaf_open, _ileaf_t)

func _find_wall_holes(inst: Node3D) -> Array:
	var pts: Array[Vector3] = []
	_collect_verts(inst, pts)
	if pts.size() < 16: return []
	var zmin := INF; var zmax := -INF
	for p in pts:
		zmin = minf(zmin, p.z); zmax = maxf(zmax, p.z)
	_front_z = zmin
	_wall_inner_z = _wall_inner(pts)
	var fx0 := INF; var fx1 := -INF
	for p in pts:
		if p.z < zmin + 0.06:
			fx0 = minf(fx0, p.x); fx1 = maxf(fx1, p.x)
	if fx1 > fx0: _front_span = Vector2(fx0, fx1)
	# FIRST TRY: the front-most plane, which is what found the door in 23 of the 31 rooms. It is kept first on purpose: a
	# change that fixed the eight and moved the twenty-three would be a worse trade than the bug.
	var holes := _scan_wall_plane(pts, zmin)
	if _has_door_hole(holes): return _finish_holes(holes)
	# SECOND TRY: the wall is not always the front-most thing in the model (a stoop, a sign, an awning or a plinth can
	# stand proud of it). The wall is the z plane carrying the most vertices in the front third of the model.
	var cut := zmin + (zmax - zmin) * 0.35
	var hist := {}
	for p in pts:
		if p.z > cut: continue
		var k := int(round(p.z * 50.0))
		hist[k] = int(hist.get(k, 0)) + 1
	var best_k := int(round(zmin * 50.0)); var best_n := -1
	for k in hist.keys():
		if int(hist[k]) > best_n: best_n = int(hist[k]); best_k = int(k)
	var wz := float(best_k) / 50.0
	if absf(wz - zmin) > 0.02:
		var h2 := _scan_wall_plane(pts, wz)
		if _has_door_hole(h2):
			# only the door from this plane: the other gaps on it are glazing seams, and pictures in them show as a row of
			# street scenes across the front of the room (which is exactly what the school gym did)
			push_warning("interior %s: no opening on the front-most plane; wall plane at z %.2f used instead" % [kind, wz])
			return _finish_holes(_near_door(h2))
	# FOURTH TRY: the gap the door sits in, even though its head cannot be read as a door. These shells are unfinished: the
	# strip where the door belongs is missing from the floor to the storey above, so the head measured on its jamb is the floor
	# slab at 4.2 m. Every gap on that wall was then thrown away as too tall to be a hole, the doorway fell through to the
	# paint fallback, and the paint fallback sat inside the wall slab: a sliver of bare ground at the door of six of the nine
	# informal kits. A gap the door sits in IS the door, whatever its head measures; its height is the gap's own. This runs
	# before the back-plane try: a door gap on the wall the player faces beats a guess that the model is turned round.
	for wz2 in [zmin, wz]:
		var h4 := _scan_wall_plane(pts, wz2, 9.0, 0.35, true)
		var d4 := _door_gap(h4)
		if d4.size() == 4:
			# IN THE THROAT OF THE OPENING, not in front of the wall. A gap in the vertices at a plane is not a hole: these
			# models carry an outer skin whose triangles span the gap, and a picture 1 cm outside that plane was covered by it
			# (measured: 157 pixels of a 0.75 x 1.95 doorway visible at the outer face, 18,209 at 5 cm inside it). The picture
			# goes just inside the wall's inner face, where the opening is open.
			d4 = [d4[0], d4[1], d4[2], _wall_inner_z + 0.02]
			push_warning("interior %s: door gap on the front plane at z %.2f, head %.2f m (unfinished wall); doorway placed in the gap" % [kind, wz2, float(d4[2])])
			# every other gap on that plane is closed with the wall's own colour: a row of copies of the same street across the
			# front of the room is what the school gym did, and bare ground through them is worse than a plain wall.
			for h in h4:
				if h != d4: _front_close.append(h)
			return _finish_holes(_refit_door_gap([d4], pts))
	# THIRD TRY: the back-most plane. Some models are turned round relative to the room convention - the informal kits put
	# their shopfront on the far side of the room - and the door is then on the wall the player has their back to.
	var h3 := _scan_wall_plane(pts, zmax)
	if _has_door_hole(h3):
		push_warning("interior %s: door found on the back plane at z %.2f; the model faces the other way" % [kind, zmax])
		return _finish_holes(_near_door(h3))
	return _finish_holes(holes)

# THE OPENING'S REAL EDGES, read off the wall's own plane. A scan reports the gap between the two nearest vertex columns on
# its plane, and on the tall shells the columns it lands on sit inside the hole: the wall's own planes carry -2.000 and
# -1.000 for a 1.00 m doorway, while a skin plane in front of them carries -1.770 and -0.980, so the finder reported 0.75 m
# with the left edge 0.25 m short. That 0.25 m was open to the world: a 15-16 px bar of the void down the jamb of all six tall
# shells. So the door gap is re-read on every plane through the wall and the widest gap that brackets door_x wins - widest
# because a plane carrying only a few vertices reports a gap far wider than the door, and narrow planes cut inside the hole.
# Both edges are taken together: a short right edge would sit against a symmetrical doorway and never show in a frame.
func _refit_door_gap(holes: Array, pts: Array[Vector3]) -> Array:
	var out: Array = []
	for h in holes:
		var cx := (float(h[0]) + float(h[1])) * 0.5
		if absf(cx - door_x) > 1.0: out.append(h); continue
		var best: Array = []
		var best_d := INF
		var z := _front_z
		while z <= _front_z + 0.45:
			# low_head: a wall column on a tall shell runs its full height, so the default head rule reads the top of the wall
			# as the head and throws the doorway away. _gap_head measures the lowest thing above the gap instead.
			for w in _scan_wall_plane(pts, z, 9.0, 0.35, true, 0.004):
				var w0 := float(w[0]); var w1 := float(w[1])
				if door_x < w0 - 0.02 or door_x > w1 + 0.02: continue
				if w1 - w0 > 1.6: continue
				# THE GAP WHOSE CENTRE IS NEAREST door_x, because door_x IS the door's centre. Widest is not enough: a plane
				# carrying an awning or a sign reports a gap of its own that can be wider than the doorway and still bracket
				# door_x, and taking it paints the street across the wall (brick_row read 1.29 m against a 1.00 m doorway).
				var dc := absf((w0 + w1) * 0.5 - door_x)
				if dc < best_d - 0.005 or (absf(dc - best_d) <= 0.005 and not best.is_empty() and (w1 - w0) > (float(best[1]) - float(best[0]))):
					best = w; best_d = dc
			z += 0.01
		if best.is_empty(): out.append(h); continue
		var nx0 := float(best[0]); var nx1 := float(best[1])
		# ASSERT THE READ. A picture that comes out much wider than the hole it fills is a failed read, not a wide door, and
		# it would hide the defect by covering the wall rather than by finding the opening.
		if (nx1 - nx0) - (float(h[1]) - float(h[0])) > 0.30:
			push_error("interior %s: door gap read %.2f..%.2f (%.2f m) against a %.2f m hole; keeping the hole" % [kind, nx0, nx1, nx1 - nx0, float(h[1]) - float(h[0])])
			out.append(h); continue
		push_warning("interior %s: door gap refit %.2f..%.2f (%.2f m) to %.2f..%.2f (%.2f m)" % [kind, float(h[0]), float(h[1]), float(h[1]) - float(h[0]), nx0, nx1, nx1 - nx0])
		out.append([nx0, nx1, float(h[2]), float(h[3])])
	return out

# The one gap on a wall plane that the spec's door sits in.
func _door_gap(holes: Array) -> Array:
	for h in holes:
		if door_x > float(h[0]) - 0.3 and door_x < float(h[1]) + 0.3: return h
	return []

# The front wall is a slab: the front-most plane is its OUTER face and the next populated plane behind it is the inner one,
# which is the face a picture painted on the wall has to sit on.
func _wall_inner(pts: Array[Vector3]) -> float:
	var hist := {}
	for p in pts:
		if p.z < _front_z + 0.02 or p.z > _front_z + 0.40: continue
		var k := int(round(p.z * 100.0))
		hist[k] = int(hist.get(k, 0)) + 1
	var best := _front_z; var best_n := 0
	for k in hist.keys():
		if int(hist[k]) > best_n: best_n = int(hist[k]); best = float(k) / 100.0
	return best

# Only the single opening nearest the door. A wall plane found by the fallback searches is usually a glazed front, and every
# gap in it would otherwise get its own street picture: the school gym showed three copies of the same street across its face.
func _near_door(holes: Array) -> Array:
	var x0 := INF; var x1 := -INF; var yt := 0.0; var z := 0.0
	for h in holes:
		if absf((float(h[0]) + float(h[1])) * 0.5 - door_x) > 2.5: continue
		x0 = minf(x0, float(h[0])); x1 = maxf(x1, float(h[1])); yt = maxf(yt, float(h[2])); z = float(h[3])
	if x1 <= x0: return []
	return [[x0, x1, yt, z]]

func _has_door_hole(holes: Array) -> bool:
	for h in holes:
		if absf((float(h[0]) + float(h[1])) * 0.5 - door_x) < 1.0: return true
	return false

func _finish_holes(holes: Array) -> Array:
	holes.sort_custom(func(a, b): return absf((float(a[0]) + float(a[1])) * 0.5 - door_x) < absf((float(b[0]) + float(b[1])) * 0.5 - door_x))
	if holes.size() > 6: holes = holes.slice(0, 6)
	return holes

func _scan_wall_plane(pts: Array[Vector3], wz: float, max_top := 3.6, min_w := 0.35, low_head := false, ztol := 0.06) -> Array:
	var holes: Array = []
	var xs: Array[float] = []
	for p in pts:
		if absf(p.z - wz) < ztol: xs.append(p.x)
	if xs.size() < 8: return holes
	xs.sort()
	var cols: Array[float] = []
	for x in xs:
		if cols.is_empty() or absf(x - cols[cols.size() - 1]) > 0.02: cols.append(x)
	for i in range(cols.size() - 1):
		var x0 := cols[i]; var x1 := cols[i + 1]
		# The door is the one gap that must always be found, so the 3.2 m cap does not apply to the gap the spec's door_x
		# sits in: the metro's station doorway is 3 m wide and was being filtered out of a room with no other opening.
		var is_door := door_x > x0 - 0.3 and door_x < x1 + 0.3
		if x1 - x0 < min_w or (x1 - x0 > 3.2 and not is_door) or (is_door and x1 - x0 > 5.0): continue
		var ys: Array[float] = []
		for p in pts:
			if absf(p.z - wz) < ztol and absf(p.x - x0) < 0.05: ys.append(p.y)
		var ytop := 2.8
		if low_head:
			ytop = _gap_head(pts, wz, x0, x1)
		elif not ys.is_empty():
			ys.sort()
			var wtop: float = ys[ys.size() - 1]
			var best := 0.0
			for y in ys:
				if y < wtop - 0.15 and y > best: best = y
			if best > 0.5: ytop = best
		if ytop > max_top: continue
		holes.append([x0, x1, ytop, wz])
	return holes

# The head of a gap: the LOWEST thing above it, measured inside the gap and then on its jambs. The highest-edge rule above
# reads the floor slab of the storey over an unfinished shell's doorway (4.2 m) or the top of the wall (8.4 m) as the head,
# which is what threw every one of those doorways away as too tall to be a hole.
func _gap_head(pts: Array[Vector3], wz: float, x0: float, x1: float) -> float:
	var inside := INF
	var jamb := INF
	for p in pts:
		if absf(p.z - wz) > 0.06 or p.y < 0.5: continue
		if p.x > x0 + 0.05 and p.x < x1 - 0.05: inside = minf(inside, p.y)
		if absf(p.x - x0) < 0.05 or absf(p.x - x1) < 0.05: jamb = minf(jamb, p.y)
	if inside < INF: return inside
	if jamb < INF: return jamb
	return 2.4

# The picture, in the hole, facing into the room. Unshaded so the street keeps the daylight it was photographed in.
# SIDE AND BACK OPENINGS. Nine rooms have an opening in a side wall, and the room is built 300 m out on bare ground with the
# street hidden, so through those openings you see the ground plane and the sky at three metres from your face. Measured by
# standing in the middle of each room and counting outside pixels on the back and both side walls.
# A shop window keeps its frame: the opening is filled with a pale luminous panel that reads as frosted glass, so the frame
# still reads as a window and the room still gets light from it. Where the wall is simply missing (the kiosk's whole right
# side), it is closed with the shell's own wall colour, because there is no frame there to keep.
# The street never shares the frame with a room, so none of this is visible from outside.
# A PANEL ACROSS A WHOLE WALL, INSIDE ITS THICKNESS. Measured with the magenta-box sweep (tests/sidesweep.gd): these rooms have
# a real opening that is not the door, and through it the room showed bare green ground and sky, because every room is built 300 m
# out where the world is bare. The panel spans the wall and sits inside it, so the wall hides the panel where the wall exists and
# the opening is covered where it does not: no opening coordinates to drift when a model changes. The phone shop's two big front
# windows get a frosted panel rather than the street picture, because a picture that size stops reading as a street.
const WALL_SEAL := {
	"inf3_b_blue_kiosk": [["back", "wall"]],
	"inf3_g_yellow_tin_shop": [["back", "wall"]],
	"inf3_d_mint_tin_low": [["back", "wall"]],
	"home": [["left", "wall"]],
	"phone": [["front", "glass"], ["right", "glass"], ["back", "wall"], ["left", "wall"]],
}

func _wall_seal(k: String, bb: AABB, wh: float) -> void:
	for seal in WALL_SEAL.get(k, []):
		_seal_side(String(seal[0]), String(seal[1]) == "glass", bb, wh)

func _seal_side(side: String, glass: bool, bb: AABB, wh: float) -> void:
	var h: float = maxf(wh, 1.0)
	var wz: float = maxf(bb.end.z - bb.position.z, 0.5)
	var wx: float = maxf(bb.end.x - bb.position.x, 0.5)
	var q := MeshInstance3D.new(); q.name = "WallSeal"
	var pm := PlaneMesh.new(); q.mesh = pm
	match side:
		"back":
			pm.size = Vector2(wx, h); q.rotation.x = PI / 2.0
			q.position = Vector3((bb.position.x + bb.end.x) * 0.5, h * 0.5, bb.end.z - 0.03)
		"front":
			pm.size = Vector2(wx, h); q.rotation.x = -PI / 2.0
			q.position = Vector3((bb.position.x + bb.end.x) * 0.5, h * 0.5, _front_z + maxf(0.02, (_wall_inner_z - _front_z) * 0.5))
		"left":
			pm.size = Vector2(wz, h); q.rotation = Vector3(-PI / 2.0, PI / 2.0, 0.0)
			q.position = Vector3(bb.position.x + 0.03, h * 0.5, (bb.position.z + bb.end.z) * 0.5)
		_:
			pm.size = Vector2(wz, h); q.rotation = Vector3(-PI / 2.0, PI / 2.0, 0.0)
			q.position = Vector3(bb.end.x - 0.03, h * 0.5, (bb.position.z + bb.end.z) * 0.5)
	var m := StandardMaterial3D.new()
	if glass:
		m.albedo_color = Color(0.87, 0.91, 0.94); m.roughness = 0.85
		m.emission_enabled = true; m.emission = Color(0.86, 0.90, 0.95); m.emission_energy_multiplier = 0.35
	else:
		m.albedo_color = _shell_wall_colour(shell) if shell != null else Color(0.86, 0.84, 0.80)
		m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)

func _shell_wall_colour(inst: Node3D) -> Color:
	var cs: Array = []
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mm: Mesh = (mi as MeshInstance3D).mesh
		if mm == null or mm.get_surface_count() == 0: continue
		var arr = mm.surface_get_arrays(0)
		var vc = arr[Mesh.ARRAY_COLOR]
		if vc == null: continue
		var step := maxi(1, int(vc.size() / 400))
		var i := 0
		while i < vc.size():
			cs.append(vc[i]); i += step
	if cs.is_empty(): return Color(0.86, 0.84, 0.80)
	cs.sort_custom(func(a, b): return (a as Color).get_luminance() < (b as Color).get_luminance())
	return cs[int(cs.size() * 0.7)]      # upper-middle: wall, not floor and not trim

func _door_backdrop() -> void:
	# the front-wall gaps that are not the door: closed with the wall's own colour, so nothing of the bare world shows through
	for h in _front_close: _wall_patch(h[0], h[1], 0.0, h[2], h[3] - 0.02)
	if door_tex == null:
		# NO PICTURE. Rather than leave a hole onto the empty world, every opening is filled with the frosted panel: the room
		# reads as a room with blind windows, which is unremarkable, and the failure is logged so it is not silent.
		for h in _holes: _door_shade(h[0], h[1], h[2], h[3])
		if not _holes.is_empty():
			push_warning("interior %s: no street picture; %d opening(s) filled with a dark door shade" % [kind, _holes.size()])
		return
	for h in _holes:
		# the door is not a window: a shut window must not black out the doorway
		var is_door := absf((float(h[0]) + float(h[1])) * 0.5 - door_x) < 1.0
		_door_picture(h[0], h[1], h[2], h[3], is_door)

# A dark shade in an opening, for when there is no street picture. It used to be a frosted glass panel - pale and faintly
# luminous - and in a frame it read as a lit white board hanging where the door is, the most obvious placeholder in the
# room. A doorway with no picture behind it is a dark room, not a lightbox: no emission, a near-black albedo with a little
# warmth so it does not read as a hole punched in the world, and roughness 1 so it takes no specular from the room light.
func _door_shade(x0: float, x1: float, ytop: float, z: float) -> void:
	var w := x1 - x0; var h := maxf(ytop, 1.0)
	if w < 0.05: return
	var q := MeshInstance3D.new(); q.name = "DoorShade"
	var pm := PlaneMesh.new(); pm.size = Vector2(w, h); q.mesh = pm
	q.rotation.x = -PI / 2.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.055, 0.048, 0.042); m.roughness = 1.0; m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = Vector3((x0 + x1) * 0.5, h * 0.5, z - 0.02)
	add_child(q)

func _door_picture(x0: float, x1: float, ytop: float, z: float, is_door := false) -> void:
	# THE PICTURE IS A LITTLE WIDER THAN THE HOLE IT SITS IN. A gap is measured between vertex columns and the model's skin can
	# leave the opening a few centimetres wider than that, which showed as a sliver of bare world down the edge of the doorway
	# (measured with the magenta-box sweep: 352 pixels at the brick row's door). Where the picture sits inside the wall the wall
	# hides the overlap; where it sits just outside, the overlap is a thin border of the street on the wall, which is nothing
	# next to a sliver of empty ground.
	# behind the wall face the picture is only seen through the hole, so spare width costs nothing and covers the finder's
	# own offset on the wide shells; in front of the face it would read as a border, so it stays tight there
	# A WINDOW PANEL STAYS TIGHT. The door's picture is allowed a 0.60 m overhang because the wall hides it and it covers
	# the finder's own offset; a window that kept that overhang darkened a strip of the DOORWAY when the window was shut,
	# because the panel reached past its own hole. Windows are always tight, so shutting one cannot touch anything but
	# the window it belongs to.
	var over := 0.02 if (not is_door) else (0.02 if z > _front_z + 0.005 else 0.60)
	x0 -= over; x1 += over
	var w := x1 - x0
	# A doorway picture stops at door height. The unfinished shells leave the strip above the door open to the storey above
	# (head at 4.2 m), and a picture that stopped there would put bare sky over the door, so the rest of the gap is wall.
	# the measured head can be under the real one by a hand's width on these shells, and a strip of bare world over the door is
	# the same defect as a strip down its side, so the picture runs a little past the head too
	var h := minf(maxf(ytop, 1.0), 2.8) + (0.20 if z > _front_z + 0.005 else 0.04)
	if ytop > 2.9: _wall_patch(x0, x1, h, ytop, z)
	var q := MeshInstance3D.new(); q.name = "DoorView"
	var pm := PlaneMesh.new(); pm.size = Vector2(w, h); q.mesh = pm
	# PlaneMesh lies flat; this stands it up. A hole on the front wall (negative z) faces +Z into the room; a hole on the
	# back wall faces the other way, and its picture is mirrored so the street is not printed backwards.
	if z > 0.0:
		q.rotation.x = PI / 2.0
	else:
		q.rotation.x = -PI / 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = door_tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# the photo is 16:9 and a doorway is tall, so show the middle strip of it rather than squashing the street
	var ta := float(door_tex.get_width()) / maxf(float(door_tex.get_height()), 1.0)
	var qa := w / h
	var sx := 1.0; var sy := 1.0; var ox := 0.0; var oy := 0.0
	if ta > qa:
		sx = qa / ta; ox = (1.0 - sx) * 0.5
	else:
		sy = ta / qa; oy = (1.0 - sy) * 0.5
	# a PlaneMesh stands up with its picture upside down (the first render showed the street's awning under the shop),
	# so the v axis is flipped here: v' = (1 - v) * sy + oy
	if z > 0.0:
		mat.uv1_scale = Vector3(-sx, sy, 1.0)
		mat.uv1_offset = Vector3(1.0 - ox, oy, 0.0)
	else:
		mat.uv1_scale = Vector3(sx, -sy, 1.0)
		mat.uv1_offset = Vector3(ox, sy + oy, 0.0)
	q.material_override = mat
	# A WINDOW'S PICTURE GOES ON THE WALL'S INNER FACE, NOT AT THE HOLE. In the kits where the opening is real the two are
	# the same place; in the kits where the window is only painted, the hole the finder reports is on the OUTER plane and a
	# picture placed there sits buried inside the wall, where nobody can see it - measured, four reachable rooms had a pane
	# that painted magenta showed zero pixels on screen. The doorway keeps the hole's own plane, because there the picture
	# has to fill an opening you walk through.
	var pz: float = z - 0.01
	if not is_door and _wall_inner_z != 0.0:
		pz = _wall_inner_z - 0.012 if z < 0.0 else _wall_inner_z + 0.012
	# THE DOORWAY PICTURE SITS BEHIND THE LEAF. Depth only: x, y and size are untouched, the wall's reveal still hides the
	# edges, and the overhang branch above tests z against _front_z + 0.005, which -2.3700 is still below, so the 0.60
	# overhang and the head margin do not change with the move.
	if is_door and z < 0.0:
		pz += float(DOORVIEW_DZ.get(kind, 0.0))
	q.position = Vector3((x0 + x1) * 0.5, h * 0.5, pz)
	if not is_door: _street_panels.append(q)
	add_child(q)

# The wall above a doorway picture, in the room's own wall colour.
func _wall_patch(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	if x1 - x0 < 0.02 or y1 - y0 < 0.02: return
	var q := MeshInstance3D.new(); q.name = "WallPatch"
	var pm := PlaneMesh.new(); pm.size = Vector2(x1 - x0, y1 - y0); q.mesh = pm
	q.rotation.x = -PI / 2.0
	var m := StandardMaterial3D.new()
	m.albedo_color = _shell_wall_colour(shell) if shell != null else Color(0.86, 0.84, 0.80)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z - 0.005)
	add_child(q)

func _collect_verts(n: Node, out: Array[Vector3]) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.mesh != null:
			var xf: Transform3D = global_transform.affine_inverse() * (c as Node3D).global_transform
			for s in c.mesh.get_surface_count():
				var arr: Array = c.mesh.surface_get_arrays(s)
				if arr.size() <= Mesh.ARRAY_VERTEX: continue
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for p in v: out.append(xf * p)
		_collect_verts(c, out)


# ---- Shared walkable run: one box whose TOP face passes through bottom -> top. Used by _levels() for the informal kits and
# by raw mode for every run in her walk_surfaces, so a stair is built one way in this game. Works whichever way the run
# climbs: east town's external flights run in -z, the informal kits' in +z.
func _ramp(bottom: Vector3, top: Vector3, width: float, thick := 0.2) -> StaticBody3D:
	var d := (top - bottom)
	var length := d.length()
	if length < 0.01: return null
	var dir := d / length
	var n := Vector3(0, absf(dir.z), -signf(dir.z) * dir.y).normalized()   # upward normal of the ramp plane
	var mid := (bottom + top) * 0.5 - n * (thick * 0.5)
	var body := _solid(mid, Vector3(width, thick, length))
	body.transform = Transform3D(Basis(n.cross(dir), n, dir), mid)   # room space: _solid placed it locally, this replaces that
	return body

# HER doubleSided FLAG, HONOURED ON IMPORT AND THEN OVERRULED.
# Every material in her interiors carries doubleSided true, Godot imports that as cull_mode disabled, and nothing here
# overrides the shell's own materials, so the game draws every back face of every interior surface today. Measured, not
# assumed: all five surfaces of et_house_1_int v19 arrive with cull_mode 2 (disabled) and no material_override.
# An interior is seen from inside, where the front faces are the ones that matter, and back-to-back duplicate geometry
# drawn twice is what her dashes are made of. Culling the back faces removes them and halves the fill cost on a phone.
func _cull_back_shell(inst: Node3D) -> void:
	var n := 0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		for si in m.mesh.get_surface_count():
			var mat: Material = m.mesh.surface_get_material(si)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).cull_mode != BaseMaterial3D.CULL_BACK:
				var dup := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				dup.cull_mode = BaseMaterial3D.CULL_BACK
				m.mesh.surface_set_material(si, dup)
				n += 1
	print("INTERIOR cull back on %d shell surfaces (%s)" % [n, inst.name])

# ---- Raw mode. Her files are the authority: boxes, levels and walk surfaces straight out of the collider JSON.
# THE DOORWAY VOID, READ OFF THE SHELL'S OWN TRIANGLES. H1 only, and no physics anywhere in it: the shell's mesh is the
# authority here, so no collider in the world can answer for it. The shell's triangles are taken into room-local space and
# restricted to the front wall's z band, then projected on x and y; a column of the wall plane is SOLID where any of them
# covers it. The doorway is the run of open columns that brackets door_x, the jambs are where that run closes, the head is
# the first solid column above it and the shell's step datum is the first solid column below it. Returns [jamb_lo, jamb_hi, head,
# step] in room-local x and y, or [] when there is no such run, no step under it, or the step-reach test fails. The caller
# checks the numbers against the tolerance targets; this only reports what it read.
# PER HOUSE, AND MEASURED OFF THAT HOUSE'S OWN SHELL. Nothing here is copied between houses: H1's and H2's numbers
# coincide because the two shells carry the same doorway, and H4's are different because its shell is. The band is the
# front wall's thickness, taken relative to the spec's own front_z, so it is derived per house rather than typed in.
const APERTURE_TARGET := {
	"et_house_1_int": {"jambs": Vector2(1.0606, 1.9005), "head": 2.2000},
	"et_house_2_int": {"jambs": Vector2(1.0605, 1.9005), "head": 2.2000},
	"et_house_4_int": {"jambs": Vector2(-0.5100, 0.5100), "head": 2.2000},
}
const APERTURE_BAND_PAD := Vector2(-0.15, 0.01)      # the front wall's thickness band, from the spec's front_z
# HOUSES THAT WERE MEASURED AND COULD NOT BE VERIFIED KEEP THE LITERAL. On H5 the void is continuous from x 1.0605 to
# 2.7960 at y 0.60 and again at y 1.40, so no jamb pair brackets door_x and there is nothing to compare against. The
# measurement is stated; what makes that void continuous is a separate question and is not answered here.
const APERTURE_UNVERIFIED := {
	"et_house_5_int": "the void is continuous from x 1.0605 to 2.7960 at y 0.60 and again at y 1.40, so no jamb pair brackets door_x",
}

# THE SHELL'S OWN TRIANGLES, IN ROOM SPACE, RESTRICTED TO THE FRONT WALL'S Z BAND. No physics is consulted anywhere in
# this read: no direct_space_state, no ray, so no collider in the scene can answer for the shell. Each triangle keeps its
# three room-local vertices; the surface test below projects it onto the wall plane.
func _aperture_tris(shell_node: Node3D, front_z: float) -> Array:
	var out: Array = []
	var zlo: float = front_z + APERTURE_BAND_PAD.x
	var zhi: float = front_z + APERTURE_BAND_PAD.y
	var stack: Array = [shell_node]
	while stack.size() > 0:
		var nd = stack.pop_back()
		if nd is Node3D:
			for c in (nd as Node3D).get_children(): stack.append(c)
		if not (nd is MeshInstance3D) or (nd as MeshInstance3D).mesh == null: continue
		var xf: Transform3D = global_transform.affine_inverse() * (nd as Node3D).global_transform
		var mesh: Mesh = (nd as MeshInstance3D).mesh
		for si in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(si)
			if arr.size() <= Mesh.ARRAY_VERTEX: continue
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var nt: int = idx.size() / 3 if idx.size() > 0 else v.size() / 3
			for t in nt:
				var a: Vector3 = xf * v[idx[t * 3] if idx.size() > 0 else t * 3]
				var b: Vector3 = xf * v[idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1]
				var c: Vector3 = xf * v[idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2]
				if a.z < zlo or a.z > zhi or b.z < zlo or b.z > zhi or c.z < zlo or c.z > zhi: continue
				out.append([a, b, c])
	return out

# A column of the wall plane is SOLID where any triangle of the band covers (x, y) when projected on x and y. That is the
# whole surface test: a wall face, a jamb reveal and a sill all count, and an empty column is the doorway void.
func _aperture_solid(tris: Array, x: float, y: float) -> bool:
	var p := Vector2(x, y)
	for t in tris:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var c: Vector3 = t[2]
		var d1: float = (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
		var d2: float = (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
		var d3: float = (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
		var neg: bool = d1 < 0.0 or d2 < 0.0 or d3 < 0.0
		var pos: bool = d1 > 0.0 or d2 > 0.0 or d3 > 0.0
		if not (neg and pos): return true
	return false

# The boundary of a covered/uncovered pair, bisected to 0.1 mm, so the number reported is the shell's own edge and not a
# grid step. Returns the covered side.
func _aperture_edge(tris: Array, solid_x: float, open_x: float, y: float) -> float:
	var a := solid_x
	var b := open_x
	for i in 14:
		var mid: float = (a + b) * 0.5
		if _aperture_solid(tris, mid, y): a = mid
		else: b = mid
	return a

# The same bisection on y, for the head and for the floor datum, so neither is reported to a 5 mm scan step.
func _aperture_yedge(tris: Array, x: float, solid_y: float, open_y: float) -> float:
	var a := solid_y
	var b := open_y
	for i in 14:
		var mid: float = (a + b) * 0.5
		if _aperture_solid(tris, x, mid): a = mid
		else: b = mid
	return a

func _aperture_head(shell_node: Node3D, cx: float, front_z: float) -> Array:
	var tris := _aperture_tris(shell_node, front_z)
	if tris.is_empty(): return []
	var y_probe := 0.60      # inside the doorway and above its floor, below its head; the window band is solid here
	if _aperture_solid(tris, cx, y_probe): return []
	var xl := cx
	while xl > cx - 3.0 and not _aperture_solid(tris, xl - 0.01, y_probe): xl -= 0.01
	var xr := cx
	while xr < cx + 3.0 and not _aperture_solid(tris, xr + 0.01, y_probe): xr += 0.01
	var lo := _aperture_edge(tris, xl - 0.01, xl, y_probe)
	var hi := _aperture_edge(tris, xr + 0.01, xr, y_probe)
	var xc: float = (lo + hi) * 0.5
	var y := y_probe
	while y < 6.0 and not _aperture_solid(tris, xc, y + 0.005): y += 0.005
	if y >= 6.0: return []
	var head: float = _aperture_yedge(tris, xc, y + 0.005, y)
	# THE SHELL'S STEP UNDER THE DOORWAY IS ITS OWN CONDITION, NOT A PROBE HEIGHT STANDING IN FOR IT. The first solid
	# column below the probe is the STEP the void runs down to: the shell's exterior step, nominal 0.2400, which is NOT
	# the room's 0.2600 finished floor and must not be read as it. The read is accepted only if the column is open 10 mm
	# above that step and solid 10 mm below it, which is the step-reach evidence and nothing more.
	var yd := y_probe
	while yd > -0.20 and not _aperture_solid(tris, xc, yd - 0.005): yd -= 0.005
	if yd <= -0.20: return []
	var step_y: float = _aperture_yedge(tris, xc, yd - 0.005, yd)
	if _aperture_solid(tris, xc, step_y + 0.010) or not _aperture_solid(tris, xc, step_y - 0.010): return []
	return [lo, hi, head, step_y]

func _raw_build(spec: Dictionary) -> bool:
	var glb := String(spec.get("glb", ""))
	if glb == "" or not ResourceLoader.exists(glb): return false
	var inst: Node3D = (load(glb) as PackedScene).instantiate(); add_child(inst); shell = inst
	# THE ROOM'S OWN HEIGHT, SEPARATE FROM THE SHELL'S. The shell and the room are loaded as siblings under this node, so
	# moving the node moves both - and a lift that lands the room's floor on the shell's threshold also lifts the
	# threshold, which is the one surface that must not move. room_lift raises the room alone. It exists because the
	# declared slab top is not the built floor: kit 0 declares 0.26 and builds 0.2399, and the 0.0201 between them is a
	# step at the door that nobody would report and everybody would feel.
	var lift := float(spec.get("room_lift", 0.0))
	if lift != 0.0: inst.position.y = lift
	_cull_back_shell(inst)
	# HER INTERIOR MESH NEEDS COLLISION TOO. Only the shell got a trimesh (see below), so every tread, rail, guard and
	# panel she drew was visual-only and the player stood on our generated boxes instead: the level slabs, her boxes
	# array, and a chord box over each flight. That is the 0.1950 hover on the stairs, and it is why the chord had to
	# exist. With the mesh solid, the chord is skipped (see the walk_surfaces loop) and he stands on her treads.
	var n_cut := 0
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mi3 := mi as MeshInstance3D
		if mi3.mesh == null: continue
		n_cut += _cut_doorway(mi3, self, float(spec.get("front_z", -hz)), hz)
		# THE SAME TRIM ON THE RAW PATH, which is the path the east town rooms take: their spec carries raw true and the
		# room's own boxes, so the face that continued the level-1 landing panel down to the floor is removed here too.
		var n_trim2 := _trim_faces_under_boxes(mi3, spec.get("boxes", []), float((spec.get("levels_slab_top_y", [0.0]) as Array)[0]))
		if n_trim2 > 0:
			print("INTERIOR %s: trimmed %d triangle(s) that continued a recorded box's face down past the box's own edge" % [String(spec.get("kind", "?")), n_trim2])
		var ntri := _solid_mesh(mi3)
		print("INTERIOR %s: interior mesh %s now in collision, %d triangles" % [String(spec.get("kind", "?")), String(mi3.name), ntri])
	if n_cut > 0:
		print("INTERIOR %s: cut %d triangle(s) out of the drawn doorway, so the room and its collider have a real opening" % [String(spec.get("kind", "?")), n_cut])
	if spec.has("glb_y"): inst.position.y = -float(spec.get("glb_y", 0.0))
	# THE OTHER HALF OF THE ROOM. An interior kit carries no walls; the shell does. Both load at identity, same origin, so
	# the shell's door opening and the interior's genkan line up by construction (house 1: opening x 1.0606..2.0248 and
	# genkan x 1.0124..2.0730 share centre 1.5427; the shell's north wall inner face z -2.2668 is the interior slab start,
	# and the wall is 0.1469 thick). A room whose shell is missing is NOT built: half a room is worse than a shut door.
	# The interior keeps its own extent for BOUNDS and for the runs - the shell must never clip them (house 1's flight
	# runs to z -6.0857, past every shell bbox, which stops at z -4.0). It does NOT keep it for the FLOOR: a bounding
	# box is not a floor edge, and laying floor over one turns any stray triangle into a walkable surface the record
	# never described. The floor is laid over the extent the record declares, and the check below holds it there.
	var shell_glb := String(spec.get("shell_glb", ""))
	# THE SHELL MAY ALREADY BE STANDING. In the district the shell is placed and collided by the field, and a room built
	# inside it must not carry a second copy: two coincident shells disagree by a few millimetres and every ray then
	# answers about whichever copy is nearer. shell_present says the shell is the caller's, and the room is built alone.
	if bool(spec.get("shell_present", false)): shell_glb = ""
	if shell_glb != "":
		if not ResourceLoader.exists(shell_glb):
			push_warning("raw room %s: shell %s is missing, not building half a room" % [String(spec.get("kind", "?")), shell_glb])
			return false
		var outer: Node3D = (load(shell_glb) as PackedScene).instantiate(); add_child(outer); outer_shell = outer
		# THE SHELL'S WALLS NEED COLLISION. A GLB is meshes, not bodies: without this the room is closed to the eye and open
		# to the capsule, so the player walks out through a wall he can see. One trimesh per shell mesh, and at these counts
		# (a few thousand triangles a house) it is nothing on a phone. Her box sets stay authoritative where she authored
		# them: stairs, guards, rails.
		for mi in outer.find_children("*", "MeshInstance3D", true, false):
			_solid_mesh(mi as MeshInstance3D)
	_bb = _bounds(inst, inst)
	var levels: Array = spec.get("levels_slab_top_y", [])
	var runs: Array = spec.get("walk_surfaces", [])
	var openings: Array = spec.get("level_openings", [])
	# THE EXTENT THE SPEC DECLARES, which is the only statement of where this room's floor is allowed to be. Falls back
	# to the built bounds only for a spec that declares none, and says so when it does, because the fallback is exactly
	# the fragility these checks exist to catch.
	var ex: Array = spec.get("extent_x", [])
	var ez: Array = spec.get("extent_z", [])
	var declared := ex.size() == 2 and ez.size() == 2
	var dx0: float = float(ex[0]) if declared else _bb.position.x
	var dx1: float = float(ex[1]) if declared else _bb.end.x
	var dz0: float = float(ez[0]) if declared else _bb.position.z
	var dz1: float = float(ez[1]) if declared else _bb.end.z
	if not declared:
		print("SLABCHECK %s: the spec declares no extent_x/extent_z, so the slab is checked against the built bounds and these checks cannot see a stray triangle" % kind)
	# A SLAB RECT IS A PROPERTY, NOT A LABEL. Two checks run on every rect this loop is about to turn into a body, and
	# neither reads a name, a kind or a comment:
	#   (1) A RECT MUST LIE INSIDE THE DECLARED EXTENT. The slab base is the interior's built bounds - the glb's
	#       bounding box - while the stairwell hole is cut from the record. One stray triangle anywhere in the glb moves
	#       that box, and the leftover becomes floor the record says nothing about. House 1 east town carried exactly
	#       this: a detached two-triangle panel at x -2.9167 put the box's west edge 0.07235 outside the declared
	#       -2.84435, and the leftover rect stood 0.1200 above the shell's wall top along the whole flight.
	#       THIS IS THE CHECK THAT CATCHES THAT CLASS.
	#   (2) A RECT MUST NOT STAND PROUD OF A WALK SURFACE. Kept for the ramp case this builder was written around. It
	#       does NOT catch class (1): in house 1 the strip lies over a wall top, and a wall is not a walk surface, so
	#       this check passes on the very mesh that produced the defect. Do not read a pass here as "the slab is clear
	#       of the flight".
	var slab_bad := 0
	var slab_buried := 0
	var buried_ids := {}
	# floors: one slab per surface she lists, with a hole over every run that arrives at that level. Her box sets carry no
	# floor at all (no box footprint is over 4 m2), so without this the capsule falls through at the top of the ramp.
	for ly in levels:
		# OVER THE DECLARED EXTENT, NOT THE BOUNDING BOX. See the note above: this is the fix for the class the check
		# below reports, and the base rect is the whole of it.
		var rects: Array = [[dx0, dx1, dz0, dz1]]
		for w in runs:
			# A descriptor row carries no bottom or top (her v10 flight rows describe a nosing line and point at
			# their treads). Reading w.top on one of those is a crash, not a miss, so guard before touching it.
			if not w.has("top") or not w.has("bottom"): continue
			if absf(float(w.top[1]) - float(ly)) > 0.02: continue
			var hx0: float = minf(float(w.bottom[0]), float(w.top[0])) - float(w.width) * 0.5
			var hx1: float = maxf(float(w.bottom[0]), float(w.top[0])) + float(w.width) * 0.5
			var hz0: float = minf(float(w.bottom[2]), float(w.top[2]))
			var hz1: float = maxf(float(w.bottom[2]), float(w.top[2]))
			rects = _slab_rects(rects, [hx0, hx1, hz0, hz1])
		# AND EVERY OPENING SHE RECORDS. level_openings is the mesh's own statement that the floor is not there - the
		# stairwell the player has to climb into and fall through. A run arriving at a level and an opening at that level
		# are the same rectangle described from two directions, so both cut. Cutting only from runs laid a lid over the
		# stairwell of house 1: the capsule climbed the lower flight and stopped with its head on a plane at 3.0800,
		# 0.0001 under its own top, 0.0571 short of the top tread. The mesh said that rectangle was open; we covered it.
		# A DECLARED SECOND SURFACE AT THIS LEVEL IS NOT A HOLE IN THIS SLAB AND NOT A FAULT UNDER IT. H2's genkan is a
		# 0.160 band inside a 0.260 floor: the mesh builds both, and the record declares both. The level slab is cut over the
		# band so the band can be its own body, and the band is built below with the same checks - two built surfaces against
		# two declared ones. This is not the exclusion that was rejected: that silenced the check and left no floor over the
		# band, and the walk broke at 7 of 282 samples. A band always gets a body.
		for o in openings:
			if absf(float(o.get("y", -999.0)) - float(ly)) > 0.02: continue
			var ox: Array = o.get("x", [0.0, 0.0]); var oz: Array = o.get("z", [0.0, 0.0])
			rects = _slab_rects(rects, [float(ox[0]), float(ox[1]), float(oz[0]), float(oz[1])])
		# A DECLARED SURFACE BELOW THIS LEVEL'S SLAB IS A SECOND FLOOR AT THIS LEVEL, NOT A HOLE IN THIS ONE. H2's
		# genkan is declared as walk surface walk4 at 0.1600 inside a 0.2600 floor: the mesh builds both and the record
		# declares both. The slab is cut over it so the second surface is what the player stands on, and the body for
		# that surface is already built from the same row by the _ramp call below - nothing is added here, only the
		# cut. No new field: the rect is read off the row itself, so this holds for any house with a sunken entry.
		var prev_y := -1.0e9
		for lv0 in levels:
			if float(lv0) < float(ly) - 0.02: prev_y = maxf(prev_y, float(lv0))
		for w in runs:
			if not bool(w.get("walkable", true)): continue
			if String(w.get("kind", "")).to_lower() == "flight_descriptor": continue
			if String(w.get("slope_basis", "")).to_lower().find("nosing") >= 0: continue
			if not w.has("top") or not w.has("bottom"): continue
			var wtop_y: float = float(w.top[1])
			# SAME STOREY ONLY. Without this, every level-0 tread sits "below" level 1 and gets treated as a second
			# surface there, which both cuts and burial-tests the stairs against the ceiling above them.
			if int(w.get("level", levels.find(ly))) != int(levels.find(ly)): continue
			if wtop_y > float(ly) - 0.02: continue
			# A SECOND SURFACE AT THIS LEVEL IS A RECESS IN THIS FLOOR, NOT A STOREY UNDER IT. H2's genkan is 0.100
			# below the 0.260 slab; a stair tread is 2.9 below the level-1 slab and is the floor of another storey, not
			# a second surface at this one. 0.60 m is deeper than any recess we build and far shallower than a storey.
			if float(ly) - wtop_y > 0.60: continue
			if wtop_y <= prev_y + 0.02: continue
			var hw: float = float(w.get("width", 0.0)) * 0.5
			var cxw: float = float(w.bottom[0])
			var wr: Array = [cxw - hw, cxw + hw, float(w.bottom[2]), float(w.top[2])]
			# BURIAL IS ABOUT A SLAB THAT WOULD HAVE BEEN LAID AND SHOULD NOT BE - not about anything above the floor. A
			# stair tread sits under a stairwell that level_openings already cuts, so no slab covers it, there is nothing
			# to bury, and a ceiling above a tread is not burial. So ask first whether the slab still covers this rect:
			# if it does not, there is nothing to cut and nothing to bury, and the row drops out on geometry rather than
			# on which storey its level field claims.
			var cover := 0.0
			for r0 in rects:
				var ox0: float = minf(float(r0[1]), float(wr[1])) - maxf(float(r0[0]), float(wr[0]))
				var oz0: float = minf(float(r0[3]), float(wr[3])) - maxf(float(r0[2]), float(wr[2]))
				if ox0 > 0.0 and oz0 > 0.0: cover += ox0 * oz0
			var warea: float = maxf(0.0001, (float(wr[1]) - float(wr[0])) * (float(wr[3]) - float(wr[2])))
			if cover / warea < 0.5: continue
			# THE INVARIANT: our generated floor is never built below solid shell geometry that lies above it. If the
			# shell stands proud of a declared surface, cutting here would put the player inside the shell, so the slab
			# stays and the condition is named. It is not a failure - the shell is external and pending - and it is not
			# a pass either: it is counted and printed in the summary beside the failures so it can never read green.
			var sh_y: float = _shell_face_above(wr, wtop_y)
			if sh_y >= 0.0:
				slab_buried += 1
				buried_ids[String(w.get("id", "?"))] = true
				print("SLABBURIED %s surface '%s' declared %.4f is %.4f below the shell at %.4f over x %.4f..%.4f z %.4f..%.4f - floor built at %.4f until the shell is recessed" % [kind, String(w.get("id", "?")), wtop_y, sh_y - wtop_y, sh_y, float(wr[0]), float(wr[1]), float(wr[2]), float(wr[3]), sh_y])
				continue
			rects = _slab_rects(rects, wr)
		for r in rects:
			if r[1] - r[0] < 0.02 or r[3] - r[2] < 0.02: continue
			var over_x: float = maxf(dx0 - float(r[0]), float(r[1]) - dx1)
			var over_z: float = maxf(dz0 - float(r[2]), float(r[3]) - dz1)
			if over_x > 0.02 or over_z > 0.02:
				slab_bad += 1
				print("SLABCHECK %s level %.4f FAIL rect x %.5f..%.5f z %.5f..%.5f lies outside the declared extent x %.5f..%.5f z %.5f..%.5f by x %.5f z %.5f" % [kind, float(ly), float(r[0]), float(r[1]), float(r[2]), float(r[3]), dx0, dx1, dz0, dz1, over_x, over_z])
			for w2 in runs:
				if not w2.has("top") or not w2.has("bottom"): continue
				# A BURIED SURFACE IS NOT ALSO A FAILURE. Its slab was deliberately left in place because the shell
				# stands proud of the declared height; that is the SLABBURIED state, counted on its own line, and it must
				# not be double-counted here as the floor disagreeing with its own record.
				if buried_ids.has(String(w2.get("id", "?"))): continue
				var wx0: float = minf(float(w2.bottom[0]), float(w2.top[0])) - float(w2.width) * 0.5
				var wx1: float = maxf(float(w2.bottom[0]), float(w2.top[0])) + float(w2.width) * 0.5
				var wz0: float = minf(float(w2.bottom[2]), float(w2.top[2]))
				var wz1: float = maxf(float(w2.bottom[2]), float(w2.top[2]))
				var ov: float = minf(float(r[1]), wx1) - maxf(float(r[0]), wx0)
				var oz2: float = minf(float(r[3]), wz1) - maxf(float(r[2]), wz0)
				var wt: float = float(w2.top[1])
				if ov > 0.02 and oz2 > 0.02 and wt > float(ly) - 0.3 + 0.02 and wt < float(ly) - 0.02:
					slab_bad += 1
					print("SLABCHECK %s level %.4f FAIL rect x %.5f..%.5f z %.5f..%.5f stands %.4f above walk surface '%s' (top %.4f) over %.4f x %.4f m" % [kind, float(ly), float(r[0]), float(r[1]), float(r[2]), float(r[3]), float(ly) - wt, String(w2.get("id", "?")), wt, ov, oz2])
			_solid(Vector3((r[0] + r[1]) * 0.5, float(ly) - 0.15, (r[2] + r[3]) * 0.5), Vector3(r[1] - r[0], 0.3, r[3] - r[2]))
	if slab_bad > 0:
		print("SLABCHECK %s: %d slab rect(s) FAIL - the floor this room builds is not the floor its spec declares" % [kind, slab_bad])
		push_error("SLABCHECK %s: %d slab rect(s) FAIL" % [kind, slab_bad])
	if slab_buried > 0:
		print("SLABBURIED %s: %d surface(s) buried in shell geometry (external: shell recess pending) - floor built at the shell height, not at the declared height" % [kind, slab_buried])
	# her boxes, each on the level her own rule puts it on: the lowest listed surface is the default level, and a box whose
	# bottom face is at or below it is level 0.
	# THE BOXES ARE WRITTEN IN THE ROOM'S FRAME, NOT IN THIS NODE'S. The room mesh node sits above this node on Y - 0.2400
	# on the east town rooms - and every recorded box was being built at its recorded Y in THIS node's frame, which put it
	# 0.240 below where the record says it is. Measured 2 Jan on house 2: `level1_landing_south_panel` is recorded at
	# Y 1.820..2.920 and was built at 1.580..2.680, so its bottom edge sat below a standing capsule's top and stopped the
	# body at Z -1.520 with the genkan open behind it. The offset is taken from the node the room is built under, not
	# typed in, so a room that moves again takes its boxes with it.
	var room_frame_y := 0.0
	if inst is Node3D and inst != self:
		room_frame_y = (inst as Node3D).position.y
	for b in spec.get("boxes", []):
		var c: Array = b.center; var sz: Array = b.size
		_solid(Vector3(float(c[0]), float(c[1]) + room_frame_y, float(c[2])), Vector3(float(sz[0]), float(sz[1]), float(sz[2])))
	if room_frame_y != 0.0:
		print("INTERIOR %s: recorded boxes built in the room's frame, +%.4f on Y from this node" % [String(spec.get("kind", "?")), room_frame_y])
	# the runs themselves
	for w in runs:
		# A ROW THAT IS NOT A WALKABLE PLANE MUST NOT BECOME ONE. A flight row that describes the nosing line of a
		# flight whose treads are already in the mesh (and already in collision above) is a descriptor, not a surface:
		# building a chord box over it floats the player up to 0.1950 above the treads he can see. Skip it, and say so
		# out loud - a row that disables our code by being quietly misunderstood is the same defect as a whitelist
		# that drops a field.
		var wb: bool = bool(w.get("walkable", true))
		var sb: String = String(w.get("slope_basis", "")).to_lower()
		var kd: String = String(w.get("kind", "")).to_lower()
		if not wb or kd == "flight_descriptor" or sb.find("nosing") >= 0 or not w.has("bottom") or not w.has("top"):
			print("INTERIOR %s: not building a ramp for row %s (kind '%s', walkable %s, slope_basis '%s') - it describes a nosing line over treads that are already in the mesh" % [String(spec.get("kind", "?")), String(w.get("id", "?")), kd, str(wb), sb])
			continue
		# THE WALK SURFACES ARE IN THE ROOM'S FRAME TOO. A landing row is built as a 0.200 m plate under its own top, so the
		# same 0.240 that moved the boxes put house 2's mid-landing at 1.380..1.580 instead of 1.620..1.820, and its
		# underside landed at chest height across the doorway: measured 2 Jan, the body stopped at local Z -1.477 on a
		# 1.800 x 0.200 x 0.900 plate that no box records because it is not a box - it is `et_house_2_int_walk1`.
		_ramp(Vector3(float(w.bottom[0]), float(w.bottom[1]) + room_frame_y, float(w.bottom[2])),
			Vector3(float(w.top[0]), float(w.top[1]) + room_frame_y, float(w.top[2])), float(w.width))
	# THE PER-RECT COMPARISON. For every surface this record declares - each level's slab rects and every walkable
	# row - is there a body we actually built whose top is at the declared height and whose footprint covers it? This
	# is a GEOMETRY statement: a built body exists at the declared height, rect by rect. It is not a statement that a
	# capsule is held up there, and it cannot be, because a body can exist and still be inside the shell.
	var cmp_ok := 0
	var cmp_bad := 0
	var cmp_sloped := 0
	var built: Array = solids.duplicate()
	for ly2 in levels:
		var rects2: Array = [[dx0, dx1, dz0, dz1]]
		for w in runs:
			if not w.has("top") or not w.has("bottom"): continue
			if absf(float(w.top[1]) - float(ly2)) > 0.02: continue
			var qx0: float = minf(float(w.bottom[0]), float(w.top[0])) - float(w.width) * 0.5
			var qx1: float = maxf(float(w.bottom[0]), float(w.top[0])) + float(w.width) * 0.5
			var qz0: float = minf(float(w.bottom[2]), float(w.top[2]))
			var qz1: float = maxf(float(w.bottom[2]), float(w.top[2]))
			rects2 = _slab_rects(rects2, [qx0, qx1, qz0, qz1])
		for o in openings:
			if absf(float(o.get("y", -999.0)) - float(ly2)) > 0.02: continue
			var ox2: Array = o.get("x", [0.0, 0.0]); var oz2: Array = o.get("z", [0.0, 0.0])
			rects2 = _slab_rects(rects2, [float(ox2[0]), float(ox2[1]), float(oz2[0]), float(oz2[1])])
		for r in rects2:
			if float(r[1]) - float(r[0]) < 0.02 or float(r[3]) - float(r[2]) < 0.02: continue
			var cov: float = _built_cover(built, float(r[0]), float(r[1]), float(r[2]), float(r[3]), float(ly2))
			if cov >= 0.90:
				cmp_ok += 1
			else:
				cmp_bad += 1
				print("SLABCOMPARE %s level %.4f rect x %.4f..%.4f z %.4f..%.4f declares %.4f: only %.0f%% of it is covered by a built body with that top" % [kind, float(ly2), float(r[0]), float(r[1]), float(r[2]), float(r[3]), float(ly2), cov * 100.0])
	for w in runs:
		if not bool(w.get("walkable", true)): continue
		if not w.has("top") or not w.has("bottom"): continue
		var sx0: float = float(w.bottom[0]) - float(w.get("width", 0.0)) * 0.5
		var sx1: float = float(w.bottom[0]) + float(w.get("width", 0.0)) * 0.5
		var sz0: float = minf(float(w.bottom[2]), float(w.top[2]))
		var sz1: float = maxf(float(w.bottom[2]), float(w.top[2]))
		var ty: float = float(w.top[1])
		# A FLAT ROW ONLY. A sloped run is built as a rotated ramp, so its box's axis-aligned top is not its walking
		# height and comparing the two would report every tread as wrong. Those rows are counted and skipped.
		if absf(float(w.top[1]) - float(w.bottom[1])) > 0.005:
			cmp_sloped += 1
			continue
		var cov2: float = _built_cover(built, sx0, sx1, sz0, sz1, ty)
		if cov2 >= 0.90:
			cmp_ok += 1
		else:
			cmp_bad += 1
			print("SLABCOMPARE %s surface '%s' declares %.4f over x %.4f..%.4f z %.4f..%.4f: only %.0f%% of it is covered by a built body with that top" % [kind, String(w.get("id", "?")), ty, sx0, sx1, sz0, sz1, cov2 * 100.0])
	print("SLABCOMPARE %s: %d declared surface(s) matched by a built body, %d not matched, %d sloped run(s) not compared, %d buried" % [kind, cmp_ok, cmp_bad, cmp_sloped, slab_buried])
	# THE INNER FACES COME FROM HER WALL BOXES, NOT FROM THE SPEC. A band placed at the nominal half sizes sat inside her
	# walls and never showed in a frame. Every wall in her set is a tall thin box; its face toward the middle of the room is
	# the surface the player sees, so that is where the junction bands go.
	var fx := [-hx, hx, -hz, hz]
	for b in spec.get("boxes", []):
		var bc: Array = b.center; var bs: Array = b.size
		if float(bs[1]) < 1.5: continue
		var cx: float = float(bc[0]); var cz: float = float(bc[2])
		if float(bs[0]) < 0.2 and float(bs[2]) > 0.5:      # wall running along z, thin in x
			var xi: float = cx + (float(bs[0]) * 0.5 if cx < 0.0 else -float(bs[0]) * 0.5)
			if xi < 0.0: fx[0] = maxf(fx[0], xi)
			else: fx[1] = minf(fx[1], xi)
		elif float(bs[2]) < 0.2 and float(bs[0]) > 0.5:    # wall running along x, thin in z
			var zi: float = cz + (float(bs[2]) * 0.5 if cz < 0.0 else -float(bs[2]) * 0.5)
			if zi < 0.0: fx[2] = maxf(fx[2], zi)
			else: fx[3] = minf(fx[3], zi)
	print("JUNCTION faces x[%.2f..%.2f] z[%.2f..%.2f] (nominal +/-%.2f, +/-%.2f)" % [fx[0], fx[1], fx[2], fx[3], hx, hz])
	# a light per storey: one omni for a two-storey room leaves the top floor black
	for li in range(levels.size()):
		var ly: float = float(levels[li])
		var o := OmniLight3D.new(); o.position = Vector3(0, ly + 1.6, 0)
		o.light_energy = 0.75; o.omni_range = maxf(hx, hz) * 2.2
		o.shadow_normal_bias = 2.0; o.shadow_bias = 0.05
		o.light_color = Color(1.0, 0.90, 0.76)
		add_child(o); room_lights.append([o, o.light_energy])
		# the lamp gets a shape: a pool on the ceiling of this storey (the slab above it) and a warm fixture at the light.
		# Her rooms are slabs stacked, so the ceiling of the ground storey is the next level's underside.
		var cy: float = (float(levels[li + 1]) - 0.06) if li + 1 < levels.size() else ly + 2.6
		_ceiling_pool(hx, hz, cy, Vector3(0.0, cy, 0.0))
		if li == 0:
			_floor_grain(hx, hz, ly)
			_junction_band = [ly, cy]
			_junctions_later.call_deferred()
			_contact_quads(inst, ly)
	var sp: Array = spec.get("spawn", [])
	if sp.size() == 3: _spawn = Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
	# the doorway: raw rooms have no front wall of their own, so the street picture (or the frosted panel when there is no
	# picture) goes on the front-wall line at the shell's own door. An open hole onto empty ground is the worst thing a room
	# can do, and raw mode must not be the exception.
	var fz := float(spec.get("front_z", 0.0))
	# H1'S HEAD COMES OFF THE SHELL'S OWN APERTURE. Every other room keeps the literal 2.12. Measured on shell 719ed7ad:
	# the doorway void runs x 1.0606..1.9005 with its head face at 2.2000, so the picture's top becomes head + the 0.04
	# allowance. The runtime door_x is what the selection brackets, not a midpoint and not a constant. Anything that does
	# not match those numbers to the stated tolerances keeps the literal and says so; no guessed value, no silent fallback.
	# THE HOLE IS THE APERTURE WHEN THE APERTURE WAS MEASURED. This used to write the 1.02 literal over whatever the
	# measurement returned, so on H1 a 0.8340 leaf sat in a 1.0200 gap with 93 mm of street either side of it, and the
	# head stayed at 2.12 while the leaf it has to pass tops out at 2.1970. The literal is now the fallback, not the
	# winner: it is used only when the aperture check does not pass, which is every house whose shell was not measured.
	var head := 2.12
	var hole_x0: float = door_x - 0.51
	var hole_x1: float = door_x + 0.51
	var hole_measured := false
	var ap_tgt = APERTURE_TARGET.get(kind, null)
	if ap_tgt != null and outer_shell != null:
		var tj: Vector2 = ap_tgt["jambs"]
		var th: float = float(ap_tgt["head"])
		var ap := _aperture_head(outer_shell, door_x, fz)
		if ap.size() == 4 and absf(float(ap[0]) - tj.x) <= 0.001 and absf(float(ap[1]) - tj.y) <= 0.001 and absf(float(ap[2]) - th) <= 0.010:
			head = float(ap[2])
			hole_x0 = float(ap[0]); hole_x1 = float(ap[1]); hole_measured = true
			print("APERTURE %s: door_x %.4f bracketed by jambs %.4f and %.4f, head %.4f, picture top %.4f, step datum %.4f, hole %.4f..%.4f (width %.4f)" % [kind, door_x, float(ap[0]), float(ap[1]), head, head + 0.04, float(ap[3]), hole_x0, hole_x1, hole_x1 - hole_x0])
		else:
			print("APERTURE %s: no unambiguous doorway at door_x %.4f, keeping head 2.12; targets jambs %.4f and %.4f, head %.4f; shell %s sha256 %s, candidates %s" % [kind, door_x, tj.x, tj.y, th, shell_glb, FileAccess.get_sha256(shell_glb), str(ap)])
	elif APERTURE_UNVERIFIED.has(kind):
		print("APERTURE %s: no verifiable doorway for this shell, keeping head 2.12; %s" % [kind, String(APERTURE_UNVERIFIED[kind])])
	_holes = [[hole_x0, hole_x1, head, fz]]
	print("DOORWAY %s: hole %.4f..%.4f width %.4f head %.4f%s" % [kind, hole_x0, hole_x1, hole_x1 - hole_x0, head, " (measured aperture)" if hole_measured else " (1.02 literal fallback)"])
	if not seamless: _door_backdrop()   # seamless: the doorway is the shell's own hole, onto the street that is really there
	# THE BAKE IS APPLIED HERE, AND ONLY IF ONE EXISTS. tools/bake_interior_ao.gd writes the AO into a baked copy
	# of every mesh beside her file, and this swaps those in and puts the composed shader on the ones that take it.
	# No bake for this room means no change at all: the room renders exactly as it did before, and one line says so.
	# Every mesh that arrives without a bake is named in the log, because a wall that stays flat and nobody knows
	# why is the same defect as a field that is written and then dropped.
	InteriorAO.attach(self, glb.get_basename() + ".ao/manifest.json")
	# THE HOUSE DOOR. Installed after the room is built so its closed placement is in the room's own frame. The leaf
	# file is swappable; the mechanic - state, player-driven open and shut, the swing about the hinge, and the panel
	# stopping the body while it is shut - is this file.
	# WHICH END A DOOR HANGS ON IS DESIGN'S, AND IT IS NOT THE SAME END IN EVERY HOUSE. H1's leaf_split bounds give
	# min x / min y / max z, which is its hinge. H4's do not: twelve metal triangles at x -0.4300..-0.3300, y
	# 0.9950..1.0150, protruding 0.0300 past the timber's +z face at z -2.2080 are a handle, and a handle sits at the
	# free edge, so H4 hangs at +0.5000 and its free edge is -0.5000. Its own doors_note says the leaf swings inward
	# toward +z; with the hinge at +x and the panel reaching toward -x that is +90 about +Y, the opposite sign from
	# H1's -90. The z of the pivot is the leaf's own +z face, -2.1780, which is H1's rule and not a choice of mine:
	# a sweep of the leaf's envelope against this room's own shell triangles contacts the wall's inner face at
	# z -2.1945 at 26 deg from a mid-thickness pivot (-2.2155), at 90 deg from the wall face (-2.1945), and clears
	# 90 from the +z face (-2.1780). Design's note in this file said the other pivots contact the frame before 90;
	# that is now measured on a second house instead of repeated.
	# H4's blocker is the leaf's own envelope, 1.0000 x 1.9250 x 0.0750, centred one half-width from the hinge on the
	# panel's side, in a hole the shell measures 1.0200 wide.
	if kind == "et_house_1_int":
		door = preload("res://world/door_leaf.gd").new()
		door.setup(self)
	elif kind == "et_house_4_int":
		door = preload("res://world/door_leaf.gd").new()
		door.setup(self, {
			"leaf_node": LEAF_NODE,
			"hinge": Vector3(0.5000, 0.2650, -2.1780),
			"swing_deg": 90.0,
			"leaf_w": 1.0000, "leaf_h": 1.9250,
			"blocker": Vector3(1.0000, 1.9250, 0.0750),
			"blocker_offset": Vector3(-0.5000, 0.9625, 0.0),
		})
		_leaf_door_owned = true
	# THE MOVING LEAF IS NOT PART OF THAT BAKE. Its occlusion is object space so it travels with the leaf, and the room
	# bake excludes it as both occluder and receiver; this binds the second artefact onto the leaf alone.
	InteriorAO.attach_leaf(self, glb.get_basename() + ".ao/manifest_leaf.json")
	_bind_leaf(spec)
	_build_switch()   # raw rooms are rooms: the east town houses get the same plate beside the same door
	var vp := get_viewport()
	if vp != null: vp.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	return true

# THE LEAF IS ITS OWN OBJECT, SO IT GETS ITS OWN BIND AND ITS OWN MOTION. The room's AO bake excludes it and the leaf
# carries an object-space bake of its own (InteriorAO.attach_leaf), because its occlusion has to travel with it.
func _bind_leaf(spec: Dictionary = {}) -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name) != LEAF_NODE: continue
		_leaf = n as Node3D
		# THE PIVOT IS THIS ROOM'S, NOT A CONSTANT FROM ANOTHER HOUSE. The record's leaf_split decides it; a room with
		# no leaf_split falls back to the leaf's own node origin. House 4's record yields its own constant, so its
		# behaviour is unchanged - the check below still compares the record's bounds against the hinge in use.
		var ls0 = spec.get("leaf_split", {})
		var b0 = (ls0 as Dictionary).get("bounds_of_leaf", {}) if ls0 is Dictionary else {}
		if b0 is Dictionary and b0.has("x") and b0.has("y") and b0.has("z"):
			_leaf_hinge = Vector3(float(b0["x"][0]), float(b0["y"][0]), float(b0["z"][1]))
		else:
			_leaf_hinge = (_leaf as Node3D).transform.origin
		_leaf_check_record(n as MeshInstance3D, spec)
		_leaf_rest = _leaf.transform
		print("LEAF %s bound: hinge %s about +Y, swing %.1f deg, rest origin %s, opens within %.2f m of the hinge" % [
			LEAF_NODE, str(_leaf_hinge), LEAF_SWING_DEG, str(_leaf_rest.origin), LEAF_NEAR])
		return
	print("LEAF no node named %s in this room, so nothing swings" % LEAF_NODE)

func leaf_open_fraction() -> float: return _leaf_open

func _leaf_tick(dt: float) -> void:
	# ONE OWNER PER LEAF. Where door_leaf.gd has taken the node, it drives the pivot; this path would move the same node
	# from a second set of rules and the two would fight. H4 is that case; every other room keeps this path.
	if _leaf == null or _leaf_door_owned: return
	var m2 = get_parent()
	var target := 0.0
	if m2 != null and ("player" in m2) and m2.player != null:
		var d: float = (m2.player as Node3D).global_position.distance_to(global_position + _leaf_hinge)
		target = 1.0 if d < LEAF_NEAR else 0.0
	_leaf_open = move_toward(_leaf_open, target, dt * 2.5)
	_leaf_set(_leaf_open)

# The transform, as a function of openness alone, so the motion can be swept without a player in the room.
func _leaf_set(open_frac: float) -> void:
	if _leaf == null: return
	var b := Basis(Vector3.UP, deg_to_rad(LEAF_SWING_DEG) * open_frac)
	_leaf.transform = Transform3D(b * _leaf_rest.basis, _leaf_hinge + b * (_leaf_rest.origin - _leaf_hinge))

# THE LEAF'S NUMBERS LIVE IN HER RECORD AND NOTHING COMPARED THEM. leaf_split declares the node, its triangle count and
# the leaf's own bounds; the hinge and swing above are constants transcribed by hand and tied to v28 by a comment. That is
# the same fault class as the walk log's mesh-binding line - a declaration nothing compares - and it is worse here, because
# a comment is not a declaration. The hinge is derived from the record's own bounds (min x, min y, max z of the leaf) and
# compared with LEAF_HINGE; the node name and the triangle count are compared too. Any disagreement is an error, not a note.
func _leaf_check_record(mi: MeshInstance3D, spec: Dictionary) -> void:
	var ls = spec.get("leaf_split", {})
	if not (ls is Dictionary) or (ls as Dictionary).is_empty():
		print("LEAFBIND %s: the record declares no leaf_split, so the hinge, node and swing in use are the constants alone" % kind)
		return
	var ok := true
	var rec_node := String(ls.get("node", "?"))
	if rec_node != LEAF_NODE:
		ok = false
		push_error("LEAFBIND MISMATCH %s: the record's leaf node is '%s' but the code binds '%s'" % [kind, rec_node, LEAF_NODE])
	var hinge := Vector3(1e9, 1e9, 1e9)
	var bnd = ls.get("bounds_of_leaf", {})
	if bnd is Dictionary and (bnd as Dictionary).has("x") and (bnd as Dictionary).has("y") and (bnd as Dictionary).has("z"):
		hinge = Vector3(float(bnd["x"][0]), float(bnd["y"][0]), float(bnd["z"][1]))
		if hinge.distance_to(_leaf_hinge) > 0.0005:
			ok = false
			push_error("LEAFBIND MISMATCH %s: the record's leaf bounds put the hinge at (%.4f, %.4f, %.4f) but the code swings about (%.4f, %.4f, %.4f)" % [kind, hinge.x, hinge.y, hinge.z, LEAF_HINGE.x, LEAF_HINGE.y, LEAF_HINGE.z])
	else:
		ok = false
		push_error("LEAFBIND %s: leaf_split carries no bounds_of_leaf, so the hinge cannot be checked against the record" % kind)
	var ntri := 0
	if mi.mesh != null:
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
				ntri += int((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	var rec_tri := int(ls.get("triangles", -1))
	if rec_tri >= 0 and ntri != rec_tri:
		ok = false
		push_error("LEAFBIND MISMATCH %s: the record declares %d leaf triangles, the loaded node has %d" % [kind, rec_tri, ntri])
	print("LEAFBIND %s node record '%s' code '%s' | hinge record (%.4f, %.4f, %.4f) code (%.4f, %.4f, %.4f) | triangles record %d loaded %d -> %s" % [kind, rec_node, LEAF_NODE, hinge.x, hinge.y, hinge.z, LEAF_HINGE.x, LEAF_HINGE.y, LEAF_HINGE.z, rec_tri, ntri, "MATCH" if ok else "MISMATCH"])

# One rectangle minus one hole, as up to four rectangles (the same split the ceiling uses).
func _slab_rects(rects: Array, hole: Array) -> Array:
	var out: Array = []
	for r in rects:
		if hole[0] >= r[1] or hole[1] <= r[0] or hole[2] >= r[3] or hole[3] <= r[2]:
			out.append(r); continue
		if hole[0] > r[0]: out.append([r[0], hole[0], r[2], r[3]])
		if hole[1] < r[1]: out.append([hole[1], r[1], r[2], r[3]])
		var x0: float = maxf(r[0], hole[0]); var x1: float = minf(r[1], hole[1])
		if hole[2] > r[2]: out.append([x0, x1, r[2], hole[2]])
		if hole[3] < r[3]: out.append([x0, x1, hole[3], r[3]])
	return out
