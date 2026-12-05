extends Node
# Local multiplayer over a LAN or a phone hotspot (Godot ENet, UDP 7777). The host creates the server, the friend joins by IP.
# Nothing runs until the player opens the phone app and presses host or join, so single player is untouched when it is off.
# Grab / carry: one link at a time. "hand" = hold hands and follow, "carry" = the other player is lifted and rides along.
# A link only exists after the other player accepts it in their own phone, so nobody can grab somebody who did not agree.
const PORT := 7777
const DISCOVERY_PORT := 7778   # hosts shout their name and port here once a second; the joiner listens and shows a list
var player: CharacterBody3D
var train: Node = null          # the B2 set: the host owns its movement, every client plays it back
var train_north: Node = null
var _tr_t := 0.0
var peer: ENetMultiplayerPeer
var on := false
var role := ""          # "host" or "client"
var msg := "غير مفعّل"
var avatars := {}       # peer id -> Node3D
var targets := {}       # peer id -> [Vector3, yaw, link_with, link_mode]
var _send_t := 0.0
var link_with := 0      # peer id we are holding hands with or carrying / being carried by, 0 when free
var link_mode := ""     # "hand" or "carry"
var req_in := {}        # a request waiting for our answer: {"from": id, "mode": mode}
var held_by := 0        # peer id that is carrying us: a grab takes effect at once, no request and no answer
var held_pos := Vector3.ZERO   # where the grabber is putting our body while they drag us around the screen
var held_fresh := false
var req_out := 0        # the peer we asked, 0 when we are not waiting
var req_out_mode := ""
var room := ""          # host name shown in the discovery list
var hosts := {}         # ip -> {"name": String, "players": int, "t": float} seen on the LAN in the last few seconds
var _bc: PacketPeerUDP
var _lis: PacketPeerUDP
var _disc_t := 0.0
var failed := false     # the last join attempt timed out or was refused
var _join_addr := ""    # the address of that attempt, for the message
var _join_t0 := 0.0
var _carry_fly := false   # we turned the player's fly mode on to be carried, so turn it off again on release

func host() -> void:
	leave()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, 3) != OK:
		msg = "تعذر بدء الاستضافة على المنفذ %d" % PORT; return
	peer = p; multiplayer.multiplayer_peer = peer
	on = true; role = "host"; msg = "أنت المضيف على المنفذ %d" % PORT
	if not multiplayer.peer_connected.is_connected(_on_peer):
		multiplayer.peer_connected.connect(_on_peer)
	if host_ip() == "": msg = "أنت المضيف على المنفذ %d (لا يوجد عنوان شبكة)" % PORT
	room = "غرفة %d" % (multiplayer.get_unique_id() % 1000)
	_start_discovery()

func join(ip: String) -> void:
	leave()
	var a := ip.strip_edges()
	if a == "": msg = "اكتب عنوان المضيف"; return
	var p := ENetMultiplayerPeer.new()
	if p.create_client(a, PORT) != OK:
		msg = "عنوان غير صالح: %s" % a; return
	peer = p; multiplayer.multiplayer_peer = peer
	on = true; role = "client"; failed = false; _join_addr = a; _join_t0 = Time.get_ticks_msec() / 1000.0
	msg = "جارٍ الاتصال بـ %s…" % a
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected)
	_stop_discovery()

func leave() -> void:
	on = false; role = ""; msg = "غير مفعّل"; failed = false; _unfly()
	link_with = 0; link_mode = ""; req_in = {}; req_out = 0; req_out_mode = ""
	held_by = 0; held_fresh = false
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	for id in avatars: (avatars[id] as Node).queue_free()
	avatars.clear(); targets.clear()
	_stop_discovery()

# joiner side: listen for host shouts so the panel can show a tappable list instead of typing an IP
func scan() -> void:
	if on: return
	if _lis == null:
		_lis = PacketPeerUDP.new()
		if _lis.bind(DISCOVERY_PORT) != OK:
			_lis = null
			msg = "تعذر البحث في الشبكة"

func _start_discovery() -> void:
	_stop_discovery()
	_bc = PacketPeerUDP.new()
	_bc.set_broadcast_enabled(true)
	_disc_t = 0.0

func _stop_discovery() -> void:
	if _bc != null: _bc.close(); _bc = null
	if _lis != null: _lis.close(); _lis = null
	hosts.clear()

func _poll_discovery(dt: float) -> void:
	if _bc != null:
		_disc_t += dt
		if _disc_t >= 1.0:
			_disc_t = 0.0
			_bc.set_dest_address("255.255.255.255", DISCOVERY_PORT)
			_bc.put_packet(("ANIMELIFE|%s|%d|%d" % [room, PORT, multiplayer.get_peers().size() + 1]).to_utf8_buffer())
	if _lis != null:
		while _lis.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _lis.get_packet()
			var ip: String = _lis.get_packet_ip()
			var parts: PackedStringArray = pkt.get_string_from_utf8().split("|")
			if parts.size() >= 4 and parts[0] == "ANIMELIFE":
				hosts[ip] = {"name": parts[1], "port": int(parts[2]), "players": int(parts[3]), "t": Time.get_ticks_msec() / 1000.0}
	var now: float = Time.get_ticks_msec() / 1000.0
	for ip in hosts.keys():
		if now - float(hosts[ip]["t"]) > 6.0: hosts.erase(ip)

