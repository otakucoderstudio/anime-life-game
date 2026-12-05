extends RefCounted
# Music app (split out of phone_host.gd): folder browser, track list and player. State lives here; the host keeps thin music_* wrappers.
var h: Node   # the phone host
var _mus: AudioStreamPlayer = null
var _mus_i := 0
var _mus_dir := ""        # chosen folder, saved in user://music.cfg
var _mus_browse := ""     # folder being browsed ("" = show the player)
var _mus_page := 0
var _mus_files: Array = []
func _mus_load() -> void:
	if _mus_dir != "": return
	var cf := ConfigFile.new()
	if cf.load("user://music.cfg") == OK: _mus_dir = String(cf.get_value("music", "dir", ""))
func _mus_start_path() -> String:
	if OS.get_name() == "Android": return "/storage/emulated/0"
	var h := OS.get_environment("HOME")
	return h if h != "" else "/"
func _mus_scan() -> void:
	_mus_files = []
	var d := DirAccess.open(_mus_dir) if _mus_dir != "" else null
	if d == null: return
	for f in d.get_files():
		var l := f.to_lower()
		if l.ends_with(".mp3") or l.ends_with(".ogg"): _mus_files.append(f)
	_mus_files.sort()
func music_tracks() -> Array:
	_mus_load(); _mus_scan(); return _mus_files
func _mus_stream(f: String) -> AudioStream:
	var path := "%s/%s" % [_mus_dir, f]
	if f.to_lower().ends_with(".ogg"): return AudioStreamOggVorbis.load_from_file(path)
	var m := AudioStreamMP3.new(); m.data = FileAccess.get_file_as_bytes(path); return m
func music_play() -> void:
	var tr := music_tracks()
	if tr.size() == 0: return
	if _mus == null:
		_mus = AudioStreamPlayer.new(); h.add_child(_mus)
		_mus.finished.connect(func(): music_step(1, true))
	_mus_i = _mus_i % tr.size()
	var st := _mus_stream(tr[_mus_i])
	if st == null: return
	_mus.stream = st; _mus.play()
func music_toggle() -> void:
	if _mus != null and _mus.playing: _mus.stop(); return
	music_play()
func music_step(d: int, keep: bool) -> void:
	var tr := music_tracks()
	if tr.size() == 0: return
	var was: bool = keep or (_mus != null and _mus.playing)
	if _mus != null: _mus.stop()
	_mus_i = (_mus_i + d + tr.size()) % tr.size()
	if was: music_play()
	if h._app == "music": h.open_app("music")
func music_choose(path: String) -> void:
	_mus_dir = path; _mus_browse = ""; _mus_i = 0
	if _mus != null: _mus.stop()
	var cf := ConfigFile.new(); cf.set_value("music", "dir", path); cf.save("user://music.cfg")
	if h._app == "music": h.open_app("music")
# Bundled tracks (Hotaru's three) are the ones other players can hear: a personal mp3 from this phone's folder does not exist on their phone.
const SHARED := ["rooftop_dusk", "konbini_night", "paper_lanterns"]
const ML := preload("res://world/music_loop.gd")
var _shared := ""    # the bundled track we are sharing, "" when none
func _net() -> Node:
	var n := h.get_tree().root.find_child("NetPlay", true, false)
	return n if n != null and n.on else null
func play_shared(nm: String) -> void:
	if _mus == null:
		_mus = AudioStreamPlayer.new(); h.add_child(_mus)
		_mus.finished.connect(func(): music_step(1, true))
	var st = load("res://assets/audio/music/%s.ogg" % nm)
	if st != null and st is AudioStreamOggVorbis: st = st.duplicate()
	if st != null: ML.play_looped(_mus, st)   # fades at the seam: the delivered tracks do not loop cleanly
	_shared = nm
	var net = _net()
	if net != null: net.music_play(nm, true, 0.0)
	if h._app == "music": h.open_app("music")
func stop_shared() -> void:
	_shared = ""
	if _mus != null: _mus.stop()
	var net = _net()
	if net != null: net.music_play("", false, 0.0)
	if h._app == "music": h.open_app("music")

