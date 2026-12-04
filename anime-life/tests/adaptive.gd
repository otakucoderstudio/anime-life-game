extends SceneTree
# Adaptive quality: the phone picks its own tier from its hardware, the player may pick any tier over it,
# and a tier that cannot hold a frame rate drops one step instead of being capped up front.
func _initialize():
	var Q = root.get_node("Quality")
	var prof: String = ProjectSettings.globalize_path(Q.PROFILE)
	if FileAccess.file_exists(prof): DirAccess.remove_absolute(prof)
	var fails := 0
	for i in 3: await process_frame   # let the Quality autoload run its _ready, which is where the boot pick happens
	print("XX boot tier %d manual %s (AL_TIER '%s')" % [Q.tier, str(Q.manual), OS.get_environment("AL_TIER")])
	# 1. device picks are deterministic and only fall for genuinely small phones
	var cases := [[4, 2000, 0], [4, 4000, 0], [6, 3000, 1], [6, 6000, 1], [8, 3000, 1], [8, 5500, 2], [8, 8000, 2], [12, 12000, 2], [1, 512, 0], [8, 0, 2], [16, 0, 2]]
	for c in cases:
		var got: int = Q.auto_tier_for(c[0], c[1])
		if got != c[2]:
			fails += 1
			print("XX auto cores %d ram %d -> %d want %d" % [c[0], c[1], got, c[2]])
	print("XX device cases %d fails %d" % [cases.size(), fails])
	# 2. every tier is reachable on any device, including the top one
	var seen := {}
	for t in Q.TIERS.size():
		Q.pick(t)
		seen[Q.tier] = true
	print("XX reachable tiers %s (want %d)" % [str(seen.size()), Q.TIERS.size()])
	if seen.size() != Q.TIERS.size(): fails += 1
	# 3. a player choice is marked manual (auto never undoes it), and the saved profile round-trips
	print("XX after picks manual %s" % str(Q.manual))
	if not Q.manual: fails += 1
	Q.set_tier(2)
	Q._save_manual()
	Q.tier = 0
	Q.manual = false
	Q._load_manual()
	print("XX profile round-trip tier %d manual %s (want 2 true)" % [Q.tier, str(Q.manual)])
	if Q.tier != 2 or not Q.manual: fails += 1
	Q.manual = true
	Q.set_tier(2)
	Q.auto_dropped = 0
	Q._slow_t = 0.0
	for i in 6: Q.note_fps(1.0)
	print("XX manual tier after 6s at 1fps %d (want 2)" % Q.tier)
	if Q.tier != 2: fails += 1
	# 4. an automatic tier drops one step after SLOW_S of bad frames
	Q.manual = false
	Q.set_tier(2)
	Q.auto_dropped = 0
	Q._slow_t = 0.0
	for i in 6: Q.note_fps(1.0)
	print("XX auto tier after 6s at 1fps %d (want 1)" % Q.tier)
	if Q.tier != 1: fails += 1
	# 5. it never drops below the lowest tier
	Q.set_tier(0)
	Q.auto_dropped = 0
	Q._slow_t = 0.0
	for i in 30: Q.note_fps(1.0)
	print("XX floor tier %d (want 0)" % Q.tier)
	if Q.tier != 0: fails += 1
	# 6. good frames leave the tier alone
	Q.set_tier(2)
	Q.auto_dropped = 0
	Q._slow_t = 0.0
	for i in 1200: Q.note_fps(1.0 / 120.0)
	print("XX tier after 10s at 120fps %d (want 2)" % Q.tier)
	if Q.tier != 2: fails += 1
	if FileAccess.file_exists(prof): DirAccess.remove_absolute(prof)
	print("XX RESULT ", "PASS" if fails == 0 else "FAIL %d" % fails)
	quit()
