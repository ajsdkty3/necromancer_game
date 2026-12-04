extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
var failures := 0
func check(ok: bool,label: String):
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _initialize(): call_deferred("run")
func fixture():
	var c = Campaign.new()
	var e = c.start_new(42)
	for u in e.units:
		if u.team == "human": u.position = [18+e.units.find(u)%4,8]
	e.unit("pale_knight").position = [4,5]
	e.unit("zombie_0").position = [5,4]
	e.unit("zombie_1").position = [6,5]
	e.unit("zombie_2").position = [3,3]
	var t: Dictionary = e.units.filter(func(u): return u.team == "human")[0]
	t.position = [5,5]
	return [c,e,t]
func run():
	var f = fixture()
	var c = f[0]
	var e = f[1]
	var t: Dictionary = f[2]
	check(c.roster.size() == 4,"four starting units")
	check(e.unit("pale_knight").hp == 15 and e.unit("pale_knight").ap == 6,"knight stats")
	for id in ["zombie_0","zombie_1","zombie_2"]:
		check(e.unit(id).hp == 10 and e.unit(id).ap == 6 and e.unit_definition(e.unit(id)).damage == 3,"zombie stats")
	var before: int = t.hp
	e.execute({"actor":"pale_knight","kind":"SLASH","target":t.id})
	check(t.hp == before-5 and e.unit("pale_knight").ap == 1,"slash cost and damage")
	check(e.unit("zombie_0").ap == 6,"independent resource")
	check(not e.validate({"actor":"pale_knight","kind":"SLASH","target":t.id}),"cannot overspend")
	e.execute({"actor":"pale_knight","kind":"MOVE","cell":[3,5]})
	check(e.unit("pale_knight").ap == 0,"attack then move")
	check(not e.validate({"actor":"pale_knight","kind":"MOVE","cell":[2,5]}),"zero AP movement blocked")
	e.execute({"actor":"zombie_2","kind":"MOVE","cell":[3,4]})
	check(e.unit("zombie_2").ap == 5 and e.unit("zombie_1").ap == 6,"zombie move only spends own AP")
	e.execute({"kind":"END_TURN"})
	while e.phase == "human" and e.winner == "":
		e.execute({"actor":e.human_order[e.human_index],"kind":"END_UNIT"})
	for id in ["pale_knight","zombie_0","zombie_1","zombie_2"]:
		check(e.unit(id).ap == 6,"all owned AP reset to six")
	f = fixture()
	e = f[1]
	t = f[2]
	t.hp = 20
	e.execute({"actor":"pale_knight","kind":"THRUST","target":t.id})
	check(t.hp == 10 and e.unit("pale_knight").ap == 1,"thrust double damage")
	f = fixture()
	e = f[1]
	t = f[2]
	e.unit("zombie_0").hp = 4
	var a := {"actor":"zombie_0","kind":"GNAW","target":t.id}
	check(e.validate(a),"gnaw advantage enabled by surround")
	e.execute(a)
	check(e.unit("zombie_0").hp == 7 and e.unit("zombie_0").ap == 1 and t.hp == t.max_hp-3,"gnaw heal and damage")
	f = fixture()
	e = f[1]
	t = f[2]
	e.unit("zombie_0").hp = 9
	t.hp = 1
	e.execute({"actor":"zombie_0","kind":"GNAW","target":t.id})
	check(e.unit("zombie_0").hp == 10,"overkill heal capped by actual HP and max")
	f = fixture()
	e = f[1]
	t = f[2]
	e.unit("pale_knight").position = [1,1]
	check(not e.validate({"actor":"zombie_0","kind":"GNAW","target":t.id}),"gnaw needs advantage")
	e.execute({"actor":"zombie_0","kind":"SCRATCH","target":t.id})
	check(t.hp == t.max_hp-3 and t.wounds == 0 and e.unit("zombie_0").ap == 1,"scratch no wound")
	# Binding inherits the original troop AP. Hollow AP is untouched.
	for kind in c.definitions:
		if kind.begins_with("bound_") and kind != "bound_zombie":
			check(c.definitions[kind].ap == c.definitions[kind.trim_prefix("bound_")].ap,"bound independent archetype AP")
		if kind.begins_with("hollow_"):
			check(c.definitions[kind].ap == c.definitions[kind.trim_prefix("hollow_")].ap,"hollow AP unchanged")
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	scene.selected = "zombie_0"
	scene.refresh()
	check(scene.detail.text.contains("AP 6/6") and not scene.status.text.contains("支配力"),"independent AP UI")
	check(scene.buttons[1].text.contains("抓挠") and scene.buttons[2].text.contains("啃咬"),"zombie action buttons")
	scene.queue_free()
	await process_frame
	print("Independent AP and starting army: ",failures," failures")
	quit(1 if failures else 0)
