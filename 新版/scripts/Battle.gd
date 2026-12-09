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
const MENU_BGM := "res://assets/audio/music/menu_theme.wav"
const BATTLE_BGM := "res://assets/audio/music/wilderness_battle_bgm.wav"
const ACT1_BGM := "res://assets/audio/music/act1_exploration.wav"
var music_player: AudioStreamPlayer
var music_path := ""
var music_streams: Dictionary = {}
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
var last_active_undead := ""
var end_all_button: Button
var end_button: Button
var restart_button: Button
var result_label: Label
var hint: Label
var warning: ConfirmationDialog
var warning_check: CheckBox
var pending_action: Dictionary = {}
var skip_warning := false
var logs: Array = []
const OPENING_SECONDS := 5.0
const OPENING_LINES := {
	"pale_lady": [
		"夫君，又有新鲜的材料了。",
		"这些躯壳看起来还算完整呢。",
		"别害怕，死亡并不是你们的终点。",
		"夫君，您看中了哪一具？",
		"他们的心脏还在跳动……真令人怀念。"
	],
	"scavenger": [
		"真是见鬼了，"
	],
	"vagrant": [
		"神后在上，那是什么东西"
	]
}
var elapsed := 0.0
const DEATH_DIALOGUE_MS := 3000
const DEATH_LINES := {
	"pale_lady": [
		"抱歉，夫君……让您失望了。",
		"看来……这副躯壳已经到极限了。",
		"夫君，请不要忘记唤醒我……",
		"又要与您分别了吗……",
		"死亡……还是这般令人厌倦。"
	],
	"scavenger": [
		"好不容易……才活到今天……",
		"终究还是……成了一堆破烂……",
		"别碰我的包……"
	],
	"vagrant": [
		"为什么……偏偏是我……",
		"不要……不想变成那种东西……",
		"神后啊……您听见了吗……"
	]
}
var dialogue_rng := RandomNumberGenerator.new()
const MORALE_LINES := {
	"vagrant": ["……祈祷是没有用的。","神后……我听不见您的声音。"],
	"scavenger": ["那张脸……是我亲手埋的。","它们在等我……一直在等我……"]
}
var death_dialogue: Dictionary = {}
var morale_dialogue: Dictionary = {}
var last_morale_until := 0
var last_death_until := 0
var opening_dialogue: Dictionary = {}
var opening_until := 0.0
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
	music_player = AudioStreamPlayer.new()
	music_player.name = "BackgroundMusic"
	music_player.volume_db = -10.0
	add_child(music_player)
	show_main_menu()

func play_music(path: String):
	if music_player == null: return
	# Keep one player and do not restart the same track when opening submenus.
	if music_path == path and music_player.playing: return
	if not music_streams.has(path):
		var stream := load(path) as AudioStream
		if stream == null: return
		stream = stream.duplicate() as AudioStream
		if stream is AudioStreamWAV:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = int(round(stream.get_length() * stream.mix_rate))
		elif stream is AudioStreamMP3:
			stream.loop = true
			stream.loop_offset = 0.0
		music_streams[path] = stream
	music_player.stop()
	music_player.stream = music_streams[path]
	music_path = path
	music_player.play()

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
	restart_button.text = "测试一 · 荒野远射阵　▾"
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
	end_button.text = "结束当前单位行动"
	end_button.position = Vector2(1180,818)
	end_button.size = Vector2(248,62)
	end_button.pressed.connect(func(): request_action({"kind":"END_UNDEAD","actor":engine.active_undead()}))
	hud.add_child(end_button)
	end_all_button = Button.new()
	end_all_button.text = "结束所有单位行动"
	end_all_button.position = Vector2(1180,694)
	end_all_button.size = Vector2(248,52)
	end_all_button.tooltip_text = "结束本轮己方所有剩余单位（包括自动行动的单位），结算回合结束效果后进入敌方回合。"
	end_all_button.pressed.connect(func(): request_action({"kind":"END_ALL"}))
	hud.add_child(end_all_button)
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
	engine = Rules.new(-1,true,level,configured_test_setup(level) if not campaign_mode else {})
	install_battle(engine)

func install_battle(next_engine):
	last_active_undead = ""
	if next_engine == null:
		if campaign_mode and campaign != null and campaign.state == "cemetery": show_cemetery()
		return
	engine = next_engine
	play_music(BATTLE_BGM)
	Policy.cached_steps.clear()
	if flow != null: flow.hide()
	restart_button.text = engine.setup.name + "　菜单 ▾"
	shown = engine.observation()
	death_dialogue.clear()
	morale_dialogue.clear()
	last_morale_until = 0
	last_death_until = 0
	dialogue_rng.randomize()
	opening_dialogue = pick_opening_dialogue(shown.units,dialogue_rng)
	opening_until = elapsed+OPENING_SECONDS
	selected = ""
	mode = ""
	offset = Vector2(350,185)
	logs = [engine.setup.name, "亡灵先手：每个单位独立使用AP，在所属阵营回合开始时恢复至自身上限。", "敌方顺序：" + " → ".join(engine.human_order.map(func(id): return Rules.log_unit(engine.unit(id)))), "架镰响应进入／区内移动／离开，移动先扣本步费用。"]
	refresh()

static func pick_opening_dialogue(units: Array, rng: RandomNumberGenerator) -> Dictionary:
	var lines := {}
	for u in units:
		if not u.alive or u.corpse or not OPENING_LINES.has(u.type) or rng.randf() >= 0.2: continue
		var phrases: Array = OPENING_LINES[u.type]
		lines[u.id] = phrases[rng.randi_range(0,phrases.size()-1)]
	return lines


