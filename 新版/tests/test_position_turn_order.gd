extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize():
	var entries: Array = []
	for team in ["undead","human"]:
		var shift := 0 if team == "undead" else 10
		for pair in [["bottom",[1,7]],["right",[4,3]],["left",[2,3]],["fast",[5,8]]]:
			var fast: bool = pair[0] == "fast"
			var kind := ("pale_knight" if fast else "bound_zombie") if team == "undead" else ("scavenger" if fast else "vagrant")
			entries.append({"id":team+pair[0],"name":"unit","type":kind,"team":team,"position":[pair[1][0]+shift,pair[1][1]],"autonomous":false})
	var setup := {"seed":0,"width":20,"height":10,"obstacles":[],"units":entries}
	entries.append({"id":"hollow_slow","name":"slow","type":"hollow_zombie","team":"undead","position":[2,0],"autonomous":true})
	entries.append({"id":"hollow_fast","name":"fast","type":"hollow_ambusher","team":"undead","position":[3,0],"autonomous":true})
	for seed_value in 20:
		var e = Rules.new(seed_value,true,1,setup)
		var allies := ["undeadfast","undeadleft","undeadright","undeadbottom","hollow_fast","hollow_slow"]
		var enemies := ["humanfast","humanleft","humanright","humanbottom"]
		check(e.undead_order == allies and e.human_order == enemies,"speed then row then column, seed independent")
		# Moving units and rejected actions do not change the queue.
		for team in ["undead","human"]:
			var old: Array = e.unit(team+"left").position.duplicate()
			e.unit(team+"left").position = e.unit(team+"bottom").position.duplicate()
			e.unit(team+"bottom").position = old
		var removed := {"actor":"undeadfast","kind":"WAIT"}
		check(not e.validate(removed) and not e.actions("undeadfast").has(removed),"wait is unavailable")
		e.execute(removed)
		check(e.undead_order == allies and e.active_undead() == "undeadfast","removed action cannot reorder the turn")
		e.execute({"kind":"END_ALL"})
		while e.phase == "human": e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
		check(e.round_number == 2 and e.undead_order == allies and e.human_order == enemies,"next round restores original order despite moved positions")
	print("Position turn order: ",failures," failures")
	quit(1 if failures else 0)
