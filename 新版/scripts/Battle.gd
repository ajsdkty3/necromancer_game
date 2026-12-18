extends Node2D

class PauseOverlay extends ColorRect:
	signal resume_requested

	func _input(event):
		if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			resume_requested.emit()

const Campaign = preload("res://scripts/Campaign.gd")
const JourneyScreen = preload("res://scripts/JourneyScreen.gd")
const Rules = preload("res://scripts/Rules.gd")
const HollowPolicy = preload("res://scripts/HollowPolicy.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")
const WORLD_SCALE := 1.5
const SIZE := 52.0 * WORLD_SCALE
@export_range(96.0,180.0,1.0) var visual_cell_width := 128.0
@export_range(0.65,1.0,0.01) var board_height_ratio := 0.7
@export_range(100.0,220.0,1.0) var unit_visual_height := 170.0
const MAX_UNIT_OCCLUSION := 0.25
const WASTELAND_GROUND = preload("res://assets/wasteland/ground.png")
const WASTELAND_PROPS = preload("res://assets/wasteland/props.png")
# Atlas region, contact point in the source sheet and displayed height.
const WASTELAND_ART = {
	"gallows":[Rect2(102,26,316,464),Vector2(239,462),114.0],
	"tree":[Rect2(535,14,464,475),Vector2(750,430),129.0],
	"cart":[Rect2(1040,88,448,370),Vector2(1324,405),88.0],
	"rock":[Rect2(36,621,451,315),Vector2(257,900),63.0],
	"fence":[Rect2(532,598,457,349),Vector2(740,887),82.0],
	"banner":[Rect2(1201,540,199,449),Vector2(1228,972),101.0],
}
const BLUE := Color(0.22, 0.68, 1.0)
const DEFENSE_PURPLE := Color("d4a4ff")
const RED := Color(1.0, 0.25, 0.31)
const MENU_BGM := "res://assets/audio/music/menu_theme.wav"
const BATTLE_BGM := "res://assets/audio/music/wilderness_battle_bgm.wav"
const ACT1_BGM := "res://assets/audio/music/act1_exploration.wav"
const UndeadArt = preload("res://scripts/CharacterPortraits.gd")
const SCAVENGER_ART = preload("res://assets/characters/scavenger/scavenger_bust.png")
const SCAVENGER_REGION := Rect2(6,28,1238,1198)
const ZOMBIE_ART = preload("res://assets/characters/zombie/zombie_bust.png")
const VAGRANT_ART = preload("res://assets/characters/vagrant/vagrant_stone.jpeg")
# Visible subject bounds omit transparent padding; original files stay intact.
const ZOMBIE_REGION := Rect2(202,67,824,1145)
const VAGRANT_REGION := Rect2(95,70,815,852)
# Trace the JPEG silhouette so its dark background does not cover the board.
const VAGRANT_OUTLINE = [
	Vector2(99,410),Vector2(117,350),Vector2(159,320),Vector2(204,306),Vector2(241,286),
	Vector2(266,303),Vector2(278,340),Vector2(321,331),Vector2(286,306),Vector2(300,278),
	Vector2(275,245),Vector2(313,151),Vector2(408,76),Vector2(501,72),Vector2(557,115),
	Vector2(608,123),Vector2(628,162),Vector2(677,208),Vector2(662,256),Vector2(648,287),
	Vector2(642,326),Vector2(705,320),Vector2(744,336),Vector2(791,407),Vector2(812,466),
	Vector2(832,516),Vector2(859,530),Vector2(853,572),Vector2(906,644),Vector2(891,709),
	Vector2(854,684),Vector2(832,753),Vector2(801,824),Vector2(726,883),Vector2(723,921),
	Vector2(220,921),Vector2(234,878),Vector2(166,885),Vector2(129,849),Vector2(98,786),
	Vector2(127,720),Vector2(145,652),Vector2(144,541),Vector2(121,488)
]
const LADY_IDLE_ART = preload("res://assets/characters/pale_lady/pale_lady_ice_eye.png")
const LADY_IDLE_REGION := Rect2(37,10,1182,1235)
var music_player: AudioStreamPlayer
var music_path := ""
var music_streams: Dictionary = {}
var engine
var campaign
var campaign_mode := false
var flow
var flow_layer: CanvasLayer
var level := 7
var route_window: AcceptDialog
var pause_overlay: PauseOverlay
var pause_return_button: Button
var route_buttons: Array = []
var shown: Dictionary
var selected := ""
var mode := "":
	set(value):
		mode = value
		for button in buttons: button.queue_redraw()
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
const ATTACK_ANIMATION_SPEED := 0.8
var progress := 0.0
var projectiles: Array[Dictionary] = []
const DAMAGE_NUMBER_MS := 650
var damage_numbers: Array[Dictionary] = []
var blessing_flashes: Dictionary = {}
const BLESSING_FLASH_MS := 700
var hud: CanvasLayer
var log_box: RichTextLabel
var detail: Label
var automatic_skill_scroll: ScrollContainer
var automatic_skill_detail: Label
var status: Label
var army_ratio_bar: Control
var action_box: HBoxContainer
var last_active_undead := ""
var resurrection_button: Button
var end_all_button: Button
var end_button: Button
var restart_button: Button
var result_label: Label
var action_tray: PanelContainer
var stat_panel: PanelContainer
var ferry_target := ""
var warning: ConfirmationDialog
var warning_check: CheckBox
var pending_action: Dictionary = {}
var skip_warning := false
var logs: Array = []
const OPENING_SECONDS := 5.0
const OPENING_LINES := {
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
var trait_glows: Dictionary = {}
var ai_thread: Thread
var ai_generation := 0
var ai_job_generation := -1
var ai_steps: Array = []

static func compute_ai(snapshot: Dictionary, automatic: bool) -> Dictionary:
	if not automatic: return Policy.plan_snapshot(snapshot)
	var copy = Policy.Planner.restore(snapshot)
	var action := HollowPolicy.choose_action(copy)
	return {"steps":[{"key":JSON.stringify(snapshot),"action":action}],"reason":""}

func collect_ai():
	if ai_thread == null or ai_thread.is_alive(): return
	var result: Dictionary = ai_thread.wait_to_finish()
	ai_thread = null
	if ai_job_generation != ai_generation: return
	ai_steps = result.get("steps",[])
	if result.get("reason","") != "": logs.append(enemy_faction_name()+"战术："+str(result.reason))

func advance_ai(automatic: bool):
	if ai_thread != null: return
	var snapshot: Dictionary = engine.observation()
	if not ai_steps.is_empty():
		var step: Dictionary = ai_steps.pop_front()
		if step.key == JSON.stringify(snapshot) and engine.validate(step.action):
			run_action(step.action)
			return
		ai_steps.clear()
	ai_job_generation = ai_generation
	ai_thread = Thread.new()
	var error := ai_thread.start(compute_ai.bind(snapshot,automatic))
	if error != OK:
		ai_thread = null
		push_error("无法启动AI计算线程：%s" % error)

func _exit_tree():
	if ai_thread != null:
		ai_thread.wait_to_finish()
		ai_thread = null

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
	army_ratio_bar = preload("res://scripts/ArmyRatioBar.gd").new()
	army_ratio_bar.position = Vector2(430,66)
	army_ratio_bar.size = Vector2(640,26)
	hud.add_child(army_ratio_bar)
	resurrection_button = Button.new()
	resurrection_button.position = Vector2(12,12)
	resurrection_button.size = Vector2(310,42)
	resurrection_button.tooltip_text = "选择任意尸体，使其在原地变成临时僵尸"
	resurrection_button.pressed.connect(func():
		if busy or flow.visible or warning.visible or route_window.visible or engine.resurrection_targets().is_empty(): return
		mode = "" if mode == "RESURRECT" else "RESURRECT"
		queue_redraw())
	hud.add_child(resurrection_button)
	var log_panel := panel(Rect2(12,64,310,303))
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
	automatic_skill_scroll = ScrollContainer.new()
	automatic_skill_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	automatic_skill_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(automatic_skill_scroll)
	automatic_skill_detail = Label.new()
	automatic_skill_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	automatic_skill_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	automatic_skill_detail.add_theme_font_size_override("font_size",15)
	automatic_skill_detail.modulate = Color("cde9e4")
	automatic_skill_scroll.add_child(automatic_skill_detail)
	automatic_skill_scroll.hide()
	stat_panel = panel(Rect2(1158,12,270,160))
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
	action_tray = panel(Rect2(350,796,0,0))
	var tray_style := StyleBoxFlat.new()
	tray_style.bg_color = Color("101a20")
	tray_style.border_color = Color("435953")
	tray_style.set_border_width_all(1)
	tray_style.set_corner_radius_all(5)
	tray_style.set_content_margin_all(7)
	action_tray.add_theme_stylebox_override("panel",tray_style)
	action_box = HBoxContainer.new()
	action_box.add_theme_constant_override("separation",6)
	action_tray.add_child(action_box)
	action_tray.hide()
	get_viewport().size_changed.connect(layout_battle_hud)
	layout_battle_hud()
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
	route_window.title = "路线一 · 9节点"
	route_window.min_size = Vector2i(720,330)
	route_window.ok_button_text = "返回战场"
	hud.add_child(route_window)
	create_pause_menu()
	var route_layout := VBoxContainer.new()
	route_window.add_child(route_layout)
	var route_info := Label.new()
	route_info.text = "路线一：集结、战斗、祭坛与商店"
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

func create_pause_menu():
	pause_overlay = PauseOverlay.new()
	pause_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_overlay.color = Color(0.018,0.027,0.035,0.78)
	pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(pause_overlay)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	pause_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var menu := PanelContainer.new()
	menu.custom_minimum_size.x = 280
	center.add_child(menu)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("111c23")
	style.border_color = Color("52666e")
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(16)
	menu.add_theme_stylebox_override("panel",style)
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation",8)
	menu.add_child(items)
	var title := Label.new()
	title.text = "暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",22)
	items.add_child(title)
	pause_return_button = Button.new()
	pause_return_button.text = "返回"
	pause_return_button.custom_minimum_size.y = 42
	pause_return_button.pressed.connect(close_pause_menu)
	items.add_child(pause_return_button)
	var main_button := Button.new()
	main_button.text = "回到主菜单"
	main_button.custom_minimum_size.y = 42
	main_button.pressed.connect(leave_paused_battle)
	items.add_child(main_button)
	pause_overlay.resume_requested.connect(close_pause_menu)
	pause_overlay.hide()

func open_pause_menu():
	dragging = false
	pause_overlay.show()
	get_tree().paused = true
	pause_return_button.grab_focus()

func close_pause_menu():
	pause_overlay.hide()
	get_tree().paused = false

func leave_paused_battle():
	actor_effect = ""
	hit_effect = ""
	protected_effect = ""
	motion_id = ""
	attack_cells.clear()
	ai_generation += 1
	ai_steps.clear()
	busy = false
	mode = ""
	if campaign_mode and campaign != null and engine.winner != "":
		campaign.resolve(engine)
	close_pause_menu()
	show_main_menu()

func restart():
	if busy: return
	if flow != null: flow.hide()
	engine = Rules.new(-1,true,level,configured_test_setup(level) if not campaign_mode else {})
	install_battle(engine)

func install_battle(next_engine):
	ai_generation += 1
	ai_steps.clear()
	last_active_undead = ""
	if next_engine == null:
		if campaign_mode and campaign != null: show_route_state()
		return
	engine = next_engine
	play_music(BATTLE_BGM)
	projectiles.clear()
	damage_numbers.clear()
	blessing_flashes.clear()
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
	if engine.setup.get("terrain","") == "wasteland": fit_battle_camera()
	else: focus_opening_camera()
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
	army_ratio_bar.update_units(shown.get("units",[]))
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
		var title: String = {"SCATTER":"分散","ORDER_ATTACK":"进攻命令","ORDER_DEFEND":"防御命令","AUTO_ATTACK":"自动攻击"}[command.kind]
		status.text += "\n仆从指令 · " + title
	var active_id: String = engine.active_undead()
	if active_id != "":
		var current: Dictionary = engine.unit(active_id)
		status.text += "\n当前：%s · 速度%d · AP %d/%d" % [current.name,current.speed,current.ap,current.max_ap]
	end_button.text = "结束当前单位行动"
	end_button.disabled = busy or not engine.player_turn() or engine.winner != ""
	end_all_button.disabled = end_button.disabled
	resurrection_button.text = "献祭石 · %d/%d 次" % [engine.resurrection_remaining,engine.resurrection_limit]
	resurrection_button.disabled = busy or engine.resurrection_targets().is_empty()
	restart_button.disabled = busy
	result_label.text = "" if busy or engine.winner == "" else ("胜利！敌方已被击败" if engine.winner == "undead" else "战败 · 在菜单中重新开始")
	log_box.text = "战斗记录\n" + "\n".join(logs.slice(maxi(0,logs.size()-160)))
	for child in action_box.get_children():
		action_box.remove_child(child)
		child.queue_free()
	buttons.clear()
	action_tray.hide()
	automatic_skill_detail.text = ""
	automatic_skill_scroll.hide()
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
			if d.has("trait_description") and (u.team != "undead" or u.type == "hollow_ghoul"): detail.text += "\n"+str(d.trait_description)
			if u.has("morale"):
				detail.text += "\n士气 %d/%d" % [u.morale,u.max_morale]
				if u.get("morale_collapsed",false): detail.text += " · 崩溃：跳过一回合，下次己方回合开始恢复一半士气"
			if int(u.get("blessing",0)) > 0: detail.text += "\n冥祝：最大生命与基础伤害各+%d" % u.blessing
			for key in u.get("sacrifice_traits",[]):
				detail.text += "\n献祭强化："+Campaign.Traits.EFFECTS[key].text
			if u.get("temporary",false): detail.text += "\n临时召唤：遵循无主指令，战后消失"
			if u.type == "pale_lady": detail.text += "\n必须上场的亲信"
			if d.has("evolve_to"): detail.text += "\n蝇王之赐：%d/%d次%s；达标后战后进化，继承献祭" % [int(u.get("growth_hits",0)),int(d.evolve_hits),"进攻" if d.get("growth_on_attack",false) else "伤害"]
			if d.get("extra_corpse",0) > 0: detail.text += "\n死亡后在八邻空格额外产生一具尸体"
			if int(u.get("wounds",0)) > 0: detail.text += "\n创伤%d层：回合结束固定扣1血，层数减半向下取整" % u.wounds
			if int(u.get("bruises",0)) > 0: detail.text += "\n挫伤（不可叠加）：基础伤害降至%d" % maxi(0,int(d.damage)-1)
			for pair in [["braced","架镰中"],["protecting","护卫中"],["disarmed","缴械：无法攻击"],["stunned","眩晕：无法行动"],["rooted","定身：无法主动移动"]]:
				if u.get(pair[0],false): detail.text += "\n" + pair[1]
			if d.has("command_costs"):
				for option in [
					["ORDER_ATTACK","进攻命令","全地图选择目标格；仆从先走到目标列，再沿列走向目标行，途中可攻击。"],
					["ORDER_DEFEND","防御命令","全地图选择目标格；仆从先走到目标列，再沿列走向目标行并驻守。"],
				]:
					var kind: String = option[0]
					var cost: int = d.command_costs[kind]
					add_action("%s · %dAP\n%s" % [option[1],cost,option[2]],kind,engine.can_command(u,kind),"需要 %d AP" % cost)
			add_action(normal_action_text(d),d.normal,has_kind(d.normal),"资源不足／无目标／当前状态不可用")
			for kind in d.get("extra_actions",{}):
				var extra: Dictionary = d.extra_actions[kind]
				add_action("%s · %dAP\n%s" % [extra.name,extra.cost,extra_action_description(d,kind)],kind,has_kind(kind),"资源不足／无合法目标／当前状态不可用")
			if d.special != "":
				var special_description: String = {
					"DISARM":"十字一格 · 基础伤害×1，缴械一回合",
					"SHACKLE":"十字一格 · 基础伤害×1，定身一回合（只能禁止主动移动）",
					"BASH":"十字一格 · 基础伤害×1，眩晕一回合",
				}.get(d.special,"")
				add_action("优势动作：%s · %dAP\n%s\n仅可对被包围目标使用" % [d.special_name,d.special_cost,special_description],d.special,has_kind(d.special),"未满足包围／无目标／资源不足")
		add_action("取消", "", true, "")
	queue_redraw()