static func pick_death_line(unit: Dictionary, rng: RandomNumberGenerator) -> String:
	if unit.is_empty() or unit.corpse or not DEATH_LINES.has(unit.type) or rng.randf() >= 0.2: return ""
	var lines: Array = DEATH_LINES[unit.type]
	return lines[rng.randi_range(0,lines.size()-1)]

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
	if not busy:
		var current: String = engine.active_undead()
		if current != last_active_undead:
			last_active_undead = current
			selected = current
			mode = ""
	update_trait_glows()
	legal = engine.actions(selected) if selected != "" else []
	reachable = engine.paths(selected) if selected != "" and not selected_unit().get("autonomous",false) else {}
	if selected != "" and not selected_unit().alive:
		selected = ""
		mode = ""
	status.text = "第%d回合 · %s\n每个单位独立AP · 回合开始恢复\n速度高者先行动；同速先上后下、同行先左后右（开局固定）\n%s" % [shown.round, "亡灵" if shown.phase == "undead" else enemy_faction_name(), "%s自动行动" % Rules.follower_prefix(engine.unit(engine.active_hollow())) if engine.active_hollow() != "" else ("动画播放中" if busy else "选择单位查看详情")]
	var command: Dictionary = shown.get("hollow_command",{})
	if not command.is_empty():
		var title: String = {"SCATTER":"分散","ORDER_ATTACK":"进攻","ORDER_DEFEND":"防御"}[command.kind]
		status.text += "\n仆役指令 · " + title
	var active_id: String = engine.active_undead()
	if active_id != "":
		var current: Dictionary = engine.unit(active_id)
		status.text += "\n当前：%s · 速度%d · AP %d/%d" % [current.name,current.speed,current.ap,current.max_ap]
	end_button.text = "结束当前单位行动"
	end_button.disabled = busy or not engine.player_turn() or engine.winner != ""
	end_all_button.disabled = end_button.disabled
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
			var d: Dictionary = engine.unit_definition(u)
			detail.text += "%s · 基础伤害%d\n" % [d.role,d.damage]
			detail.text += ("独立AP %d/%d（每回合恢复）\n尸阵：尸体计入包围敌人的友方占位" % [u.ap,u.max_ap]) if u.team == "undead" else ("AP %d/%d · 速度%d\n众志成城：每名正交邻格王国军友军使伤害+1（当前+%d）" % [u.ap,u.max_ap,u.speed,engine.bonus(u)])
			if u.get("autonomous",false):
				detail.text = "%s\nHP %d/%d · 基础伤害%d\n%s · 自动行动\n独立AP %d/%d（每回合恢复）\n尸阵：尸体计入包围敌人的友方占位" % [u.name,u.hp,u.max_hp,d.damage,Rules.follower_prefix(u),u.ap,u.max_ap]
			if u.get("faction", "") == "bandit":
				detail.text = "%s\nHP %d/%d · AP %d/%d\n强盗 · 速度%d · 基础伤害%d\n恃众凌弱：攻击被包围目标，基础伤害+1，再计算倍率与次数。" % [u.name,u.hp,u.max_hp,u.ap,u.max_ap,u.speed,d.damage]
			if u.has("morale"):
				detail.text += "\n士气 %d/%d" % [u.morale,u.max_morale]
				if u.get("morale_collapsed",false): detail.text += " · 崩溃"
			if int(u.get("blessing",0)) > 0: detail.text += "\n冥祝：最大生命与基础伤害各+%d" % u.blessing
			if u.type == "pale_lady": detail.text += "\n主角已死去的妻子"
			if int(u.get("wounds",0)) > 0: detail.text += "\n创伤%d层：回合结束受伤后减半" % u.wounds
			if int(u.get("bruises",0)) > 0: detail.text += "\n挫伤（不可叠加）：基础伤害降至%d" % maxi(0,int(d.damage)-1)
			for pair in [["braced","架镰中"],["protecting","护卫中"],["disarmed","缴械：无法攻击"],["stunned","眩晕：无法行动"]]:
				if u[pair[0]]: detail.text += "\n" + pair[1]
			add_action("移动 · 每格1点", "MOVE", not reachable.is_empty(), "没有可达空格／无法行动")
			if d.has("command_costs"):
				for option in [
					["SCATTER","分散","仆役单位拉开间距"],
					["ORDER_ATTACK","进攻","攻击沿途可命中的敌人，目标格友军也会被打"],
					["ORDER_DEFEND","防御","选目标格，优先绕开敌人"]
				]:
					var kind: String = option[0]
					var cost: int = d.command_costs[kind]
					add_action("%s · %dAP\n%s" % [option[1],cost,option[2]],kind,engine.can_command(u,kind),"需要 %d AP" % cost)
			var normal_text: String = "%s · %d%s\n" % [d.normal_name,d.normal_cost,"AP"]
			match d.normal:
				"SWEEP": normal_text = "横扫 · %dAP\n周围8格各%d伤害，含友伤" % [d.normal_cost,d.damage]
				"BRACE": normal_text = "架镰 · 10AP\n先击八邻格一名单位：1基础伤害\n点自身可空放；移动触发%d基础伤害\n移动解除" % d.damage
				"BLESSING": normal_text += "9×9内一名友军（可选自己）\n最大生命与基础伤害各+%d，持续一轮" % d.damage
				"SLASH", "SCRATCH": normal_text += "十字一格单体 · 基础伤害×1"
				"LACERATE", "BITE": normal_text += "十字一格 · 基础伤害×1＋1创伤"
				"CRUSH_ADVANCE": normal_text += "十字一格 · 基础伤害×1"
				"REND": normal_text += "十字一格 · 一名敌人，基础伤害×1"
				"SLAUGHTER": normal_text += "选择十字方向：前方及其两侧3格\n各基础伤害×1＋1创伤，含友伤"
				"CARVE": normal_text = "割肉 · %d%s\n十字一格单体 · %d基础伤害＋1创伤" % [d.normal_cost,"AP",d.damage]
				"STONE": normal_text = "飞石 · %d%s\n八向直线3格 · %d基础伤害＋挫伤（不可叠加）\n单位与障碍阻挡，含友伤" % [d.normal_cost,"AP",d.damage]
				"CHOP": normal_text = "双劈 · %d%s\n十字一格 · 连续2次%d基础伤害" % [d.normal_cost,"AP",d.damage]
				"HAMSTRING": normal_text = "断筋 · %d%s\n八方向直线5格 · %d基础伤害＋3创伤\n障碍阻挡；命中首个单位，含友伤" % [d.normal_cost,"AP",d.damage]
				"SHOOT": normal_text = "速射 · %d%s\n八方向直线5格 · %d基础伤害\n障碍阻挡；命中首个单位，含友伤" % [d.normal_cost,"AP",d.damage]
				_: normal_text = "护卫 · 5AP\n承受八邻格友军伤害\n移动解除"
			normal_text += surround_description(d,d.normal)
			add_action(normal_text,d.normal,has_kind(d.normal),"资源不足／无目标／当前状态不可用")
			for kind in d.get("extra_actions",{}):
				var extra: Dictionary = d.extra_actions[kind]
				var description: String = {
					"CLEAVE":"十字一格单体 · 基础伤害×2",
					"EXECUTION":"十字一格单体 · 基础伤害×2",
					"DEVOUR":"吞噬十字相邻尸体，增加其当前生命值等量的最大生命，并回满生命",
					"GUARD_ALLY":"替十字相邻一名友军承伤一回合，期间不能移动",
				}.get(kind,"")
				description += surround_description(d,kind)
				add_action("%s · %dAP\n%s" % [extra.name,extra.cost,description],kind,has_kind(kind),"资源不足／无合法目标／当前状态不可用")
			if d.special != "":
				var special_description: String = {
					"DISARM":"十字一格 · 基础伤害×1，缴械一回合",
					"BASH":"十字一格 · 基础伤害×1，眩晕一回合",
				}.get(d.special,"")
				add_action("优势动作：%s · %dAP\n%s\n仅可对被包围目标使用" % [d.special_name,d.special_cost,special_description],d.special,has_kind(d.special),"未满足包围／无目标／资源不足")
		add_action("取消", "", true, "")
	queue_redraw()

