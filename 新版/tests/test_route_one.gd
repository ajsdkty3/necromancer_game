extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")
func _initialize(): call_deferred("run")

func fixture():
	var e = Rules.new(42,true,101)
	e.unit("pale_knight").position = [5,5]
	e.unit("scavenger_0").position = [6,5]
	e.unit("scavenger_1").position = [12,8]
	e.unit("vagrant").position = [8,5]
	return e

func run():
	var e = Rules.new(42,true,101)
	assert(e.width == 24 and e.units.size() == 6)
	assert(e.unit("pale_knight").hp == 30 and e.domination == 30)
	assert(e.human_order.size() == 5 and e.unit(e.human_order[3]).type == "vagrant" and e.unit(e.human_order[4]).type == "vagrant")
	assert(e.special_targets("pale_knight").is_empty())
	assert(e.unit("scavenger_0").position[0] - e.unit("pale_knight").position[0] == 10)
	e = fixture()
	assert(e.validate({"actor":"pale_knight","kind":"SLASH","target":"scavenger_0"}))
	e.execute({"actor":"pale_knight","kind":"SLASH","target":"scavenger_0"})
	assert(e.domination == 25 and e.unit("scavenger_0").hp == 5)
	e = fixture()
	e.phase = "human"
	e.human_order = ["scavenger_0","scavenger_1","vagrant"]
	e.execute({"actor":"scavenger_0","kind":"CARVE","target":"pale_knight"})
	assert(e.unit("pale_knight").hp == 28 and e.unit("pale_knight").wounds == 1)
	assert(e.unit("scavenger_0").ap == 3)
	e.human_index = 2
	e.unit("scavenger_0").position = [6,6]
	for i in 2:
		e.unit("vagrant").ap = 4
		e.execute({"actor":"vagrant","kind":"STONE","target":"pale_knight"})
	assert(e.unit("pale_knight").bruises == 1 and e.unit("vagrant").ap == 0)
	e.execute({"actor":"vagrant","kind":"END_UNIT"})
	assert(e.phase == "undead" and e.unit("pale_knight").bruise_active == 1)
	e.unit("scavenger_0").position = [6,5]
	e.execute({"actor":"pale_knight","kind":"SLASH","target":"scavenger_0"})
	assert(e.unit("scavenger_0").hp == 6,"repeated bruises only reduce base damage by one")
	var prior := int(e.unit("pale_knight").hp)
	e.execute({"kind":"END_TURN"})
	assert(e.unit("pale_knight").hp == prior-1 and e.unit("pale_knight").wounds == 0)
	assert(e.unit("pale_knight").bruises == 0)
	# 创伤不转移，不应用强盗基础伤害或特性。
	e = fixture()
	e.unit("scavenger_0").wounds = 3
	e.unit("scavenger_1").position = [6,6]
	e.unit("scavenger_1").protecting = true
	e.phase = "human"
	e.finish_unit(e.unit("scavenger_0"))
	assert(e.unit("scavenger_0").hp == 7 and e.unit("scavenger_0").wounds == 1)
	assert(e.unit("scavenger_1").hp == 10)
	# 挫伤可使基础伤害归零，仍按独立状态规则处理。
	e = fixture()
	e.definitions.pale_knight.damage = 1
	e.unit("pale_knight").bruises = 1
	e.execute({"actor":"pale_knight","kind":"SLASH","target":"scavenger_0"})
	assert(e.unit("scavenger_0").hp == 10)
	# 突刺需要包围，消耗5支配力，造成双倍基础伤害。
	e = fixture()
	var thrust := {"actor":"pale_knight","kind":"THRUST","target":"scavenger_0"}
	assert(not e.validate(thrust))
	for position in [[6,4],[7,5]]:
		var ally: Dictionary = e.unit("pale_knight").duplicate(true)
		ally.id = str(position)
		ally.position = position
		e.units.append(ally)
	e.unit("pale_knight").hp = 10
	e.unit("scavenger_0").hp = 15
	assert(e.validate(thrust))
	e.execute(thrust)
	assert(e.unit("scavenger_0").hp == 5 and e.domination == 25)
	assert(e.unit("pale_knight").hp == 10)
	e.unit("pale_knight").bruises = 1
	e.unit("scavenger_0").hp = 15
	e.execute(thrust)
	assert(e.unit("scavenger_0").hp == 7 and e.domination == 20)
	# 飞石同样在斜线上被障碍挡住。
	e = fixture()
	e.phase = "human"
	e.human_order = ["vagrant","scavenger_0","scavenger_1"]
	e.unit("vagrant").position = [8,8]
	e.obstacles = [[7,7]]
	e.execute({"actor":"vagrant","kind":"STONE","target":"pale_knight"})
	assert(e.unit("pale_knight").hp == 30 and e.unit("pale_knight").bruises == 0)
	# 新敌人的完整回合可推进且动作合法。
	e = Rules.new(42,true,101)
	for turn in 4:
		if e.winner != "": break
		e.execute({"kind":"END_TURN"})
		var count := 0
		while e.phase == "human" and e.winner == "" and count < 35:
			var id: String = e.human_order[e.human_index]
			var action: Dictionary = Policy.choose_action(e.observation(),e.actions(id))
			assert(e.validate(action))
			e.execute(action)
			count += 1
		assert(count < 35)
	assert(e.unit("pale_knight").hp < 30)
	var scene = load("res://Battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	assert(scene.route_buttons.size() == 10)
	assert(not scene.route_buttons[0].disabled)
	assert(not scene.route_buttons[1].disabled)
	assert(not scene.route_buttons[2].disabled)
	assert(not scene.route_buttons[3].disabled)
	for button in scene.route_buttons: assert(not button.disabled)
	scene.route_buttons[0].pressed.emit()
	assert(scene.level == 101 and scene.engine.units.size() >= 6)
	scene.campaign_mode = false
	scene.install_battle(Rules.new(42,true,101))
	scene.selected = "pale_knight"
	scene.refresh()
	assert(scene.buttons.size() == 4 and scene.buttons[2].disabled)
	assert(scene.buttons[1].text.contains("挥斩 · 5支配力"))
	assert(scene.buttons[2].text.contains("突刺 · 5支配力"))
	scene.selected = "scavenger_0"
	scene.refresh()
	assert(scene.buttons.size() == 3,"no advantage button for scavenger")
	await process_frame
	scene.queue_free()
	await process_frame
	print("Route one: roster, statuses, slash, thrust, AI, route menu and unavailable slots passed")
	quit()