func normal_action_text(d: Dictionary) -> String:
	var normal_text: String = "%s · %d%s\n" % [d.normal_name,d.normal_cost,"AP"]
	match d.normal:
		"SCREAM": normal_text = "尖啸 · 4AP\n八邻格所有敌人：基础伤害×1，额外士气伤害1＋基础伤害，不影响友军"
		"DETONATE": normal_text = "自爆 · 1AP\n八邻格非亡灵单位：基础伤害×1及等量额外士气伤害，含尸体；自身死亡且不留尸体"
		"PLAGUE": normal_text = "蝇灾 · 6AP\n周围1格（3×3）敌人：基础伤害×1及等量创伤；自身回复一次基础伤害生命"
		"SWEEP": normal_text = "横扫 · %dAP\n周围8格各%d伤害，含友伤" % [d.normal_cost,d.damage]
		"BRACE": normal_text = "架镰 · 10AP\n先击八邻格一名单位：1基础伤害\n点自身可空放；移动触发%d基础伤害\n移动解除" % d.damage
		"BLESSING": normal_text += "9×9内一名友军（可选自己）\n最大生命与基础伤害各+%d，持续一轮" % d.damage
		"SLASH", "SCRATCH": normal_text += "十字一格单体 · 基础伤害×1"
		"LACERATE", "BITE": normal_text += "十字一格 · 基础伤害×1＋1创伤"
		"CRUSH_ADVANCE": normal_text += "十字一格 · 基础伤害×1、挫伤并击退；受阻时目标受到1点碰撞伤害"
		"REND": normal_text += "十字一格 · 一名敌人，基础伤害×1"
		"SLAUGHTER": normal_text += "选择十字方向：前方及其两侧3格\n各基础伤害×1＋2创伤，含友伤"
		"CARVE": normal_text = "割肉 · %d%s\n十字一格单体 · %d基础伤害＋1创伤" % [d.normal_cost,"AP",d.damage]
		"STONE": normal_text = "飞石 · %d%s\n八向直线3格 · %d基础伤害＋挫伤（不可叠加）\n单位与障碍阻挡，含友伤" % [d.normal_cost,"AP",d.damage]
		"CHOP": normal_text = "双劈 · %d%s\n十字一格 · 连续2次%d基础伤害" % [d.normal_cost,"AP",d.damage]
		"BLOOD_HOOK": normal_text = "血钩 · 6AP\n八向5格 · 基础伤害×1，拉到自身前方空格；障碍阻挡，首个单位挡射"
		"HAMSTRING": normal_text = "断筋 · %d%s\n八方向直线5格 · %d基础伤害＋4创伤\n障碍阻挡；命中首个单位，含友伤" % [d.normal_cost,"AP",d.damage]
		"SHOOT": normal_text = "射击 · %d%s\n八方向直线5格 · %d基础伤害\n障碍阻挡；命中首个单位，含友伤" % [d.normal_cost,"AP",d.damage]
		_: normal_text = "护卫 · 5AP\n承受八邻格友军伤害\n移动解除"
	if d.get("wound_scale",false): normal_text = "%s · %dAP\n%s · 基础伤害×1及等量创伤" % [d.normal_name,d.normal_cost,"八方向直线3格，障碍阻挡、首个单位拦截" if d.has("ranged_range") else "十字一格单体"]
	if d.get("heal_scale",false): normal_text += "\n回复基础伤害×1生命，不超过上限"
	if d.get("push_on_hit",false): normal_text = "%s · %dAP\n十字一格单体 · 基础伤害×1并击退，受阻时目标受到1点碰撞伤害" % [d.normal_name,d.normal_cost]
	if d.get("root_on_hit",false): normal_text += "并定身一回合"
	if d.normal == "SHOOT" and d.get("enemy_only",false) and not d.get("wound_scale",false):
		normal_text = "%s · %dAP\n八方向直线%d格 · 基础伤害×1；障碍阻挡，首个单位拦截" % [d.normal_name,d.normal_cost,d.ranged_range]
	if Rules.Elite.DESCRIPTIONS.has(d.normal): normal_text = "%s · %dAP\n%s" % [d.normal_name,d.normal_cost,Rules.Elite.DESCRIPTIONS[d.normal]]
	normal_text += surround_description(d,d.normal)
	return normal_text

func extra_action_description(d: Dictionary, kind: String) -> String:
	var description: String = {
		"CLEAVE":"十字一格单体 · 基础伤害×1",
		"EXECUTION":"十字一格单体 · 3＋基础伤害×1；目标生命低于50%（向下取整）时为3＋基础伤害×2",
		"SHACKLE":"十字一格 · 基础伤害×1，定身1回合；不能主动步行，仍可攻击",
		"DEVOUR":"摧毁十字相邻的一具尸体，恢复等于尸体当前生命值的生命，不超过自身生命上限",
		"GUARD_ALLY":"守护十字相邻一格一回合；自身位置改变即解除",
		"SWAP":"与八向相邻一名存活友军交换位置；位移解除护主",
	}.get(kind,"")
	if Rules.Elite.DESCRIPTIONS.has(kind): description = Rules.Elite.DESCRIPTIONS[kind]
	description += surround_description(d,kind)
	return description

func surround_description(_d: Dictionary, kind: String) -> String:
	if kind == "SWEEP": return "\n无围杀增伤"
	if kind in ["BLESSING","DEVOUR","PROTECT","GUARD_ALLY","SWAP","BLOOD_FEAST"] or (Rules.Elite.handles(kind) and kind not in Rules.Elite.ATTACKS): return ""
	return "\n围杀：攻击被包围目标时，基础伤害＋1（先加成，再计算倍率与次数）"

func has_kind(kind: String) -> bool:
	for a in legal:
		if a.kind == kind: return true
	return false

# Each stroke uses a 16×16 icon grid.
const ACTION_STROKES := {
	"MOVE": [[8,2,8,14],[2,8,14,8],[5,5,8,2,11,5],[5,11,8,14,11,11]],
	"SCATTER": [[6,6,2,2,2,6],[2,2,6,2],[10,10,14,14,14,10],[14,14,10,14]],
	"ORDER_ATTACK": [[2,8,14,8],[9,3,14,8,9,13],[5,4,9,8,5,12]],
	"ORDER_DEFEND": [[8,2,14,4,13,10,8,14,3,10,2,4,8,2]],
	"AUTO_ATTACK": [[4,3,11,3,14,6],[11,6,14,6,14,3],[12,13,5,13,2,10],[5,10,2,10,2,13]],
	"BLESSING": [[8,1,10,6,15,8,10,10,8,15,6,10,1,8,6,6,8,1]],
	"SWAP": [[2,5,14,5,11,2],[14,11,2,11,5,14]],
	"GUARD_ALLY": [[8,2,14,4,13,10,8,14,3,10,2,4,8,2],[5,8,7,10,11,6]],
	"DEVOUR": [[2,6,5,10,8,6,11,10,14,6],[2,12,14,12]],
	"RANGED": [[3,2,7,8,3,14],[3,2,3,14],[2,8,14,8,11,5],[14,8,11,11]],
	"STONE": [[2,7,6,3,12,4,14,9,10,13,4,12,2,7]],
	"": [[3,3,13,13],[13,3,3,13]],
	"MELEE": [[4,12,13,3,12,8,7,13],[2,9,8,15]],
}

func draw_action_icon(button: Button, kind: String, shortcut: int):
	var icon_key := kind
	if kind in ["SHOOT","HAMSTRING"]: icon_key = "RANGED"
	var strokes: Array = ACTION_STROKES.get(icon_key,ACTION_STROKES.MELEE)
	var color := Color("cde9e4") if not button.disabled else Color("87969a")
	if kind == "BLESSING" and not button.disabled: color = Color("e6c78a")
	if kind != "" and mode == kind:
		button.draw_rect(Rect2(Vector2(2,2),button.size-Vector2(4,4)),Color("dfbd77"),false,2)
	var origin := Vector2(button.size.x/2-12,11)
	for stroke in strokes:
		var points := PackedVector2Array()
		for pair in range(0,stroke.size(),2):
			points.append(origin+Vector2(stroke[pair],stroke[pair+1])*1.5)
		button.draw_polyline(points,color,1.6,true)
	button.draw_string(ThemeDB.fallback_font,Vector2(4,button.size.y-4),str(shortcut),HORIZONTAL_ALIGNMENT_LEFT,-1,13,color)

func add_action(label_text: String, kind: String, enabled: bool, reason: String):
	var button := Button.new()
	var shortcut := buttons.size()+1
	button.custom_minimum_size = Vector2(56,56)
	for style in [["normal","25363b","526960"],["hover","354b4d","d1b57b"],["pressed","3c514c","d1b57b"],["disabled","18262c","354943"]]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(style[1])
		box.border_color = Color(style[2])
		box.set_border_width_all(1)
		box.set_corner_radius_all(4)
		button.add_theme_stylebox_override(style[0],box)
	button.disabled = not enabled or busy or not engine.player_turn() or (kind != "" and (selected != engine.active_undead() or selected_unit().get("autonomous",false)))
	button.tooltip_text = "[%d] %s" % [shortcut,label_text]
	# Keep skills readable without hovering icons, for enemies and allies alike.
	if kind != "" and kind != "MOVE":
		if automatic_skill_detail.text.is_empty(): automatic_skill_detail.text = "技能\n"
		else: automatic_skill_detail.text += "\n\n"
		automatic_skill_detail.text += label_text
		automatic_skill_scroll.show()
	if selected_unit().get("autonomous",false):
		if kind != "" and kind != "MOVE":
			button.tooltip_text = label_text + "\n仆从自动使用"
	elif button.disabled and not reason.is_empty():
		button.tooltip_text += "\n不可用 · " + reason
	button.draw.connect(func(): draw_action_icon(button,kind,shortcut))
	button.pressed.connect(func(): select_action(kind))
	action_box.add_child(button)
	buttons.append(button)
	action_tray.show()
	action_tray.reset_size()

func select_action(kind: String):
	if busy or flow.visible or not engine.player_turn(): return
	if kind != "" and (selected_unit().get("autonomous",false) or selected != engine.active_undead()): return
	mode = kind
	ferry_target = ""
	if kind in ["PROTECT","SCATTER","AUTO_ATTACK"]: request_action({"actor":selected,"kind":kind})
	queue_redraw()

func request_action(a: Dictionary):
	if busy or flow.visible or route_window.visible or warning.visible or engine.winner != "": return
	if a.kind != "RESURRECT" and not engine.player_turn(): return
	if a.has("actor") and engine.unit(a.actor).get("autonomous",false): return
	if not engine.validate(a): return
	if a.has("target") and a.kind not in ["RESURRECT","BLESSING","GUARD_ALLY","SWAP","HEAL","CORPSE_AID","AWAKEN","FERRY"] and not skip_warning:
		var target: Dictionary = engine.unit(a.target)
		if a.kind in ["SHOOT","STONE","HAMSTRING","BLOOD_HOOK"]:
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
	var generation := ai_generation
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
			if e.has("projectile"): launch_projectile(e.projectile)
			if e.has("affected_cells"):
				attack_cells = e.affected_cells.map(Rules.cell)
			elif e.has("impact_cell"):
				attack_cells.append(Rules.cell(e.impact_cell))
			else:
				for id in e.targets:
					for u in e.state.units:
						if u.id == id: attack_cells.append(Rules.cell(u.position))
		elif e.kind == "damage":
			hit_effect = e.target
			show_damage_number(e)
		elif e.kind == "protected": protected_effect = e.target
		elif e.get("effect","") == "blessing":
			blessing_flashes[e.target] = Time.get_ticks_msec()
		elif e.kind == "morale":
			var speaker: Dictionary = engine.unit(e.target)
			var title := "士气恢复" if e.get("result","") == "recover" else "士气崩溃"
			var pool: Array = MORALE_LINES.get(speaker.type,[])
			if e.get("result","") == "collapse" and not pool.is_empty() and dialogue_rng.randf() < 0.2:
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
		elif e.kind in ["attack", "damage", "protected"]: duration = 0.24 / ATTACK_ANIMATION_SPEED
		elif e.kind == "stance": duration = 0.15
		if duration > 0:
			progress = 0
			var tween := create_tween()
			tween.tween_method(func(value: float):
				if generation == ai_generation: progress = value
			,0.0,1.0,duration)
			await tween.finished
			if generation != ai_generation: return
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
			await get_tree().create_timer(remaining/1000.0,false).timeout
			if generation != ai_generation: return
	busy = false
	if engine.phase != before_phase: selected = ""
	refresh()
	if campaign_mode and campaign != null and engine.winner != "" and campaign.resolve(engine):
		if campaign.state == "reward": show_rewards()
		elif campaign.state == "defeated": show_defeat()
		else: show_camp()