func build(cw: float, ch: float) -> void:
	h._title("الموسيقى", cw)
	_mus_load()
	if OS.get_name() == "Android" and not OS.get_granted_permissions().has("android.permission.READ_MEDIA_AUDIO"): OS.request_permissions()
	if _mus_dir == "" and _mus_browse == "": _mus_browse = _mus_start_path()
	if _mus_browse != "":
		_browser(cw, ch); return
	_mus_scan()
	var fl: Label = h._lbl(_mus_dir.get_file(), 12, Color(1, 1, 1, 0.6), false); fl.position = Vector2(0, 50 * h._u); fl.size = Vector2(cw, 22 * h._u); h.content.add_child(fl)
	if _mus_files.size() == 0:
		var e: Label = h._lbl("لا توجد ملفات mp3 أو ogg في هذا المجلد", 14, Color(1, 1, 1, 0.75)); e.position = Vector2(8 * h._u, ch * 0.3); e.size = Vector2(cw - 16 * h._u, 60 * h._u); e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(e)
	else:
		_mus_i = _mus_i % _mus_files.size()
		var nl: Label = h._lbl(String(_mus_files[_mus_i]).get_basename(), 15, Color.WHITE, false); nl.position = Vector2(8 * h._u, ch * 0.22); nl.size = Vector2(cw - 16 * h._u, 60 * h._u); nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.content.add_child(nl)
		var cn: Label = h._lbl("%d / %d" % [_mus_i + 1, _mus_files.size()], 12, Color(1, 1, 1, 0.6), false); cn.position = Vector2(0, ch * 0.22 + 64 * h._u); cn.size = Vector2(cw, 22 * h._u); h.content.add_child(cn)
		for bb in [["<", 0.06, -1], [">", 0.74, 1]]:
			var b: Button = h._btn(bb[0], 20, h._accent, Color.WHITE, false); b.position = Vector2(cw * bb[1], ch * 0.5); b.size = Vector2(cw * 0.2, 48 * h._u)
			var dd: int = bb[2]; b.pressed.connect(func(): music_step(dd, false)); h.content.add_child(b)
		var pp: Button = h._btn("تشغيل / إيقاف", 14, h._accent.darkened(0.1)); pp.position = Vector2(cw * 0.3, ch * 0.5); pp.size = Vector2(cw * 0.4, 48 * h._u); pp.pressed.connect(music_toggle); h.content.add_child(pp)
		# progress: a slim bar under the buttons, elapsed / total under it, tap the bar to seek.
		# It refreshes on a 4 Hz timer, not every frame, so a weak phone pays almost nothing for it.
		var bar_y: float = ch * 0.5 + 60 * h._u
		var track: Panel = Panel.new(); track.position = Vector2(10 * h._u, bar_y); track.size = Vector2(cw - 20 * h._u, 10 * h._u)
		track.add_theme_stylebox_override("panel", h._sb(Color(1, 1, 1, 0.18), 5 * h._u)); h.content.add_child(track)
		var fill: Panel = Panel.new(); fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; fill.position = Vector2.ZERO; fill.size = Vector2(0, 10 * h._u)
		fill.add_theme_stylebox_override("panel", h._sb(h._accent, 5 * h._u)); track.add_child(fill)
		var tlbl: Label = h._lbl(_mmss(0.0) + " / " + _mmss(_length()), 11, Color(1, 1, 1, 0.65), false)
		tlbl.position = Vector2(0, bar_y + 14 * h._u); tlbl.size = Vector2(cw, 20 * h._u); h.content.add_child(tlbl)
		var hit: Control = Control.new(); hit.position = Vector2(0, bar_y - 8 * h._u); hit.size = Vector2(cw, 26 * h._u); hit.mouse_filter = Control.MOUSE_FILTER_STOP
		hit.gui_input.connect(func(ev: InputEvent):
			var x := -1.0
			if ev is InputEventMouseButton and ev.pressed: x = ev.position.x
			elif ev is InputEventScreenTouch and ev.pressed: x = ev.position.x
			if x >= 0.0: seek_frac(clampf(x / maxf(1.0, cw), 0.0, 1.0))); h.content.add_child(hit)
		var bar_w: float = cw - 20 * h._u
		_bar_fill = fill; _bar_lbl = tlbl; _bar_w = bar_w
		var tmr: Timer = Timer.new(); tmr.wait_time = 0.25; tmr.autostart = true
		tmr.timeout.connect(func(): _tick_bar(fill, tlbl, bar_w)); h.content.add_child(tmr)
		_tick_bar(fill, tlbl, bar_w)
	# bundled tracks: these are the ones nearby players hear (positional, so they fade with distance)
	var sttl: Label = h._lbl("موسيقى يسمعها من حولك", 13, Color(1, 1, 1, 0.8)); sttl.position = Vector2(0, ch - 236 * h._u); sttl.size = Vector2(cw, 22 * h._u); h.content.add_child(sttl)
	for i in SHARED.size():
		var nm2: String = SHARED[i]
		var sb: Button = h._btn(nm2 + ("  ▶" if nm2 == _shared else ""), 12, h._accent if nm2 == _shared else Color(1, 1, 1, 0.12), Color.WHITE, false)
		sb.position = Vector2(8 * h._u, ch - 208 * h._u + i * 38 * h._u); sb.size = Vector2(cw - 16 * h._u, 32 * h._u)
		sb.pressed.connect(func(): play_shared(nm2)); h.content.add_child(sb)
	var stp: Button = h._btn("إيقاف المشاركة", 12, Color(1, 1, 1, 0.14)); stp.position = Vector2(8 * h._u, ch - 208 * h._u + 3 * 38 * h._u); stp.size = Vector2(cw - 16 * h._u, 32 * h._u)
	stp.pressed.connect(stop_shared); h.content.add_child(stp)
	var chg: Button = h._btn("تغيير المجلد", 13, Color(1, 1, 1, 0.14)); chg.position = Vector2(cw * 0.2, ch - 50 * h._u); chg.size = Vector2(cw * 0.6, 40 * h._u)
	chg.pressed.connect(func(): _mus_browse = _mus_dir if _mus_dir != "" else _mus_start_path(); _mus_page = 0; h.open_app("music")); h.content.add_child(chg)
