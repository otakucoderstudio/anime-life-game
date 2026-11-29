extends RefCounted
# Builds the Hotaru-kit street (with collision) under a parent node. Shared by bench and game scenes.
const A := "res://assets/"
const BLD := ["models/kbld/house_a.glb","models/kbld/house_b.glb","models/kbld/house_cottage.glb","models/kbld/house_duplex.glb","models/kbld/apartment_a.glb","models/kbld/apartment_b.glb","models/kbld/house_machiya.glb","models/kbld/house_terrace.glb"]
const PROPS := ["street/lamp_post_a.glb","street/vending_snack.glb","street/bollard.glb","trees/street_tree.glb","trees/sakura_a.glb","plants/hedge_run.glb"]
const CARS := ["models/props/car_hatch.glb","models/props/car_kei_van.glb","models/props/car_taxi.glb","models/vehicles/car_suv.glb","models/vehicles/van_micro.glb"]
const SHOP_H := {"cafe": 4.82, "konbini": 4.75, "pharmacy": 4.82, "bakery": 5.1, "ramen": 5.1, "boutique": 5.02, "library": 6.5, "supermarket": 5.32}
const CAR_H := {"car_suv": 1.75, "van_micro": 2.0}
static var cache := {}
# Hotaru shop exteriors: id -> [side (1 right, -1 left), z centre, front-face local z (abs)]
const SHOPS := {
	"cafe": [1, -14.0, 5.52], "konbini": [1, -35.0, 4.92], "pharmacy": [1, -50.0, 4.05], "bakery": [1, -62.0, 4.05], "ramen": [1, -74.0, 3.725],
	"boutique": [-1, -22.0, 4.15], "library": [-1, -38.0, 6.45], "supermarket": [-1, -58.0, 6.45],
}

static func model(path: String) -> Node3D:
	if not cache.has(path):
		cache[path] = load(A + path) if ResourceLoader.exists(A + path) else null
	var ps: PackedScene = cache[path]
	return ps.instantiate() as Node3D if ps else null

static func aabb(n: Node, t := Transform3D.IDENTITY) -> AABB:
	var out := AABB(); var first := true
	if n is MeshInstance3D and n.mesh:
		out = t * n.mesh.get_aabb(); first = false
	for c in n.get_children():
		var ct := t
		if c is Node3D: ct = t * c.transform
		var b := aabb(c, ct)
		if b.size != Vector3.ZERO:
			out = b if first else out.merge(b); first = false
	return out

# Places a model, scaled to `height`, feet on the ground. solid=true adds a box collider.
static func place(path: String, pos: Vector3, rot: float, height: float, parent: Node3D, solid := false) -> void:
	var m := model(path)
	if m == null: return
	var b := aabb(m)
	var s := height / maxf(b.size.y, 0.01)
	m.scale = Vector3.ONE * s
	m.position = pos - Vector3(0, b.position.y * s, 0)
	m.rotation.y = rot
	parent.add_child(m)
	if solid:
		var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
		var sz := b.size * s
		bx.size = sz; cs.shape = bx
		var ctr := (b.position + b.size * 0.5) * s
		body.position = pos + Vector3(0, sz.y * 0.5, 0) + Vector3(ctr.x, 0, ctr.z).rotated(Vector3.UP, rot)
		body.rotation.y = rot
		body.add_child(cs); parent.add_child(body)

static func build(parent: Node3D, rows: int, with_home := false) -> float:
	var length := rows * 12.0
	var ground := StaticBody3D.new(); var gs := CollisionShape3D.new(); var gb := BoxShape3D.new()
	gb.size = Vector3(60, 1, length + 80); gs.shape = gb; gs.position = Vector3(0, -0.5, 0); ground.add_child(gs)
	ground.position = Vector3(0, 0, -length * 0.5); parent.add_child(ground)
	var mi := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(60, length + 80)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.3, 0.3, 0.33); pl.material = gm
	mi.mesh = pl; mi.position = ground.position; parent.add_child(mi)
	for i in rows:
		var z := -i * 12.0
		for side in [-1, 1]:
			if with_home and side < 0 and i < 2: continue
			if with_home and side > 0 and i >= 1 and i <= 6: continue  # shops stand here
			if with_home and side < 0 and i >= 2 and i <= 5: continue
			var bi := (i * 2 + (0 if side < 0 else 1)) % BLD.size()
			place(BLD[bi], Vector3(side * 12.0, 0, z), (PI * 0.5) if side < 0 else -PI * 0.5, 8.0 + float(bi % 3) * 3.0, parent, true)
			var pi := (i + bi) % PROPS.size()
			place(PROPS[pi], Vector3(side * 4.5, 0, z - 5.0), 0.0, 3.0 if pi < 3 else 6.0, parent, pi < 3 or pi == 3)
			if i % 2 == 0:
				var cp: String = CARS[(i / 2 + (0 if side < 0 else 1)) % CARS.size()]
				place(cp, Vector3(side * 3.0, 0, z - 2.0), 0.0, CAR_H.get(cp.get_file().get_basename(), 1.5), parent, true)
	if with_home:
		for id in SHOPS:
			var sp: Array = SHOPS[id]
			var side: int = sp[0]
			var cx: float = side * (6.1 + sp[2])
			place("models/props/shop_%s.glb" % id, Vector3(cx, 0, sp[1]), PI * 0.5 * side, SHOP_H[id], parent, true)
		place("models/kbld/school_building.glb", Vector3(0, 0, -137.0), PI, 18.6, parent, true)
		place("models/vehicles/bus_city.glb", Vector3(3.2, 0, -84.0), 0.0, 3.2, parent, true)
		var h := model("models/kbld/home_exterior.glb")
		if h:
			h.position = Vector3(-14, 0, -6); h.rotation.y = -PI * 0.5; parent.add_child(h)
			var body := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
			bx.size = Vector3(12.5, 9.0, 9.3); cs.shape = bx; body.add_child(cs)
			body.position = Vector3(-13.7, 4.5, -6.0); parent.add_child(body)
	return length