func _process(delta: float):
	collect_ai()
	if engine == null or flow.visible: return
	elapsed += delta
	var cutoff := Time.get_ticks_msec()-DAMAGE_NUMBER_MS
	while not damage_numbers.is_empty() and int(damage_numbers.front().start) <= cutoff:
		damage_numbers.pop_front()
	if not warning.visible and not route_window.visible:
		var direction := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		if direction != Vector2.ZERO:
			offset -= direction * delta * 380 / scale.x
			clamp_camera()
	if mode == "RESURRECT" and not engine.resurrection_targets().is_empty():
		queue_redraw()
		return
	if engine.player_turn() and engine.unit(engine.active_undead()).stunned and not busy and not warning.visible and not route_window.visible:
		run_action({"actor":engine.active_undead(),"kind":"END_UNDEAD"})
	elif engine.active_hollow() != "" and not busy and not warning.visible and not route_window.visible:
		advance_ai(true)
	elif engine.phase == "human" and not busy and engine.winner == "" and not warning.visible and not route_window.visible:
		advance_ai(false)
	queue_redraw()

func layout_battle_hud():
	var extra := get_viewport_rect().size-Vector2(1440,900)
	army_ratio_bar.position.x = 430+extra.x/2
	restart_button.position.x = 560+extra.x/2
	result_label.position.x = 530+extra.x/2
	stat_panel.position.x = 1158+extra.x
	end_button.position = Vector2(1180,818)+extra
	end_all_button.position = Vector2(1180,694)+extra
	action_tray.position.y = 796+extra.y

func battle_view_rect() -> Rect2:
	var viewport := get_viewport_rect().size
	return Rect2(350,205,maxf(200,viewport.x-460),maxf(200,viewport.y-430))

func focus_opening_camera():
	var allies: Array = engine.units.filter(func(u): return u.alive and not u.corpse and u.team == "undead")
	if allies.is_empty():
		fit_battle_camera()
		return
	var center := Vector2.ZERO
	for ally in allies:
		center += Vector2(Rules.cell(ally.position))+Vector2(0.5,0.5)
	center /= allies.size()
	offset = Vector2.ZERO
	scale = Vector2.ONE
	var area := battle_view_rect()
	var focus := area.position + area.size * Vector2(0.42,0.55)
	offset = focus-project_grid(center)
	queue_redraw()

func fit_battle_camera():
	offset = Vector2.ZERO
	var bounds := Rect2()
	var first := true
	for u in engine.units:
		if not u.alive or u.corpse: continue
		var tile := Rect2(portrait_origin(Vector2(Rules.cell(u.position))),cell_size())
		var footprint := tile.merge(unit_card_rect(tile)).grow(22)
		bounds = footprint if first else bounds.merge(footprint)
		first = false
	if first: bounds = projected_board_bounds()
	var area := battle_view_rect()
	var zoom := minf(0.70,minf(area.size.x/bounds.size.x,area.size.y/bounds.size.y))
	scale = Vector2.ONE*zoom
	offset = area.get_center()/zoom-bounds.get_center()
	queue_redraw()

func clamp_camera():
	var area := battle_view_rect()
	var bounds := projected_board_bounds()
	var padding := Vector2(40,unit_visual_height)
	var lower := area.end/scale.x-bounds.end-padding
	var upper := area.position/scale.x-bounds.position+padding
	offset.x = clampf(offset.x,minf(lower.x,upper.x),maxf(lower.x,upper.x))
	offset.y = clampf(offset.y,minf(lower.y,upper.y),maxf(lower.y,upper.y))

func zoom_battle(factor: float, cursor: Vector2):
	var old_zoom := scale.x
	var point := cursor/old_zoom-offset
	var new_zoom := clampf(old_zoom*factor,0.15,2.25)
	scale = Vector2.ONE*new_zoom
	offset = cursor/new_zoom-point
	clamp_camera()
	hover = screen_to_cell(get_local_mouse_position())
	queue_redraw()

func _input(event):
	if flow != null and flow.visible: return
	if engine != null and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and not warning.visible and not route_window.visible:
		get_viewport().set_input_as_handled()
		open_pause_menu()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed: dragging = false
	if event is InputEventMouseMotion:
		hover = screen_to_cell(get_local_mouse_position())
		if dragging and not warning.visible and not route_window.visible:
			offset += event.relative / scale.x
			clamp_camera()

func _unhandled_input(event):
	if engine == null or flow.visible or warning.visible or route_window.visible: return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_battle(1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.15,event.position)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		dragging = event.pressed
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F:
			fit_battle_camera()
			return
		var index: int = event.keycode - KEY_1
		if event.keycode >= KEY_KP_1 and event.keycode <= KEY_KP_9: index = event.keycode - KEY_KP_1
		if index >= 0 and index < buttons.size() and not buttons[index].disabled: buttons[index].pressed.emit()
		return
	if busy or not (event is InputEventMouseButton) or not event.pressed: return
	if event.button_index == MOUSE_BUTTON_RIGHT and mode not in ["","MOVE"]:
		mode = ""
		ferry_target = ""
		queue_redraw()
		return
	var click: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
	var p := screen_to_cell(click)
	if not engine.inside(p): return
	var target: Dictionary = engine.occupant(p)
	if mode == "RESURRECT":
		if event.button_index == MOUSE_BUTTON_LEFT and not target.is_empty() and target.corpse:
			request_action({"kind":"RESURRECT","target":target.id})
		queue_redraw()
		return
	if engine.player_turn() and selected != "" and not selected_unit().get("autonomous",false):
		if event.button_index == MOUSE_BUTTON_LEFT and Rules.Elite.handles(mode):
			if mode == "FERRY":
				if not target.is_empty() and legal.any(func(a): return a.kind == "FERRY" and a.target == target.id):
					ferry_target = target.id
					queue_redraw()
				elif ferry_target != "": request_action({"actor":selected,"kind":mode,"target":ferry_target,"cell":Rules.packed(p)})
			elif mode in ["GUARD_ALLY","SOOTHE","MIGRATE"]: request_action({"actor":selected,"kind":mode,"cell":Rules.packed(p)})
			elif not target.is_empty(): request_action({"actor":selected,"kind":mode,"target":target.id})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode == "BRACE":
			var a := {"actor":selected,"kind":"BRACE"}
			if not target.is_empty() and target.id != selected and not target.corpse:
				a.target = target.id
			elif p != Rules.cell(selected_unit().position): return
			request_action(a)
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and mode in ["", "MOVE"] and target.is_empty() and reachable.has(p):
			request_action({"actor":selected,"kind":"MOVE","cell":Rules.packed(p)})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["SLAUGHTER","ORDER_ATTACK","ORDER_DEFEND"]:
			request_action({"actor":selected,"kind":mode,"cell":Rules.packed(p)})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["SWEEP","SCREAM","DETONATE","PLAGUE"]:
			if engine.attack_range(selected_unit(),p,false,mode): request_action({"actor":selected,"kind":mode})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["SWAP","DEVOUR","REND","GUARD_ALLY","CLEAVE","DISARM","BASH","CHOP","SHOOT","SLASH","SCRATCH","CARVE","STONE","HAMSTRING","BLOOD_HOOK","SHACKLE","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","BLESSING"]:
			if not target.is_empty(): request_action({"actor":selected,"kind":mode,"target":target.id})
			return
	if event.button_index == MOUSE_BUTTON_LEFT and not target.is_empty():
		selected = "" if selected == target.id else str(target.id)
		mode = ""
		refresh()

func cell_size() -> Vector2:
	return Vector2(visual_cell_width,visual_cell_width*board_height_ratio)

# Both grid axes are diagonal; portraits and the HUD remain upright.
func projection_scale() -> Vector2:
	return cell_size()*Vector2(0.5,0.4)

func project_grid(p: Vector2) -> Vector2:
	return offset+Vector2(p.x+p.y,p.y-p.x)*projection_scale()

func screen_to_cell(point: Vector2) -> Vector2i:
	var projected := (point-offset)/projection_scale()
	return Vector2i(floori((projected.x-projected.y)/2),floori((projected.x+projected.y)/2))

func projected_board_bounds() -> Rect2:
	var bounds := Rect2(project_grid(Vector2.ZERO)-offset,Vector2.ZERO)
	for corner in [Vector2(engine.width,0),Vector2(engine.width,engine.height),Vector2(0,engine.height)]:
		bounds = bounds.expand(project_grid(corner)-offset)
	return bounds

func screen(p: Vector2i) -> Vector2:
	return project_grid(Vector2(p))

func tile_polygon(p: Vector2i) -> PackedVector2Array:
	return PackedVector2Array([screen(p),screen(p+Vector2i.RIGHT),screen(p+Vector2i.ONE),screen(p+Vector2i.DOWN)])

func fill_tile(p: Vector2i, color: Color):
	draw_colored_polygon(tile_polygon(p),color)

func portrait_origin(p: Vector2) -> Vector2:
	return project_grid(p+Vector2(0.5,0.5))-Vector2(cell_size().x/2,cell_size().y*0.85)

func draw_order_marker(p: Vector2i, defending: bool):
	var corners := tile_polygon(p)
	var center := (corners[0]+corners[2])*0.5
	var inset := PackedVector2Array()
	for corner in corners:
		inset.append(center.lerp(corner,0.80))
	inset.append(inset[0])
	if defending:
		draw_colored_polygon(inset.slice(0,4),Color(0.44,0.21,0.59,0.52))
		draw_polyline(inset,Color("2e183a"),7.0,true)
		draw_polyline(inset,DEFENSE_PURPLE,3.5,true)
		var shield := PackedVector2Array([center+Vector2(-7,-5),center+Vector2(0,-8),center+Vector2(7,-5),center+Vector2(6,2),center+Vector2(0,7),center+Vector2(-6,2),center+Vector2(-7,-5)])
		draw_polyline(shield,DEFENSE_PURPLE,2.2,true)
		return
	draw_colored_polygon(inset.slice(0,4),Color(0.69,0.12,0.12,0.35))
	draw_polyline(inset,Color("2b1118"),7.0,true)
	draw_polyline(inset,Color("ff7563"),3.5,true)
	var tip := center.lerp(corners[3],0.50)
	var chevron := PackedVector2Array([tip+Vector2(-7,-3),tip,tip+Vector2(7,-3)])
	draw_polyline(chevron,Color("2b1118"),5.0,true)
	draw_polyline(chevron,Color("ffe0c8"),2.2,true)

func outline(cells: Array, color: Color, line_width := 3.0):
	for p in cells:
		var corners := tile_polygon(p)
		if not cells.has(p + Vector2i.UP): draw_line(corners[0],corners[1],color,line_width,true)
		if not cells.has(p + Vector2i.DOWN): draw_line(corners[3],corners[2],color,line_width,true)
		if not cells.has(p + Vector2i.LEFT): draw_line(corners[0],corners[3],color,line_width,true)
		if not cells.has(p + Vector2i.RIGHT): draw_line(corners[1],corners[2],color,line_width,true)

func around(p: Vector2i, diagonal: bool) -> Array:
	var cells: Array = []
	for y in range(-1,2):
		for x in range(-1,2):
			var q := p + Vector2i(x,y)
			if q == p or not engine.inside(q): continue
			if diagonal or absi(x)+absi(y) == 1: cells.append(q)
	return cells

func launch_projectile(shot: Dictionary):
	var flight := shot.duplicate()
	flight.progress = 0.0
	projectiles.append(flight)
	var tween := create_tween()
	var duration := (0.23 if flight.shape == "stone" else 0.17) / ATTACK_ANIMATION_SPEED
	tween.tween_method(func(value: float):
		flight.progress = value
		queue_redraw()
	,0.0,1.0,duration)
	tween.tween_callback(func():
		projectiles.erase(flight)
		queue_redraw())

func projectile_position(flight: Dictionary, time: float) -> Vector2:
	var from := Vector2(Rules.cell(flight.from))
	var to := Vector2(Rules.cell(flight.to))
	var center := project_grid(from.lerp(to,time)+Vector2(0.5,0.5))
	var height := 88.0 if flight.shape == "stone" else 7.0
	return center-Vector2(0,lerpf(30.0,17.0,time)+height*4*time*(1-time))

func draw_projectiles():
	for flight in projectiles:
		var time := float(flight.progress)
		var point := projectile_position(flight,time)
		if flight.shape == "stone":
			var rock := PackedVector2Array()
			for corner in [Vector2(-8,-2),Vector2(-3,-7),Vector2(5,-6),Vector2(9,0),Vector2(4,7),Vector2(-6,5)]:
				rock.append(point+corner.rotated(time*TAU))
			draw_colored_polygon(rock,Color("a59e8f"))
			draw_line(rock[1],rock[2],Color("dbd1be"),2.0,true)
		else:
			var forward := (projectile_position(flight,time+0.01)-point).normalized()
			var side := forward.orthogonal()
			draw_line(point-forward*22,point,Color("c29668"),2.4,true)
			draw_colored_polygon(PackedVector2Array([point+forward*8,point-forward*2+side*4,point-forward*2-side*4]),Color("dee4e6"))
			draw_line(point-forward*17,point-forward*23+side*3,Color("eee0cb"),2.0,true)
			draw_line(point-forward*17,point-forward*23-side*3,Color("eee0cb"),2.0,true)