func _browser(cw: float, ch: float) -> void:
	var pl: Label = h._lbl(_mus_browse, 11, Color(1, 1, 1, 0.7), false); pl.position = Vector2(4 * h._u, 48 * h._u); pl.size = Vector2(cw - 8 * h._u, 22 * h._u); pl.clip_text = true; h.content.add_child(pl)
	var dirs := []
	var d := DirAccess.open(_mus_browse)
	if d != null:
		for f in d.get_directories(): if not f.begins_with("."): dirs.append(f)
		dirs.sort()
	var nfiles := 0
	if d != null: for f in d.get_files(): if f.to_lower().ends_with(".mp3") or f.to_lower().ends_with(".ogg"): nfiles += 1
	var y: float = 74.0 * h._u; var per := 6
	var up: Button = h._btn("..", 14, Color(1, 1, 1, 0.14), Color.WHITE, false); up.position = Vector2(8 * h._u, y); up.size = Vector2(cw - 16 * h._u, 34 * h._u)
	up.pressed.connect(func(): _mus_browse = _mus_browse.get_base_dir(); _mus_page = 0; h.open_app("music")); h.content.add_child(up); y += 38 * h._u
	_mus_page = clampi(_mus_page, 0, maxi(0, (dirs.size() - 1) / per))
	for i in range(_mus_page * per, mini(dirs.size(), (_mus_page + 1) * per)):
		var nm: String = dirs[i]
		var b: Button = h._btn(nm, 13, Color(1, 1, 1, 0.1), Color.WHITE, false); b.position = Vector2(8 * h._u, y); b.size = Vector2(cw - 16 * h._u, 34 * h._u); b.clip_text = true
		b.pressed.connect(func(): _mus_browse = _mus_browse.path_join(nm); _mus_page = 0; h.open_app("music")); h.content.add_child(b); y += 38 * h._u
	if dirs.size() > per:
		for bb in [["▲", 0.1, -1], ["▼", 0.6, 1]]:
			var pg: Button = h._btn(bb[0], 12, Color(1, 1, 1, 0.14), Color.WHITE, false); pg.position = Vector2(cw * bb[1], 74 * h._u + 38 * h._u * (per + 1)); pg.size = Vector2(cw * 0.3, 28 * h._u)
			var dd: int = bb[2]; pg.pressed.connect(func(): _mus_page += dd; h.open_app("music")); h.content.add_child(pg)
	var ok: Button = h._btn("اختيار هذا المجلد (%d أغنية)" % nfiles, 13, h._accent.darkened(0.1)); ok.position = Vector2(8 * h._u, ch - 46 * h._u); ok.size = Vector2(cw - 16 * h._u, 40 * h._u)
	var cur := _mus_browse; ok.pressed.connect(func(): music_choose(cur)); h.content.add_child(ok)

# elapsed / total in the phone player: keeps the last position while stopped, so the bar does not jump back to zero.
var _pos_hint := 0.0
var _bar_fill: Panel = null
var _bar_lbl: Label = null
var _bar_w := 0.0
func _length() -> float:
	if _mus == null or _mus.stream == null: return 0.0
	return _mus.stream.get_length()
func _mmss(t: float) -> String:
	var s := maxi(0, int(t))
	return "%d:%02d" % [s / 60, s % 60]
func _tick_bar(fill: Panel, lbl: Label, bar_w: float) -> void:
	var total := _length()
	var pos := 0.0
	if _mus != null:
		if _mus.playing: pos = _mus.get_playback_position(); _pos_hint = pos
		else: pos = minf(_pos_hint, total)
	fill.size = Vector2(bar_w * (clampf(pos / total, 0.0, 1.0) if total > 0.0 else 0.0), fill.size.y)
	lbl.text = _mmss(pos) + " / " + _mmss(total)
func seek_frac(f: float) -> void:
	var total := _length()
	if _mus == null or total <= 0.0: return
	var t := total * clampf(f, 0.0, 1.0)
	_mus.seek(t); _pos_hint = t
	if _bar_fill != null and is_instance_valid(_bar_fill): _tick_bar(_bar_fill, _bar_lbl, _bar_w)
