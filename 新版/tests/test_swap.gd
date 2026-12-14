extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	var e = Rules.new(42,true,1,{"name":"换位测试","width":8,"height":8,"obstacles":[],"units":[
		{"id":"guard","type":"revenant","team":"undead","position":[3,3]},
		{"id":"friend","type":"hollow_zombie","autonomous":true,"team":"undead","position":[4,4]},
		{"id":"enemy","type":"dog","faction":"bandit","team":"human","position":[2,3]}]})
	var action := {"actor":"guard","kind":"SWAP","target":"friend"}
	assert(e.validate(action) and e.attack_range(e.unit("guard"),Vector2i(4,4),false,"SWAP"))
	assert(not e.validate({"actor":"guard","kind":"SWAP","target":"enemy"}))
	assert(not e.validate({"actor":"guard","kind":"SWAP","target":"guard"}))
	e.unit("guard").ap = 0
	assert(not e.validate(action))
	e.unit("guard").ap = 6
	e.unit("guard").protecting = true
	assert(not e.validate(action))
	e.unit("guard").protecting = false
	e.unit("guard").disarmed = true
	e.unit("friend").protecting = true
	var events: Array = e.execute(action)
	assert(e.unit("guard").position == [4,4] and e.unit("friend").position == [3,3])
	assert(e.unit("guard").ap == 5 and e.unit("friend").ap == 6)
	assert(not e.unit("friend").protecting and e.unit("friend").hp == 10)
	assert(events.any(func(event): return event.kind == "swap"))
	e.unit("friend").position = [0,0]
	assert(not e.validate(action))
	e.unit("friend").position = [3,3]
	e.die(e.unit("friend"))
	assert(not e.validate(action))
	assert(not e.validate({"actor":"guard","kind":"SWAP","target":"friend_corpse"}))
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.install_battle(e)
	scene.selected = "guard"
	scene.refresh()
	assert(scene.buttons.any(func(button): return button.tooltip_text.contains("换位") and button.tooltip_text.contains("1AP")))
	scene.queue_free()
	await process_frame
	print("Swap: diagonal allies, AP, states, invalid targets, atomic positions and UI passed")
	quit()
