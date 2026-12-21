extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
const StartingBattle = preload("res://tests/fixtures/StartingBattle.gd")
const Planner = preload("res://scripts/TacticalPlanner.gd")

func _initialize(): call_deferred("run")

func run():
	var c := Campaign.new()
	c.start_new(42)
	assert(c.resurrection_limit == 0)
	c.choose_followers(0)
	c.grant_followers({"zombie":6})
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.campaign = c
	scene.campaign_mode = true
	scene.show_team()
	assert(scene.flow.buttons.has("sacrifice_entry") and not scene.flow.buttons.has("resurrection_upgrade"))
	scene.flow.buttons.sacrifice_entry.pressed.emit()
	assert(scene.flow.buttons.has("attribute_entry") and scene.flow.buttons.has("summon_elite"))
	scene.flow.buttons.resurrection_upgrade.pressed.emit()
	assert(scene.flow.buttons.confirm_payment.disabled)
	var ids: Array = c.roster.filter(func(m): return Campaign.formation_row(m) == 0).map(func(m): return m.id)
	assert(not c.upgrade_resurrection([ids[0],ids[0],ids[1]]))
	assert(not c.upgrade_resurrection(["pale_lady",ids[0],ids[1]]))
	assert(c.resurrection_upgrade_cost() == 1)
	assert(not c.can_upgrade_resurrection(["pale_lady"]))
	assert(not c.can_upgrade_resurrection([]))
	scene.flow.buttons["pay_"+ids[0]].pressed.emit()
	assert(not scene.flow.buttons.confirm_payment.disabled)
	assert(scene.flow.buttons.confirm_payment.text.contains("1"))
	scene.flow.buttons.confirm_payment.pressed.emit()
	assert(c.resurrection_limit == 1 and c.roster.size() == 9)
	assert(c.resurrection_upgrade_cost() == 2)
	assert(not c.upgrade_resurrection([ids[1]]))
	assert(not c.upgrade_resurrection([ids[1],ids[1]]))
	assert(not c.upgrade_resurrection(ids.slice(1,4)))
	scene.flow.buttons.resurrection_upgrade.pressed.emit()
	scene.flow.buttons["pay_"+ids[1]].pressed.emit()
	assert(scene.flow.buttons.confirm_payment.disabled)
	scene.flow.buttons["pay_"+ids[2]].pressed.emit()
	assert(scene.flow.buttons["pay_"+ids[3]].disabled)
	scene.flow.buttons.confirm_payment.pressed.emit()
	assert(c.resurrection_upgrade_cost() == 3)
	assert(c.resurrection_limit == 2 and c.roster.size() == 7)
	var e = StartingBattle.next_battle(c)
	assert(e.resurrection_remaining == 2 and not c.upgrade_resurrection(ids.slice(6)))
	scene.set_process(false)
	scene.install_battle(e)
	var actor: Dictionary = e.unit("pale_lady")
	actor.ap = 0
	for i in 2: e.die(e.unit(e.human_order[i]))
	var cast := {"kind":"RESURRECT","target":e.human_order[0]}
	assert(not e.validate(cast))
	for i in 2:
		if i == 1:
			e.execute({"kind":"END_UNDEAD","actor":actor.id})
		cast.target = e.human_order[i] + "_corpse"
		var corpse: Dictionary = e.unit(cast.target)
		var position: Array = corpse.position.duplicate()
		assert(e.validate(cast))
		if i == 0:
			e.phase = "human"
			assert(not e.validate(cast))
			e.phase = "undead"
			scene.selected = ""
			scene.refresh()
			assert(not scene.resurrection_button.disabled)
			scene.resurrection_button.pressed.emit()
			assert(scene.mode == "RESURRECT")
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			click.position = scene.to_global(scene.project_grid(Vector2(position[0],position[1])+Vector2(0.5,0.5)))
			scene._unhandled_input(click)
			while scene.busy: await process_frame
		else:
			e.execute(cast)
		var zombie: Dictionary = e.occupant(Vector2i(position[0],position[1]))
		assert(zombie.type == "hollow_zombie" and zombie.temporary and zombie.autonomous)
		assert(not corpse.alive and zombie.id in e.undead_order)
		assert(actor.ap == 0)
		if i == 0: assert(e.active_undead() == "pale_lady")
		else: assert(e.active_hollow() != "" and actor.alive)
		assert(not e.validate(cast))
	scene.install_battle(e)
	assert(scene.resurrection_button.disabled)
	assert(e.resurrection_remaining == 0)
	assert(Planner.restore(e.observation()).resurrection_remaining == 0)
	e.begin_phase("undead")
	assert(e.resurrection_remaining == 0)
	var retry = c.retry()
	assert(retry.resurrection_remaining == 2 and c.roster.size() == 7)
	retry.die(retry.unit("pale_lady"))
	assert(retry.units.any(func(u): return u.team == "undead" and u.alive and not u.corpse))
	assert(retry.winner == "human" and retry.resurrection_targets().is_empty())
	assert(c.resolve(retry) and c.state == "defeated" and c.retry() == null)
	c.start_new(43)
	assert(c.resurrection_limit == 0)
	scene.queue_free()
	await process_frame
	print("Resurrection spell: sacrifices, stacked charges, same-turn casts, temporary zombies and retry passed")
	quit()
