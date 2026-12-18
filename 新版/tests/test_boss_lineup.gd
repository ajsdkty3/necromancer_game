extends SceneTree
const Route = preload("res://scripts/RouteThree.gd")
const Rules = preload("res://scripts/Rules.gd")
func _initialize(): call_deferred("run")
func run():
	var c = Route.new()
	var boss_positions := {}
	for seed_value in 30:
		var deployment: Array = c.scattered_bandit_deployment(Route.BOSS_ENEMIES,15,seed_value)
		assert(deployment == c.scattered_bandit_deployment(Route.BOSS_ENEMIES,15,seed_value))
		var boss: Dictionary = deployment.filter(func(u): return u.type == "gor")[0]
		assert(boss.position in [[13,0],[14,14]])
		boss_positions[str(boss.position)] = true
	assert(boss_positions.size() == 2)
	for seed_value in 10:
		c.start_new(seed_value)
		for location in c.locations[12]: assert(location.encounters[0].enemies == Route.BOSS_ENEMIES)
	for level in [7,8]:
		var path := "res://data/level_%02d.json" % level
		var setup: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var allies: Array = setup.units.filter(func(u): return u.team == "undead").duplicate(true)
		if "--rewrite-configs" in OS.get_cmdline_user_args():
			setup.units = allies.duplicate(true)
			var enemies: Array = c.scattered_bandit_deployment(Route.BOSS_ENEMIES,int(setup.height),int(setup.seed))
			for enemy in enemies:
				enemy.hp = int(c.definitions[enemy.type].hp)
				enemy.max_hp = enemy.hp
			setup.units.append_array(enemies)
			setup.name = "戈尔围猎 · 原通关阵容%s · 六伏击者" % ("一" if level == 7 else "二")
			var file = FileAccess.open(path,FileAccess.WRITE)
			file.store_string(JSON.stringify(setup,"  ")+"\n")
			file.close()
		var loaded: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert(loaded.units.filter(func(u): return u.team == "undead") == allies)
		var e = Rules.new(-1,true,level)
		var counts := {}
		var cells := {}
		for u in e.units:
			assert(not cells.has(u.position) and e.inside(Rules.cell(u.position)))
			cells[u.position] = true
			if u.team == "human": counts[u.type] = int(counts.get(u.type,0))+1
		assert(counts == Route.BOSS_ENEMIES)
		var center := floori(float(e.height)/2.0)
		assert(Rules.cell(e.unit("gor_0").position) in [Vector2i(13,0),Vector2i(14,e.height-1)])
		assert(Rules.cell(e.unit("brute_0").position) == Vector2i(14,center-1))
		assert(Rules.cell(e.unit("executioner_0").position) == Vector2i(14,center+1))
		for u in e.units:
			if u.type in ["ambusher","headhunter"] and u.team == "human": assert(int(u.position[0]) == 15)
		var actual_enemies: Array = e.units.filter(func(u): return u.team == "human")
		var generated: Array = c.scattered_bandit_deployment(Route.BOSS_ENEMIES,e.height,int(loaded.seed))
		for u in actual_enemies:
			var same: Array = generated.filter(func(v): return v.id == u.id)
			assert(Rules.cell(u.position) == Rules.cell(same[0].position))
		assert(e.resurrection_remaining == 1)
	print("PASS fixed route-three boss roster and both test battles; allied configuration unchanged")
	quit()
