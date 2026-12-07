extends Node
# THE SHELL INSTALLER. Hotaru designs the shells; this takes one and puts it on a block: it replaces the placeholder massing
# box, gives the block its door trigger and gives it its interior layout from the height class. Nothing here draws a shell:
# every shell is a GLB she delivers, one per shell per door-end layout, capped at 6,000 tris, one material, vertex colour.
# Until her first GLB lands the installer places a STAND-IN box through exactly the same path, so the day an asset arrives it
# is a file drop, not a rewrite.
#
# THE CONTRACT WITH THE ASSET, so a delivered GLB needs no code:
#   path      res://assets/models/shells/<shell>_<layout>.glb
#   origin    the block's centre at ground level, +Z facing the street (the same convention the towers use)
#   door      the doorway sits on the +Z face, centred on local x = 0, 1.00 m wide, head 1.95 m: the same opening the
#             interior finder already reads, so the door trigger and the street picture need nothing new
#   scale     1 unit = 1 m, and the shell's height is the height class it is filed under (11/14/17/20/23)

const DIR := "res://assets/models/shells/"

# FIVE SHELLS, one per height class band. A band with two shells gives the street variety without another model; the hall
# class is one shell because a 23 m lot is a landmark and should not repeat inside one view.
const BAND_SHELLS := {
	11.0: ["s1", "s2"],
	14.0: ["s2", "s3"],
	17.0: ["s3", "s4"],
	20.0: ["s4", "s5"],
	23.0: ["s5"],
}

# The interior layout each class gets. The layout is what the interior builder is handed; the shell decides the outside.
const BAND_LAYOUT := {
	11.0: "small_shop",
	14.0: "small_shop",
	17.0: "office",
	20.0: "office",
	23.0: "shop_floor",
}

# Interior half-extents and door height per layout, used when the lot has no interior spec of its own.
const LAYOUT_SPEC := {
	"small_shop": {"hx": 4.0, "hz": 3.5, "door_x": 0.0},
	"office": {"hx": 6.0, "hz": 5.0, "door_x": 0.0},
	"shop_floor": {"hx": 9.0, "hz": 7.0, "door_x": 0.0},
}

# Two palettes per shell. The neighbour rule keeps two adjacent lots from sharing a shell AND a palette, which is what makes a
# row of the same model read as a row rather than as a copy-paste.
const PALETTES := [
	[Color(0.86, 0.82, 0.74), Color(0.62, 0.58, 0.52)],
	[Color(0.72, 0.78, 0.80), Color(0.44, 0.50, 0.55)],
]

var plan: Array = []          # one entry per lot that gets a shell
var installed := 0
var stand_ins := 0

# THE PLAN, decided once and in order: for each lot, a shell from its class band and a palette, with neighbours forced to
# differ in the pair. Deterministic from the lot id so the street looks the same every run.
func plan_lots(lots: Array) -> Array:
	plan.clear()
	var placed: Array = []
	var ci := 0
	for l in lots:
		if String(l.get("kind", "")) != "generated": continue
		var h := float(l.get("height", 0.0))
		if not BAND_SHELLS.has(h): continue
		var band: Array = BAND_SHELLS[h]
		var choice: Array = []
		for tries in 8:
			var shell: String = band[(ci + tries) % band.size()]
			var pal := (ci + tries) % PALETTES.size()
			var clash := false
			for p in placed:
				if absf(float(p.l.cx) - float(l.cx)) < 22.0 and absf(float(p.l.cz) - float(l.cz)) < 22.0 \
						and String(p.shell) == shell and int(p.palette) == pal:
					clash = true
			if not clash:
				choice = [shell, pal]; break
		if choice.is_empty(): choice = [band[ci % band.size()], ci % PALETTES.size()]
		ci += 1
		var e := {
			"l": l, "shell": String(choice[0]), "palette": int(choice[1]),
			"layout": String(BAND_LAYOUT[h]),
			"asset": DIR + String(choice[0]) + "_" + String(BAND_LAYOUT[h]) + ".glb",
		}
		e["stand_in"] = not ResourceLoader.exists(String(e.asset))
		plan.append(e); placed.append(e)
	return plan