func _draw():
	if engine == null: return
	var font := ThemeDB.fallback_font
	var wasteland: bool = engine.setup.get("terrain","") == "wasteland"
	if wasteland:
		var bounds := projected_board_bounds()
		bounds.position += offset
		var bleed := bounds.size*0.035
		draw_texture_rect(WASTELAND_GROUND,Rect2(bounds.position-bleed,bounds.size+bleed*2),false)
	else:
		for y in engine.height:
			for x in engine.width:
				var p := Vector2i(x,y)
				var at := portrait_origin(Vector2(p))
				fill_tile(p,Color(0.12,0.21,0.2) if (x+y)%2 == 0 else Color(0.135,0.225,0.215))
				if engine.obstacles.has([x,y]):
					draw_style_box(rock_style(),Rect2(at+Vector2(12,12),cell_size()-Vector2(24,24)))
					draw_string(font,at+Vector2(15,48),"障碍",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color(0.65,0.7,0.72))
	# Draw shared edges once, after all fills. Adjacent tile fills must not
	# overwrite thin borders when the camera sits between physical pixels.
	var grid_color := Color(0.69,0.62,0.49,0.34) if wasteland else Color(0.30,0.43,0.43)
	for x in range(engine.width+1):
		draw_line(screen(Vector2i(x,0)),screen(Vector2i(x,engine.height)),grid_color,1.5,true)
	for y in range(engine.height+1):
		draw_line(screen(Vector2i(0,y)),screen(Vector2i(engine.width,y)),grid_color,1.5,true)
	for u in shown.units:
		if not u.alive or u.corpse: continue
		if u.braced:
			var cells := around(Rules.cell(u.position),true)
			for p in cells: fill_tile(p,Color(1,0.1,0.2,0.15))
			outline(cells,RED,2.5)
		if u.protecting:
			if u.has("protect_cell"):
				outline([Rules.cell(u.protect_cell)],Color(0.95,0.98,1),3.0)
			elif u.get("protect_target","") != "":
				for ally in shown.units:
					if ally.id == u.protect_target and ally.alive and Rules.adjacent4(Rules.cell(u.position),Rules.cell(ally.position)):
						outline([Rules.cell(ally.position)],Color(0.95,0.98,1),3.0)
			else: outline(around(Rules.cell(u.position),true),Color(0.95,0.98,1),3.0)
	var command: Dictionary = shown.get("hollow_command",{})
	if not busy and mode == "RESURRECT":
		var corpse_cells: Array = engine.resurrection_targets().map(func(corpse): return Rules.cell(corpse.position))
		outline(corpse_cells,BLUE)
		if hover in corpse_cells: fill_tile(hover,Color(BLUE,0.33))
	elif not busy and selected != "" and engine.winner == "":
		if mode in ["", "MOVE"]:
			outline(reachable.keys(),BLUE)
			if reachable.has(hover): fill_tile(hover,Color(0.2,0.6,1,0.4))
		elif Rules.Elite.handles(mode):
			var cells: Array = []
			for a in legal:
				if a.kind != mode: continue
				var p: Vector2i
				if mode == "FERRY" and ferry_target != "":
					if a.target != ferry_target: continue
					p = Rules.cell(a.cell)
				elif a.has("target"): p = Rules.cell(engine.unit(a.target).position)
				else: p = Rules.cell(a.cell)
				if p not in cells: cells.append(p)
			var color := RED if mode in Rules.Elite.ATTACKS else BLUE
			outline(cells,color)
			if hover in cells:
				if mode == "SOOTHE":
					for p in around(hover,true)+[hover]: fill_tile(p,Color(color,0.3))
				else: fill_tile(hover,Color(color,0.3))
			if mode == "FERRY" and ferry_target != "": outline([Rules.cell(engine.unit(ferry_target).position)],Color.WHITE,3)
		elif mode in ["SWAP","DEVOUR","REND","GUARD_ALLY", "SLAUGHTER", "SWEEP", "SCREAM", "DETONATE", "PLAGUE", "CLEAVE", "DISARM", "BASH", "BRACE", "CHOP", "SHOOT",   "SLASH", "SCRATCH",   "CARVE", "STONE","HAMSTRING","BLOOD_HOOK","SHACKLE","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","BLESSING"]:
			var range_cells: Array = []
			for y in engine.height:
				for x in engine.width:
					var p := Vector2i(x,y)
					if engine.attack_range(selected_unit(),p,mode == engine.definitions[selected_unit().type].special,mode): range_cells.append(p)
			var range_color := BLUE if mode in ["BLESSING","GUARD_ALLY","SWAP"] else RED
			outline(range_cells,range_color)
			if hover in range_cells:
				var preview: Array = range_cells if mode in ["SWEEP","SCREAM","DETONATE","PLAGUE"] else [hover]
				if mode == "SLAUGHTER": preview = engine.slaughter_cells(selected_unit(),hover)
				if mode in ["SHOOT","STONE","HAMSTRING","BLOOD_HOOK"]:
					var trace: Dictionary = engine.shot_trace(selected_unit(),hover)
					if trace.has("cell"): preview = [Rules.cell(trace.cell)]
				for p in preview: fill_tile(p,Color(range_color,0.33))
	if not busy and mode in ["ORDER_ATTACK","ORDER_DEFEND"] and engine.inside(hover):
		draw_order_marker(hover,mode == "ORDER_DEFEND")
	elif command.get("kind","") in ["ORDER_ATTACK","ORDER_DEFEND"] and command.has("cell"):
		draw_order_marker(Rules.cell(command.cell),command.kind == "ORDER_DEFEND")
	if not attack_cells.is_empty():
		for p in attack_cells: fill_tile(p,Color(1,0.11,0.16,0.55))
		outline(attack_cells,Color("3a0a10"),8.0)
		outline(attack_cells,Color("ff544d"),4.5)
	var drawing_units := ordered_visible_units()
	var props: Array = engine.setup.get("scenery",[]).duplicate()
	props.sort_custom(func(a,b): return scenery_foot(a).y < scenery_foot(b).y)
	var next_prop := 0
	for u in drawing_units:
		var tile := Rect2(unit_screen_position(u),cell_size())
		var foot_y := tile.position.y+tile.size.y*0.85
		while next_prop < props.size() and scenery_foot(props[next_prop]).y <= foot_y:
			draw_wasteland_prop(props[next_prop])
			next_prop += 1
		draw_unit_card(u,tile,font)
	while next_prop < props.size():
		draw_wasteland_prop(props[next_prop])
		next_prop += 1
	draw_projectiles()
	# Target warning uses the displayed state, so it follows event playback.
	for u in drawing_units:
		if Rules.surrounded_by(u,"human" if u.team == "undead" else "undead",shown.units):
			var card := unit_card_rect(Rect2(unit_screen_position(u),cell_size()))
			var marker := Vector2(card.end.x+9,card.position.y+17)
			draw_circle(marker-Vector2(0,7),13,Color(0.12,0.02,0.03,0.95))
			draw_string(font,marker-Vector2(6,0),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,27,Color("ff253b"))
	# Bars stay readable even where a foreground portrait overlaps a rear unit.
	var turn_labels := unit_turn_labels()
	for u in drawing_units:
		draw_unit_bars(u,unit_card_rect(Rect2(unit_screen_position(u),cell_size())),font,turn_labels.get(u.id,""))
	if elapsed < opening_until or Time.get_ticks_msec() < maxi(last_death_until,last_morale_until): draw_battle_dialogue(font)
	draw_damage_numbers(font)
	if not busy and mode in ["", "MOVE"] and reachable.has(hover):
		var text := "%d%s" % [reachable[hover].size(), "AP"]
		var cursor := get_local_mouse_position()+Vector2(16,-20)
		draw_rect(Rect2(cursor-Vector2(5,19),Vector2(110,28)),Color(0.02,0.04,0.06,0.95))
		draw_string(font,cursor,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)

func scenery_foot(prop: Dictionary) -> Vector2:
	return project_grid(Vector2(Rules.cell(prop.position))+Vector2(0.5,0.5))

func draw_wasteland_prop(prop: Dictionary):
	var spec: Array = WASTELAND_ART[prop.kind]
	var region: Rect2 = spec[0]
	var factor: float = spec[2]/region.size.y
	var foot := scenery_foot(prop)
	var anchor: Vector2 = spec[1]-region.position
	var rect := Rect2(foot-anchor*factor,region.size*factor)
	draw_texture_rect_region(WASTELAND_PROPS,rect,region)

func unit_screen_position(u: Dictionary) -> Vector2:
	if u.id == motion_id: return portrait_origin(motion_from.lerp(motion_to,progress))
	return portrait_origin(Vector2(Rules.cell(u.position)))

func ordered_visible_units() -> Array:
	var result: Array = shown.units.filter(func(u): return u.alive)
	result.sort_custom(func(a,b):
		var pa := unit_screen_position(a)
		var pb := unit_screen_position(b)
		return pa.y < pb.y if not is_equal_approx(pa.y,pb.y) else pa.x < pb.x)
	return result

func unit_card_rect(tile: Rect2) -> Rect2:
	# Footprint belongs to the tile; the upright body extends into the row behind it.
	# Include the foreground card/bars and the shortest portrait pose, not just
	# portrait-to-portrait overlap. Reserve 3 px for animation and outlines.
	var shortest_pose_ratio := 585.0/600.0
	var allowed_height := (tile.size.y-3.0-MAX_UNIT_OCCLUSION*shortest_pose_ratio*25.0)/(1.0-MAX_UNIT_OCCLUSION*shortest_pose_ratio)
	var size := Vector2(72.0,minf(unit_visual_height,allowed_height)*0.8)
	return Rect2(Vector2(tile.get_center().x-size.x/2,tile.position.y+tile.size.y*0.85-size.y),size)

func portrait_kind(u: Dictionary) -> String:
	if u.corpse: return ""
	var archetype := str(u.type).trim_prefix("hollow_").trim_prefix("bound_")
	return archetype if archetype in ["zombie","vagrant","scavenger","pale_lady"] or UndeadArt.PORTRAITS.has(archetype) else ""

func follower_art_rect(body: Rect2, region: Rect2, kind := "", ground_anchor := Vector2(-1,-1), ground_gap := 0.0, reference_height := 0.0) -> Rect2:
	var factor := minf(body.size.y/region.size.y,body.size.x/region.size.x)
	if kind in ["skeleton","skeleton_bow","skeleton_spear"]:
		# Match standing height and give the bow extra horizontal room.
		factor = minf(body.size.y,body.size.x*0.92)/(reference_height if reference_height > 0.0 else region.size.y)
	var size := region.size*factor
	if region.has_point(ground_anchor):
		var foot := Vector2(body.get_center().x,body.end.y+ground_gap)
		return Rect2(foot-(ground_anchor-region.position)*factor,size)
	return Rect2(Vector2(body.get_center().x-size.x/2,body.end.y-size.y),size)

func portrait_frame(kind: String, attacking: bool) -> Resource:
	var portrait: Resource = UndeadArt.PORTRAITS.get(kind)
	if portrait != null and attacking and portrait.attack_pose != null: return portrait.attack_pose
	return portrait

func draw_follower_portrait(u: Dictionary, body: Rect2, kind: String, canvas: CanvasItem = self):
	var texture: Texture2D = ZOMBIE_ART if kind == "zombie" else VAGRANT_ART
	var region: Rect2 = ZOMBIE_REGION if kind == "zombie" else VAGRANT_REGION
	if kind == "pale_lady":
		texture = LADY_IDLE_ART
		region = LADY_IDLE_REGION
	elif kind == "scavenger":
		texture = SCAVENGER_ART
		region = SCAVENGER_REGION
	var silhouette: Array = VAGRANT_OUTLINE if kind == "vagrant" else []
	var ground_anchor := Vector2(-1,-1)
	var reference_height := 0.0
	var attacking: bool = canvas == self and u.get("id","") == actor_effect
	var pose: Resource = portrait_frame(kind,attacking)
	if pose != null:
		texture = pose.texture
		region = pose.region
		silhouette = Array(pose.outline)
		if canvas == self: ground_anchor = pose.ground_anchor
		reference_height = pose.reference_height
	var art := follower_art_rect(body,region,kind,ground_anchor,2.0,reference_height)
	if pose != null:
		var reduced_size: Vector2 = art.size*pose.display_scale
		art = Rect2(Vector2(art.get_center().x-reduced_size.x/2,art.end.y-reduced_size.y),reduced_size)
	if kind == "scavenger" and not UndeadArt.PORTRAITS.has(kind):
		var shrink := art.size*0.13
		art.position += Vector2(shrink.x/2,shrink.y)
		art.size -= shrink
	if attacking and reference_height <= 0.0: art.position.y -= absf(sin(progress*PI*2))*2
	if u.has("id") and u.id == hit_effect: art.position.x += sin(progress*PI*8)*2
	var tint := Color(1,0.55,0.55) if u.has("id") and u.id == hit_effect else Color.WHITE
	# Normalize source facing so each army looks toward its opponents.
	var source_faces_left: bool = pose != null and pose.faces_left
	var facing := -1.0 if (u.team != "undead") != source_faces_left else 1.0
	var pivot_x := body.get_center().x if region.has_point(ground_anchor) else art.get_center().x
	var origin := Vector2(pivot_x*(1.0-facing),0)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	for point in silhouette:
		points.append(art.position+(point-region.position)*(art.size/region.size))
		uvs.append(point/Vector2(texture.get_size()))
	if canvas == self and int(u.get("blessing",0)) > 0:
		var phase := blessing_phase(u.id)
		var flash := smoothstep(0.32,0.57,phase)*(1.0-smoothstep(0.57,0.91,phase))
		var breath := 0.5+0.5*sin(elapsed*2.8)
		for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var halo := Color(0.60,0.44,0.76,0.27+0.48*flash+0.08*breath)
			draw_set_transform(origin+direction*(2.0+2.8*flash),0,Vector2(facing,1))
			paint_portrait(canvas,texture,art,region,points,uvs,halo)
		tint = tint.lerp(Color("e5d4f9"),0.12+0.36*flash)
	canvas.draw_set_transform(origin,0,Vector2(facing,1))
	paint_portrait(canvas,texture,art,region,points,uvs,tint)
	canvas.draw_set_transform(Vector2.ZERO)

func paint_portrait(canvas: CanvasItem, texture: Texture2D, art: Rect2, region: Rect2, points: PackedVector2Array, uvs: PackedVector2Array, tint: Color):
	if points.is_empty():
		canvas.draw_texture_rect_region(texture,art,region,tint)
	else:
		canvas.draw_polygon(points,PackedColorArray([tint]),uvs,texture)

func blessing_phase(id: String) -> float:
	var age := Time.get_ticks_msec()-int(blessing_flashes.get(id,-BLESSING_FLASH_MS))
	return clampf(float(age)/BLESSING_FLASH_MS,0.0,1.0)

func draw_blessing_convergence(body: Rect2, phase: float):
	var chest := body.position+body.size*Vector2(0.5,0.49)
	var ink := Color("e3c4f2")
	for i in 5:
		var side := -1.0 if i%2 == 0 else 1.0
		var travel := clampf((phase-float(i)*0.038)/0.49,0.0,1.0)
		if travel <= 0.0 or travel >= 1.0: continue
		var ribbon := PackedVector2Array()
		var start := body.get_center()+Vector2(side*(33.0+3.0*i),17.0+3.0*i)
		for j in 9:
			var t := clampf(travel-(8-j)*0.046,0.0,1.0)
			var point := start.cubic_interpolate(chest,start+Vector2(side*90,-4),chest+Vector2(-side*84,-58),t)
			ribbon.append(point)
		var opacity := sin(travel*PI)
		draw_polyline(ribbon,Color(0.27,0.12,0.39,opacity*0.65),6,true)
		draw_polyline(ribbon,Color(ink,opacity*0.88),2,true)
		draw_circle(ribbon[-1],2.1,Color("f8e8ff")*Color(1,1,1,opacity))
	var ignition := smoothstep(0.43,0.62,phase)*(1.0-smoothstep(0.62,0.86,phase))
	if ignition > 0.0:
		draw_circle(chest,9.0*ignition,Color(0.75,0.51,0.89,0.26*ignition))
		draw_circle(chest,3.7*ignition,Color(0.96,0.88,1.0,0.84*ignition))

