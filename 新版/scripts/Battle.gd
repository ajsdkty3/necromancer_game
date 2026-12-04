extends Node2D
const Campaign = preload("res://scripts/Campaign.gd")
const JourneyScreen = preload("res://scripts/JourneyScreen.gd")
const Rules = preload("res://scripts/Rules.gd")
const HollowPolicy = preload("res://scripts/HollowPolicy.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")
const WORLD_SCALE := 1.5
const SIZE := 52.0 * WORLD_SCALE
const BLUE := Color(0.22, 0.68, 1.0)
const RED := Color(1.0, 0.25, 0.31)
var engine
var campaign
var campaign_mode := false
var flow
var flow_layer: CanvasLayer
var level := 1
var route_window: AcceptDialog
var route_buttons: Array = []
var shown: Dictionary
var selected := ""
var mode := ""
var legal: Array = []
var reachable: Dictionary = {}
var hover := Vector2i(-1,-1)
var offset := Vector2(350,185)
var busy := false
var dragging := false
var actor_effect := ""
var hit_effect := ""
var protected_effect := ""
var attack_cells: Array = []
var motion_id := ""
var motion_from := Vector2.ZERO
var motion_to := Vector2.ZERO
var progress := 0.0
var hud: CanvasLayer
var log_box: RichTextLabel
var detail: Label
var status: Label
var action_box: VBoxContainer
var end_button: Button
var restart_button: Button
var result_label: Label
var hint: Label
var warning: ConfirmationDialog
var warning_check: CheckBox
var pending_action: Dictionary = {}
var skip_warning := false
var logs: Array = []
var elapsed := 0.0
var buttons: Array = []
var ai_plan_serial := -1
var trait_glows: Dictionary = {}

func _ready():
	create_ui()
	flow_layer = CanvasLayer.new()
	flow_layer.layer = 20
	add_child(flow_layer)
	flow = JourneyScreen.new()
	flow_layer.add_child(flow)
	flow.hide()
	restart()
	show_main_menu()

func panel(rect: Rect2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = rect.position
	p.size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055,0.085,0.11,0.97)
	style.border_color = Color(0.2,0.31,0.37)
	style.set_border_width_all(1)
	style.set_content_margin_all(12)
	style.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", style)
	hud.add_child(p)
	return p

func create_ui():
	hud = CanvasLayer.new()
	add_child(hud)
	var log_panel := panel(Rect2(12,12,310,355))
	log_box = RichTextLabel.new()
	log_box.scroll_following = true
	log_box.add_theme_font_size_override("normal_font_size", 16)
	log_panel.add_child(log_box)
	var info_panel := panel(Rect2(12,390,310,490))
	var col := VBoxContainer.new()
	info_panel.add_child(col)
	detail = Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 17)
	col.add_child(detail)
	action_box = VBoxContainer.new()
	col.add_child(action_box)
	var stat_panel := panel(Rect2(1158,12,270,160))
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stat_panel.add_child(status)
	restart_button = Button.new()
	restart_button.text = "第一关 · 荒野遭遇　▾"
	restart_button.position = Vector2(560,18)
	restart_button.size = Vector2(330,42)
	hud.add_child(restart_button)
	var menu := PopupMenu.new()
	menu.add_item("继续战斗", 0)
	menu.add_item("队伍管理", 10)
	menu.add_item("重新开始本关", 11)
	menu.add_item("返回主菜单", 12)
	menu.id_pressed.connect(func(id):
		if id == 10: show_team()
		elif id == 11: retry_current()
		elif id == 12: show_main_menu())
	restart_button.add_child(menu)
	restart_button.pressed.connect(func():
		menu.position = Vector2i(restart_button.global_position + Vector2(0,45))
		menu.popup())
	end_button = Button.new()
	end_button.text = "结束亡灵回合"
	end_button.position = Vector2(1180,818)
	end_button.size = Vector2(248,62)
	end_button.pressed.connect(func(): request_action({"kind":"END_TURN"}))
	hud.add_child(end_button)
	result_label = Label.new()
	result_label.position = Vector2(530,95)
	result_label.size = Vector2(430,65)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.add_theme_font_size_override("font_size",30)
	hud.add_child(result_label)
	hint = Label.new()
	hint.position = Vector2(350,760)
	hint.text = "左键选中／再次点击取消 · 右键移动 · 1/2/3 选择动作 · Esc取消\nWASD／中键拖动平移　蓝框：可达　红色：架镰　白框：护卫\n平地每格1点 · 尸体占格 · 包围需上下左右至少三名友军"
	hint.add_theme_font_size_override("font_size",16)
	hud.add_child(hint)
	warning = ConfirmationDialog.new()
	warning.title = "友军伤害警告"
	warning.dialog_text = "横扫将击中友军，确定执行？"
	warning.ok_button_text = "仍然攻击"
	warning.cancel_button_text = "取消"
	warning.min_size = Vector2i(440,180)
	warning_check = CheckBox.new()
	warning_check.text = "本次运行不再提示"
	warning.add_child(warning_check)
	warning_check.position = Vector2(18,75)
	warning.confirmed.connect(func():
		skip_warning = warning_check.button_pressed
		var a := pending_action.duplicate(true)
		pending_action.clear()
		run_action(a))
	warning.canceled.connect(func(): pending_action.clear())
	hud.add_child(warning)
	route_window = AcceptDialog.new()
	route_window.title = "路线一 · 10关总集"
	route_window.min_size = Vector2i(720,330)
	route_window.ok_button_text = "返回战场"
	hud.add_child(route_window)
	var route_layout := VBoxContainer.new()
	route_window.add_child(route_layout)
	var route_info := Label.new()
	route_info.text = "路线一：按节点区间随机抽取遭遇"
	route_layout.add_child(route_info)
	var grid := GridContainer.new()
	grid.columns = 5
	route_layout.add_child(grid)
	var routes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/routes.json"))
	for stage in routes[0].stages:
		var button := Button.new()
		button.text = "第%d关\n%s" % [stage.number,stage.title]
		button.custom_minimum_size = Vector2(132,70)
		button.disabled = stage.level == null
		if stage.level != null:
			var destination := int(stage.level)
			button.pressed.connect(func():
				route_window.hide()
				campaign = Campaign.new()
				campaign.start_new()
				campaign.stage = destination-100
				campaign.state = "camp"
				campaign_mode = true
				level = destination
				install_battle(campaign.launch()))
		grid.add_child(button)
		route_buttons.append(button)