# Put one shell on its block. A delivered GLB is instanced and takes the block's footprint; otherwise the stand-in box goes
# down through the same door so the wiring is proven before the art exists.
func place(parent: Node3D, e: Dictionary) -> Node3D:
	var l: Dictionary = e.l
	var node: Node3D
	if e.stand_in:
		node = _stand_in_box(l, e)
		stand_ins += 1
	else:
		var ps: PackedScene = load(String(e.asset))
		node = ps.instantiate()
		# the GLB's own size wins; the block's footprint is only the fallback when it is authored at unit scale
		var mi := _first_mesh(node)
		if mi != null:
			var bb: AABB = mi.get_aabb()
			if bb.size.x > 0.01 and bb.size.z > 0.01:
				var sx: float = float(l.size_x) / bb.size.x
				var sz: float = float(l.size_z) / bb.size.z
				node.scale = Vector3(sx, 1.0, sz)
		installed += 1
	node.name = "Shell_%s_%s" % [e.shell, String(l.id)]
	node.position = Vector3(float(l.cx), 0.0, float(l.cz))
	parent.add_child(node)
	return node

# THE STAND-IN. A plain box at the class height in the shell's palette, carrying the same footprint and the same door on the
# +Z face. It is deliberately not a design: it is the shape the installer has to handle, so the wiring can be tested now.
func _stand_in_box(l: Dictionary, e: Dictionary) -> Node3D:
	var n := Node3D.new()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = float(l.height)
	var hx: float = float(l.size_x) * 0.5; var hz: float = float(l.size_z) * 0.5
	var col: Color = PALETTES[e.palette][0]
	var dark: Color = PALETTES[e.palette][1]
	var v := [Vector3(-hx,0,-hz), Vector3(hx,0,-hz), Vector3(hx,0,hz), Vector3(-hx,0,hz),
		Vector3(-hx,h,-hz), Vector3(hx,h,-hz), Vector3(hx,h,hz), Vector3(-hx,h,hz)]
	var faces := [[0,1,5,4], [1,2,6,5], [2,3,7,6], [3,0,4,7], [4,5,6,7]]
	for f in faces:
		var a: Vector3 = v[f[0]]; var b: Vector3 = v[f[1]]; var d: Vector3 = v[f[2]]
		var nn := (b - a).cross(d - b).normalized()
		st.set_color(col * (1.0 if f == faces[4] else 0.86))
		st.set_normal(nn)
		for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(v[f[k]])
	# THE DOOR, on the +Z face, 1.00 m wide and 1.95 m to the head, in the darker palette: the opening the interior finder
	# reads, so the trigger below and the street picture both land on it.
	var dw := 0.5; var dh := 1.95
	var z := hz + 0.02
	# clockwise seen from +Z, which is the way Godot winds a front face: the first cut of this was wound the other way and the
	# door was invisible from the street, which is the one place it has to be visible from
	var dq := [Vector3(-dw,0.0,z), Vector3(-dw,dh,z), Vector3(dw,dh,z), Vector3(dw,0.0,z)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(dark); st.set_normal(Vector3(0, 0, 1)); st.add_vertex(dq[k])
	var mi := MeshInstance3D.new(); mi.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 1.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mi.material_override = m
	n.add_child(mi)
	var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new()
	bs.size = Vector3(float(l.size_x), h, float(l.size_z)); cs.shape = bs
	body.add_child(cs); body.position = Vector3(0, h * 0.5, 0)
	n.add_child(body)
	return n

# THE DOOR TRIGGER, built the way the numbered lots build theirs: a point on the lot's street face and a return point 1.9 m
# out, with the interior kind the layout names.
func door_for(e: Dictionary) -> Dictionary:
	var l: Dictionary = e.l
	var fdir := Vector3(-1, 0, 0) if int(l.yaw) == 90 else (Vector3(1, 0, 0) if int(l.yaw) == -90 else Vector3(0, 0, 1))
	var dp := Vector3(float(l.cx), 0, float(l.cz))
	if fdir.x < 0: dp.x = float(l.x0) - 0.3
	elif fdir.x > 0: dp.x = float(l.x1) + 0.3
	else: dp.z = float(l.z1) + 0.3
	var rp := dp + fdir * 1.9
	return {"kind": String(e.layout), "p": [dp.x, 0, dp.z], "side": 1 if fdir.x >= 0 else -1, "ret": [rp.x, 0, rp.z]}

func spec_for(e: Dictionary) -> Dictionary:
	var s: Dictionary = (LAYOUT_SPEC[String(e.layout)] as Dictionary).duplicate()
	s["kind"] = String(e.layout)
	s["shell"] = String(e.shell)
	s["palette"] = int(e.palette)
	return s

func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D: return n
	for c in n.get_children():
		var r := _first_mesh(c)
		if r != null: return r
	return null