func surround_description(d: Dictionary, kind: String) -> String:
	var upgrade: Dictionary = d.get("surround_upgrades",{}).get(kind,{})
	return "" if upgrade.is_empty() else "\n围杀自动强化：%s" % upgrade.description

func has_kind(kind: String) -> bool:
	for a in legal:
		if a.kind == kind: return true
	return false

func add_action(label_text: String, kind: String, enabled: bool, reason: String):
	var button := Button.new()
	button.text = "[%d] %s" % [buttons.size()+1,label_text]
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(280,42)
	button.disabled = not enabled or busy or not engine.player_turn() or (kind != "" and (selected != engine.active_undead() or selected_unit().get("autonomous",false)))
	button.tooltip_text = reason if button.disabled else label_text
	button.pressed.connect(func(): select_action(kind))
	action_box.add_child(button)
	buttons.append(button)

func select_action(kind: String):
	if busy or flow.visible or not engine.player_turn(): return
	if kind != "" and (selected_unit().get("autonomous",false) or selected != engine.active_undead()): return
	mode = kind
	if kind in ["PROTECT","SCATTER"]: request_action({"actor":selected,"kind":kind})
	queue_redraw()

func request_action(a: Dictionary):
	if busy or flow.visible or route_window.visible or warning.visible or engine.winner != "": return
	if not engine.player_turn(): return
	if a.has("actor") and engine.unit(a.actor).get("autonomous",false): return
	if not engine.validate(a): return
	if a.has("target") and a.kind not in ["BLESSING","GUARD_ALLY"] and not skip_warning:
		var target: Dictionary = engine.unit(a.target)
		if a.kind in ["SHOOT","STONE","HAMSTRING"]:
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
		elif e.kind == "morale":
			var speaker: Dictionary = engine.unit(e.target)
			var title := "士气崩溃"
			var pool: Array = MORALE_LINES.get(speaker.type,[])
			if not pool.is_empty() and dialogue_rng.randf() < 0.2:
				title += "\n" + pool[dialogue_rng.randi_range(0,pool.size()-1)]
			last_morale_until = Time.get_ticks_msec()+DEATH_DIALOGUE_MS
			morale_dialogue[e.target] = {"line":title,"until":last_morale_until}
		elif e.kind == "death":
			var line := pick_death_line(engine.unit(e.target),dialogue_rng)
			if line != "":
				last_death_until = Time.get_ticks_msec()+DEATH_DIALOGUE_MS
				death_dialogue[e.target] = {"line":line,"until":last_death_until}
		shown = e.state
		refresh()
		var duration := 0.0
		if e.kind == "move": duration = 0.16
		elif e.kind in ["attack", "damage", "protected"]: duration = 0.24
		elif e.kind == "stance": duration = 0.15
		elif e.kind == "revival": duration = 0.3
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
	if campaign_mode and engine.winner != "":
		var remaining := maxi(last_death_until,last_morale_until)-Time.get_ticks_msec()
		if remaining > 0:
			queue_redraw()
			await get_tree().create_timer(remaining/1000.0).timeout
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
	if engine.player_turn() and engine.unit(engine.active_undead()).stunned and not busy and not warning.visible and not route_window.visible:
		run_action({"actor":engine.active_undead(),"kind":"END_UNDEAD"})
	elif engine.active_hollow() != "" and not busy and not warning.visible and not route_window.visible:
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
	var click: Vector2 = get_canvas_transform().affine_inverse() * event.position
	var p := Vector2i(((click - offset) / SIZE).floor())
	if not engine.inside(p): return
	var target: Dictionary = engine.occupant(p)
	if engine.player_turn() and selected != "" and not selected_unit().get("autonomous",false):
		if event.button_index == MOUSE_BUTTON_LEFT and mode == "BRACE":
			var a := {"actor":selected,"kind":"BRACE"}
			if not target.is_empty() and target.id != selected and not target.corpse:
				a.target = target.id
			elif p != Rules.cell(selected_unit().position): return
			request_action(a)
			return
		if (event.button_index == MOUSE_BUTTON_RIGHT and mode in ["", "MOVE"]) or (event.button_index == MOUSE_BUTTON_LEFT and mode == "MOVE"):
			request_action({"actor":selected,"kind":"MOVE","cell":Rules.packed(p)})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["SLAUGHTER","ORDER_ATTACK","ORDER_DEFEND"]:
			request_action({"actor":selected,"kind":mode,"cell":Rules.packed(p)})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode == "SWEEP":
			if Rules.adjacent8(Rules.cell(selected_unit().position),p): request_action({"actor":selected,"kind":"SWEEP"})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["DEVOUR","REND","GUARD_ALLY","CLEAVE","DISARM","BASH","CHOP","SHOOT","SLASH","SCRATCH","CARVE","STONE","HAMSTRING","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","BLESSING"]:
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
		if u.protecting:
			if u.get("protect_target","") != "":
				for ally in shown.units:
					if ally.id == u.protect_target and ally.alive and Rules.adjacent4(Rules.cell(u.position),Rules.cell(ally.position)):
						outline([Rules.cell(ally.position)],Color(0.95,0.98,1),3.0)
			else: outline(around(Rules.cell(u.position),true),Color(0.95,0.98,1),3.0)
	var command: Dictionary = shown.get("hollow_command",{})
	if command.has("cell"):
		var marker := Rect2(screen(Rules.cell(command.cell))+Vector2(5,5),Vector2.ONE*(SIZE-10))
		draw_rect(marker,RED if command.kind == "ORDER_ATTACK" else BLUE,false,4.0)
	if not busy and selected != "" and engine.winner == "":
		if mode in ["", "MOVE"]:
			outline(reachable.keys(),BLUE)
			if reachable.has(hover): draw_rect(Rect2(screen(hover),Vector2.ONE*SIZE),Color(0.2,0.6,1,0.4))
		elif mode in ["ORDER_ATTACK","ORDER_DEFEND"] and engine.inside(hover):
			draw_rect(Rect2(screen(hover),Vector2.ONE*SIZE),Color(RED if mode == "ORDER_ATTACK" else BLUE,0.45))
		elif mode in ["DEVOUR","REND","GUARD_ALLY", "SLAUGHTER", "SWEEP", "CLEAVE", "DISARM", "BASH", "BRACE", "CHOP", "SHOOT",   "SLASH", "SCRATCH",   "CARVE", "STONE","HAMSTRING","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","BLESSING"]:
			var range_cells: Array = []
			for y in engine.height:
				for x in engine.width:
					var p := Vector2i(x,y)
					if engine.attack_range(selected_unit(),p,mode == engine.definitions[selected_unit().type].special,mode): range_cells.append(p)
			var range_color := BLUE if mode in ["BLESSING","GUARD_ALLY"] else RED
			outline(range_cells,range_color)
			if hover in range_cells:
				var preview: Array = range_cells if mode == "SWEEP" else [hover]
				if mode == "SLAUGHTER": preview = engine.slaughter_cells(selected_unit(),hover)
				if mode in ["SHOOT","STONE","HAMSTRING"]:
					var trace: Dictionary = engine.shot_trace(selected_unit(),hover)
					if trace.has("cell"): preview = [Rules.cell(trace.cell)]
				for p in preview: draw_rect(Rect2(screen(p),Vector2.ONE*SIZE),Color(range_color,0.33))
	for p in attack_cells: draw_rect(Rect2(screen(p),Vector2.ONE*SIZE),Color(1,0.15,0.22,0.48))
	for u in shown.units:
		if not u.alive: continue
		var center := screen(Rules.cell(u.position)) + Vector2.ONE*SIZE/2
		if u.id == motion_id: center = offset + motion_from.lerp(motion_to,progress) * SIZE + Vector2.ONE*SIZE/2
		center.y -= 8
		if u.id == actor_effect: center.y -= sin(progress*PI*2)*7*WORLD_SCALE
		if u.id == hit_effect: center.x += sin(progress*PI*6)*4*WORLD_SCALE
		var collapsed: bool = u.get("morale_collapsed",false)
		var color := Color(0.49,0.88,0.85) if u.team == "undead" else Color(0.95,0.75,0.39)
		if u.corpse: color = Color(0.6,0.63,0.65)
		if collapsed: color = Color("f3f1e9")
		if u.id == hit_effect: color = RED
		if u.id == protected_effect: color = Color.WHITE
		# 柔和的多层径向光晕，随事件快照更新，不再使用特性描边。
		if not collapsed and trait_glows.has(u.id):
			var glow: Color = trait_glows[u.id]
			var unity := glow.g > glow.r
			var pulse := 0.85 + 0.15 * sin(elapsed * 3.0)
			for layer in range(12):
				var radius := (40.0 if unity else 35.0) - layer * (1.5 if unity else 1.15)
				draw_circle(center,radius*WORLD_SCALE,Color(glow.r,glow.g,glow.b,(0.065 if unity else 0.025)*pulse))
		draw_circle(center,33,Color("d8dbd5") if collapsed else Color(0.04,0.075,0.09))
		if not collapsed and trait_glows.has(u.id):
			var glow: Color = trait_glows[u.id]
			draw_circle(center,31.5,Color(glow.r,glow.g,glow.b,0.22 if glow.g > glow.r else 0.12))
		draw_arc(center,33,0,TAU,48,color,2.1,true)
		if u.id == selected: draw_arc(center,36,0,TAU,48,Color(0.8,0.93,1.0),3.0,true)
		var name_text: String = "尸体" if u.corpse else ("禁卫" if u.type == "revenant" else str(u.name).replace("缚灵－", "").replace("仆役－", "").replace("复生－", ""))
		var name_size := 21
		while name_size > 12 and font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size).x > 70: name_size -= 1
		if u.team == "undead" and not u.corpse:
			var role_text := Rules.follower_prefix(u)
			var role_color := Color("9cb9b5")
			draw_string(font,center+Vector2(-font.get_string_size(role_text,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x/2,-21),role_text,HORIZONTAL_ALIGNMENT_LEFT,-1,11,role_color)
			if role_text == "缚灵":
				draw_circle(center+Vector2(25,-24),6.5,Color("182329"))
				draw_circle(center+Vector2(25,-24),4.5,Color("ff4e57"))
		var width_text := font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size).x
		var ink := Color("252a2b") if collapsed else color
		draw_string(font,center+Vector2(-width_text/2,0),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size,ink)
		var hp_text := "%d/%d" % [u.hp,u.max_hp]
		draw_string(font,center+Vector2(-font.get_string_size(hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x/2,18),hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,19,ink if collapsed or u.corpse else Color.WHITE)
		if not u.corpse:
			if u.braced or u.protecting:
				var tag := "架镰" if u.braced else "护卫"
				draw_string(font,center+Vector2(-18,-35),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
			draw_status_icons(u,center+Vector2(0,31))
	if elapsed < opening_until or Time.get_ticks_msec() < maxi(last_death_until,last_morale_until): draw_battle_dialogue(font)
	if not busy and mode in ["", "MOVE"] and reachable.has(hover):
		var text := "%d%s" % [reachable[hover].size(), "AP"]
		var cursor := get_global_mouse_position()+Vector2(16,-20)
		draw_rect(Rect2(cursor-Vector2(5,19),Vector2(110,28)),Color(0.02,0.04,0.06,0.95))
		draw_string(font,cursor,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)

func draw_battle_dialogue(font: Font):
	const FONT_SIZE := 18
	var viewport := get_viewport_rect()
	var painted: Array[Rect2] = []
	var now := Time.get_ticks_msec()
	for u in shown.units:
		var line := ""
		var opacity := 0.0
		var speech: Dictionary = death_dialogue.get(u.id,{}) if not u.alive else {}
		if speech.is_empty(): speech = morale_dialogue.get(u.id,{})
		if not speech.is_empty() and now < int(speech.until):
			line = speech.line
			opacity = clampf((int(speech.until)-now)/400.0,0.0,1.0)
		elif u.alive and elapsed < opening_until and shown.winner == "" and opening_dialogue.has(u.id):
			line = opening_dialogue[u.id]
			opacity = clampf((opening_until-elapsed)*2.5,0.0,1.0)
		else:
			continue
		var anchor := screen(Rules.cell(u.position)) + Vector2(SIZE/2,0)
		if u.id == motion_id: anchor = offset + motion_from.lerp(motion_to,progress)*SIZE + Vector2(SIZE/2,0)
		if not viewport.grow(24).has_point(anchor): continue
		var rows := line.split("\n")
		var width := 0.0
		for row in rows:
			width = maxf(width,font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x+24.0)
		var height := 14.0+22.0*rows.size()
		var box := Rect2(clampf(anchor.x-width/2,12.0,maxf(12.0,viewport.end.x-width-12.0)),maxf(8.0,anchor.y-height-12.0),width,height)
		for other in painted:
			if box.grow(3).intersects(other): box.position.y = other.position.y-box.size.y-6.0
		if box.position.y < 8.0: box.position.y = anchor.y+16.0
		painted.append(box)
		var ink := Color("a5d5cb") if u.team == "undead" else Color("dbc295")
		var tail_x := clampf(anchor.x,box.position.x+8.0,box.end.x-8.0)
		draw_line(Vector2(tail_x,clampf(anchor.y,box.position.y,box.end.y)),anchor,Color(ink,opacity),1.5,true)
		draw_rect(box,Color(0.048,0.085,0.09,0.96*opacity))
		draw_rect(box,Color(ink,opacity),false,1.0)
		for i in rows.size():
			draw_string(font,box.position+Vector2(12,24+i*22),rows[i],HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,Color(0.96,0.97,0.94,opacity))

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
	play_music(MENU_BGM)
	flow.reset("EXILED NECROMANCER / 流放死亡法师", "她已死去，却仍与你同行。", "率领亡灵穿过荒野，带领随从继续前行。")
	var columns = flow.row()
	var route = flow.card("路线一 · 荒野", "10个节点，按阶段随机遭遇。\n由苍白夫人与3名仆役僵尸出发。",columns)
	flow.button("start","开始游戏",start_campaign,route)
	if campaign != null:
		flow.button("continue","继续路线一",resume_campaign,route)
	var tests = flow.card("测试关卡", "独立战斗，不影响路线进度、队伍。",columns)
	flow.button("tests","进入测试关卡",show_tests,tests)
	flow.label("开始新游戏会重新建立队伍。当前路线进度保存在本次运行中。",15,Color("829696"))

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
	elif campaign.state == "cemetery": show_cemetery()
	else: show_camp()

func show_tests():
	play_music(MENU_BGM)
	flow.reset("测试关卡", "独立战斗", "测试关卡与路线一的资源、队伍互不影响。")
	var columns = flow.row()
	var first = flow.card("荒野远射阵", "缚灵苍白夫人、亡骸禁卫\n仆役恶犬、伏击者、劫掠者、屠夫各2\n对阵2猎命者、4伏击者、6流民",columns)
	flow.button("test1","开始测试一",func(): start_test(1),first)
	flow.button("formation_test1","调整站位",open_test_formation.bind(1),first)
	var second = flow.card("强盗伏击", "缚灵亡骸禁卫、残魂钩镰兵\n对阵2劫掠者、2伏击者",columns)
	flow.button("test2","开始测试二",func(): start_test(2),second)
	flow.button("formation_test2","调整站位",open_test_formation.bind(2),second)
	var more_tests = flow.row()
	var third = flow.card("屠夫与恶犬", "缚灵苍白骑士、缚灵僵尸、3仆役拾荒者\n对阵2屠夫、4恶犬",more_tests)
	flow.button("test3","开始测试三",func(): start_test(3),third)
	flow.button("formation_test3","调整站位",open_test_formation.bind(3),third)
	var fourth = flow.card("流民与拾荒者", "缚灵苍白夫人、8仆役僵尸\n对阵4流民、4拾荒者",more_tests)
	flow.button("test4","开始测试四",func(): start_test(4),fourth)
	flow.button("formation_test4","调整站位",open_test_formation.bind(4),fourth)
	var fifth = flow.card("禁卫与强盗", "缚灵苍白夫人、亡骸禁卫\n仆役：2僵尸、2拾荒者、2劫掠者\n对阵6劫掠者、2伏击者、2流民",flow.row())
	flow.button("test5","开始测试五",func(): start_test(5),fifth)
	flow.button("formation_test5","调整站位",open_test_formation.bind(5),fifth)
	var sixth = flow.card("食尸鬼与强盗","苍白夫人、食尸鬼对阵拾荒者、流民、屠夫",flow.row())
	flow.button("test6","开始测试六",start_test.bind(6),sixth)
	flow.button("formation_test6","调整站位",open_test_formation.bind(6),sixth)
	flow.button("back","返回主菜单",show_main_menu)

func open_test_formation(destination: int):
	if not test_formations.has(destination):
		var editor := Campaign.new()
		editor.state = "camp"
		var setup := read_test_setup(destination)
		for unit in setup.units:
			if unit.team == "undead": editor.roster.append(unit)
		test_formations[destination] = editor
	formation_campaign = test_formations[destination]
	formation_test_level = destination
	selected_formation_id = ""
	formation_dirty = false
	show_formation()

func read_test_setup(destination: int) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/level_%02d.json" % destination))

func configured_test_setup(destination: int) -> Dictionary:
	if not test_formations.has(destination): return {}
	var setup := read_test_setup(destination)
	var editor: Campaign = test_formations[destination]
	var positions := editor.formation_positions()
	for unit in setup.units:
		if positions.has(unit.id):
			unit.position = positions[unit.id]
			setup.height = maxi(int(setup.height),int(unit.position[1])+1)
	return setup

func start_test(destination: int):
	campaign_mode = false
	level = destination
	restart()

func show_rewards():
	play_music(ACT1_BGM)
	flow.reset("路线一 / 战斗胜利", "战斗结算", "存活的随从可以继续作战。")
	flow.route_progress(campaign.completed,campaign.stage)
	flow.button("confirm_rewards","继续",func():
		if campaign.confirm_rewards(): show_camp())

func show_cemetery():
	play_music(ACT1_BGM)
	level = 100 + campaign.stage
	if not campaign.cemetery_pending.is_empty():
		show_ritual_offers()
		return
	flow.reset("路线一 / 第%d节点" % campaign.stage, "墓地", "收编与升级伤害各可使用一次。由你选择献祭一名随从，再从随机候选中选择受益者。")
	flow.route_progress(campaign.stage-1,campaign.stage)
	var columns = flow.row()
	for kind in ["bind","damage"]:
		var used: bool = campaign.ritual_used(kind)
		var title := "收编" if kind == "bind" else "升级伤害"
		var description := "献祭一名随从，从剩余仆役随从中随机抽取至多3名，选择1名收编为缚灵。" if kind == "bind" else "献祭一名随从，从剩余仆役或缚灵随从中随机抽取至多3名，选择1名永久基础伤害+1。"
		var card = flow.card(title + (" · 已使用" if used else " · 剩余1次"),description,columns)
		var available: bool = campaign.roster.any(func(m): return campaign.can_sacrifice(kind,m.id))
		flow.button("ritual_"+kind,"选择献祭随从",show_sacrifice.bind(kind),card,not available)
		if not used and not available: flow.label("没有可献祭并保留合适受益者的组合",16,Color("dca990"),card)
	flow.button("manage","查看队伍",show_team)
	flow.button("advance","离开墓地 · 前往第%d节点" % (campaign.stage+1),advance_campaign)
	flow.button("main","返回主菜单",show_main_menu)

func show_sacrifice(kind: String):
	flow.reset("墓地 / 献祭", "选择献祭随从", "献祭会永久移除该随从。所有随从均可选择，但必须留下至少一名符合条件的受益者。")
	for member in campaign.roster:
		var d: Dictionary = campaign.member_definition(member)
		flow.button("sacrifice_"+member.id,"%s · %d/%d生命 · 基础伤害%d" % [follower_label(member),member.hp,member.max_hp,d.damage],confirm_sacrifice.bind(kind,member.id),null,not campaign.can_sacrifice(kind,member.id))
	flow.button("back","返回墓地",show_cemetery)

func confirm_sacrifice(kind: String, id: String):
	var member: Dictionary = campaign.roster.filter(func(m): return m.id == id)[0]
	flow.reset("墓地 / 确认献祭", "献祭"+follower_label(member), "该随从将永久离队。确认后消耗本墓地此次功能的使用机会，并抽取候选；不能重新抽取。")
	flow.button("confirm","确认献祭",func():
		if campaign.begin_ritual(kind,id): show_cemetery())
	flow.button("back","重新选择",show_sacrifice.bind(kind))

func show_ritual_offers():
	var pending: Dictionary = campaign.cemetery_pending
	flow.reset("墓地 / 选择受益者", "选择一名随从"+("收编" if pending.kind == "bind" else "升级伤害"), "献祭已完成。候选已固定；请选择一名，完成本次仪式。")
	for id in pending.offers:
		var member: Dictionary = campaign.roster.filter(func(m): return m.id == id)[0]
		var d: Dictionary = campaign.member_definition(member)
		var effect := "基础伤害 %d → %d" % [d.damage,d.damage+1]
		if pending.kind == "bind":
			var bound: Dictionary = campaign.definitions[member.type.replace("hollow_","bound_")]
			effect = "收编为%s · %d生命 · 基础伤害%d" % [bound.name,bound.hp,int(bound.damage)+int(member.get("damage_bonus",0))]
		flow.button("offer_"+id,follower_label(member)+" · "+effect,func():
			if campaign.finish_ritual(id): show_cemetery())
	flow.button("main","返回主菜单",show_main_menu)

func show_camp():
	play_music(ACT1_BGM)
	flow.reset("路线一 / 战后营地", "整顿队伍", "下一关开始时，存活单位回满生命。")
	flow.route_progress(campaign.completed,campaign.stage+1 if campaign.stage < Campaign.LAST_STAGE else 0)
	var columns = flow.row()
	var team = flow.card("队伍 · %d名随从" % campaign.roster.size(), "仅第3、6、9节点墓地可以收编仆役。\n此处可查看队伍和单位详情。",columns)
	flow.button("manage","管理队伍",show_team,team)
	var next_text := "路线一的10个节点已完成。"
	if campaign.stage < Campaign.LAST_STAGE: next_text = "第%d节点\n进入时从对应阶段的配置池随机抽取敌人。" % (campaign.stage+1)
	if campaign.stage+1 in Campaign.CEMETERY_STAGES: next_text = "第%d节点 · 墓地\n在这里可献祭随从进行收编或升级伤害，无需战斗。" % (campaign.stage+1)
	var next = flow.card("下一段旅程" if campaign.stage < Campaign.LAST_STAGE else "当前路线内容已完成",next_text,columns)
	if campaign.stage < Campaign.LAST_STAGE: flow.button("advance","前往墓地" if campaign.stage+1 in Campaign.CEMETERY_STAGES else "前往第%d节点" % (campaign.stage+1),advance_campaign,next)
	flow.button("main","返回主菜单",show_main_menu)

func advance_campaign():
	var next = campaign.advance()
	if campaign.state == "cemetery": show_cemetery()
	elif next != null:
		level = 100 + campaign.stage
		install_battle(next)

func follower_label(member: Dictionary) -> String:
	return Rules.follower_name(member,str(campaign.definitions[member.type].name))


class FormationSlot extends Button:
	var member_id := ""
	var formation_row := 0
	var column := 0
	var move_member: Callable

	func _get_drag_data(_position: Vector2) -> Variant:
		if member_id == "": return null
		var preview := Label.new()
		preview.text = text
		set_drag_preview(preview)
		return {"id":member_id,"row":formation_row}

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("row",-1) == formation_row and data.get("id","") != member_id

	func _drop_data(_position: Vector2, data: Variant):
		move_member.call(data.id,formation_row,column)

var selected_formation_id := ""
var formation_dirty := false
var formation_campaign: Campaign
var formation_test_level := 0
var test_formations: Dictionary = {}

func open_formation():
	formation_campaign = campaign
	formation_test_level = 0
	selected_formation_id = ""
	formation_dirty = false
	show_formation()

func show_formation():
	flow.reset("测试关卡" if formation_test_level > 0 else "路线一 / 队伍管理","初始布阵","拖动兵牌，或先选兵牌再点同排格子。落到已有兵牌的格子会交换位置。")
	var slots: Array = formation_campaign.formation_slots()
	var by_id := {}
	for member in formation_campaign.roster: by_id[member.id] = member
	for row in 2:
		flow.label("前排 · 仆役" if row == 0 else "后排 · 缚灵",19)
		var grid := GridContainer.new()
		grid.columns = Campaign.FORMATION_COLUMNS
		grid.add_theme_constant_override("h_separation",4)
		flow.body.add_child(grid)
		for column in Campaign.FORMATION_COLUMNS:
			var slot := FormationSlot.new()
			slot.formation_row = row
			slot.column = column
			slot.member_id = slots[row][column]
			slot.move_member = move_formation_slot
			slot.custom_minimum_size = Vector2(72,58)
			slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slot.add_theme_font_size_override("font_size",14)
			slot.clip_text = true
			slot.text = str(column+1) if slot.member_id == "" else str(formation_campaign.definitions[by_id[slot.member_id].type].name)
			slot.tooltip_text = "第%d格 · %s" % [column+1,slot.text]
			if slot.member_id != "" and slot.member_id == selected_formation_id:
				slot.add_theme_color_override("font_color",Color("e9d7a4"))
			slot.pressed.connect(click_formation_slot.bind(row,column,slot.member_id))
			grid.add_child(slot)
	var reserve_names := PackedStringArray()
	for member in formation_campaign.roster:
		if member.id not in slots[0] and member.id not in slots[1]:
			reserve_names.append(Rules.follower_name(member,str(formation_campaign.definitions[member.type].name)))
	if not reserve_names.is_empty(): flow.label("自动部署 · " + "、".join(reserve_names))
	if formation_test_level > 0:
		flow.button("formation_start","开始测试",start_test.bind(formation_test_level))
		flow.button("formation_back","返回测试关卡",show_tests)
	else:
		flow.button("formation_back","返回队伍",finish_formation)

func click_formation_slot(row: int, column: int, id: String):
	if selected_formation_id != "" and selected_formation_id != id and formation_campaign.move_formation_member(selected_formation_id,row,column):
		selected_formation_id = ""
		formation_dirty = true
	else:
		selected_formation_id = "" if selected_formation_id == id else id
	show_formation()

func move_formation_slot(id: String, row: int, column: int):
	if not formation_campaign.move_formation_member(id,row,column): return
	formation_dirty = true
	selected_formation_id = ""
	show_formation()

func finish_formation():
	if formation_dirty and campaign.state == "battle" and campaign.can_edit_formation():
		install_battle(campaign.retry())
	show_team()

func show_team(id: String = ""):
	if campaign == null or not campaign_mode:
		flow.reset("测试关卡", "队伍管理仅用于路线一", "测试战斗不生成永久队伍。")
		flow.button("back","返回战斗",func(): flow.hide())
		return
	flow.reset("路线一 / 队伍管理", "亡者名册", "选择左侧兵牌查看详情。仅第3、6、9节点墓地可收编；仆役不受玩家控制。")
	if campaign.can_edit_formation(): flow.button("formation","调整初始布阵",open_formation)
	var members: Array = campaign.roster
	if campaign.state == "battle":
		members = campaign.battle.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead")
	var columns = flow.row()
	var roster_card = flow.card("队伍", "随从 %d名" % members.size(),columns)
	var grid := GridContainer.new()
	grid.columns = 2
	roster_card.add_child(grid)
	var chosen: Dictionary = {}
	for member in members:
		if chosen.is_empty() or member.id == id: chosen = member
		var d: Dictionary = campaign.definitions[member.type]
		var member_id: String = member.id
		var unit_button = flow.button("unit_"+member_id,"%s\n%d/%d HP · %s" % [follower_label(member),member.hp,member.max_hp,"自动" if member.type.begins_with("hollow_") or member.has("revived_damage") else "可控"],func(): show_team(member_id),grid)
		if member_id == id or (id == "" and member_id == members[0].id):
			unit_button.add_theme_color_override("font_color",Color("e9d7a4"))
			var selected_style := StyleBoxFlat.new()
			selected_style.bg_color = Color("29473e")
			selected_style.border_color = Color("b9a875")
			selected_style.set_border_width_all(2)
			unit_button.add_theme_stylebox_override("normal",selected_style)
	if not chosen.is_empty():
		var d: Dictionary = campaign.member_definition(chosen)
		var revived: bool = chosen.has("revived_damage")
		var hollow: bool = chosen.type.begins_with("hollow_") and not revived
		var info = flow.card(follower_label(chosen),"生命 %d/%d\n基础伤害 %d\n%s\n普通动作：%s · %d%s" % [chosen.hp,chosen.max_hp,d.damage,"%s：自动行动，独立%dAP" % [Rules.follower_prefix(chosen),d.ap] if hollow or revived else "缚灵：玩家操控，独立%dAP" % d.ap,d.normal_name,d.normal_cost,"AP"],columns)
		for kind in d.get("extra_actions",{}):
			flow.label("普通动作：%s · %dAP" % [d.extra_actions[kind].name,d.extra_actions[kind].cost],16,Color("dca990"),info)
		if revived: flow.label("复生 · 自动行动，阵亡不留下尸体。",16,Color("dca990"),info)
		elif hollow: flow.label("仆役 · 不可操控。收编需在墓地使用献祭仪式，随机抽选候选。",16,Color("dca990"),info)
		else: flow.label("已缚灵 · 可操控",18,Color("8ccdb0"),info)
	flow.button("back","返回墓地" if campaign.state == "cemetery" else ("返回营地" if campaign.state == "camp" else "返回战斗"),func():
		if campaign.state == "cemetery": show_cemetery()
		elif campaign.state == "camp": show_camp()
		else: flow.hide())

func retry_current():
	if busy: return
	if campaign_mode and campaign != null:
		var next = campaign.retry()
		if next != null: install_battle(next)
	else: restart()

func show_defeat():
	play_music(ACT1_BGM)
	flow.reset("路线一 / 战败", "旅途在此中断", "可重试本关，恢复本关开战时的队伍；不会重复获得战后奖励。")
	flow.button("retry","重试本关",retry_current)
	flow.button("main","返回主菜单",show_main_menu)