# Addresses a friend can type to reach this phone. Hotspot ranges first (Android 192.168.43.x, iOS 172.20.10.x, Windows 192.168.137.x), then the rest.
const HOTSPOT := ["192.168.43.", "192.168.42.", "172.20.10.", "192.168.137.", "192.168.232."]
func _ip_rank(a: String) -> int:
	for i in HOTSPOT.size():
		if a.begins_with(HOTSPOT[i]): return i
	if a.begins_with("192.168."): return 10
	if a.begins_with("10."): return 11
	if a.begins_with("172."): return 12
	if a.begins_with("169.254."): return 30   # link local, almost never the right one
	return 20
func local_ips() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		var s := String(a)
		if s.contains(":") or s.begins_with("127.") or s == "0.0.0.0" or out.has(s): continue
		out.append(s)
	out.sort_custom(func(x, y): return _ip_rank(String(x)) < _ip_rank(String(y)))
	return out
func host_ip() -> String:
	var l: Array = local_ips()
	return "" if l.is_empty() else String(l[0])

# a failed join keeps its own line and explanation, because leave() clears the rest
func _fail_join() -> void:
	var a := _join_addr
	leave()
	failed = true; _join_addr = a
	msg = "تعذر الاتصال بـ %s" % a

func hint() -> String:
	if not failed: return ""
	# short lines on purpose: the phone labels do not wrap reliably, so the breaks are explicit
	return "تأكد من صحة العنوان (خذه من شاشة المضيف).\nوأن الجهازين على نفس شبكة الواي فاي أو نقطة الاتصال.\nوأن نقطة الاتصال تسمح للأجهزة برؤية بعضها.\nاضغط انضمام للمحاولة مرة أخرى."

func status() -> String:
	if failed: return msg
	if not on: return "غير مفعّل"
	var n: int = multiplayer.get_peers().size() + 1
	return "%s — %d لاعب" % [msg, n]

func _process(dt: float) -> void:
	_poll_discovery(dt)
	_tick_emotes(dt)
	_tick_race()
	if not on or peer == null: return
	if role == "client":
		var el: float = Time.get_ticks_msec() / 1000.0 - _join_t0
		if peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			msg = "متصل"
		elif el > 8.0:
			_fail_join()   # a wrong address or a network that hides the two phones: say so instead of spinning forever
		elif msg.begins_with("جارٍ"):
			msg = "جارٍ الاتصال بـ %s… (%d ث)" % [_join_addr, int(el)]
	for id in multiplayer.get_peers():
		if not avatars.has(id): _spawn(id)
	for id in avatars.keys():
		if not multiplayer.get_peers().has(id):
			(avatars[id] as Node).queue_free(); avatars.erase(id); targets.erase(id)
			if _mplayers.has(id):
				var mp = _mplayers[id]
				if mp != null and is_instance_valid(mp): mp.queue_free()
				_mplayers.erase(id); music.erase(id)
			if link_with == id: link_with = 0; link_mode = ""; _unfly()
			if held_by == id: held_by = 0; held_fresh = false   # the grabber left mid-drag: our body is ours again
			if req_out == id: req_out = 0
			if not req_in.is_empty() and int(req_in["from"]) == id: req_in = {}
	_follow(dt)
	_send_t += dt
	if _send_t >= 0.1 and player != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_send_t = 0.0
		_state.rpc(multiplayer.get_unique_id(), player.global_position, player.yaw, link_with, link_mode)
	_place_avatars()
	_sync_train(dt)

# The train is a shared object: one host runs it, everyone else copies the state so the same stop, the same chime and
# the same doors happen for both players. LAN and online use the same path, the transport is ENet in both cases.
func _sync_train(dt: float) -> void:
	if not on or train == null or peer == null: return
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: return
	if role == "client":
		if not bool(train.get("net_driven")): train.set("net_driven", true)
		if train_north != null and not bool(train_north.get("net_driven")): train_north.set("net_driven", true)
		return
	_tr_t += dt
	if _tr_t < 0.15: return
	_tr_t = 0.0
	var s: Dictionary = train.call("net_state")
	_train_state.rpc(multiplayer.get_unique_id(), s)

# ---- who may call what ----
# Every RPC below is any_peer, so the engine lets any connected peer call any of them. The one thing a peer cannot
# forge is multiplayer.get_remote_sender_id(): the ENet peer id the connection was given, 0 for a plain local call
# (the tests, the host acting on itself). The shape of the traffic is fixed: one host (id 1); good clients send to the
# host only (rpc_id(1, ...)) and the host relays, except _state and _me, which every peer sends to every peer.
# So: on the host, a payload that names a player must name the sender; on a client, a payload that names a player must
# come from the host (relayed, the host already checked it) or from that player. Payloads that name nobody must come
# from the host.
func _who_ok(who: int) -> bool:
	var from := multiplayer.get_remote_sender_id()
	if from == 0: return true
	if role == "host": return who == from
	return from == 1 or from == who

func _host_only() -> bool:
	var from := multiplayer.get_remote_sender_id()
	return from == 0 or role == "host" or from == 1

# ---- what a peer may send, and how often ----
# Limits for payloads and for how fast one peer can call the same RPC. They only reject traffic the game itself never
# produces; every number is a constant here so a tester can move it. The host applies the rate limit (it is the one
# that relays), every receiver applies the payload checks.
const SAY_MAX := 120            # characters of a chat line (the quick phrases and the emoji mark are far shorter)
const NAME_MAX := 24            # characters of a player name
const NAME_SHAPE_MAX := 40      # characters of a sound or track name
const VID_MAX := 40             # characters of a vehicle name
const SEAT_MAX := 63            # highest seat number accepted. GUESS: the bus has fewer seats than this
const VEHICLES_MAX := 32        # vehicles the seat table and the car table may hold. GUESS: this world has two (CarDrive, BusEnter)
const COORD_MAX := 20000.0      # metres from the origin. GUESS: the district is far smaller than this; the point is to reject NaN, inf and absurd values
const LINK_MODES := ["", "hand", "carry"]
const RATE_MS := {"say": 300, "snd": 30, "emote": 300, "race": 1500, "music": 300, "me": 100, "ring": 1000, "ask": 300, "claim": 100, "drop": 100, "grab": 100}
var _last := {}                 # "peer|kind" -> msec of that peer's last accepted call of that kind (host only)

