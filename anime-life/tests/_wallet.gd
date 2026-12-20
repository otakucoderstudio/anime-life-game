# THE JOB PAYS, AND THE MAP POINTS AT IT. Drives the mission the way a player does - talk to the keeper, take the job, hand
# it in - and prints the balance and the map marker at each step.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	var mis = m.mission
	print("WALLET start balance=%d marker_targets=%d" % [mis.balance, m.mapfly.targets.size()])
	mis._at_start()
	for i: int in 3: await process_frame
	print("WALLET after taking the job: state=%s markers=%s" % [String(mis.state), _labels(m)])
	mis._at_end()
	for i: int in 3: await process_frame
	print("WALLET after delivering: state=%s balance=%d label=%s markers=%s" % [String(mis.state), mis.balance, String(mis.wallet.text) if mis.wallet != null else "none", _labels(m)])
	quit(0)
func _labels(m) -> String:
	var out := PackedStringArray()
	for t in m.mapfly.targets: out.append(String(t.get("label", "?")))
	return ", ".join(out)
