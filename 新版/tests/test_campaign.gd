extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")

func _initialize(): call_deferred("run")

func win(c):
	for u in c.battle.units.duplicate():
		if u.alive and not u.corpse and u.team == "human": c.battle.die(u)
	assert(c.resolve(c.battle))

func payment(c) -> Array:
	return c.roster.filter(func(m): return m.type != "pale_lady").slice(0,3).map(func(m): return m.id)

func run():
	for seed_value in 12:
		var c = Campaign.new()
		assert(c.start_new(seed_value) == null and c.state == "choice" and c.roster.size() == 1)
		assert(c.choose_followers(seed_value%2))
		assert(not c.choose_followers(0))
		assert(c.roster.size() == (4 if seed_value%2 == 0 else 3))
		for stage in range(2,10):
			c.advance()
			assert(c.stage == stage)
			match stage:
				2,4,7,9:
					assert(c.state == "battle")
					var encounter: Dictionary = c.current_encounter().duplicate(true)
					for kind in encounter.enemies:
						assert(c.battle.units.filter(func(u): return u.team == "human" and u.type == kind).size() == int(encounter.enemies[kind]))
					var seed_before: int = c.battle.rng.seed
					assert(c.retry() != null and c.current_encounter() == encounter and c.battle.rng.seed == seed_before)
					var count: int = c.roster.size()
					var reward_count := 0
					for n in encounter.reward.values(): reward_count += int(n)
					if "soul_talisman" in c.relics: reward_count += 1
					win(c)
					assert(c.roster.size() == count+reward_count)
					assert(not c.resolve(c.battle))
					assert(c.confirm_rewards() and not c.confirm_rewards())
				3,6:
					assert(c.state == "choice" and c.battle == null)
					assert(c.choose_followers(seed_value%2))
				5:
					assert(c.state == "relic")
					if seed_value%2 == 0:
						assert(c.choose_followers(0) and c.relics.is_empty())
					else:
						var ids := payment(c)
						assert(c.sacrifice_for_relic(ids) and c.relics.size() == 1)
						assert(ids.all(func(id): return c.trait_member(id).is_empty()))
				8:
					assert(c.state == "shop")
					assert(not c.buy("executioner",["pale_lady","pale_lady","pale_lady"]))
					for kind in ["executioner","brute","headhunter"]:
						var ids := payment(c)
						if ids.size() == 3:
							assert(c.buy(kind,ids))
							assert(not c.buy(kind,payment(c)))
		assert(c.state == "complete" and c.completed == 9 and c.advance() == null)
		assert(c.relics.size() <= 3)

	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	scene.start_campaign()
	assert(scene.campaign.stage == 1 and scene.flow.buttons.has("choose_1"))
	await capture("route_start")
	scene.flow.buttons.choose_1.pressed.emit()
	assert(scene.campaign.roster.filter(func(m): return m.type == "hollow_ghoul").size() == 2)
	scene.flow.buttons.advance.pressed.emit()
	assert(scene.campaign.stage == 2 and scene.engine != null and not scene.flow.visible)
	win(scene.campaign)
	scene.show_rewards()
	scene.flow.buttons.confirm_rewards.pressed.emit()
	scene.flow.buttons.advance.pressed.emit()
	assert(scene.campaign.stage == 3 and scene.flow.buttons.has("choose_0"))
	scene.show_team()
	scene.flow.buttons.back.pressed.emit()
	assert(scene.flow.buttons.has("choose_0"))
	scene.flow.buttons.choose_0.pressed.emit()
	scene.campaign.stage = 8
	scene.campaign.state = "shop"
	scene.show_route_state()
	await capture("route_shop")
	scene.flow.buttons.buy_executioner.pressed.emit()
	assert(scene.flow.buttons.confirm_payment.disabled)
	var ids := payment(scene.campaign)
	for id in ids: scene.flow.buttons["pay_"+id].pressed.emit()
	assert(not scene.flow.buttons.confirm_payment.disabled)
	var before: int = scene.campaign.roster.size()
	scene.flow.buttons.confirm_payment.pressed.emit()
	assert(scene.campaign.roster.size() == before-2 and scene.flow.buttons.buy_executioner.disabled)
	scene.queue_free()
	await process_frame
	print("Route one: 12 complete runs, paired rewards, fixed retries, shop, relics and UI passed")
	quit()

func capture(name: String):
	if OS.get_environment("NECRO_CAPTURE") != "1" or DisplayServer.get_name() == "headless": return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/necro_"+name+".png")