func _rate_ok(kind: String) -> bool:
	var from := multiplayer.get_remote_sender_id()
	if from == 0 or role != "host": return true
	var k := "%d|%s" % [from, kind]
	var now := Time.get_ticks_msec()
	if now - int(_last.get(k, -100000)) < int(RATE_MS.get(kind, 0)): return false
	_last[k] = now
	return true

func _pos_ok(p: Vector3) -> bool:
	return p.is_finite() and absf(p.x) <= COORD_MAX and absf(p.y) <= COORD_MAX and absf(p.z) <= COORD_MAX

# a file name part (sound, track): letters, digits, underscore and dash only, so it cannot point anywhere else
func _name_ok(n: String) -> bool:
	if n.length() == 0 or n.length() > NAME_SHAPE_MAX: return false
	for i in n.length():
		var c := n.unicode_at(i)
		if not ((c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95 or c == 45): return false
	return true

@rpc("any_peer", "call_remote", "unreliable")
func _train_state(who: int, s: Dictionary) -> void:
	var from := multiplayer.get_remote_sender_id()
	# only the host drives the set, and the host never receives this: it used to relay and apply a client's state
	if role == "host" or from != 1: return
	if train != null: train.call("apply_net", s)
	if train_north != null: train_north.call("apply_net", s)

# where the other players are drawn: their own reported position, except the body we are carrying, which we place ourselves
func _place_avatars() -> void:
	for id in avatars:
		if link_mode == "carry" and int(id) == link_with and player != null:
			var a2: Node3D = avatars[id]
			var fwd := Vector3(-sin(player.yaw), 0.0, -cos(player.yaw))
			a2.global_position = a2.global_position.lerp(player.global_position + fwd * 0.8 + Vector3(0, 1.2, 0), 0.5)
			a2.rotation.y = player.yaw + PI
			continue
		if targets.has(id):
			var a: Node3D = avatars[id]
			a.global_position = a.global_position.lerp(targets[id][0], 0.35)
			a.rotation.y = lerp_angle(a.rotation.y, targets[id][1], 0.35)

# the link moves our own body: carried = lifted onto the carrier and moving with them, hand = pulled along when the gap grows
func _follow(dt: float) -> void:
	if held_by != 0 and held_fresh and player != null:
		# being dragged: the grabber owns the position, so our body goes where their finger is, not in front of them
		player.global_position = held_pos
		player.velocity = Vector3.ZERO
		return
	if player == null or link_with == 0 or not targets.has(link_with): return
	var anchor: Vector3 = targets[link_with][0]
	if link_mode == "carry":
		# carried: in front of the carrier and a little high, so the carrier can see us and it reads as being carried.
		# fly mode only turns off gravity and our own collision, so the body holds the pose instead of sagging
		if player.has_method("set_fly") and not player.fly:
			player.set_fly(true); _carry_fly = true
		var yaw: float = targets[link_with][1]
		player.global_position = anchor + Vector3(-sin(yaw), 0.0, -cos(yaw)) * 0.8 + Vector3(0, 1.2, 0)
		player.velocity = Vector3.ZERO
	elif link_mode == "hand":
		var d: float = player.global_position.distance_to(anchor)
		if d > 2.0:
			var toward: Vector3 = anchor + (player.global_position - anchor).normalized() * 1.5
			player.global_position = player.global_position.lerp(toward, 0.25)
			player.velocity = Vector3.ZERO

func _spawn(id: int) -> void:
	var n := Node3D.new(); n.name = "Remote_%d" % id
	var mi := MeshInstance3D.new(); mi.name = "Body"; var cap := CapsuleMesh.new(); cap.radius = 0.3; cap.height = 1.7
	mi.mesh = cap; mi.position.y = 0.85
	var m := StandardMaterial3D.new(); m.albedo_color = player_colour(id)
	mi.material_override = m; n.add_child(mi)
	# the name plate: the name the player chose in their phone, not a number (item 1)
	var lb := Label3D.new(); lb.name = "Name"; lb.text = player_name(id); lb.position.y = 2.05; lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.font_size = 48; lb.pixel_size = 0.005; lb.no_depth_test = false; lb.outline_size = 10; n.add_child(lb)
	# what the player says or the emoji they pick, over their head for a few seconds
	var sy := Label3D.new(); sy.name = "Say"; sy.position.y = 2.95; sy.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sy.font_size = 96; sy.pixel_size = 0.006; sy.outline_size = 14; sy.visible = false; n.add_child(sy)
	# a coloured emoji picture goes in the same place as the text bubble
	var si := Sprite3D.new(); si.name = "SayImg"; si.position.y = 2.95; si.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	si.pixel_size = 0.0055; si.no_depth_test = false; si.visible = false; n.add_child(si)
	add_child(n)
	if player != null: n.global_position = player.global_position
	avatars[id] = n

# Grab another player straight away (Marwan, 7:24: no permission needed). We take them here and tell their phone it is
# being carried, so their own body moves on their screen too. Dragging then streams their position to them.
func grab(target: int) -> void:
	if not on or target == 0 or target == multiplayer.get_unique_id(): return
	req_out = 0; req_in = {}
	link_with = target; link_mode = "carry"; msg = "ماسك لاعب %d" % target
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: return
	if role == "host":
		if multiplayer.get_peers().has(target): _grab.rpc_id(target, multiplayer.get_unique_id(), target)
	else:
		_grab.rpc_id(1, multiplayer.get_unique_id(), target)

# Where the grabber puts the player they are dragging: move our own body there and hold it while the drag lasts.
func drag_held(pos: Vector3) -> void:
	held_pos = pos; held_fresh = true
	if targets.has(link_with): targets[link_with][0] = pos
	if player != null:
		player.global_position = pos
		player.velocity = Vector3.ZERO
	if peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: return
	if role == "host":
		for p2 in multiplayer.get_peers(): _held_pos.rpc_id(p2, pos)
	else:
		_held_pos.rpc_id(1, pos)

# ask another player to hold hands or to carry them; they answer in their own phone before anything happens
func ask(target: int, mode: String) -> void:
	if not on or target == 0: return
	req_out = target; req_out_mode = mode; msg = "في انتظار موافقة لاعب %d" % target
	if role == "host": _ask.rpc_id(target, multiplayer.get_unique_id(), target, mode)
	else: _ask.rpc_id(1, multiplayer.get_unique_id(), target, mode)

func answer(ok: bool) -> void:
	if req_in.is_empty(): return
	var from: int = int(req_in["from"]); var mode: String = String(req_in["mode"])
	req_in = {}
	if ok:
		link_with = from; link_mode = mode; msg = "ماسك لاعب %d" % from
	else:
		msg = "رفضت طلب لاعب %d" % from
	if role == "host": _ans.rpc_id(from, ok, mode)
	else: _ans.rpc_id(1, from, ok, mode)

func _unfly() -> void:
	if _carry_fly and player != null and player.has_method("set_fly"):
		player.set_fly(false)
	_carry_fly = false

func release() -> void:
	req_out = 0
	held_by = 0; held_fresh = false
	if link_with == 0: return
	var other: int = link_with
	link_with = 0; link_mode = ""; _unfly()
	if on:
		if role == "host": _rel.rpc_id(other)
		else: _rel.rpc_id(1, other)

# one-shot sounds other players should hear (horn, doors, brakes, engine start and stop): played positionally at the source.
# The caller plays its own copy; the host relays ours so everyone else hears it where it happened.
const SFX_DIR := "res://assets/audio/vehicles/"
@rpc("any_peer", "call_remote", "reliable")
func _snd(kind: String, pos: Vector3) -> void:
	if not _host_only() or not _rate_ok("snd") or not _name_ok(kind) or not _pos_ok(pos): return
	var from := multiplayer.get_remote_sender_id()
	if role == "host":
		for p in multiplayer.get_peers():
			if p != from: _snd.rpc_id(p, kind, pos)
	_play_at(kind, pos)

func net_sound(kind: String, pos: Vector3) -> void:
	if not on or multiplayer.multiplayer_peer == null: return
	if role == "host":
		for p in multiplayer.get_peers(): _snd.rpc_id(p, kind, pos)
	else: _snd.rpc_id(1, kind, pos)

func _play_at(kind: String, pos: Vector3) -> void:
	var path := SFX_DIR + kind + ".ogg"
	if not ResourceLoader.exists(path): return
	var p := AudioStreamPlayer3D.new(); p.stream = load(path)
	p.unit_size = 7.0; p.max_distance = 55.0; p.volume_db = -3.0
	add_child(p); p.global_position = pos
	p.finished.connect(p.queue_free); p.play()

# who is who: every peer tells the others the name they chose in their phone settings and the colour they picked,
# so the contacts app can list them and the other players see the right name and colour over the avatar
var names := {}      # peer id -> name
var cols := {}       # peer id -> Color
var my_name := ""    # set by the phone host when the app opens
var my_col := Color(0.30, 0.60, 0.95)
const PALETTE := [Color(0.30, 0.60, 0.95), Color(0.92, 0.42, 0.28), Color(0.36, 0.75, 0.45), Color(0.86, 0.72, 0.25),
	Color(0.66, 0.42, 0.85), Color(0.90, 0.45, 0.66), Color(0.35, 0.78, 0.82), Color(0.85, 0.85, 0.88)]
const PROFILE := "user://profile.json"
func _on_peer(_id: int) -> void: _announce()
func _on_connected() -> void: _announce()

func player_name(id: int) -> String:
	var n: String = String(names.get(id, ""))
	return n if n != "" else "لاعب %d" % id

func player_colour(id: int) -> Color:
	return cols.get(id, PALETTE[absi(id) % PALETTE.size()])

# the colour is our own choice, kept on the phone so it survives a restart
func set_colour(c: Color) -> void:
	my_col = c; _save_profile(); _announce()

func _save_profile() -> void:
	var f := FileAccess.open(PROFILE, FileAccess.WRITE)
	if f == null: return
	f.store_string(JSON.stringify({"name": my_name, "col": "#" + my_col.to_html(false)})); f.close()

func _load_profile() -> void:
	if not FileAccess.file_exists(PROFILE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PROFILE))
	if typeof(d) != TYPE_DICTIONARY: return
	if String(d.get("name", "")) != "": my_name = String(d["name"])
	var hx: String = String(d.get("col", ""))
	if hx.length() == 6 or hx.length() == 7: my_col = Color(hx)