func draw_unit_card(u: Dictionary, tile: Rect2, font: Font):
	var card := unit_card_rect(tile)
	var color := Color("7cddd5") if u.team == "undead" else Color("edb953")
	if u.corpse: color = Color("969c9e")
	var foot := Vector2(card.get_center().x,card.end.y)
	var blessed := int(u.get("blessing",0)) > 0
	var phase := blessing_phase(u.id) if blessed else 1.0
	draw_set_transform(foot,0,Vector2(1,0.25))
	draw_circle(Vector2.ZERO,25,Color(0.02,0.04,0.05,0.65))
	draw_arc(Vector2.ZERO,27,0,TAU,48,color,2,true)
	if u.id == selected: draw_arc(Vector2.ZERO,30,0,TAU,48,Color("d9f6ff"),3,true)
	draw_set_transform(Vector2.ZERO)
	if portrait_kind(u).is_empty():
		draw_rect(card,Color(0.06,0.11,0.12,0.75))
		draw_rect(card,color,false,1.5)
	if trait_glows.has(u.id) and not u.get("morale_collapsed",false):
		var glow: Color = trait_glows[u.id]
		draw_rect(card,Color(glow,0.2+0.05*sin(elapsed*3)))
	var status_space := 2.0
	var body := Rect2(card.position+Vector2(5,23),Vector2(card.size.x-10,card.size.y-23-status_space))
	if not portrait_kind(u).is_empty():
		draw_follower_portrait(u,body,portrait_kind(u))
	else:
		var label := "尸体" if u.corpse else (Rules.follower_prefix(u) if u.team == "undead" else "敌军")
		draw_string(font,Vector2(body.get_center().x-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x/2,body.position.y+13),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,color)
		if u.braced or u.protecting:
			draw_string(font,Vector2(body.position.x,body.end.y-2),"架镰" if u.braced else "护卫",HORIZONTAL_ALIGNMENT_LEFT,body.size.x,10,Color.WHITE)
	if blessed and phase < 1.0: draw_blessing_convergence(body,phase)
	if u.id == hit_effect or u.id == protected_effect:
		draw_rect(body,Color(RED if u.id == hit_effect else Color.WHITE,0.2))
	if u.get("morale_collapsed",false):
		var flag := card.position+Vector2(7,25)
		draw_line(flag,flag+Vector2(0,12),Color.WHITE,1)
		draw_colored_polygon(PackedVector2Array([flag,flag+Vector2(9,2),flag+Vector2(0,6)]),Color.WHITE)
	if not u.corpse:
		draw_set_transform(Vector2(card.get_center().x,card.end.y-13),0,Vector2.ONE*0.7)
		draw_status_icons(u,Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)

func unit_bar_rects(_u: Dictionary, card: Rect2) -> Array[Rect2]:
	var width := minf(78.0,card.size.x-8.0)
	var left := card.get_center().x-width/2
	return [Rect2(left,card.position.y+3, width,10),Rect2(left,card.position.y+15,width,4)]

func horizontal_bar_fill(bar: Rect2, value: float, maximum: float) -> Rect2:
	return Rect2(bar.position,Vector2(bar.size.x*clampf(value/maxf(1,maximum),0,1),bar.size.y))

func unit_turn_labels() -> Dictionary:
	var living := {}
	for u in shown.units:
		if u.alive and not u.corpse: living[u.id] = u
	var labels := {}
	var confidant_rank := 0
	var servant_rank := 0
	for id in shown.undead_order:
		if not living.has(id): continue
		if living[id].get("autonomous",false):
			servant_rank += 1
			labels[id] = str(servant_rank)
		else:
			confidant_rank += 1
			labels[id] = str(confidant_rank)
	var enemy_rank := 0
	for id in shown.human_order:
		if not living.has(id): continue
		enemy_rank += 1
		labels[id] = str(enemy_rank)
	return labels