func restart():
	if busy: return
	if flow != null: flow.hide()
	engine = Rules.new(-1,true,level)
	install_battle(engine)

func install_battle(next_engine):
	engine = next_engine
	Policy.cached_steps.clear()
	if flow != null: flow.hide()
	restart_button.text = engine.setup.name + "　菜单 ▾"
	shown = engine.observation()
	selected = ""
	mode = ""
	offset = Vector2(350,185)
	logs = [engine.setup.name, "亡灵先手：%d/%d支配力，每回合恢复%d。" % [engine.domination,engine.cap,engine.regen], "敌方顺序：" + " → ".join(engine.human_order.map(func(id): return Rules.log_unit(engine.unit(id)))), "架镰响应进入／区内移动／离开，移动先扣本步费用。"]
	refresh()

func selected_unit() -> Dictionary:
	return engine.unit(selected)

func enemy_faction_name() -> String:
	var factions: Array = []
	for u in shown.units:
		if u.team != "human" or u.corpse: continue
		var title := "强盗" if u.get("faction", "") == "bandit" else "王国军"
		if not factions.has(title): factions.append(title)
	return "／".join(factions)

func update_trait_glows():
	trait_glows.clear()
	var snapshot = Rules.new(0,false)
	snapshot.units = shown.units
	snapshot.definitions = shown.definitions
	snapshot.obstacles = shown.obstacles
	for u in shown.units:
		if not u.alive or u.corpse: continue
		if Rules.unity_bonus(u,shown.units) > 0:
			trait_glows[u.id] = Color(0.2,1.0,0.35)
		elif u.get("faction", "") == "bandit":
			for target in shown.units:
				if not target.alive or target.corpse or target.team == u.team: continue
				if not snapshot.surrounded(u,target) or not snapshot.attack_range(u,Rules.cell(target.position)): continue
				if int(shown.definitions[u.type].get("ranged_range",0)) > 0 and not snapshot.clear_shot(u,target): continue
				trait_glows[u.id] = Color(1.0,0.12,0.18)
				break

