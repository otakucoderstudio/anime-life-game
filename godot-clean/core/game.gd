extends RefCounted
# Tiny shared state between scenes (no autoload needed).
static var from_home := false
static var from_home_leaving := false
const HOME_POS := Vector3(-14, 0, -6)       # house origin in the street
const GATE := Vector3(-6.6, 0, -8.85)       # walk here to enter the house
const OUT_SPAWN := Vector3(-5.2, 0.2, -8.85)  # standing outside the gate

static var home_floor := 0
static var home_spawn := Vector3.INF

# Places the player can enter from the street: id -> [street trigger position, street spawn when coming out, label]
const PLACES := {
	"konbini": [Vector3(5.6, 0, -36.0), Vector3(3.8, 0.2, -36.0), "كونبيني", "door"],
}
static var place := "konbini"
static var place_leaving := false
static var street_spawn := Vector3.INF
static var street_yaw := 0.0