func draw_unit_bars(u: Dictionary, card: Rect2, font: Font, turn_label: String):
	if not u.corpse:
		const ORDER_SIZE := 19
		var order_width := font.get_string_size(turn_label,HORIZONTAL_ALIGNMENT_LEFT,-1,ORDER_SIZE).x
		var prefix_width := 0.0 if turn_label.is_empty() else order_width+5.0
		var name_size := 13
		var name_width := font.get_string_size(u.name,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size).x
		while prefix_width+name_width > 112.0 and name_size > 10:
			name_size -= 1
			name_width = font.get_string_size(u.name,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size).x
		var width := prefix_width+name_width
		var left := card.get_center().x-width/2
		var baseline := card.position.y-3
		var label_height := 20.0 if not turn_label.is_empty() else 14.0
		draw_rect(Rect2(left-4,baseline-label_height,width+8,label_height+4),Color(0.035,0.06,0.07,0.9))
		if not turn_label.is_empty():
			var order_color := Color("f27472")
			if u.team == "undead":
				order_color = Color("91a9c2") if u.get("autonomous",false) else Color("58e6e5")
			draw_string(font,Vector2(left,baseline),turn_label,HORIZONTAL_ALIGNMENT_LEFT,-1,ORDER_SIZE,order_color)
		var name_color := Color("c2eee7") if u.team == "undead" else Color("ffe4b2")
		draw_string(font,Vector2(left+prefix_width,baseline),u.name,HORIZONTAL_ALIGNMENT_LEFT,-1,name_size,name_color)
	var bars := unit_bar_rects(u,card)
	var hp_bar: Rect2 = bars[0]
	draw_rect(hp_bar.grow(1),Color("10191b"))
	draw_rect(hp_bar,Color("38282b"))
	draw_rect(horizontal_bar_fill(hp_bar,u.hp,u.max_hp),Color("bd5358"))
	var hp := "%d/%d" % [u.hp,u.max_hp]
	# HP and morale stay above the portrait, with ordinary horizontal text.
	draw_set_transform(hp_bar.get_center())
	draw_string(font,Vector2(-font.get_string_size(hp,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x/2,3),hp,HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if u.has("morale") and not u.corpse:
		var bar: Rect2 = bars[1]
		draw_rect(bar.grow(1),Color("10191b"))
		draw_rect(bar,Color("343a3b"))
		draw_rect(horizontal_bar_fill(bar,u.morale,u.max_morale),Color("eeeae0"))

func show_damage_number(event: Dictionary):
	var loss := int(event.get("hp_loss",0))
	if loss <= 0: return
	for target in event.state.units:
		if target.id != event.target: continue
		damage_numbers.append({"cell":Rules.cell(target.position),"loss":loss,"start":Time.get_ticks_msec()})
		return

func draw_damage_numbers(font: Font):
	const FONT_SIZE := 24
	var now := Time.get_ticks_msec()
	for number in damage_numbers:
		var time := float(now-int(number.start))/DAMAGE_NUMBER_MS
		if time >= 1.0: continue
		var tile := Rect2(portrait_origin(Vector2(number.cell)),cell_size())
		var card := unit_card_rect(tile)
		var text := "-%d" % number.loss
		var text_width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x
		var baseline := Vector2(card.get_center().x-text_width/2,card.position.y-27-36*ease(time,0.65))
		var opacity := 1.0-smoothstep(0.45,1.0,time)
		draw_string_outline(font,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,5,Color(0.12,0.025,0.035,opacity))
		draw_string(font,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,Color(1.0,0.55,0.49,opacity))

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
		var anchor := unit_screen_position(u)+Vector2(cell_size().x/2,0)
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
	if u.get("rooted",false): result.append({"kind":"rooted","count":1,"color":Color("94b6df")})
	if u.get("stunned",false): result.append({"kind":"stunned","count":1,"color":Color("ffe778")})
	return result

func draw_status_icons(u: Dictionary, origin: Vector2):
	var statuses := negative_statuses(u)
	if int(u.get("blessing",0)) > 0: statuses.push_front({"kind":"blessing","color":Color("dec5ed")})
	if statuses.is_empty(): return
	var font := ThemeDB.fallback_font
	var left := origin.x-float(statuses.size()-1)*9.0
	for i in statuses.size():
		var entry: Dictionary = statuses[i]
		var at := Vector2(left+i*18,origin.y)
		var ink: Color = entry.color
		draw_style_box(status_style(),Rect2(at+Vector2(-8,-8),Vector2(16,25 if entry.has("count") else 16)))
		match entry.kind:
			"blessing":
				draw_colored_polygon(PackedVector2Array([at+Vector2(-7,-2),at+Vector2(-6,-5),at+Vector2(-3,-5),at+Vector2(-1,-3),at+Vector2(1,-5),at+Vector2(3,-5),at+Vector2(4,-2),at+Vector2(-1,5)]),ink)
				draw_line(at+Vector2(5,4),at+Vector2(5,-2),ink,1.5,true)
				draw_polyline(PackedVector2Array([at+Vector2(3,0),at+Vector2(5,-3),at+Vector2(7,0)]),ink,1.5,true)
			"wounds":
				# Blood drop.
				draw_colored_polygon(PackedVector2Array([at+Vector2(0,-7),at+Vector2(-5,0),at+Vector2(-3,4),at+Vector2(3,4),at+Vector2(5,0)]),ink)
				draw_line(at+Vector2(-2,0),at+Vector2(-1,2),Color.WHITE,1.2,true)
			"bruises":
				draw_colored_polygon(PackedVector2Array([at+Vector2(-6,1),at+Vector2(-2,-6),at+Vector2(1,-7),at+Vector2(0,-3),at+Vector2(-4,2)]),ink)
				draw_line(at+Vector2(-7,0),at+Vector2(-3,3),ink,1.5,true)
				draw_line(at+Vector2(-6,2),at+Vector2(-7,5),ink,1.5,true)
				draw_line(at+Vector2(4,-4),at+Vector2(4,4),ink,1.7,true)
				draw_polyline(PackedVector2Array([at+Vector2(1,1),at+Vector2(4,4),at+Vector2(7,1)]),ink,1.7,true)
			"disarmed":
				# Sword crossed out.
				draw_line(at+Vector2(-4,5),at+Vector2(4,-5),ink,2.2,true)
				draw_line(at+Vector2(-5,0),at+Vector2(0,4),ink,1.6,true)
				draw_line(at+Vector2(-5,-5),at+Vector2(5,5),Color("ff756b"),2,true)
			"rooted":
				draw_rect(Rect2(at+Vector2(-5,-1),Vector2(10,7)),ink,false,1.6)
				draw_arc(at+Vector2(0,-1),4,PI,TAU,12,ink,1.6,true)
			"stunned":
				# Four-point daze star.
				draw_colored_polygon(PackedVector2Array([at+Vector2(0,-7),at+Vector2(2,-2),at+Vector2(6,0),at+Vector2(2,2),at+Vector2(0,6),at+Vector2(-2,2),at+Vector2(-6,0),at+Vector2(-2,-2)]),ink)
		if entry.has("count"):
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
	var route = flow.card("路线一 · 荒野", "11个节点：集结、战斗、祭坛与商店。\n冥王使徒独自出发，在节点1选择3僵尸或2食尸鬼。",columns)
	flow.button("start","开始游戏",show_opening_story,route)
	if campaign != null and campaign.route_id == 1:
		flow.button("continue","继续"+campaign.route_name,resume_campaign,route)
	var route_two = flow.card("路线二 · 雾中猎场", "5轮集结与战斗，共10个节点。\n开局二选一，后续三选一，每组两名随机一阶亡灵；战后随机复生两名参战敌人。",columns)
	flow.button("start_route_two","开始路线二",start_campaign.bind(2),route_two)
	if campaign != null and campaign.route_id == 2:
		flow.button("continue_route_two","继续路线二",resume_campaign,route_two)
	var route_three = flow.card("路线三 · 荒野歧途","12层分支地图 · 4–6场战斗\n树林、宝箱与墓穴；终点挑战捕人者·戈尔。",flow.row())
	flow.button("start_route_three","开始路线三",start_campaign.bind(3),route_three)
	if campaign != null and campaign.route_id == 3:
		flow.button("continue_route_three","继续路线三",resume_campaign,route_three)
	var tests = flow.card("测试关卡", "独立战斗，不影响路线进度、队伍。",columns)
	flow.button("tests","进入测试关卡",show_tests,tests)
	flow.label("开始新游戏会重新建立队伍。当前路线进度保存在本次运行中。",15,Color("829696"))

func show_opening_story():
	if flow_layer.has_node("OpeningStory"): return
	play_music(ACT1_BGM)
	var story = preload("res://scripts/OpeningStory.gd").new()
	story.name = "OpeningStory"
	story.finished.connect(start_campaign.bind(1))
	flow_layer.add_child(story)

func start_campaign(selected_route := 1):
	campaign = preload("res://scripts/RouteThree.gd").new() if selected_route == 3 else Campaign.new(selected_route)
	campaign_mode = true
	level = 101
	install_battle(campaign.start_new())

func resume_campaign():
	if campaign == null: return
	campaign_mode = true
	level = 100 + campaign.stage
	show_route_state()

const MAGGOT_TEST_FIRST := 9
const SKELETON_TEST := 15
const TIER_ONE_TEST_ENEMIES := {"scavenger":"拾荒者","vagrant":"流民","dog":"恶犬"}

func maggot_test_pairs() -> Array:
	var pairs := []
	var enemies := TIER_ONE_TEST_ENEMIES.keys()
	for first in enemies.size():
		for second in range(first,enemies.size()):
			pairs.append([enemies[first],enemies[second]])
	return pairs

func maggot_test_setup(destination: int, pair: Array) -> Dictionary:
	return {
		"name":"双蛆测试 · %s＋%s" % [TIER_ONE_TEST_ENEMIES[pair[0]],TIER_ONE_TEST_ENEMIES[pair[1]]],
		"width":12,"height":10,"obstacles":[],"seed":1200+destination,
		"units":[
			{"id":"pale_lady","type":"pale_lady","team":"undead","autonomous":false,"position":[3,5]},
			{"id":"maggot_0","type":"hollow_maggot","team":"undead","autonomous":true,"position":[5,4]},
			{"id":"maggot_1","type":"hollow_maggot","team":"undead","autonomous":true,"position":[5,6]},
			{"id":"bandit_0","type":pair[0],"team":"human","faction":"bandit","position":[7,4]},
			{"id":"bandit_1","type":pair[1],"team":"human","faction":"bandit","position":[7,6]},
		]
	}

func skeleton_test_setup() -> Dictionary:
	var route = preload("res://scripts/RouteThree.gd").new()
	var seed_value := randi()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var enemies := {}
	for tier in 2:
		var pool: Array = route.ENEMY_POOLS[tier]
		for count in [4,2][tier]:
			var kind: String = pool[rng.randi_range(0,pool.size()-1)]
			enemies[kind] = int(enemies.get(kind,0))+1
	var entries: Array = [
		{"id":"pale_lady","type":"pale_lady","team":"undead","autonomous":false,"position":[3,7]},
	]
	var kinds := ["hollow_skeleton","hollow_skeleton_bow","hollow_skeleton_spear"]
	var rows := [[5,9],[4,10],[6,8]]
	for kind_index in kinds.size():
		for row in rows[kind_index]:
			entries.append({"id":"skeleton_%d" % row,"type":kinds[kind_index],"team":"undead","autonomous":true,"position":[5,row]})
	entries.append_array(route.scattered_bandit_deployment(enemies,15,seed_value))
	return {"name":"三种骷髅混编 · 随机强盗","width":20,"height":15,"obstacles":[],"seed":seed_value,"units":entries}

func show_tests():
	play_music(MENU_BGM)
	flow.reset("测试关卡", "战斗测试", "")
	var wasteland = flow.card("荒野断路","三种骷髅随冥王使徒迎战强盗，枯树、板车和破栅栏会挡路。")
	flow.button("test16","开始荒野场景测试",start_test.bind(16),wasteland)
	var skeletons = flow.card("三种骷髅混编","冥王使徒，钩镰、弓箭、矛盾骷髅各 2 名\n敌方每次开战随机抽取 2 名Ⅱ阶、4 名Ⅰ阶强盗。")
	flow.button("test%d" % SKELETON_TEST,"开始三种骷髅混编测试",start_test.bind(SKELETON_TEST),skeletons)
	flow.button("formation_test%d" % SKELETON_TEST,"调整站位",open_test_formation.bind(SKELETON_TEST),skeletons)
	var columns = flow.row()
	for destination in [7,8]:
		var setup := read_test_setup(destination)
		var party: Array = setup.units.filter(func(u): return u.team == "undead")
		var enemies: Array = setup.units.filter(func(u): return u.team == "human")
		var title := "原通关阵容一 · 新Boss敌阵" if destination == 7 else "原通关阵容二 · 新Boss敌阵"
		var card = flow.card(title,"己方%d名 · 敌方%d名\n献祭石每场%d次 · 保留原通关强化\n观察血钩拖人后，强盗是否包围并集火。" % [party.size(),enemies.size(),setup.resurrection_limit],columns)
		flow.button("test%d" % destination,"开始Boss测试",start_test.bind(destination),card)
		flow.button("formation_test%d" % destination,"调整站位",open_test_formation.bind(destination),card)
	var maggots = flow.card("双蛆对战","冥王使徒率领2只巨大的蛆，对战2名Ⅰ阶强盗。")
	var matchups := GridContainer.new()
	matchups.columns = 3
	matchups.add_theme_constant_override("h_separation",12)
	matchups.add_theme_constant_override("v_separation",8)
	maggots.add_child(matchups)
	var pairs := maggot_test_pairs()
	for index in pairs.size():
		var destination := MAGGOT_TEST_FIRST+index
		var pair: Array = pairs[index]
		var label := "%s＋%s" % [TIER_ONE_TEST_ENEMIES[pair[0]],TIER_ONE_TEST_ENEMIES[pair[1]]]
		var button = flow.button("test%d" % destination,label,start_test.bind(destination),matchups)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.button("back","返回主菜单",show_main_menu)

func open_test_formation(destination: int):
	if not test_formations.has(destination):
		var editor := Campaign.new()
		if destination in [7,8,SKELETON_TEST]: editor.route_id = 2
		editor.state = "camp"
		var setup := read_test_setup(destination)
		for unit in setup.units:
			if unit.team == "undead":
				editor.roster.append(unit)
				# Match the test's flank deployment when opening the editor.
				editor.formation[unit.id] = int(unit.position[1])-(1 if editor.route_id >= 2 else 0)
		test_formations[destination] = editor
	formation_campaign = test_formations[destination]
	formation_test_level = destination
	selected_formation_id = ""
	formation_dirty = false
	show_formation()

func read_test_setup(destination: int) -> Dictionary:
	if destination == SKELETON_TEST: return skeleton_test_setup()
	if destination >= MAGGOT_TEST_FIRST:
		var pairs := maggot_test_pairs()
		var index := destination-MAGGOT_TEST_FIRST
		if index < pairs.size(): return maggot_test_setup(destination,pairs[index])
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/level_%02d.json" % destination))

func configured_test_setup(destination: int) -> Dictionary:
	if not test_formations.has(destination):
		return read_test_setup(destination) if destination >= MAGGOT_TEST_FIRST else {}
	var setup := read_test_setup(destination)
	var editor: Campaign = test_formations[destination]
	var positions := editor.formation_positions()
	setup.units = setup.units.filter(func(u): return u.team != "undead" or positions.has(u.id))
	for unit in setup.units:
		if positions.has(unit.id):
			unit.position = positions[unit.id]
			setup.height = maxi(int(setup.height),int(unit.position[1])+1)
	return setup

func start_test(destination: int):
	campaign_mode = false
	level = destination
	restart()

func show_route_state():
	if campaign == null: return
	level = 100+campaign.stage
	match campaign.state:
		"battle": install_battle(campaign.battle)
		"map": show_route_map()
		"event": show_route_event()
		"reward": show_rewards()
		"defeated": show_defeat()
		"choice","relic","shop": show_route_node()
		"complete": show_completion()
		_: show_camp()

func show_relic_summary(parent: Node = null):
	if campaign.route_id >= 2: return
	var card = flow.card("遗物 %d/3" % campaign.relics.size(),"同名不重复、不叠加。" if not campaign.relics.is_empty() else "尚未获得遗物",parent)
	for key in campaign.relics:
		var relic: Dictionary = campaign.relic_definitions[key]
		flow.label(relic.name,20,Color("d6c18b"),card)
		flow.label(relic.description,16,Color("bbc8c7"),card)

func show_route_node():
	play_music(ACT1_BGM)
	var node: Dictionary = campaign.node()
	flow.reset(campaign.route_name+" / 第%d节点" % campaign.stage,node.title,"新增随从均为无主；超出出战名额的单位进入候补，仍可在队伍管理中调整。")
	if campaign.route_id != 3: flow.route_progress(campaign.completed,campaign.stage,campaign.nodes)
	if campaign.pending_relic != "":
		var incoming: String = campaign.pending_relic
		flow.label("遗物已满，请丢弃一件。新获得："+campaign.relic_definitions[incoming].name,22)
		for key in campaign.relics:
			flow.button("discard_"+key,"丢弃 "+campaign.relic_definitions[key].name,func():
				if campaign.accept_relic(key): show_route_state()
			,null,incoming in campaign.relics and key != incoming)
		flow.button("discard_incoming","丢弃新遗物",func():
			if campaign.accept_relic("incoming"): show_route_state())
	elif campaign.state == "shop":
		var columns = flow.row()
		for kind in node.goods:
			var d: Dictionary = campaign.definitions["hollow_"+kind]
			var sold: bool = kind in campaign.shop_bought
			var price: int = campaign.shop_price(kind)
			var title: String = ["Ⅰ阶","Ⅱ阶","Ⅲ阶"][price-1] if campaign.route_id == 3 else d.name
			var card = flow.card(title+(" · 已购买" if sold else ""),"价格：献祭%d名随从 · 每种限购一次" % price,columns)
			add_recruit_bundle(card,{kind:1})
			flow.button("buy_"+kind,"选择支付随从",show_route_payment.bind(kind,[]),card,sold or campaign.roster.size()-1 < price)
		flow.button("advance","离开商店 · 返回地图" if campaign.route_id == 3 else "离开商店 · 前往第10节点",advance_campaign)
	else:
		var columns: Container
		if campaign.route_id == 3:
			var grid := GridContainer.new()
			grid.columns = 3
			grid.add_theme_constant_override("h_separation",18)
			grid.add_theme_constant_override("v_separation",18)
			flow.body.add_child(grid)
			columns = grid
		else:
			columns = flow.row()
		var offers: Array = node.get("offers",[])
		for i in offers.size():
			var title: String = campaign.SYSTEM_NAMES[i] if campaign.route_id == 3 else "获得 "+campaign.bundle_label(offers[i])
			var card = flow.card(title,"悬浮画像查看单位详情",columns)
			add_recruit_bundle(card,offers[i])
			flow.button("choose_%d" % i,"选择此项",func():
				if campaign.choose_followers(i): show_camp()
			,card)
		if campaign.state == "relic":
			var card = flow.card("献祭换遗物","选择3名随从永久献祭，随机获得1件未持有的遗物。与领取僵尸二选一。",columns)
			flow.button("relic_payment","选择3名祭品",show_route_payment.bind("relic",[]),card,campaign.roster.size()<4)
	flow.button("manage","管理队伍",show_team)
	show_relic_summary()
	flow.button("main","返回主菜单",show_main_menu)

func show_route_payment(product: String, selected_ids: Array):
	var resurrection := product == "resurrection"
	var payment_count: int = campaign.resurrection_upgrade_cost() if resurrection else (3 if product == "relic" else campaign.shop_price(product))
	var title: String = "献祭石 · 上限 %d" % campaign.resurrection_limit if resurrection else ("随机遗物" if product == "relic" else campaign.definitions["hollow_"+product].name)
	flow.reset(("献祭石 / 充能" if resurrection else campaign.route_name+" / 献祭支付"),title,"献祭%d名仆从，献祭石每场使用上限永久+1。" % payment_count if resurrection else "选择%d名随从。确认后永久移除这些随从及其强化；冥王使徒不可支付。取消不消耗任何单位。" % payment_count)
	flow.label("已选择 %d/%d" % [selected_ids.size(),payment_count],23,Color("d6c18b"))
	var select_payment := func(id: String):
		var next := selected_ids.duplicate()
		if id in next: next.erase(id)
		elif next.size() < payment_count: next.append(id)
		var scroll_position: int = flow.scroll.scroll_vertical
		show_route_payment(product,next)
		flow.scroll.set_deferred("scroll_vertical",scroll_position)
	if not resurrection:
		var grid := GridContainer.new()
		grid.columns = 3
		flow.body.add_child(grid)
		for member in campaign.roster:
			if member.type == "pale_lady": continue
			var id: String = member.id
			var chosen: bool = id in selected_ids
			flow.button("pay_"+id,("✓ " if chosen else "")+follower_label(member)+" · %d生命" % member.max_hp,
				select_payment.bind(id),grid,not chosen and selected_ids.size() >= payment_count)
	flow.button("confirm_payment","确认献祭%d名随从" % payment_count,func():
		if resurrection:
			if campaign.upgrade_resurrection(selected_ids): show_sacrifice_menu()
			return
		var ok: bool = campaign.sacrifice_for_relic(selected_ids) if product == "relic" else campaign.buy(product,selected_ids)
		if ok: show_route_state()
	,null,not (campaign.can_upgrade_resurrection(selected_ids) if resurrection else campaign.valid_payment(selected_ids,payment_count)))
	flow.button("cancel_payment","取消并返回",func():
		if resurrection: show_sacrifice_menu()
		else: show_route_node()
	)

	if resurrection:
		var can_select := func(member: Dictionary):
			return Campaign.formation_row(member) == 0 and (member.id in selected_ids or selected_ids.size() < payment_count)
		show_sacrifice_roster("pay_",selected_ids,can_select,select_payment)

func show_rewards():
	play_music(ACT1_BGM)
	flow.reset(campaign.route_name+" / 战斗胜利", "战斗结算", "全部参战随从已满血归队，阵亡不会造成永久损失；临时召唤单位已消失。")
	if campaign.route_id != 3: flow.route_progress(campaign.completed,campaign.stage,campaign.nodes)
	if campaign.last_reward.is_empty():
		flow.card("战斗结束","本场没有额外随从奖励。")
	else:
		var rewards = flow.card("已获得仆从","悬浮画像查看随从详情。")
		add_recruit_bundle(rewards,campaign.last_reward)
	for evolution in campaign.last_evolutions: flow.card("蝇王之赐 · 战后进化",str(evolution)+"\n继承献祭词条，新阶段伤害计数归零。")
	flow.button("confirm_rewards",campaign.route_name+"通关" if campaign.stage == campaign.last_stage else "继续",func():
		if campaign.confirm_rewards(): show_route_state())

func show_camp():
	if campaign.route_id == 3 and campaign.state == "camp" and campaign.completed == campaign.stage and campaign.stage < campaign.last_stage:
		advance_campaign()
		return
	play_music(ACT1_BGM)
	flow.reset(campaign.route_name+" / 节点完成", "整顿队伍", "战斗无永久损耗；主动献祭仍永久消耗随从。队伍管理可调整出战阵型，也可向献祭石献祭。")
	flow.route_progress(campaign.completed,campaign.stage,campaign.nodes)
	var columns = flow.row()
	var team = flow.card("队伍 · %d名随从" % campaign.roster.size(),"出战上限：3亲信（含冥王使徒）、9仆从。\n其余单位留在候补。",columns)
	flow.button("manage","管理队伍",show_team,team)
	if campaign.stage < campaign.last_stage:
		var next: Dictionary = campaign.nodes[str(campaign.stage+1)]
		var card = flow.card("下一节点", "第%d节点 · %s" % [campaign.stage+1,next.title],columns)
		flow.button("advance","继续前进",advance_campaign,card)
	show_relic_summary()
	flow.button("main","返回主菜单",show_main_menu)

func show_completion():
	play_music(ACT1_BGM)
	flow.reset(campaign.route_name, campaign.route_name+"通关", "你已完成全部%d个节点，可查看最终队伍。" % campaign.last_stage)
	flow.route_progress(campaign.last_stage,0,campaign.nodes)
	flow.button("manage","查看最终队伍",show_team)
	show_relic_summary()
	flow.button("main","返回主菜单",show_main_menu)

func advance_campaign():
	campaign.advance()
	show_route_state()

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
	show_team()

func show_formation():
	flow.reset("测试关卡" if formation_test_level > 0 else campaign.route_name+" / 队伍管理","初始布阵","点击兵牌只选中；拖动兵牌调整位置，拖到同排已有兵牌的格子可交换位置。")
	var slots: Array = formation_campaign.formation_slots()
	var by_id := {}
	for member in formation_campaign.roster: by_id[member.id] = member
	for row in 2:
		flow.label("前排 · 仆从" if row == 0 else "后排 · 亲信",19)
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
	if not reserve_names.is_empty(): flow.label("未上场候补 · " + "、".join(reserve_names))
	if formation_test_level > 0:
		flow.button("formation_start","开始测试",start_test.bind(formation_test_level))
		flow.button("formation_back","返回测试关卡",show_tests)
	else:
		flow.button("formation_back","返回队伍",finish_formation)

func click_formation_slot(_row: int, _column: int, id: String):
	selected_formation_id = id
	show_formation()

func move_formation_slot(id: String, row: int, column: int):
	if not formation_campaign.move_formation_member(id,row,column): return
	formation_dirty = true
	selected_formation_id = ""
	if formation_test_level > 0: show_formation()
	else:
		if campaign.state == "battle": install_battle(campaign.retry())
		show_team(id)

func finish_formation():
	if formation_dirty and campaign.state == "battle" and campaign.can_edit_formation():
		install_battle(campaign.retry())
	show_team()

class TeamSlot extends Button:
	var member_id := ""
	var rank := -1
	var in_reserve := false
	var column := -1
	var editable := false
	var drop_member: Callable
	var required := false
	func _get_drag_data(_position: Vector2) -> Variant:
		if not editable or member_id == "": return null
		var preview := Label.new()
		preview.text = text
		set_drag_preview(preview)
		return {"team_member":member_id,"rank":rank,"required":required,"from_reserve":in_reserve}
	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		if data is Dictionary and ((in_reserve and data.get("required",false)) or (required and data.get("from_reserve",false))): return false
		return editable and data is Dictionary and data.has("team_member") and (in_reserve or data.get("rank",-2) == rank) and data.team_member != member_id
	func _drop_data(_position: Vector2, data: Variant):
		drop_member.call(str(data.team_member),-1 if in_reserve else rank,column)

var team_selection := ""

func team_slot(parent: Node, member: Dictionary, rank: int, column: int) -> Button:
	var slot := TeamSlot.new()
	slot.member_id = str(member.get("id",""))
	slot.required = member.get("type","") == "pale_lady"
	slot.rank = Campaign.formation_row(member) if not member.is_empty() else rank
	slot.in_reserve = rank < 0
	slot.column = column
	slot.editable = campaign.can_edit_formation()
	slot.drop_member = move_team_member
	configure_roster_card(slot,member,-1 if slot.in_reserve else column,slot.member_id != "" and slot.member_id == team_selection)
	slot.tooltip_text += "\n拖至同类出战格上场或换位；拖至候补区下场。"
	parent.add_child(slot)
	if slot.in_reserve: slot.pressed.connect(click_team_reserve.bind(slot.member_id))
	else: slot.pressed.connect(click_team_position.bind(rank,column,slot.member_id))
	flow.buttons["team_%d_%d_%s" % [rank,column,slot.member_id]] = slot
	return slot

func configure_roster_card(slot: Button, member: Dictionary, column: int, selected: bool):
	slot.custom_minimum_size = Vector2(68,70)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.add_theme_font_size_override("font_size",13)
	slot.clip_text = true
	var text := "+" if column < 0 else str(column+1)
	if not member.is_empty():
		var current: Dictionary = campaign.battle.unit(member.id) if campaign.state == "battle" and campaign.battle != null else {}
		var hp: int = current.get("hp",member.hp)
		text = "%s\n%s\n%d/%d" % ["亲信" if Campaign.formation_row(member) == 1 else "仆从",campaign.definitions[member.type].name,hp,member.max_hp]
	slot.text = text
	slot.tooltip_text = text
	var style := StyleBoxFlat.new()
	style.bg_color = Color("242820") if column < 0 else Color("1b302e")
	style.border_color = Color("b49a63") if selected else Color("526054")
	style.set_border_width_all(2 if selected else 1)
	style.set_corner_radius_all(4)
	slot.add_theme_stylebox_override("normal",style)

func sacrifice_roster_card(parent: Node, member: Dictionary, column: int, key_prefix: String, selected_ids: Array, can_select: Callable, select_member: Callable):
	var slot := Button.new()
	var id := str(member.get("id",""))
	configure_roster_card(slot,member,column,id != "" and id in selected_ids)
	slot.disabled = member.is_empty() or not can_select.call(member)
	if id != "":
		var disabled_style: StyleBoxFlat = slot.get_theme_stylebox("normal").duplicate()
		disabled_style.bg_color = disabled_style.bg_color.darkened(0.4)
		slot.add_theme_stylebox_override("disabled",disabled_style)
		slot.tooltip_text += "\n当前不可选为祭品" if slot.disabled else "\n点击选择或取消"
		if not slot.disabled:
			slot.pressed.connect(select_member.bind(id))
		flow.buttons[key_prefix+id] = slot
	parent.add_child(slot)

func show_sacrifice_roster(key_prefix: String, selected_ids: Array, can_select: Callable, select_member: Callable):
	var slots: Array = campaign.formation_slots()
	for rank in [0,1]:
		var count: int = Campaign.FORMATION_COLUMNS-slots[rank].count("")
		flow.label(("亲信 · 后排" if rank == 1 else "仆从 · 前排")+"  %d/%d" % [count,Campaign.DEPLOYMENT_LIMITS[rank]],19,Color("d6c18b"))
		var grid := GridContainer.new()
		grid.columns = Campaign.FORMATION_COLUMNS
		grid.add_theme_constant_override("h_separation",5)
		flow.body.add_child(grid)
		for column in Campaign.FORMATION_COLUMNS:
			sacrifice_roster_card(grid,campaign.trait_member(slots[rank][column]),column,key_prefix,selected_ids,can_select,select_member)
	var reserves: Array = campaign.reserve_members()
	var stash = flow.card("候补随从 · %d人" % reserves.size(),"点击兵牌选择祭品。")
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	stash.add_child(grid)
	for id in campaign.reserve_slots():
		sacrifice_roster_card(grid,campaign.trait_member(id),-1,key_prefix,selected_ids,can_select,select_member)

func move_team_member(id: String, rank: int, column: int):
	var changed: bool = campaign.bench_member(id,column) if rank < 0 else campaign.move_formation_member(id,rank,column)
	if changed and campaign.state == "battle": install_battle(campaign.retry())
	show_team(id)

func click_team_position(_rank: int, _column: int, id: String):
	show_team(id)

func click_team_reserve(id: String):
	show_team(id)

func show_team(id: String = ""):
	if campaign == null or not campaign_mode:
		flow.reset("测试关卡", "队伍管理仅用于正式路线", "测试战斗不生成永久队伍。")
		flow.button("back","返回战斗",func(): flow.hide())
		return
	team_selection = id
	flow.reset(campaign.route_name+" / 队伍管理", "亡者名册", "上方调整出战位置，下方存放候补。点击只选择兵牌；拖动才会移动或交换同类单位，战斗开始行动后锁定布阵。")
	var toolbar = flow.row()
	flow.button("back","返回战斗" if campaign.state == "battle" else "返回旅程",func():
		if campaign.state == "battle": flow.hide()
		else: show_route_state()
	,toolbar)
	flow.buttons["formation_back"] = flow.buttons.back
	flow.button("sacrifice_entry","献祭",show_sacrifice_menu,toolbar,not campaign.can_attribute())
	flow.button("formation","调整站位：拖动兵牌",open_formation,toolbar,not campaign.can_edit_formation())
	var count_label = flow.label("队伍 %d人 · 出战最多12人" % campaign.roster.size(),18,Color("d6c18b"))
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slots: Array = campaign.formation_slots()
	for rank in [0,1]:
		var count: int = Campaign.FORMATION_COLUMNS-slots[rank].count("")
		flow.label(("亲信 · 后排" if rank == 1 else "仆从 · 前排")+"  %d/%d" % [count,Campaign.DEPLOYMENT_LIMITS[rank]],19,Color("d6c18b"))
		var grid := GridContainer.new()
		grid.columns = Campaign.FORMATION_COLUMNS
		grid.add_theme_constant_override("h_separation",5)
		flow.body.add_child(grid)
		for column in Campaign.FORMATION_COLUMNS:
			team_slot(grid,campaign.trait_member(slots[rank][column]),rank,column)
	var columns = flow.row()
	show_roster_member_details(columns,campaign.trait_member(id),"选择兵牌查看动作和已有强化。")
	var reserves: Array = campaign.reserve_members()
	var stash = flow.card("候补随从 · %d人" % reserves.size(),"不上场的随从仍保留，可献祭或换入；空格也可接收拖入的出战单位。",columns)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0,235)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stash.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	scroll.add_child(grid)
	var reserve_slots: Array = campaign.reserve_slots()
	for index in reserve_slots.size():
		team_slot(grid,campaign.trait_member(reserve_slots[index]),-1,index)

func show_roster_member_details(parent: Node, chosen: Dictionary, empty_hint: String):
	var info = flow.card("随从详情" if chosen.is_empty() else follower_label(chosen),empty_hint if chosen.is_empty() else "生命 %d/%d" % [chosen.hp,chosen.max_hp],parent)
	info.get_parent().custom_minimum_size.x = 300
	info.get_parent().size_flags_horizontal = Control.SIZE_FILL
	if not chosen.is_empty():
		var d: Dictionary = campaign.member_definition(chosen)
		flow.label("基础伤害%d · %dAP · 速度%d\n%s · %dAP" % [d.damage,d.ap,d.speed,d.normal_name,d.normal_cost],17,Color("bbc8c7"),info)
		if d.has("evolve_to"): flow.label("蝇王之赐：%d/%d次；战后进化为%s" % [int(chosen.get("growth_hits",0)),int(d.evolve_hits),campaign.definitions[d.evolve_to].name],17,Color("bbc8c7"),info)
		if d.has("trait_description"): flow.label(str(d.trait_description),17,Color("d6c18b"),info)
		if Rules.Elite.DESCRIPTIONS.has(d.normal): flow.label(Rules.Elite.DESCRIPTIONS[d.normal],16,Color("bbc8c7"),info)
		for kind in d.get("extra_actions",{}):
			flow.label("%s · %dAP\n%s" % [d.extra_actions[kind].name,d.extra_actions[kind].cost,Rules.Elite.DESCRIPTIONS.get(kind,"")],16,Color("bbc8c7"),info)
		var sacrifice_source := Campaign.Traits.source(str(chosen.type))
		if chosen.type == "pale_lady":
			flow.label("冥王使徒必须上场，不可移入候补、不可献祭",17,Color("bbc8c7"),info)
		elif Campaign.Traits.EFFECTS.has(sacrifice_source):
			flow.label("作为祭品的效果："+str(Campaign.Traits.EFFECTS[sacrifice_source].text),17,Color("d6c18b"),info)
		else:
			flow.label("作为祭品：暂无强化效果",17,Color("bbc8c7"),info)
		flow.label("献祭强化 %d/%d" % [chosen.get("sacrifice_traits",[]).size(),Campaign.Traits.capacity(chosen)],18,Color("d6c18b"),info)
		for key in chosen.get("sacrifice_traits",[]): flow.label(Campaign.Traits.EFFECTS[key].text,16,Color("b9d8d3"),info)

func show_sacrifice_menu():
	if campaign == null or not campaign.can_attribute(): return
	flow.reset("队伍管理 / 献祭","献祭石","")
	var columns = flow.row()
	var charge = flow.card("充能","每场可用%d次。献祭%d名仆从，上限加1。" % [campaign.resurrection_limit,campaign.resurrection_upgrade_cost()],columns)
	flow.button("resurrection_upgrade","充能",show_route_payment.bind("resurrection",[]),charge)
	var attributes = flow.card("强化","将祭品对应的词条赋予选中的随从。",columns)
	flow.button("attribute_entry","强化",open_attribution,attributes)
	var summon = flow.card("召唤","每累计献祭5名随从，选择召唤一位尚未拥有的亲信。当前%d/5。" % campaign.elite_sacrifice_progress,columns)
	flow.button("summon_elite","召唤",show_elite_summoning,summon)
	flow.button("back_sacrifice","返回队伍",func(): show_team(team_selection))

class AttributeSlot extends Button:
	var member_id := ""
	var is_material := false
	var accepts: Callable
	var dropped: Callable
	func _get_drag_data(_position: Vector2) -> Variant:
		if not is_material or member_id == "": return null
		var preview := Label.new()
		preview.text = "献祭材料\n"+text
		set_drag_preview(preview)
		return {"sacrifice_material":member_id}
	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("sacrifice_material") and accepts.call(str(data.sacrifice_material),member_id)
	func _drop_data(_position: Vector2, data: Variant):
		if _can_drop_data(_position,data): dropped.call(str(data.sacrifice_material),member_id)

func can_drop_attribute(donor_id: String, recipient_id: String) -> bool:
	if campaign == null or not campaign.can_attribute() or donor_id == recipient_id: return false
	var donor: Dictionary = campaign.trait_member(donor_id)
	return not donor.is_empty() and donor.type != "pale_lady" and not campaign.trait_member(recipient_id).is_empty() and Campaign.Traits.EFFECTS.has(Campaign.Traits.source(str(donor.type)))

func drop_attribute(donor_id: String, recipient_id: String):
	if can_drop_attribute(donor_id,recipient_id): show_attribution.call_deferred(recipient_id,donor_id)

func attribute_slot(parent: Node, member: Dictionary, column: int, selected_id: String):
	var slot := AttributeSlot.new()
	slot.member_id = str(member.get("id",""))
	slot.accepts = can_drop_attribute
	slot.dropped = drop_attribute
	slot.custom_minimum_size = Vector2(68,70)
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.add_theme_font_size_override("font_size",13)
	slot.clip_text = true
	slot.text = str(column+1) if column >= 0 else "+"
	if not member.is_empty():
		var source := Campaign.Traits.source(str(member.type))
		slot.is_material = member.type != "pale_lady" and Campaign.Traits.EFFECTS.has(source)
		slot.text = "%s\n%s\n%d/%d" % ["亲信" if Campaign.formation_row(member) == 1 else "仆从",campaign.definitions[member.type].name,member.hp,member.max_hp]
		slot.tooltip_text = ("拖到其他单位身上作为强化材料：\n"+str(Campaign.Traits.EFFECTS[source].text)) if slot.is_material else "可接受强化，不能作为献祭材料。"
		slot.pressed.connect(open_attribution.bind(str(member.id)))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("242820") if column < 0 else Color("1b302e")
	style.border_color = Color("b49a63") if slot.member_id == selected_id and selected_id != "" else Color("526054")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	slot.add_theme_stylebox_override("normal",style)
	var hover_style := style.duplicate()
	hover_style.border_color = Color("e4c780")
	hover_style.set_border_width_all(2)
	slot.add_theme_stylebox_override("hover",hover_style)
	parent.add_child(slot)
	if slot.member_id != "": flow.buttons["attribute_unit_"+slot.member_id] = slot

func open_attribution(selected_id: String = ""):
	if campaign == null or not campaign.can_attribute(): return
	flow.reset("献祭石 / 强化", "献祭强化", "将材料随从拖到要强化的单位身上。松开后弹窗确认；这里不会改变出战位置。")
	flow.button("back_attribute_selection","返回献祭",show_sacrifice_menu)
	var slots: Array = campaign.formation_slots()
	for rank in [0,1]:
		flow.label("仆从 · 前排" if rank == 0 else "亲信 · 后排",19,Color("d6c18b"))
		var grid := GridContainer.new()
		grid.columns = Campaign.FORMATION_COLUMNS
		grid.add_theme_constant_override("h_separation",5)
		flow.body.add_child(grid)
		for column in Campaign.FORMATION_COLUMNS:
			attribute_slot(grid,campaign.trait_member(slots[rank][column]),column,selected_id)
	var columns = flow.row()
	show_roster_member_details(columns,campaign.trait_member(selected_id),"点击兵牌查看随从详情，拖动材料到目标身上进行强化。")
	var reserves: Array = campaign.reserve_members()
	var stash = flow.card("候补随从 · %d人" % reserves.size(),"候补也可作为材料或接受强化。",columns)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	stash.add_child(grid)
	for id in campaign.reserve_slots(): attribute_slot(grid,campaign.trait_member(id),-1,selected_id)

func retry_current():
	if busy: return
	if campaign_mode and campaign != null:
		var next = campaign.retry()
		if next != null: install_battle(next)
	else: restart()

func show_defeat():
	play_music(ACT1_BGM)
	flow.reset(campaign.route_name+" / 战败", "旅途在此中断", "可重试本关，恢复本关开战时的队伍；不会重复获得战后奖励。")
	flow.button("retry","重试本关",retry_current)
	flow.button("main","返回主菜单",show_main_menu)

func add_recruit_bundle(parent: Node, bundle: Dictionary):
	var portraits := GridContainer.new()
	portraits.columns = mini(5,bundle.size())
	portraits.add_theme_constant_override("h_separation",10)
	portraits.add_theme_constant_override("v_separation",10)
	parent.add_child(portraits)
	for kind in bundle:
		var portrait := PanelContainer.new()
		add_recruit_portrait(portraits,portrait,"hollow_"+str(kind)," ×%d" % int(bundle[kind]))

func add_recruit_portrait(parent: Node, tile: Control, unit_type: String, suffix: String = ""):
	var d: Dictionary = campaign.definitions[unit_type]
	tile.custom_minimum_size = Vector2(112,142)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lines := PackedStringArray(["%s%s\n生命 %d · 基础伤害 %d · %d AP · 速度 %d" % [d.name,suffix,d.hp,d.damage,d.ap,d.speed],normal_action_text(d)])
	for kind in d.get("extra_actions",{}):
		var action: Dictionary = d.extra_actions[kind]
		lines.append("%s · %dAP\n%s" % [action.name,action.cost,extra_action_description(d,kind)])
	if unit_type == "hollow_ghoul": lines.append(str(d.trait_description))
	if int(d.get("extra_corpse",0)) > 0: lines.append("死亡后在八邻空格额外生成一具尸体。")
	var trait_key := Campaign.Traits.source(unit_type)
	if Campaign.Traits.EFFECTS.has(trait_key):
		lines.append("作为祭品："+str(Campaign.Traits.EFFECTS[trait_key].text))
	if d.get("evolve_to","") != "":
		lines.append("进化：累计%d次攻击后战后进化为%s" % [d.evolve_hits,campaign.definitions[d.evolve_to].name])
	tile.tooltip_text = "\n\n".join(lines)
	parent.add_child(tile)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := Control.new()
	art.custom_minimum_size = Vector2(0,107)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(art)
	var unit := {"type":unit_type,"team":"undead","corpse":false}
	var kind := portrait_kind(unit)
	if kind != "":
		art.draw.connect(func(): draw_follower_portrait(unit,Rect2(Vector2(7,7),art.size-Vector2(14,10)),kind,art))
	var caption := Label.new()
	caption.text = d.name+suffix
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(caption)

func show_elite_summoning(selected_ids: Array = [], notice := "", summon_kind := "revenant"):
	if campaign == null or not campaign.can_attribute(): return
	var limit := Campaign.ELITE_SACRIFICE_COST
	flow.reset("献祭石 / 召唤", "召唤亲信", "每累计献祭%d名随从，召唤一位亲信；每位亲信仅有一名，最多上场3名（含必须上场的冥王使徒）。" % limit)
	var choices := GridContainer.new()
	choices.columns = Campaign.ELITE_TYPES.size()
	flow.body.add_child(choices)
	for kind in Campaign.ELITE_TYPES:
		var owned: bool = campaign.roster.any(func(m): return m.type == kind)
		var choice := Button.new()
		choice.disabled = owned
		choice.toggle_mode = true
		choice.button_pressed = kind == summon_kind
		add_recruit_portrait(choices,choice,kind,"（已拥有）" if owned else "")
		choice.pressed.connect(show_elite_summoning.bind([],"",kind))
		flow.buttons["summon_choice_"+kind] = choice
	var d: Dictionary = campaign.definitions[summon_kind]
	var preview = flow.card("献祭进度 %d / %d" % [campaign.elite_sacrifice_progress,limit],"%s · 亲信 · 可操控\n%d生命 · 基础伤害%d · %dAP · 速度%d" % [d.name,d.hp,d.damage,d.ap,d.speed])
	if notice != "": flow.label(notice,20,Color("d6c18b"),preview)
	flow.label("已选祭品 %d / %d" % [selected_ids.size(),limit],22,Color("d6c18b"),preview)
	if campaign.elite_sacrifice_progress >= 5:
		flow.button("claim_ready_elite","领取 "+d.name,func():
			if campaign.claim_ready_elite(summon_kind): show_elite_summoning([],d.name+"已加入队伍！",summon_kind)
		,null,campaign.roster.any(func(m): return m.type == summon_kind))
	var actions = flow.row()
	flow.button("confirm_elite","确认献祭（进度+%d）" % selected_ids.size(),func():
		var complete: bool = campaign.elite_sacrifice_progress + selected_ids.size() >= limit
		if campaign.sacrifice_batch_for_elite(selected_ids,summon_kind):
			show_elite_summoning([],d.name+"已加入队伍！" if complete else "献祭已完成，累计进度已保留。",summon_kind)
	,actions,not campaign.can_sacrifice_for_elite(selected_ids,summon_kind))
	flow.button("back_elite","返回献祭",show_sacrifice_menu,actions)
	var can_select := func(member: Dictionary):
		return member.type != "pale_lady" and (member.id in selected_ids or selected_ids.size() < limit)
	var select_donor := func(id: String):
		var next := selected_ids.duplicate()
		if id in next: next.erase(id)
		elif next.size() < limit: next.append(id)
		var scroll_position: int = flow.scroll.scroll_vertical
		show_elite_summoning(next,"",summon_kind)
		flow.scroll.set_deferred("scroll_vertical",scroll_position)
	show_sacrifice_roster("elite_donor_",selected_ids,can_select,select_donor)

func attribute_dialog(title_text: String, message: String, confirm_text: String, action: Callable) -> ConfirmationDialog:
	var dialog := ConfirmationDialog.new()
	dialog.name = "AttributeDialog"
	dialog.title = title_text
	dialog.dialog_text = message
	dialog.ok_button_text = confirm_text
	dialog.cancel_button_text = "取消"
	add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.hide()
		dialog.queue_free()
		action.call()
	)
	dialog.popup_centered(Vector2i(560,200))
	return dialog

