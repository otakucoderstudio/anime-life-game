# BUYING A PHONE OUT OF THE BALANCE. Three cases: can afford, cannot afford, already owned.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 80: await process_frame
	var cat: Array = m._catalog()
	var p: Dictionary = cat[0]
	var price := int(p.get("price", 0))
	print("BUY phone=%s price=%d start balance=%d" % [String(p.get("id", "")), price, m.mission.balance])
	print("BUY cannot afford -> %s balance=%d owned=%s" % [str(m.mission.buy(p)), m.mission.balance, str(m.mission.owned)])
	m.mission.balance = price + 500
	print("BUY can afford -> %s balance=%d owned=%s" % [str(m.mission.buy(p)), m.mission.balance, str(m.mission.owned)])
	print("BUY again -> %s balance=%d owned=%s" % [str(m.mission.buy(p)), m.mission.balance, str(m.mission.owned)])
	var saved: Dictionary = m.save_file.read()
	print("BUY saved balance=%d owned=%s" % [int(saved.get("balance", -1)), str(saved.get("owned", []))])
	quit(0)