func refresh():
	update_trait_glows()
	legal = engine.actions(selected) if selected != "" else []
	reachable = engine.paths(selected) if selected != "" and not selected_unit().get("autonomous",false) else {}
	if selected != "" and not selected_unit().alive:
		selected = ""
		mode = ""
	status.text = "第%d回合 · %s\n支配力 %d/%d　每回合+%d\n速度高者先行动（同速顺序开局固定）\n%s" % [shown.round, "亡灵" if shown.phase == "undead" else enemy_faction_name(), shown.domination, shown.cap, shown.regen, "残魂自动行动" if engine.active_hollow() != "" else ("动画播放中" if busy else "选择单位查看详情")]
	if campaign_mode and campaign != null: status.text += "\n灵魂 %d" % campaign.souls
	end_button.disabled = busy or not engine.player_turn() or engine.winner != ""
	restart_button.disabled = busy
	result_label.text = "" if busy or engine.winner == "" else ("胜利！敌方已被击败" if engine.winner == "undead" else "战败 · 在菜单中重新开始")
	log_box.text = "战斗记录\n" + "\n".join(logs.slice(maxi(0,logs.size()-160)))
	for child in action_box.get_children():
		action_box.remove_child(child)
		child.queue_free()
	buttons.clear()
	var u := selected_unit()
	if u.is_empty():
		detail.text = "选择一个单位查看属性与动作\n\n包围：目标十字相邻至少三名友军。"
	else:
		detail.text = "%s\nHP %d / %d\n" % [u.name,u.hp,u.max_hp]
		if u.corpse:
			detail.text += "尸体 · 占据格子\n可以被攻击和摧毁\n不受状态和护卫影响"
		else:
			var d: Dictionary = engine.definitions[u.type]
			detail.text += "%s · 基础伤害%d\n" % [d.role,d.damage]
			detail.text += ("共享支配力 %d/%d\n尸阵：尸体计入包围敌人的友方占位" % [engine.domination,engine.cap]) if u.team == "undead" else ("AP %d/%d · 速度%d\n众志成城：每名正交邻格王国军友军使伤害+1（当前+%d）" % [u.ap,u.max_ap,u.speed,engine.bonus(u)])
			if u.get("autonomous",false):
				detail.text = "%s\nHP %d/%d · 基础伤害%d\n残魂 · 自动行动\n独立AP %d/%d（每回合恢复）\n尸阵：尸体计入包围敌人的友方占位" % [u.name,u.hp,u.max_hp,d.damage,u.ap,u.max_ap]
			if u.get("faction", "") == "bandit":
				detail.text = "%s\nHP %d/%d · AP %d/%d\n强盗 · 速度%d · 基础伤害%d\n恃众凌弱：攻击被包围目标，基础伤害+1，再计算倍率与次数。" % [u.name,u.hp,u.max_hp,u.ap,u.max_ap,u.speed,d.damage]
			if u.type == "pale_knight": detail.text += "\n主角已死去的妻子"
			if int(u.get("wounds",0)) > 0: detail.text += "\n创伤%d层：回合结束受伤后减半" % u.wounds
			if int(u.get("bruises",0)) > 0: detail.text += "\n挫伤（不可叠加）：基础伤害降至%d" % maxi(0,int(d.damage)-1)
			for pair in [["braced","架镰中"],["protecting","护卫中"],["disarmed","缴械：无法攻击"],["stunned","眩晕：无法行动"]]:
				if u[pair[0]]: detail.text += "\n" + pair[1]
			add_action("移动 · 每格1点", "MOVE", not reachable.is_empty(), "没有可达空格／无法行动")
			var normal_text: String = "%s · %d%s\n" % [d.normal_name,d.normal_cost,"支配力" if engine.uses_domination(u) else "AP"]
			match d.normal:
				"SWEEP": normal_text = "横扫 · 20支配力\n周围8格各10伤害，含友伤"
				"BRACE": normal_text = "架镰 · 10点\n先击八邻格敌人：1基础伤害\n点自身可空放；移动触发%d基础伤害\n移动解除" % d.damage
				"SLASH": normal_text += "十字一格单体 · 基础伤害×1"
				"LACERATE", "BITE": normal_text += "十字一格 · 基础伤害×1＋1创伤"
				"CRUSH_ADVANCE": normal_text += "十字一格 · 基础伤害×1，击退后跟进\n击退受阻：仅目标眩晕，不跟进"
				"SLAUGHTER": normal_text += "选择十字方向：前方及其两侧3格\n各基础伤害×1＋1创伤，含友伤"
				"CARVE": normal_text = "割肉 · %d%s\n十字一格单体 · %d基础伤害＋1创伤" % [d.normal_cost,"支配力" if engine.uses_domination(u) else "AP",d.damage]
				"STONE": normal_text = "飞石 · %d%s\n八向直线3格 · %d基础伤害＋挫伤（不可叠加）\n单位与障碍阻挡，含友伤" % [d.normal_cost,"支配力" if engine.uses_domination(u) else "AP",d.damage]
				"CHOP": normal_text = "双劈 · %d%s\n十字一格 · 连续2次%d基础伤害" % [d.normal_cost,"支配力" if engine.uses_domination(u) else "AP",d.damage]
				"HAMSTRING": normal_text = "断筋 · %d%s\n八方向直线5格 · %d基础伤害＋1创伤\n障碍阻挡；命中首个单位，含友伤" % [d.normal_cost,"支配力" if engine.uses_domination(u) else "AP",d.damage]
				"SHOOT": normal_text = "速射 · %d%s\n八方向直线5格 · %d基础伤害\n障碍阻挡；命中首个单位，含友伤" % [d.normal_cost,"支配力" if engine.uses_domination(u) else "AP",d.damage]
				_: normal_text = "护卫 · 5AP\n承受八邻格友军伤害\n移动解除"
			add_action(normal_text, d.normal, has_kind(d.normal), "资源不足／无目标／当前状态不可用")
			var special_text: String = "%s · %d点\n" % [d.special_name,d.special_cost]
			match d.special:
				"THRUST": special_text = "%s · %d支配力\n十字一格单体 · 基础伤害×2" % [d.special_name,d.special_cost]
				"CLEAVE": special_text += "十字一格 · 20伤害"
				"DISARM": special_text += "十字一格 · %d伤害＋缴械" % d.damage
				"BASH": special_text += "十字一格 · 1伤害＋眩晕"
				"FRENZY": special_text += "十字一格 · 连续3次基础伤害"
				"SMASH": special_text += "十字一格 · 基础伤害×2"
				"BLOODLETTING": special_text += "十字一格 · 基础伤害×1＋3创伤"
				"EXECUTION": special_text += "十字一格 · 基础伤害×2＋目标创伤层数"
				"SNIPE": special_text += "八方向直线5格 · 基础伤害×1＋5创伤\n障碍阻挡；命中首个单位，含友伤"
				"WEAK_SHOT": special_text += "八方向直线5格 · 基础伤害×2\n障碍阻挡；命中首个单位，含友伤"
			if d.special != "": add_action("优势动作：" + special_text + "\n需三名友军包围目标", d.special, has_kind(d.special), "未满足包围／无目标／资源不足")
		add_action("取消", "", true, "")
	queue_redraw()

func has_kind(kind: String) -> bool:
	for a in legal:
		if a.kind == kind: return true
	return false

func add_action(label_text: String, kind: String, enabled: bool, reason: String):
	var button := Button.new()
	button.text = "[%d] %s" % [buttons.size()+1,label_text]
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(280,42)
	button.disabled = not enabled or busy or not engine.player_turn() or (kind != "" and (selected_unit().team != "undead" or selected_unit().get("autonomous",false)))
	button.tooltip_text = reason if button.disabled else label_text
	button.pressed.connect(func(): select_action(kind))
	action_box.add_child(button)
	buttons.append(button)