func _ready() -> void:
	_load_profile(); _load_emoji()

func _announce() -> void:
	if multiplayer.multiplayer_peer == null: return
	for p in multiplayer.get_peers(): _me.rpc_id(p, multiplayer.get_unique_id(), my_name, my_col)

# the avatar's name plate and colour, kept right when a name or colour arrives after the avatar was spawned
func _apply_look(id: int) -> void:
	if not avatars.has(id): return
	var n: Node3D = avatars[id]
	var lb = n.get_node_or_null("Name")
	if lb != null: lb.text = player_name(id)
	var mi = n.get_node_or_null("Body")
	if mi != null and mi.material_override != null: (mi.material_override as StandardMaterial3D).albedo_color = player_colour(id)

@rpc("any_peer", "call_remote", "reliable")
func _me(who: int, nm: String, col: Color) -> void:
	if not _who_ok(who) or not _rate_ok("me"): return
	nm = nm.substr(0, NAME_MAX)
	names[who] = nm; cols[who] = col
	if role == "host":
		for p in multiplayer.get_peers():
			if p != multiplayer.get_remote_sender_id(): _me.rpc_id(p, who, nm, col)
	_apply_look(who)

# footsteps: the walker sends the surface, everyone else plays it at that player's avatar (world/footsteps.gd)
signal stepped(who: int, surf: String)
func step(surf: String) -> void:
	if not on or multiplayer.multiplayer_peer == null: return
	if role == "host": _step.rpc(multiplayer.get_unique_id(), surf)
	else: _step.rpc_id(1, multiplayer.get_unique_id(), surf)

