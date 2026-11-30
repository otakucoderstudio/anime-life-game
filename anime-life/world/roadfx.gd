# Junction fillets (Hotaru roadkit v2), turn loops, 9 m lane and landmark tower. Data: data/fillets.json (corner list), lists below.
const LANES := [[-120.0, 40.5, 93.5]]   # x, z0, z1 (9 m lane between av4 and av5_airport)
const LOOPS := [-118.0, -54.0, 10.0]     # turn-loop caps at x=416.5 on these rows, rotation 270
const TOWER := Vector3(240.0, 0.0, 62.0)
static var _corners: Array = []
static func corners() -> Array:
	if _corners.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fillets.json"))
		_corners = d.corners
	return _corners
# sidewalk sections (along the road) that a fillet patch replaces: on `side` of the road at rc
static func fillet_holes(along_x: bool, rc: float, side: float) -> Array:
	var out := []
	for k in corners():
		var jx: float = k[0]; var jz: float = k[1]; var sx: float = k[2]; var sz: float = k[3]
		if along_x and is_equal_approx(jz, rc) and sz == side:
			var a: float = jx + sx * 6.5; var b: float = jx + sx * 12.5
			out.append(Vector2(minf(a, b), maxf(a, b)))
		elif (not along_x) and is_equal_approx(jx, rc) and sx == side:
			var a2: float = jz + sz * 6.5; var b2: float = jz + sz * 12.5
			out.append(Vector2(minf(a2, b2), maxf(a2, b2)))
	return out
