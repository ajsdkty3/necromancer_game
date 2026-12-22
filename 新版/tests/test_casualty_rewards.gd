extends SceneTree
const Route = preload("res://scripts/RouteTwo.gd")
const Game = preload("res://scripts/Battle.gd")
func _initialize(): call_deferred("run")
func run():
	var c = Route.new()
	c.start_new(731)
	c.choose_followers(0)
	assert(c.pending_acquisitions.values().reduce(func(a,b): return a+b,0) == 3)
	c.advance()
	c.choose_followers(0)
	c.grant_followers({"rotfly":1,"flydemon":1})
	for member in c.roster:
		if member.type != "pale_lady": assert(c.corpse_return_value(member.id) == int(c.definitions[member.type].tier))
	c.advance()
	var e = c.battle
	var losses := 0
	for u in e.units.duplicate():
		if u.team == "undead" and u.type != "pale_lady":
			losses += int(e.definitions[u.type].tier)
			e.die(u)
	var enemy_reward := 0
	for u in e.units.duplicate():
		if u.team == "human" and not u.corpse:
			enemy_reward += int(e.definitions[u.type].tier)
			e.die(u)
	assert(e.winner == "undead")
	assert(e.earned_corpse_remains() == losses+enemy_reward)
	# Destroying generated corpses does not count the same death twice.
	for u in e.units.duplicate():
		if u.corpse and u.alive: e.die(u)
	assert(e.earned_corpse_remains() == losses+enemy_reward)
	var before: int = c.corpse_remains
	assert(c.resolve(e) and c.corpse_remains == before+losses+enemy_reward)
	assert(not c.resolve(e))
	var game = Game.new()
	root.add_child(game)
	game.set_process(false)
	game.campaign = c
	game.campaign_mode = true
	game.engine = e
	game.show_acquisition_notice()
	assert(is_instance_valid(game.acquisition_dialog) and c.pending_acquisitions.is_empty())
	game.acquisition_dialog.confirmed.emit()
	await process_frame
	game.show_victory_overlay()
	await process_frame
	var labels := texts(game.victory_overlay)
	assert("阵亡强盗" in labels and "己方阵亡" in labels)
	assert("尸体残骸总计：%d" % (losses+enemy_reward) in labels)
	assert(labels.any(func(t): return "×" in t))
	assert(labels.any(func(t): return t.begins_with("残骸：")))
	print("PASS rewards: servant tier refunds, allied/enemy deaths, no corpse double count, once-only payment, acquisition portraits, casualty totals")
	game.queue_free()
	await process_frame
	quit()
func texts(node: Node) -> Array:
	var result := []
	if node is Label: result.append(node.text)
	for child in node.get_children(): result.append_array(texts(child))
	return result