@rpc("any_peer", "call_remote", "unreliable")
func _step(who: int, surf: String) -> void:
	if not _who_ok(who): return
	var from := multiplayer.get_remote_sender_id()
	if role == "host":
		for p in multiplayer.get_peers():
			if p != from: _step.rpc_id(p, who, surf)
	stepped.emit(who, surf)

# emotes: a wave or a dance, played on the avatar so the other players see it too (shared, both sides)
var emotes := {}     # peer id -> [kind, seconds left]
func emote(kind: String) -> void:
	if not on: return
	_show_emote(multiplayer.get_unique_id(), kind)
	if multiplayer.multiplayer_peer == null: return
	if role == "host": _emote.rpc(multiplayer.get_unique_id(), kind)
	else: _emote.rpc_id(1, multiplayer.get_unique_id(), kind)

@rpc("any_peer", "call_remote", "reliable")
func _emote(who: int, kind: String) -> void:
	if not _who_ok(who) or not _rate_ok("emote"): return
	kind = kind.substr(0, NAME_SHAPE_MAX)
	var from := multiplayer.get_remote_sender_id()
	if role == "host":
		for p in multiplayer.get_peers():
			if p != from: _emote.rpc_id(p, who, kind)
	_show_emote(who, kind)

func _show_emote(who: int, kind: String) -> void:
	emotes[who] = [kind, 3.0 if kind == "dance" else 2.0]
	if avatars.has(who): _show_said(who, "♪" if kind == "dance" else "أهلا")

# the body moves, not the avatar root: the root is driven by the network lerp, the mesh is free
func _tick_emotes(dt: float) -> void:
	for id in emotes.keys():
		var e: Array = emotes[id]
		e[1] = float(e[1]) - dt
		var n = avatars.get(id, null)
		var b = n.get_node_or_null("Body") if n != null and is_instance_valid(n) else null
		if b == null:
			emotes.erase(id); continue
		if float(e[1]) <= 0.0:
			b.rotation.z = 0.0; b.position.y = 0.85; emotes.erase(id); continue
		var t: float = Time.get_ticks_msec() / 1000.0
		if String(e[0]) == "wave": b.rotation.z = sin(t * 9.0) * 0.22
		else: b.position.y = 0.85 + absf(sin(t * 7.0)) * 0.3

# Hotaru's coloured emoji (128x128 PNG): the chat buttons use the images, and an emoji sent as a picture is shown
# as a picture over the head instead of a text glyph, because the game font only has monochrome outlines
const EMOJI_NAMES := ["grin", "laugh", "heart", "thumbs", "wow", "sad", "wave"]
var emoji_tex := {}
func _load_emoji() -> void:
	for n in EMOJI_NAMES:
		var p: String = "res://assets/ui/emoji/emoji_%s.png" % n
		if ResourceLoader.exists(p): emoji_tex[n] = load(p)

# an emoji is sent as a marked message so both the log and the head bubble know to draw the picture
const EMOJI_MARK := "\u241F"
func say_emoji(name: String) -> void:
	if emoji_tex.has(name): say(EMOJI_MARK + name)
static func emoji_of(text: String) -> String:
	return text.substr(1) if text.begins_with(EMOJI_MARK) else ""

# mini-game: a race to the park fountain. Anyone can start it, everyone counts down together,
# the first player within reach of the fountain wins and everybody is told who won. Small on purpose.
const RACE_COUNT := 3.0     # seconds of countdown before the run starts
const RACE_REACH := 4.5     # how close counts as arrived
var race := {}              # {on, from, target, t0, winner} while a race is running
func race_target() -> Vector3:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/district.json"))
	if typeof(d) == TYPE_DICTIONARY and d.has("park") and d["park"].has("fountain"):
		var f: Array = d["park"]["fountain"]
		return Vector3(float(f[0]), 0.0, float(f[1]))
	return Vector3(34.5, 0.0, -10.5)

