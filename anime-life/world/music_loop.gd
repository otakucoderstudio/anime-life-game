extends RefCounted
# Hotaru's three tracks are not seamless: their tails are much quieter than their heads (measured ~9363 RMS head vs 512 tail
# on rooftop_dusk), so a hard loop clicks. Play them without the engine loop and fade the last 0.4 s out and the first 0.4 s in.
const FADE := 0.4

static func play_looped(p, st: AudioStream) -> void:
	if p == null or st == null: return
	if st is AudioStreamOggVorbis: st.loop = false   # the fades do the looping, not the decoder
	p.stream = st
	_go(p)

static func _go(p) -> void:
	var st = p.stream
	if st == null: return
	var ln: float = st.get_length()
	p.volume_db = -20.0
	p.play()
	var tw = p.create_tween()
	if tw != null: tw.tween_property(p, "volume_db", 0.0, FADE)
	if ln > 2.0 * FADE:
		var tm: SceneTreeTimer = p.get_tree().create_timer(ln - FADE, false)
		tm.timeout.connect(func():
			if is_instance_valid(p) and p.playing:
				var t2 = p.create_tween()
				if t2 != null: t2.tween_property(p, "volume_db", -40.0, FADE))
	if not p.finished.is_connected(_restart):
		p.finished.connect(_restart.bind(p), CONNECT_ONE_SHOT)

static func _restart(p) -> void:
	if is_instance_valid(p): _go(p)
