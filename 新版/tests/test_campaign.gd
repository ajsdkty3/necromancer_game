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
		for stage in range(2,12):
			c.advance()
			assert(c.stage == stage)
			match stage:
				4,6,8,10,11:
					assert(c.state == "battle")
					var encounter: Dictionary = c.current_encounter().duplicate(true)
					for kind in encounter.enemies:
						assert(c.battle.units.filter(func(u): return u.team == "human" and u.type == kind).size() == int(encounter.enemies[kind]))
					var seed_before: int = c.battle.rng.seed
					assert(c.retry() != null and c.current_encounter() == encounter and c.battle.rng.seed == seed_before)
					if stage == 11:
						for kind in ["headhunter","brute","executioner","dog"]:
							assert(int(encounter.enemies[kind]) == (4 if kind == "dog" else 3))
					var count: int = c.roster.size()
					win(c)
					assert(c.roster.size() == count)
					assert(not c.resolve(c.battle))
					assert(c.confirm_rewards() and not c.confirm_rewards())
				2,3,7:
					assert(c.state == "choice" and c.battle == null)
					assert(c.choose_followers(seed_value%3 if stage == 2 else seed_value%2))
				5:
					assert(c.state == "relic")
					if seed_value%2 == 0:
						assert(c.choose_followers(0) and c.relics.is_empty())
					else:
						var ids := payment(c)
						assert(c.sacrifice_for_relic(ids) and c.relics.size() == 1)
						assert(ids.all(func(id): return c.trait_member(id).is_empty()))
				9:
					assert(c.state == "shop")
					for kind in ["executioner","brute","headhunter"]:
						var price: int = c.shop_price(kind)
						c.corpse_remains = price-1
						assert(not c.buy(kind))
						c.corpse_remains = price
						assert(c.buy(kind) and c.corpse_remains == 0)
						assert(not c.buy(kind))
		assert(c.state == "complete" and c.completed == 11 and c.advance() == null)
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
	assert(scene.campaign.stage == 2 and scene.campaign.battle == null and scene.flow.visible)
	var count_before: int = scene.campaign.roster.size()
	scene.flow.buttons.choose_1.pressed.emit()
	assert(scene.campaign.roster.size() == count_before+2)
	assert(scene.campaign.roster[-1].type == "hollow_vagrant")
	scene.flow.buttons.advance.pressed.emit()
	assert(scene.campaign.stage == 3 and scene.flow.buttons.has("choose_0"))
	scene.show_team()
	scene.flow.buttons.back.pressed.emit()
	assert(scene.flow.buttons.has("choose_0"))
	scene.flow.buttons.choose_0.pressed.emit()
	scene.campaign.stage = 9
	scene.campaign.state = "shop"
	scene.show_route_state()
	await capture("route_shop")
	assert(scene.flow.buttons.buy_executioner.disabled)
	scene.campaign.corpse_remains = scene.campaign.shop_price("executioner")
	scene.show_route_state()
	var before: int = scene.campaign.roster.size()
	scene.flow.buttons.buy_executioner.pressed.emit()
	assert(scene.campaign.roster.size() == before+1 and scene.flow.buttons.buy_executioner.disabled)
	scene.queue_free()
	await process_frame
	print("Route one: 12 complete runs, corpse-only rewards, fixed retries, shop, relics and UI passed")
	quit()

func capture(name: String):
	if OS.get_environment("NECRO_CAPTURE") != "1" or DisplayServer.get_name() == "headless": return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("TEMP")+"/necro_"+name+".png")