func race_start() -> void:
	if not on: return
	var t := race_target()
	_begin_race(multiplayer.get_unique_id(), t)
	if multiplayer.multiplayer_peer == null: return
	if role == "host": _race.rpc(multiplayer.get_unique_id(), t)
	else: _race.rpc_id(1, multiplayer.get_unique_id(), t)

@rpc("any_peer", "call_remote", "reliable")
func _race(who: int, target: Vector3) -> void:
	if not _who_ok(who) or not _rate_ok("race") or not _pos_ok(target): return
	var from := multiplayer.get_remote_sender_id()
	if role == "host":
		for p in multiplayer.get_peers():
			if p != from: _race.rpc_id(p, who, target)
	_begin_race(who, target)

func _begin_race(who: int, target: Vector3) -> void:
	race = {"on": true, "from": who, "target": target, "t0": Time.get_ticks_msec() / 1000.0, "winner": 0}
	msg = "سباق إلى النافورة!"
	if avatars.has(who): _show_said(who, "سباق!")

func race_state() -> String:
	if race.is_empty() or not bool(race.get("on", false)): return ""
	if int(race.get("winner", 0)) != 0: return "فاز %s" % player_name(int(race["winner"]))
	var el: float = Time.get_ticks_msec() / 1000.0 - float(race.get("t0", 0.0))
	if el < RACE_COUNT: return "استعد… %d" % int(ceil(RACE_COUNT - el))
	return "انطلق! اذهب إلى النافورة"

func _tick_race() -> void:
	if race.is_empty() or not bool(race.get("on", false)) or player == null: return
	if int(race.get("winner", 0)) != 0: return
	var el: float = Time.get_ticks_msec() / 1000.0 - float(race.get("t0", 0.0))
	if el < RACE_COUNT: return
	var tgt: Vector3 = race["target"]
	if Vector2(player.global_position.x - tgt.x, player.global_position.z - tgt.z).length() > RACE_REACH: return
	var me: int = multiplayer.get_unique_id()
	_win_race(me)
	if multiplayer.multiplayer_peer == null: return
	if role == "host": _race_win.rpc(me)
	else: _race_win.rpc_id(1, me)

@rpc("any_peer", "call_remote", "reliable")
func _race_win(who: int) -> void:
	if not _who_ok(who): return
	var from := multiplayer.get_remote_sender_id()
	if role == "host":
		for p in multiplayer.get_peers():
			if p != from: _race_win.rpc_id(p, who)
	_win_race(who)

func _win_race(who: int) -> void:
	if race.is_empty() or int(race.get("winner", 0)) != 0: return
	race["winner"] = who
	msg = "فاز %s في السباق" % player_name(who)
	if avatars.has(who): _show_said(who, "فزت!")

# quick chat: a short phrase or an emoji, shown above the sender's head for a few seconds and kept in the panel log
signal said(who: int, text: String)
var chat_log: Array = []      # [{who, text, t}] newest last, 30 kept
const SAY_HOLD := 5.0
func say(text: String) -> void:
	var t := text.strip_edges()
	if t == "" or not on: return
	_show_said(multiplayer.get_unique_id(), t)   # our own line goes in our log at once
	if multiplayer.multiplayer_peer == null: return
	if role == "host": _say.rpc(multiplayer.get_unique_id(), t)
	else: _say.rpc_id(1, multiplayer.get_unique_id(), t)

@rpc("any_peer", "call_remote", "reliable")
func _say(who: int, text: String) -> void:
	if not _who_ok(who) or not _rate_ok("say"): return
	text = text.substr(0, SAY_MAX)
	var from := multiplayer.get_remote_sender_id()
	if role == "host":
		for p in multiplayer.get_peers():
			if p != from: _say.rpc_id(p, who, text)
	_show_said(who, text)

func _show_said(who: int, text: String) -> void:
	chat_log.append({"who": who, "text": text, "t": Time.get_ticks_msec()})
	if chat_log.size() > 30: chat_log.pop_front()
	said.emit(who, text)
	if not avatars.has(who): return        # our own line: no own body to draw over
	var lb = (avatars[who] as Node).get_node_or_null("Say")
	var im = (avatars[who] as Node).get_node_or_null("SayImg")
	if lb == null: return
	var em: String = emoji_of(text)
	if em != "" and emoji_tex.has(em) and im != null:   # a coloured emoji picture, not a text glyph
		lb.visible = false; im.texture = emoji_tex[em]; im.visible = true
		var mine_em: String = text
		await get_tree().create_timer(SAY_HOLD).timeout
		if is_instance_valid(im) and String(chat_log[chat_log.size() - 1].get("text", "")) == mine_em: im.visible = false
		return
	if im != null: im.visible = false
	lb.text = text; lb.visible = true
	var mine: String = text
	await get_tree().create_timer(SAY_HOLD).timeout
	if is_instance_valid(lb) and lb.text == mine: lb.visible = false

# in-game call: ringing a player in the session shows the call screen on both phones (no real phone call)
var call_req := 0    # a player ringing us
var call_with := 0   # who we are on a call with
func ring(target: int) -> void:
	if not on or target == 0: return
	if role == "host": _ring.rpc_id(target, multiplayer.get_unique_id(), target)
	else: _ring.rpc_id(1, multiplayer.get_unique_id(), target)

@rpc("any_peer", "call_remote", "reliable")
func _ring(who: int, target: int) -> void:
	if not _who_ok(who) or not _rate_ok("ring"): return
	if role == "host" and target != multiplayer.get_unique_id() and not multiplayer.get_peers().has(target): return
	if role == "host" and target != multiplayer.get_unique_id():
		_ring.rpc_id(target, who, target); return
	call_req = who

