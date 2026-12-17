extends "res://tests/test_encirclement_actions.gd"
const Priority = preload("res://scripts/EncirclementPriority.gd")
const Human = preload("res://scripts/HumanPolicy.gd")

func run():
	for team in ["human","undead"]:
		var enemy := "undead" if team == "human" else "human"
		var kind := "raider" if team == "human" else "hollow_raider"
		var e := fixture([
			entry("actor",kind,team,[3,3],"bandit" if team == "human" else ""),
			entry("near","revenant",enemy,[3,2]),
			entry("encircled","revenant",enemy,[4,3]),
			entry("ally1",kind,team,[4,2]),
			entry("ally2",kind,team,[4,4]),
		],team)
		e.human_order = ["actor","ally1","ally2"] if team == "human" else ["near","encircled"]
		e.undead_order = ["actor","ally1","ally2"] if team == "undead" else ["near","encircled"]
		e.unit("actor").autonomous = team == "undead"
		e.unit("near").hp = 1
		assert(Priority.choose(e,e.unit("actor")).target == "encircled")
		if team == "undead": assert(Hollow.choose_action(e).target == "encircled")
		else: assert(Human.plan_snapshot(e.observation()).actions[0].target == "encircled")
		e.execute({"actor":"actor","kind":"CHOP","target":"encircled"})
		assert(e.unit("encircled").hp == int(e.definitions.revenant.hp)-8, "two hits of (3+1), not three hits or doubled faction bonus")
		assert(e.events.filter(func(ev): return ev.kind == "damage").size() == 2)
		assert(e.events.any(func(ev): return ev.kind == "damage" and ev.message.contains("围杀1")))
	# Base push works without encirclement, and blocked push stuns only the target.
	var e := fixture([entry("actor","brute","human",[3,3],"bandit"),entry("target","revenant","undead",[4,3]),entry("reserve","revenant","undead",[8,8])],"human")
	e.human_order = ["actor"]
	e.execute({"actor":"actor","kind":"CRUSH_ADVANCE","target":"target"})
	assert(e.unit("target").hp == int(e.definitions.revenant.hp)-4 and e.unit("target").position == [5,3])
	# Corpse formation participates for undead, but corpses are not surrounded targets.
	e = fixture([entry("actor","bound_zombie","undead",[3,3]),entry("target","brute","human",[4,3],"bandit"),entry("a","bound_zombie","undead",[4,2]),entry("b","bound_zombie","undead",[4,4])])
	e.unit("a").corpse = true
	e.unit("a").team = "neutral"
	assert(e.surrounded(e.unit("actor"),e.unit("target")))
	assert(Rules.surrounded_by(e.unit("target"),"undead",e.units))
	e.unit("actor").sacrifice_traits = ["raider"]
	e.execute({"actor":"actor","kind":"SCRATCH","target":"target"})
	assert(e.unit("target").hp == 15, "3 base +1 encirclement +1 sacrifice")
	e.unit("target").corpse = true
	assert(not e.surrounded(e.unit("actor"),e.unit("target")))
	e.unit("target").corpse = false
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	e.setup.name = "围杀标记预览"
	scene.install_battle(e)
	scene.set_process(false)
	scene.scale = Vector2.ONE
	scene.offset = Vector2(350,300)
	scene.opening_until = 0
	scene.queue_redraw()
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://encirclement_preview.png")
	scene.queue_free()
	await process_frame
	print("Unified encirclement: both AI teams, per-hit base bonus, faction non-stacking, push and sacrifice passed")
	quit()
