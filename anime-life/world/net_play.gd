extends Node
# Local multiplayer over a LAN or a phone hotspot (Godot ENet, UDP 7777). The host creates the server, the friend joins by IP.
# Nothing runs until the player opens the phone app and presses host or join, so single player is untouched when it is off.
const PORT := 7777
var player: CharacterBody3D
var peer: ENetMultiplayerPeer
var on := false
var role := ""          # "host" or "client"
var msg := "غير مفعّل"
var avatars := {}       # peer id -> Node3D
var targets := {}       # peer id -> [Vector3, yaw]
var _send_t := 0.0

func host() -> void:
	leave()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, 3) != OK:
		msg = "تعذر بدء الاستضافة على المنفذ %d" % PORT; return
	peer = p; multiplayer.multiplayer_peer = peer
	on = true; role = "host"; msg = "أنت المضيف على المنفذ %d" % PORT

func join(ip: String) -> void:
	leave()
	var a := ip.strip_edges()
	if a == "": msg = "اكتب عنوان المضيف"; return
	var p := ENetMultiplayerPeer.new()
	if p.create_client(a, PORT) != OK:
		msg = "عنوان غير صالح: %s" % a; return
	peer = p; multiplayer.multiplayer_peer = peer
	on = true; role = "client"; msg = "جارٍ الاتصال بـ %s…" % a

func leave() -> void:
	on = false; role = ""; msg = "غير مفعّل"
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	for id in avatars: (avatars[id] as Node).queue_free()
	avatars.clear(); targets.clear()

func status() -> String:
	if not on: return "غير مفعّل"
	var n: int = multiplayer.get_peers().size() + 1
	return "%s — %d لاعب" % [msg, n]

func _process(dt: float) -> void:
	if not on or peer == null: return
	if role == "client" and msg.begins_with("جارٍ") and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		msg = "متصل"
	for id in multiplayer.get_peers():
		if not avatars.has(id): _spawn(id)
	for id in avatars.keys():
		if not multiplayer.get_peers().has(id):
			(avatars[id] as Node).queue_free(); avatars.erase(id); targets.erase(id)
	_send_t += dt
	if _send_t >= 0.1 and player != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_send_t = 0.0
		_state.rpc(multiplayer.get_unique_id(), player.global_position, player.yaw)
	for id in avatars:
		if targets.has(id):
			var a: Node3D = avatars[id]
			a.global_position = a.global_position.lerp(targets[id][0], 0.35)
			a.rotation.y = lerp_angle(a.rotation.y, targets[id][1], 0.35)

func _spawn(id: int) -> void:
	var n := Node3D.new(); n.name = "Remote_%d" % id
	var mi := MeshInstance3D.new(); var cap := CapsuleMesh.new(); cap.radius = 0.3; cap.height = 1.7
	mi.mesh = cap; mi.position.y = 0.85
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.92, 0.42, 0.28) if id % 2 == 1 else Color(0.30, 0.60, 0.95)
	mi.material_override = m; n.add_child(mi)
	var lb := Label3D.new(); lb.text = "لاعب %d" % id; lb.position.y = 2.05; lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.font_size = 48; lb.pixel_size = 0.005; lb.no_depth_test = false; n.add_child(lb)
	add_child(n)
	if player != null: n.global_position = player.global_position
	avatars[id] = n

# position sync: every peer sends its own state 10 times a second; the host relays so three or four phones see each other.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(src: int, pos: Vector3, yaw: float) -> void:
	targets[src] = [pos, yaw]
	if role == "host":
		var from := multiplayer.get_remote_sender_id()
		for p in multiplayer.get_peers():
			if p != from: _state.rpc_id(p, src, pos, yaw)