func answer_call(ok: bool) -> void:
	var who: int = call_req; call_req = 0
	if not ok or who == 0: return
	call_with = who
	if role == "host": _picked.rpc_id(who, multiplayer.get_unique_id(), who)
	else: _picked.rpc_id(1, multiplayer.get_unique_id(), who)

@rpc("any_peer", "call_remote", "reliable")
func _picked(who: int, target: int) -> void:
	if not _who_ok(who): return
	if role == "host" and target != multiplayer.get_unique_id() and not multiplayer.get_peers().has(target): return
	if role == "host" and target != multiplayer.get_unique_id():
		_picked.rpc_id(target, who, target); return
	call_with = who

func hang_up() -> void:
	call_with = 0; call_req = 0

# friends: names added from the contacts app, kept on this phone only (a peer id is per session, a name is not)
const FRIENDS := "user://friends.json"
func friends() -> Array:
	if FileAccess.file_exists(FRIENDS):
		var d = JSON.parse_string(FileAccess.get_file_as_string(FRIENDS))
		if d is Array: return d
	return []
func is_friend(nm: String) -> bool:
	for f in friends():
		if String(f) == nm: return true
	return false
func add_friend(nm: String) -> void:
	if nm == "" or is_friend(nm): return
	var f := friends(); f.append(nm)
	var fp := FileAccess.open(FRIENDS, FileAccess.WRITE)
	if fp != null: fp.store_string(JSON.stringify(f))

# shared rides: one driver per vehicle and passengers who ride along. The vehicle is named in the world (CarDrive, BusEnter),
# so the same protocol works for any car or bus any world adds. Seat 0 is the driver.
var ride := {}     # vid -> {peer_id: seat}
var cars := {}     # vid -> [position, yaw] as its driver reports it
func ride_driver(vid: String) -> int:
	var r: Dictionary = ride.get(vid, {})
	for id in r:
		if int(r[id]) == 0: return int(id)
	return 0
func ride_seat(vid: String, id: int) -> int: return int(ride.get(vid, {}).get(id, -1))

func claim_ride(vid: String, seat: int) -> void:
	if not on or multiplayer.multiplayer_peer == null: return
	if role == "host": _claim(vid, seat, multiplayer.get_unique_id())
	else: _claim.rpc_id(1, vid, seat, multiplayer.get_unique_id())

@rpc("any_peer", "call_remote", "reliable")
func _claim(vid: String, seat: int, who: int) -> void:
	if role != "host" or not _who_ok(who) or not _rate_ok("claim"): return
	if vid.length() == 0 or vid.length() > VID_MAX or seat < 0 or seat > SEAT_MAX: return
	if not ride.has(vid) and ride.size() >= VEHICLES_MAX: return
	var r: Dictionary = ride.get(vid, {}).duplicate()
	for id in r:
		if int(r[id]) == seat and int(id) != who: return   # taken: the asker keeps walking
	r[who] = seat; ride[vid] = r
	_ride.rpc(vid, r)

func leave_ride(vid: String) -> void:
	if not on or multiplayer.multiplayer_peer == null: return
	if role == "host": _drop(vid, multiplayer.get_unique_id())
	else: _drop.rpc_id(1, vid, multiplayer.get_unique_id())

@rpc("any_peer", "call_remote", "reliable")
func _drop(vid: String, who: int) -> void:
	if role != "host" or not _who_ok(who) or not _rate_ok("drop"): return
	if vid.length() > VID_MAX: return
	var r: Dictionary = ride.get(vid, {}).duplicate()
	r.erase(who); ride[vid] = r
	_ride.rpc(vid, r)

@rpc("any_peer", "call_remote", "reliable")
func _ride(vid: String, r: Dictionary) -> void:
	# the seat table is the host's: it sends it (_claim, _drop) and never receives it. It used to store and relay
	# whatever any client sent, so a client could seat itself in any car or throw the driver out.
	var from := multiplayer.get_remote_sender_id()
	if from != 0 and (role == "host" or from != 1): return
	ride[vid] = r

# the driver's transform for a vehicle, 10 times a second, relayed by the host like the player state
func send_car(vid: String, pos: Vector3, yaw: float) -> void:
	if not on or multiplayer.multiplayer_peer == null: return
	cars[vid] = [pos, yaw]
	if role == "host":
		for p in multiplayer.get_peers(): _car.rpc_id(p, vid, pos, yaw)
	else: _car.rpc_id(1, vid, pos, yaw)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _car(vid: String, pos: Vector3, yaw: float) -> void:
	var from := multiplayer.get_remote_sender_id()
	if from != 0:
		if role == "host":
			if ride_seat(vid, from) != 0: return    # only the vehicle's driver, as the host's seat table has it, moves it
		elif from != 1: return
		if not _pos_ok(pos) or not is_finite(yaw) or vid.length() > VID_MAX: return
	cars[vid] = [pos, yaw]
	if role == "host":
		for p in multiplayer.get_peers():
			if p != from: _car.rpc_id(p, vid, pos, yaw)

# shared music: a bundled track one player starts is heard by everyone near them. Positional, so it fades with distance.
const MUSIC_DIR := "res://assets/audio/music/"
const ML := preload("res://world/music_loop.gd")
var music := {}        # peer -> {"track", "playing", "pos"}
var _mplayers := {}    # peer -> AudioStreamPlayer3D riding on their avatar
func music_play(track: String, playing: bool, pos: float) -> void:
	if not on or multiplayer.multiplayer_peer == null: return
	if role == "host":
		_apply_music(multiplayer.get_unique_id(), track, playing, pos)
		for p in multiplayer.get_peers(): _music.rpc_id(p, multiplayer.get_unique_id(), track, playing, pos)
	else: _music.rpc_id(1, multiplayer.get_unique_id(), track, playing, pos)