func select_action(kind: String):
	if busy or flow.visible or not engine.player_turn(): return
	if kind != "" and selected_unit().get("autonomous",false): return
	mode = kind
	if kind == "PROTECT": request_action({"actor":selected,"kind":kind})
	queue_redraw()

func request_action(a: Dictionary):
	if busy or flow.visible or route_window.visible or warning.visible or not engine.player_turn() or engine.winner != "": return
	if a.has("actor") and engine.unit(a.actor).get("autonomous",false): return
	if not engine.validate(a): return
	if a.has("target") and not skip_warning:
		var target: Dictionary = engine.unit(a.target)
		if a.kind in ["SHOOT","WEAK_SHOT","STONE","HAMSTRING","SNIPE"]:
			target = engine.shot_target(engine.unit(a.actor),Rules.cell(target.position))
		if not target.is_empty() and target.team == engine.unit(a.actor).team and not target.corpse:
			pending_action = a
			warning.dialog_text = "本次攻击将伤害友军，确定执行？"
			warning.popup_centered()
			return
	if a.kind == "SLAUGHTER" and not skip_warning:
		var actor: Dictionary = engine.unit(a.actor)
		for p in engine.slaughter_cells(actor,Rules.cell(a.cell)):
			var target: Dictionary = engine.occupant(p)
			if not target.is_empty() and target.team == actor.team and not target.corpse:
				pending_action = a
				warning.dialog_text = "本次攻击将伤害友军，确定执行？"
				warning.popup_centered()
				return
	if a.kind == "SWEEP" and not skip_warning:
		var actor: Dictionary = engine.unit(a.actor)
		for u in engine.units:
			if u.alive and not u.corpse and u.team == actor.team and u.id != actor.id and Rules.adjacent8(Rules.cell(actor.position), Rules.cell(u.position)):
				pending_action = a
				warning.popup_centered()
				return
	run_action(a)

func run_action(a: Dictionary):
	if busy: return
	busy = true
	mode = ""
	var before_phase: String = engine.phase
	var events: Array = engine.execute(a)
	refresh()
	for e in events:
		if not e.message.is_empty(): logs.append(e.message)
		actor_effect = ""
		hit_effect = ""
		protected_effect = ""
		motion_id = ""
		attack_cells.clear()
		if e.kind == "move":
			motion_id = e.actor
			motion_from = Vector2(Rules.cell(e.from))
			motion_to = Vector2(Rules.cell(e.to))
		elif e.kind == "attack":
			actor_effect = e.actor
			if e.has("impact_cell"): attack_cells.append(Rules.cell(e.impact_cell))
			for id in e.targets:
				for u in shown.units:
					if u.id == id: attack_cells.append(Rules.cell(u.position))
		elif e.kind == "damage": hit_effect = e.target
		elif e.kind == "protected": protected_effect = e.target
		shown = e.state
		refresh()
		var duration := 0.0
		if e.kind == "move": duration = 0.16
		elif e.kind in ["attack", "damage", "protected"]: duration = 0.24
		elif e.kind == "stance": duration = 0.15
		if duration > 0:
			progress = 0
			var tween := create_tween()
			tween.tween_property(self,"progress",1.0,duration)
			await tween.finished
	actor_effect = ""
	hit_effect = ""
	protected_effect = ""
	motion_id = ""
	attack_cells.clear()
	shown = engine.observation()
	busy = false
	if engine.phase != before_phase: selected = ""
	refresh()
	if campaign_mode and campaign != null and engine.winner != "" and campaign.resolve(engine):
		if campaign.state == "reward": show_rewards()
		elif campaign.state == "defeated": show_defeat()
		else: show_camp()

func _process(delta: float):
	if engine == null or flow.visible: return
	elapsed += delta
	if not warning.visible and not route_window.visible:
		var direction := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		offset -= direction * delta * 380
		clamp_camera()
	if engine.active_hollow() != "" and not busy and not warning.visible and not route_window.visible:
		var action: Dictionary = HollowPolicy.choose_action(engine)
		run_action(action)
	elif engine.phase == "human" and not busy and engine.winner == "" and not warning.visible and not route_window.visible:
		var id: String = engine.human_order[engine.human_index]
		var action: Dictionary = Policy.choose_action(engine.observation(), engine.actions(id))
		if ai_plan_serial != Policy.plan_serial:
			ai_plan_serial = Policy.plan_serial
			logs.append(enemy_faction_name() + "战术：" + str(Policy.last_plan.get("reason","重新评估")))
		run_action(action)
	queue_redraw()

func clamp_camera():
	offset.x = clampf(offset.x, 1145 - engine.width * SIZE, 380)
	offset.y = clampf(offset.y, 730 - engine.height * SIZE, 230)

func _input(event):
	if flow != null and flow.visible: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed: dragging = false
	if event is InputEventMouseMotion:
		hover = Vector2i(((get_global_mouse_position() - offset) / SIZE).floor())
		if dragging and not warning.visible and not route_window.visible:
			offset += event.relative
			clamp_camera()

