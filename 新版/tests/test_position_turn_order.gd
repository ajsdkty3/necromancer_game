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
	for seed_value in 20:
		var e = Rules.new(seed_value,true,1,setup)
		var allies := ["undeadfast","undeadleft","undeadright","undeadbottom"]
		var enemies := ["humanfast","humanleft","humanright","humanbottom"]
		check(e.undead_order == allies and e.human_order == enemies,"speed then row then column, seed independent")
		# Reverse positions, then wait and end turns: only WAIT changes this round.
		for team in ["undead","human"]:
			var old: Array = e.unit(team+"left").position.duplicate()
			e.unit(team+"left").position = e.unit(team+"bottom").position.duplicate()
			e.unit(team+"bottom").position = old
		e.execute({"actor":"undeadfast","kind":"WAIT"})
		check(e.undead_order[-1] == "undeadfast","wait still puts current unit last")
		e.execute({"kind":"END_ALL"})
		while e.phase == "human": e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
		check(e.round_number == 2 and e.undead_order == allies and e.human_order == enemies,"next round restores original order despite moved positions")
	print("Position turn order: ",failures," failures")
	quit(1 if failures else 0)