@rpc("any_peer", "call_remote", "reliable")
func _music(who: int, track: String, playing: bool, pos: float) -> void:
	if not _who_ok(who) or not _rate_ok("music"): return
	if track != "" and not _name_ok(track): return
	var from := multiplayer.get_remote_sender_id()
	if role == "host":
		for p in multiplayer.get_peers():
			if p != from: _music.rpc_id(p, who, track, playing, pos)
	_apply_music(who, track, playing, pos)

func _apply_music(who: int, track: String, playing: bool, pos: float) -> void:
	music[who] = {"track": track, "playing": playing, "pos": pos}
	var pl: AudioStreamPlayer3D = _mplayers.get(who, null)
	if not playing or track == "":
		if pl != null and is_instance_valid(pl): pl.queue_free()
		_mplayers.erase(who)
		return
	if pl == null or not is_instance_valid(pl):
		pl = AudioStreamPlayer3D.new(); pl.unit_size = 6.0; pl.max_distance = 30.0; pl.volume_db = -6.0
		var an: Node3D = avatars.get(who, null)
		if an != null and is_instance_valid(an):
			an.add_child(pl); pl.position = Vector3(0, 1.2, 0)
		else:
			add_child(pl)
			pl.global_position = (player.global_position if player != null else Vector3.ZERO) + Vector3(0, 1.2, 0)
		_mplayers[who] = pl
	var path := MUSIC_DIR + track + ".ogg"
	if not ResourceLoader.exists(path): return
	var st = load(path)
	if st != null and st is AudioStreamOggVorbis: st = st.duplicate()
	ML.play_looped(pl, st)

# position sync: every peer sends its own state 10 times a second; the host relays so three or four phones see each other.
@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(src: int, pos: Vector3, yaw: float, lw: int, lm: String) -> void:
	if not _who_ok(src) or not _pos_ok(pos) or not is_finite(yaw) or not LINK_MODES.has(lm): return
	targets[src] = [pos, yaw, lw, lm]
	if role == "host":
		var from := multiplayer.get_remote_sender_id()
		for p in multiplayer.get_peers():
			if p != from: _state.rpc_id(p, src, pos, yaw, lw, lm)

@rpc("any_peer", "call_remote", "reliable")
func _grab(who: int, target: int) -> void:
	if not _who_ok(who) or not _rate_ok("grab"): return
	# the host relays it, so a grab between two clients still names the player who did it
	if role == "host" and target != multiplayer.get_unique_id():
		if multiplayer.get_peers().has(target):
			_grabs[who] = target
			_grab.rpc_id(target, who, target)
		return
	held_by = who; held_fresh = false
	link_with = who; link_mode = "carry"
	msg = "لاعب %d يمسكك" % who

# host side: who is dragging whom, recorded when the host relays a grab, so a drag position is only passed to the
# player that sender actually grabbed (it used to go to every other peer, and a peer held by the host took it)
var _grabs := {}      # grabber peer id -> grabbed peer id

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _held_pos(pos: Vector3) -> void:
	if not _pos_ok(pos): return
	var from := multiplayer.get_remote_sender_id()
	if role == "host":
		var t: int = int(_grabs.get(from, 0))
		if t != 0 and multiplayer.get_peers().has(t): _held_pos.rpc_id(t, pos)
		return
	if from != 1 and from != 0: return
	if held_by != from: return
	held_pos = pos; held_fresh = true

@rpc("any_peer", "call_remote", "reliable")
func _ask(who: int, target: int, mode: String) -> void:
	if not _who_ok(who) or not _rate_ok("ask") or not LINK_MODES.has(mode) or mode == "": return
	if role == "host" and target != multiplayer.get_unique_id() and not multiplayer.get_peers().has(target): return
	# `who` travels with the request: the host relays it, so a request between two clients still names the player who asked
	if role == "host" and target != multiplayer.get_unique_id():
		_ask.rpc_id(target, who, target, mode); return
	req_in = {"from": who, "mode": mode}
	msg = "طلب من لاعب %d" % who

@rpc("any_peer", "call_remote", "reliable")
func _ans(peer_id: int, ok: bool, mode: String) -> void:
	if not _host_only() or not LINK_MODES.has(mode): return
	if role == "host" and peer_id != multiplayer.get_unique_id() and not multiplayer.get_peers().has(peer_id): return
	var from := multiplayer.get_remote_sender_id()
	if role == "host" and peer_id != multiplayer.get_unique_id():
		_ans.rpc_id(peer_id, from, ok, mode); return
	if ok and req_out == from:
		link_with = from; link_mode = mode; msg = "ماسك لاعب %d" % from
	elif req_out == from:
		msg = "رفض لاعب %d" % from
	req_out = 0

@rpc("any_peer", "call_remote", "reliable")
func _rel(target: int) -> void:
	if not _host_only(): return
	var from := multiplayer.get_remote_sender_id()
	if role == "host": _grabs.erase(from)
	if role == "host" and target != multiplayer.get_unique_id():
		_rel.rpc_id(target, from); return
	if held_by == from: held_by = 0; held_fresh = false   # the drag is over: stop pinning our body to the last drag point
	if link_with == from:
		link_with = 0; link_mode = ""; _unfly()