func show_attribution(recipient_id: String, donor_id := "", _replace_slot := -1):
	if not can_drop_attribute(donor_id,recipient_id): return
	var donor: Dictionary = campaign.trait_member(donor_id)
	var recipient: Dictionary = campaign.trait_member(recipient_id)
	attribute_dialog("确认献祭", "是否确认将%s献祭给%s？\n%s将永久消失。" % [follower_label(donor),follower_label(recipient),follower_label(donor)], "确认献祭", func():
		if not can_drop_attribute(donor_id,recipient_id): return
		var current: Dictionary = campaign.trait_member(recipient_id)
		if current.get("sacrifice_traits",[]).size() < Campaign.Traits.capacity(current):
			if campaign.attribute(donor_id,recipient_id): open_attribution(recipient_id)
		else:
			attribute_dialog("强化槽位已满", "%s的强化槽位已满，继续献祭需要替换一条已有强化。\n是否继续？" % follower_label(current), "继续强化", show_attribute_replacement.bind(recipient_id,donor_id))
	)

func show_attribute_replacement(recipient_id: String, donor_id: String):
	if not can_drop_attribute(donor_id,recipient_id): return
	var recipient: Dictionary = campaign.trait_member(recipient_id)
	var slots: Array = recipient.get("sacrifice_traits",[]).duplicate()
	var selection := [-1]
	var dialog := attribute_dialog("选择要替换的强化", "", "确认替换并献祭", func():
		if not can_drop_attribute(donor_id,recipient_id): return
		if campaign.trait_member(recipient_id).get("sacrifice_traits",[]) != slots: return
		if selection[0] >= 0 and campaign.attribute(donor_id,recipient_id,selection[0]): open_attribution(recipient_id)
	)
	var list := ItemList.new()
	list.name = "ReplacementSlots"
	list.custom_minimum_size = Vector2(560,180)
	for index in slots.size():
		list.add_item("槽%d：%s" % [index+1,Campaign.Traits.EFFECTS[slots[index]].text])
	dialog.add_child(list)
	dialog.get_ok_button().disabled = true
	list.item_selected.connect(func(index):
		selection[0] = index
		dialog.get_ok_button().disabled = false
	)
	dialog.popup_centered(Vector2i(600,260))

