# ONE DELIVERY PAYS, and the number is design's now rather than a placeholder: 725 is the 5,800 starter phone divided by the
# eight deliveries design wants the first purchase to take. Eight of these is exactly the price of the cheapest phone.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	var ms = m.mission
	ms.state = "carrying"; ms.balance = 0
	ms._at_end()
	var saved: Dictionary = m.save_file.read()
	var cat: Array = m._catalog()
	var cheapest: int = 999999999
	var cheap_id := ""
	for p in cat:
		if int(p.get("price", 0)) < cheapest: cheapest = int(p.get("price", 0)); cheap_id = String(p.get("id", ""))
	print("PAY one delivery -> balance=%d state=%s saved=%d" % [ms.balance, ms.state, int(saved.get("balance", -1))])
	print("PAY eight deliveries=%d cheapest=%s %d short=%d" % [ms.balance * 8, cheap_id, cheapest, ms.balance * 8 - cheapest])
	quit(0)