func _unhandled_input(event):
	if engine == null or flow.visible or warning.visible or route_window.visible: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		dragging = event.pressed
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE: mode = ""
		var index: int = event.keycode - KEY_1
		if event.keycode >= KEY_KP_1 and event.keycode <= KEY_KP_9: index = event.keycode - KEY_KP_1
		if index >= 0 and index < buttons.size() and not buttons[index].disabled: buttons[index].pressed.emit()
		return
	if busy or not (event is InputEventMouseButton) or not event.pressed: return
	var p := Vector2i(((get_global_mouse_position() - offset) / SIZE).floor())
	if not engine.inside(p): return
	var target: Dictionary = engine.occupant(p)
	if engine.player_turn() and selected != "" and not selected_unit().get("autonomous",false):
		if event.button_index == MOUSE_BUTTON_LEFT and mode == "BRACE":
			var a := {"actor":selected,"kind":"BRACE"}
			if not target.is_empty() and target.team != selected_unit().team and not target.corpse:
				a.target = target.id
			elif p != Rules.cell(selected_unit().position): return
			request_action(a)
			return
		if (event.button_index == MOUSE_BUTTON_RIGHT and mode in ["", "MOVE"]) or (event.button_index == MOUSE_BUTTON_LEFT and mode == "MOVE"):
			request_action({"actor":selected,"kind":"MOVE","cell":Rules.packed(p)})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode == "SLAUGHTER":
			request_action({"actor":selected,"kind":mode,"cell":Rules.packed(p)})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode == "SWEEP":
			if Rules.adjacent8(Rules.cell(selected_unit().position),p): request_action({"actor":selected,"kind":"SWEEP"})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["CLEAVE","DISARM","BASH","CHOP","SHOOT","FRENZY","WEAK_SHOT","SLASH","THRUST","CARVE","STONE","HAMSTRING","SNIPE","CRUSH_ADVANCE","SMASH","LACERATE","BLOODLETTING","BITE","EXECUTION"]:
			if not target.is_empty(): request_action({"actor":selected,"kind":mode,"target":target.id})
			return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if not target.is_empty(): selected = "" if selected == target.id else str(target.id)
		else: selected = ""
		mode = ""
		refresh()

func screen(p: Vector2i) -> Vector2:
	return offset + Vector2(p) * SIZE

func outline(cells: Array, color: Color, line_width := 3.0):
	for p in cells:
		var at := screen(p)
		if not cells.has(p + Vector2i.UP): draw_line(at, at+Vector2(SIZE,0),color,line_width,true)
		if not cells.has(p + Vector2i.DOWN): draw_line(at+Vector2(0,SIZE),at+Vector2(SIZE,SIZE),color,line_width,true)
		if not cells.has(p + Vector2i.LEFT): draw_line(at,at+Vector2(0,SIZE),color,line_width,true)
		if not cells.has(p + Vector2i.RIGHT): draw_line(at+Vector2(SIZE,0),at+Vector2(SIZE,SIZE),color,line_width,true)

func around(p: Vector2i, diagonal: bool) -> Array:
	var cells: Array = []
	for y in range(-1,2):
		for x in range(-1,2):
			var q := p + Vector2i(x,y)
			if q == p or not engine.inside(q): continue
			if diagonal or absi(x)+absi(y) == 1: cells.append(q)
	return cells