func show_route_map():
	play_music(ACT1_BGM)
	flow.reset(campaign.route_name,"荒野歧途 · 第%d节点" % campaign.stage,"沿连线向上前进。只能查看当前位置和接下来两层。")
	flow.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if campaign.event_result != "": flow.label(campaign.event_result,18,Color("d6c18b"))
	var controls = flow.row()
	flow.button("manage","管理队伍",show_team,controls)
	flow.button("main","返回主菜单",show_main_menu,controls)
	var map = preload("res://scripts/RouteMap.gd").new()
	map.build(campaign)
	map.location_chosen.connect(func(lane):
		if campaign.choose_location(lane): show_route_state())
	flow.body.add_child(map)

func show_route_event():
	play_music(ACT1_BGM)
	flow.reset(campaign.route_name+" / 第%d节点" % campaign.stage,campaign.node().title,campaign.event_description())
	if int(campaign.node().event) in [0,4]:
		var grid := GridContainer.new()
		grid.columns = 3
		flow.body.add_child(grid)
		for member in campaign.roster:
			if Campaign.formation_row(member) != (1 if campaign.node().event == 0 else 0): continue
			flow.button("event_"+member.id,follower_label(member),choose_route_trait.bind(member.id),grid)
		flow.button("abandon","放弃本次强化",func():
			if campaign.abandon_event(): show_camp())
	elif int(campaign.node().event) == 8:
		var reward = flow.card("唤醒躯壳","献祭 1 名仆从，获得 2 名所选体系的一阶仆从。")
		add_recruit_bundle(reward,campaign.node().recruit_reward)
		var has_donor: bool = campaign.roster.any(func(member): return Campaign.formation_row(member) == 0)
		flow.button("binding_choose_donor","选择献祭仆从",show_binding_grave_payment,reward,not has_donor)
		flow.button("binding_leave","什么都不做",func():
			if campaign.resolve_binding_grave(): show_camp())
	elif int(campaign.node().event) == 9:
		var choices = flow.row()
		var revive = flow.card("复活尸体","获得 1 名所选体系的一阶仆从。",choices)
		add_recruit_bundle(revive,campaign.node().recruit_reward)
		flow.button("revive_grave","复活",func():
			if campaign.resolve_corpse_grave(true): show_camp()
		,revive)
		var sacrifice = flow.card("献祭尸体","随机一名亲信的最大生命值永久＋1，不占用献祭词条槽。",choices)
		flow.button("sacrifice_grave","献祭",func():
			if campaign.resolve_corpse_grave(false): show_camp()
		,sacrifice)
	else:
		if campaign.node().has("recruit_reward"):
			var reward = flow.card("获得仆从","悬浮画像查看单位详情。")
			add_recruit_bundle(reward,campaign.node().recruit_reward)
		flow.button("accept_event","领取",func():
			if campaign.apply_event(): show_camp())
	flow.button("manage","管理队伍",show_team)
	flow.button("main","返回主菜单",show_main_menu)

func show_binding_grave_payment(donor_id: String = ""):
	flow.reset(campaign.route_name+" / 禁锢之墓","选择献祭仆从","献祭 1 名仆从，获得 2 名所选体系的一阶仆从。确认后，祭品和它的强化永久消失。")
	var controls = flow.row()
	flow.button("binding_confirm","确认献祭",func():
		if campaign.resolve_binding_grave(donor_id): show_camp()
	,controls,donor_id.is_empty())
	flow.button("binding_back","返回禁锢之墓",show_route_event,controls)
	show_sacrifice_roster("binding_donor_",[donor_id],
		func(member): return Campaign.formation_row(member) == 0,
		func(id): show_binding_grave_payment("" if id == donor_id else id))

func choose_route_trait(id: String):
	var member: Dictionary = campaign.trait_member(id)
	var slots: Array = member.get("sacrifice_traits",[])
	if slots.size() < Campaign.Traits.capacity(member):
		if campaign.apply_event(id): show_camp()
		return
	flow.reset("宝箱强化",follower_label(member)+" · 选择替换词条",campaign.event_description())
	for index in slots.size():
		flow.button("replace_%d" % index,Campaign.Traits.EFFECTS[slots[index]].text,func():
			if campaign.apply_event(id,index): show_camp())
	flow.button("cancel","返回选择",show_route_event)