func _draw():
	if engine == null: return
	var font := ThemeDB.fallback_font
	for y in engine.height:
		for x in engine.width:
			var p := Vector2i(x,y)
			var at := screen(p)
			draw_rect(Rect2(at,Vector2.ONE*SIZE),Color(0.12,0.21,0.2) if (x+y)%2 == 0 else Color(0.135,0.225,0.215))
			draw_rect(Rect2(at,Vector2.ONE*SIZE),Color(0.27,0.38,0.38),false,1.0)
			if engine.obstacles.has([x,y]):
				draw_style_box(rock_style(),Rect2(at+Vector2(12,12),Vector2.ONE*(SIZE-24)))
				draw_string(font,at+Vector2(15,48),"障碍",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color(0.65,0.7,0.72))
	for u in shown.units:
		if not u.alive or u.corpse: continue
		if u.braced:
			var cells := around(Rules.cell(u.position),true)
			for p in cells: draw_rect(Rect2(screen(p),Vector2.ONE*SIZE),Color(1,0.1,0.2,0.15))
			outline(cells,RED,2.5)
		if u.protecting: outline(around(Rules.cell(u.position),true),Color(0.95,0.98,1),3.0)
	if not busy and selected != "" and engine.winner == "":
		if mode in ["", "MOVE"]:
			outline(reachable.keys(),BLUE)
			if reachable.has(hover): draw_rect(Rect2(screen(hover),Vector2.ONE*SIZE),Color(0.2,0.6,1,0.4))
		elif mode in ["SLAUGHTER", "SWEEP", "CLEAVE", "DISARM", "BASH", "BRACE", "CHOP", "SHOOT", "FRENZY", "WEAK_SHOT", "SLASH", "THRUST", "CARVE", "STONE","HAMSTRING","SNIPE","CRUSH_ADVANCE","SMASH","LACERATE","BLOODLETTING","BITE","EXECUTION"]:
			var range_cells: Array = []
			for y in engine.height:
				for x in engine.width:
					var p := Vector2i(x,y)
					if engine.attack_range(selected_unit(),p,mode == engine.definitions[selected_unit().type].special): range_cells.append(p)
			outline(range_cells,RED)
			if hover in range_cells:
				var preview: Array = range_cells if mode == "SWEEP" else [hover]
				if mode == "SLAUGHTER": preview = engine.slaughter_cells(selected_unit(),hover)
				if mode in ["SHOOT","WEAK_SHOT","STONE","HAMSTRING","SNIPE"]:
					var trace: Dictionary = engine.shot_trace(selected_unit(),hover)
					if trace.has("cell"): preview = [Rules.cell(trace.cell)]
				for p in preview: draw_rect(Rect2(screen(p),Vector2.ONE*SIZE),Color(1,0.15,0.22,0.33))
	for p in attack_cells: draw_rect(Rect2(screen(p),Vector2.ONE*SIZE),Color(1,0.15,0.22,0.48))
	for u in shown.units:
		if not u.alive: continue
		var center := screen(Rules.cell(u.position)) + Vector2.ONE*SIZE/2
		if u.id == motion_id: center = offset + motion_from.lerp(motion_to,progress) * SIZE + Vector2.ONE*SIZE/2
		center.y -= 8
		if u.id == actor_effect: center.y -= sin(progress*PI*2)*7*WORLD_SCALE
		if u.id == hit_effect: center.x += sin(progress*PI*6)*4*WORLD_SCALE
		var color := Color(0.49,0.88,0.85) if u.team == "undead" else Color(0.95,0.75,0.39)
		if u.corpse: color = Color(0.6,0.63,0.65)
		if u.id == hit_effect: color = RED
		if u.id == protected_effect: color = Color.WHITE
		# 柔和的多层径向光晕，随事件快照更新，不再使用特性描边。
		if trait_glows.has(u.id):
			var glow: Color = trait_glows[u.id]
			var unity := glow.g > glow.r
			var pulse := 0.85 + 0.15 * sin(elapsed * 3.0)
			for layer in range(12):
				var radius := (40.0 if unity else 35.0) - layer * (1.5 if unity else 1.15)
				draw_circle(center,radius*WORLD_SCALE,Color(glow.r,glow.g,glow.b,(0.065 if unity else 0.025)*pulse))
		draw_circle(center,33,Color(0.04,0.075,0.09))
		if trait_glows.has(u.id):
			var glow: Color = trait_glows[u.id]
			draw_circle(center,31.5,Color(glow.r,glow.g,glow.b,0.22 if glow.g > glow.r else 0.12))
		draw_arc(center,33,0,TAU,48,color,2.1,true)
		if u.id == selected: draw_arc(center,36,0,TAU,48,Color(0.8,0.93,1.0),3.0,true)
		var name_text: String = "尸体" if u.corpse else ("禁卫" if u.type == "revenant" else str(u.name).replace("缚灵－", "").replace("残魂－", ""))
		var name_size := 21
		while name_size > 12 and font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size).x > 70: name_size -= 1
		if str(u.type).begins_with("hollow_") or str(u.name).begins_with("缚灵"):
			var role_text := "残魂" if u.get("autonomous",false) else "缚灵"
			draw_string(font,center+Vector2(-font.get_string_size(role_text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x/2,-21),role_text,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("9cb9b5"))
		var width_text := font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size).x
		draw_string(font,center+Vector2(-width_text/2,0),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size,color)
		var hp_text := "%d/%d" % [u.hp,u.max_hp]
		draw_string(font,center+Vector2(-font.get_string_size(hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x/2,18),hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color.WHITE if not u.corpse else color)
		if not u.corpse:
			if u.braced or u.protecting:
				var tag := "架镰" if u.braced else "护卫"
				draw_string(font,center+Vector2(-18,-35),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
			draw_status_icons(u,center+Vector2(0,31))
	if not busy and mode in ["", "MOVE"] and reachable.has(hover):
		var text := "%d%s" % [reachable[hover].size(), "支配力" if selected_unit().team == "undead" else "AP"]
		var cursor := get_global_mouse_position()+Vector2(16,-20)
		draw_rect(Rect2(cursor-Vector2(5,19),Vector2(110,28)),Color(0.02,0.04,0.06,0.95))
		draw_string(font,cursor,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)

static func negative_statuses(u: Dictionary) -> Array:
	if not u.get("alive",false) or u.get("corpse",false): return []
	var result: Array = []
	if int(u.get("wounds",0)) > 0: result.append({"kind":"wounds","count":int(u.wounds),"color":Color("ff655d")})
	if int(u.get("bruises",0)) > 0: result.append({"kind":"bruises","count":1,"color":Color("bf8aff")})
	if u.get("disarmed",false): result.append({"kind":"disarmed","count":1,"color":Color("f1b566")})
	if u.get("stunned",false): result.append({"kind":"stunned","count":1,"color":Color("ffe778")})
	return result

func draw_status_icons(u: Dictionary, origin: Vector2):
	var statuses := negative_statuses(u)
	if statuses.is_empty(): return
	var font := ThemeDB.fallback_font
	var left := origin.x-float(statuses.size()-1)*9.0
	for i in statuses.size():
		var entry: Dictionary = statuses[i]
		var at := Vector2(left+i*18,origin.y)
		var ink: Color = entry.color
		draw_style_box(status_style(),Rect2(at+Vector2(-8,-8),Vector2(16,25)))
		match entry.kind:
			"wounds":
				# Blood drop.
				draw_colored_polygon(PackedVector2Array([at+Vector2(0,-7),at+Vector2(-5,0),at+Vector2(-3,4),at+Vector2(3,4),at+Vector2(5,0)]),ink)
				draw_line(at+Vector2(-2,0),at+Vector2(-1,2),Color.WHITE,1.2,true)
			"bruises":
				# Broken shield / bruised defence.
				draw_polyline(PackedVector2Array([at+Vector2(-5,-5),at+Vector2(5,-5),at+Vector2(4,1),at+Vector2(0,5),at+Vector2(-4,1),at+Vector2(-5,-5)]),ink,1.6,true)
				draw_polyline(PackedVector2Array([at+Vector2(1,-5),at+Vector2(-1,-1),at+Vector2(2,0),at+Vector2(0,4)]),ink,1.6,true)
			"disarmed":
				# Sword crossed out.
				draw_line(at+Vector2(-4,5),at+Vector2(4,-5),ink,2.2,true)
				draw_line(at+Vector2(-5,0),at+Vector2(0,4),ink,1.6,true)
				draw_line(at+Vector2(-5,-5),at+Vector2(5,5),Color("ff756b"),2,true)
			"stunned":
				# Four-point daze star.
				draw_colored_polygon(PackedVector2Array([at+Vector2(0,-7),at+Vector2(2,-2),at+Vector2(6,0),at+Vector2(2,2),at+Vector2(0,6),at+Vector2(-2,2),at+Vector2(-6,0),at+Vector2(-2,-2)]),ink)
		var number := str(entry.count)
		draw_string(font,at+Vector2(-font.get_string_size(number,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x/2,15),number,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color.WHITE)

func status_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025,0.035,0.045,0.96)
	style.set_corner_radius_all(3)
	return style

func rock_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.27,0.3,0.31)
	style.set_corner_radius_all(8)
	return style

func show_main_menu():
	if busy: return
	flow.reset("EXILED NECROMANCER / 流放死亡法师", "她已死去，却仍与你同行。", "率领亡灵穿过荒野，在灵魂与仆从之间做出选择。")
	var columns = flow.row()
	var route = flow.card("路线一 · 荒野", "10个节点，按阶段随机遭遇。\n从苍白骑士独自出发；胜利后选择奖励，管理队伍，再继续前进。",columns)
	flow.button("start","开始游戏",start_campaign,route)
	if campaign != null:
		flow.button("continue","继续路线一",resume_campaign,route)
	var tests = flow.card("测试关卡", "独立战斗，不影响路线进度、队伍或灵魂。",columns)
	flow.button("tests","进入测试关卡",show_tests,tests)
	flow.label("开始新游戏会重新建立队伍和灵魂。当前路线进度保存在本次运行中。",15,Color("829696"))

func start_campaign():
	campaign = Campaign.new()
	campaign_mode = true
	level = 101
	install_battle(campaign.start_new())

func resume_campaign():
	if campaign == null: return
	campaign_mode = true
	level = 100 + campaign.stage
	if campaign.state == "battle": install_battle(campaign.battle)
	elif campaign.state == "reward": show_rewards()
	elif campaign.state == "defeated": show_defeat()
	else: show_camp()

func show_tests():
	flow.reset("测试关卡", "独立战斗", "测试关卡与路线一的资源、队伍互不影响。")
	var columns = flow.row()
	var first = flow.card("荒野遭遇", "缚灵亡骸禁卫\n对阵2钩镰兵、1盾兵",columns)
	flow.button("test1","开始测试一",func(): start_test(1),first)
	var second = flow.card("强盗伏击", "缚灵亡骸禁卫、残魂钩镰兵\n对阵2劫掠者、2伏击者",columns)
	flow.button("test2","开始测试二",func(): start_test(2),second)
	flow.button("back","返回主菜单",show_main_menu)

func start_test(destination: int):
	campaign_mode = false
	level = destination
	restart()

func show_rewards():
	flow.reset("路线一 / 战斗胜利", "复生仆从，或双倍灵魂", "本场基础灵魂已自动获得。选择一项复生奖励，或放弃复生以获得双倍灵魂。")
	flow.route_progress(campaign.completed,campaign.stage)
	var columns: Container
	if campaign.revival_options().size() >= 2:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation",18)
		grid.add_theme_constant_override("v_separation",18)
		flow.body.add_child(grid)
		columns = grid
	else: columns = flow.row()
	var amount: int = int(campaign.awarded_souls.get(campaign.stage,0))
	var breakdown := ""
	for entry in campaign.harvest_breakdown():
		breakdown += "%s × %d：%d × %d = %d灵魂\n" % [entry.name,entry.count,entry.count,entry.each,entry.count*entry.each]
	var harvest = flow.card("不复生 · 双倍灵魂", "已自动获得%d灵魂\n" % amount + breakdown + "不复生再获得%d灵魂，本场合计%d灵魂。" % [amount,amount*2],columns)
	flow.button("harvest","不复生 · 再得%d灵魂" % amount,func(): claim_reward("harvest"),harvest)
	for reward_kind in campaign.revival_options():
		var revival_text := ""
		var names: Array = []
		var counts: Dictionary = {}
		for archetype in campaign.revival_options()[reward_kind]: counts[archetype] = int(counts.get(archetype,0))+1
		for archetype in counts:
			var d: Dictionary = campaign.definitions["hollow_"+archetype]
			names.append("%d%s" % [counts[archetype],d.name])
			revival_text += "%d名%s：每名%d生命、%d基础伤害、独立%dAP。\n" % [counts[archetype],d.name,d.hp,d.damage,d.ap]
		revival_text += "不可操控，在玩家行动前自动行动。\n保留已获得的%d灵魂。" % amount
		var raise_card = flow.card("复生仆从",revival_text,columns)
		flow.button(reward_kind,"选择复生",claim_reward.bind(reward_kind),raise_card)
	flow.label("当前灵魂：%d" % campaign.souls,20)

func claim_reward(kind: String):
	if campaign != null and campaign.choose_reward(kind): show_camp()

func show_camp():
	flow.reset("路线一 / 战后营地", "整顿队伍", "下一关开始时，存活单位回满生命；阵亡单位不会回来。")
	flow.route_progress(campaign.completed,campaign.stage+1 if campaign.stage < Campaign.LAST_STAGE else 0)
	var columns = flow.row()
	var team = flow.card("队伍 · %d名存活" % campaign.roster.size(), "灵魂：%d\n收编残魂拾荒者／流民：每名5灵魂；其他兵种价格见详情\n收编后可操控，使用共享支配力。" % campaign.souls,columns)
	flow.button("manage","管理队伍",show_team,team)
	var next_text := "路线一的10个节点已完成。"
	if campaign.stage < Campaign.LAST_STAGE: next_text = "第%d节点\n进入时从对应阶段的配置池随机抽取敌人与复生奖励。" % (campaign.stage+1)
	var next = flow.card("下一段旅程" if campaign.stage < Campaign.LAST_STAGE else "当前路线内容已完成",next_text,columns)
	if campaign.stage < Campaign.LAST_STAGE: flow.button("advance","前往第%d关" % (campaign.stage+1),advance_campaign,next)
	flow.button("main","返回主菜单",show_main_menu)

func advance_campaign():
	var next = campaign.advance()
	if next != null:
		level = 100 + campaign.stage
		install_battle(next)

func show_team(id: String = ""):
	if campaign == null or not campaign_mode:
		flow.reset("测试关卡", "队伍管理仅用于路线一", "测试战斗不生成灵魂或永久队伍。")
		flow.button("back","返回战斗",func(): flow.hide())
		return
	flow.reset("路线一 / 队伍管理", "亡者名册", "灵魂 %d  ·  选择左侧兵牌查看详情、收编。残魂不受玩家控制。" % campaign.souls)
	var members: Array = campaign.roster
	if campaign.state == "battle":
		members = campaign.battle.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead")
	var columns = flow.row()
	var roster_card = flow.card("队伍", "存活 %d名" % members.size(),columns)
	var grid := GridContainer.new()
	grid.columns = 2
	roster_card.add_child(grid)
	var chosen: Dictionary = {}
	for member in members:
		if chosen.is_empty() or member.id == id: chosen = member
		var d: Dictionary = campaign.definitions[member.type]
		var member_id: String = member.id
		var unit_button = flow.button("unit_"+member_id,"%s\n%d/%d HP · %s" % [d.name,member.hp,member.max_hp,"自动" if member.type.begins_with("hollow_") else "可控"],func(): show_team(member_id),grid)
		if member_id == id or (id == "" and member_id == members[0].id):
			unit_button.add_theme_color_override("font_color",Color("e9d7a4"))
			var selected_style := StyleBoxFlat.new()
			selected_style.bg_color = Color("29473e")
			selected_style.border_color = Color("b9a875")
			selected_style.set_border_width_all(2)
			unit_button.add_theme_stylebox_override("normal",selected_style)
	if not chosen.is_empty():
		var d: Dictionary = campaign.definitions[chosen.type]
		var hollow: bool = chosen.type.begins_with("hollow_")
		var info = flow.card(d.name,"生命 %d/%d\n基础伤害 %d\n%s\n普通动作：%s · %d%s" % [chosen.hp,chosen.max_hp,d.damage,"残魂：自动行动，独立%dAP" % d.ap if hollow else "缚灵：玩家操控，共享支配力",d.normal_name,d.normal_cost,"AP" if hollow else "支配力"],columns)
		if campaign.binding_cost(chosen.type) >= 0:
			var cost: int = campaign.binding_cost(chosen.type)
			var bound: Dictionary = campaign.definitions[chosen.type.replace("hollow_","bound_")]
			flow.label("收编后：%d/%d生命，基础伤害%d，\n成为可控的%s。" % [bound.hp,bound.hp,bound.damage,bound.name],17,Color("bbc8c7"),info)
			var selected_id: String = chosen.id
			var allowed: bool = campaign.state == "camp" and campaign.souls >= cost
			flow.button("bind","收编 · %d灵魂" % cost,func():
				if campaign.bind(selected_id): show_team(selected_id),info,not allowed)
			if not allowed: flow.label("灵魂不足" if campaign.state == "camp" else "战后营地才可收编",16,Color("dca990"),info)
		elif not hollow: flow.label("已缚灵 · 可操控",18,Color("8ccdb0"),info)
		else: flow.label("此兵种收编尚未开放",16,Color("9faeae"),info)
	flow.button("back","返回营地" if campaign.state == "camp" else "返回战斗",func():
		if campaign.state == "camp": show_camp()
		else: flow.hide())

func retry_current():
	if busy: return
	if campaign_mode and campaign != null:
		var next = campaign.retry()
		if next != null: install_battle(next)
	else: restart()

func show_defeat():
	flow.reset("路线一 / 战败", "旅途在此中断", "可重试本关，恢复本关开战时的队伍；不会重复获得战后奖励。")
	flow.button("retry","重试本关",retry_current)
	flow.button("main","返回主菜单",show_main_menu)
