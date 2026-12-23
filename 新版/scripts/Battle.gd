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
const TABLETOP_SURFACE = preload("res://scripts/TabletopSurface.gdshader")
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
const WASTELAND_SOUNDS := {
	"move": preload("res://assets/audio/sfx/wasteland/footstep.wav"),
	"attack": preload("res://assets/audio/sfx/wasteland/blade.wav"),
	"arrow": preload("res://assets/audio/sfx/wasteland/arrow.wav"),
	"stone": preload("res://assets/audio/sfx/wasteland/stone.wav"),
	"damage": preload("res://assets/audio/sfx/wasteland/impact.wav"),
	"death": preload("res://assets/audio/sfx/wasteland/fall.wav"),
	"blessing": preload("res://assets/audio/sfx/wasteland/blessing.wav"),
	"hook_swing": preload("res://assets/audio/sfx/wasteland/hook_swing.wav"),
	"hook_hit": preload("res://assets/audio/sfx/wasteland/hook_hit.wav"),
	"spear_thrust": preload("res://assets/audio/sfx/wasteland/spear_thrust.wav"),
	"spear_hit": preload("res://assets/audio/sfx/wasteland/spear_hit.wav"),
	"knife_swipe": preload("res://assets/audio/sfx/wasteland/knife_swipe.wav"),
	"knife_hit": preload("res://assets/audio/sfx/wasteland/knife_hit.wav"),
	"club_swing": preload("res://assets/audio/sfx/wasteland/club_swing.wav"),
	"club_hit": preload("res://assets/audio/sfx/wasteland/club_hit.wav"),
	"arrow_hit": preload("res://assets/audio/sfx/wasteland/arrow_hit.wav"),
	"stone_hit": preload("res://assets/audio/sfx/wasteland/stone_hit.wav"),
}
const WASTELAND_WEAPONS := {
	"skeleton": {"attack":"hook_swing","damage":"hook_hit"},
	"skeleton_spear": {"attack":"spear_thrust","damage":"spear_hit"},
	"skeleton_bow": {"attack":"arrow","damage":"arrow_hit"},
	"scavenger": {"attack":"knife_swipe","damage":"knife_hit"},
	"brute": {"attack":"club_swing","damage":"club_hit"},
	"vagrant": {"attack":"stone","damage":"stone_hit"},
}
var wasteland_wind: AudioStreamPlayer
var wasteland_effects: AudioStreamPlayer
var wasteland_audio_rng := RandomNumberGenerator.new()
var engine
var campaign
var campaign_runs: Dictionary = {}
var campaign_mode := false
var flow
var ui_toggle: Button
var flow_layer: CanvasLayer
var level := 7
const LinearRoute = preload("res://scripts/RouteTwo.gd")
var team_inventory
var member_dialog: AcceptDialog
var member_scroll: ScrollContainer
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
var motion_kind := ""
var hit_direction := Vector2.RIGHT
var motion_from := Vector2.ZERO
var motion_to := Vector2.ZERO
var motion_path: Array = []
var impact_distance := 0.72
const IMPACT_START := 0.37
const IMPACT_END := 0.55
const PICKUP_HEIGHT := 0.72
const ATTACK_ANIMATION_SPEED := 0.8
var progress := 0.0
var projectiles: Array[Dictionary] = []
const DAMAGE_NUMBER_MS := 650
var floating_text: Array[Dictionary] = []
var blessing_flashes: Dictionary = {}
const BLESSING_FLASH_MS := 700
var hud: CanvasLayer
var log_box: RichTextLabel
var detail: Label
var automatic_skill_scroll: ScrollContainer
var automatic_skill_detail: Label
var status: Label
var victory_overlay: ColorRect
var fleeing_unit: Dictionary = {}
var flee_line := ""
var army_ratio_bar: Control
var action_box: HBoxContainer
var last_active_actor := ""
var end_all_button: Button
var wait_button: Button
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
	"scavenger": {"human":"烂肉，我不怕你们！","undead":"您叫我捅谁我就捅谁"},
	"vagrant": {"human":"神后啊，从这些亵渎之物手里救我。","undead":"法师大人，我将永远做您最忠实的信徒"},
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
	var copy = Policy.Planner.restore(snapshot)
	var steps: Array = []
	var reason := ""
	var moving_actor := ""
	# Preserve per-step decisions, but prepare consecutive walking requests together.
	# AP bounds the batch; attacks/end actions remain separate playback requests.
	for i in 64:
		var observation: Dictionary = copy.observation()
		var action: Dictionary
		if automatic:
			action = HollowPolicy.choose_action(copy)
		else:
			var plan: Dictionary = Policy.plan_snapshot(observation)
			if plan.get("steps",[]).is_empty(): break
			action = plan.steps[0].action
			if reason.is_empty(): reason = plan.get("reason","")
		if not copy.validate(action): break
		if not moving_actor.is_empty() and action.get("actor","") != moving_actor: break
		steps.append({"key":JSON.stringify(observation),"action":action})
		if action.kind != "MOVE": break
		moving_actor = action.actor
		copy.execute(action)
		if copy.winner != "": break
	return {"steps":steps,"reason":reason}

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
			var continuation: Array = []
			if step.action.kind == "MOVE":
				while not ai_steps.is_empty():
					var next: Dictionary = ai_steps[0]
					if next.action.kind != "MOVE" or next.action.get("actor","") != step.action.actor: break
					continuation.append(ai_steps.pop_front())
			run_action(step.action,continuation)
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

var tabletop_surface: Node2D
const HeathBoard = preload('res://preview/gallows/HeathBoard.gd')
var heath: HeathBoard
var hide_host_labels := false

func _ready():
	tabletop_surface = Node2D.new()
	tabletop_surface.z_index = -1
	var surface_material := ShaderMaterial.new()
	surface_material.shader = TABLETOP_SURFACE
	tabletop_surface.material = surface_material
	tabletop_surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tabletop_surface.draw.connect(draw_tabletop_surface)
	add_child(tabletop_surface)
	create_ui()
	flow_layer = CanvasLayer.new()
	flow_layer.layer = 20
	add_child(flow_layer)
	flow = JourneyScreen.new()
	flow_layer.add_child(flow)
	create_ui_toggle()
	flow.hide()
	restart()
	wasteland_wind = AudioStreamPlayer.new()
	wasteland_wind.name = "WastelandWind"
	wasteland_wind.volume_db = -15.0
	var wind := preload("res://assets/audio/sfx/wasteland/wind.wav").duplicate() as AudioStreamWAV
	wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind.loop_end = roundi(wind.get_length() * wind.mix_rate)
	wasteland_wind.stream = wind
	add_child(wasteland_wind)
	wasteland_effects = AudioStreamPlayer.new()
	wasteland_effects.name = "WastelandEffects"
	wasteland_effects.stream = AudioStreamPolyphonic.new()
	add_child(wasteland_effects)
	wasteland_audio_rng.randomize()
	show_main_menu()

func create_ui_toggle():
	ui_toggle = Button.new()
	ui_toggle.name = "BattleUiToggle"
	flow_layer.add_child(ui_toggle)
	ui_toggle.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ui_toggle.offset_left = 12
	ui_toggle.offset_right = 96
	ui_toggle.offset_top = -44
	ui_toggle.offset_bottom = -12
	ui_toggle.flat = true
	ui_toggle.focus_mode = Control.FOCUS_NONE
	ui_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ui_toggle.add_theme_font_size_override("font_size",15)
	ui_toggle.modulate = Color("e0d6c5",.38)
	ui_toggle.mouse_entered.connect(func(): ui_toggle.modulate.a = .88)
	ui_toggle.mouse_exited.connect(func(): ui_toggle.modulate.a = .38)
	ui_toggle.pressed.connect(func(): set_battle_ui_visible(not hud.visible))
	ui_toggle.hide()

func set_battle_ui_visible(enabled:bool):
	hud.visible = enabled
	ui_toggle.text = "显示 UI" if not enabled else "隐藏 UI"
	queue_redraw()

func update_ui_toggle():
	var blocked:bool = flow.visible or pause_overlay.visible or victory_overlay.visible or warning.visible or route_window.visible
	ui_toggle.visible = (route_two_art() or (level == CLEAN_VIEW_TEST and not campaign_mode)) and not blocked
	if not ui_toggle.visible and not hud.visible:
		set_battle_ui_visible(true)

func set_wasteland_audio(active: bool):
	if wasteland_wind == null: return
	wasteland_wind.stop()
	wasteland_effects.stop()
	if active:
		wasteland_wind.play()
		wasteland_effects.play()

func wasteland_sound_for_event(event: Dictionary) -> String:
	var kind: String = event.kind
	if event.get("effect","") == "blessing": return "blessing"
	if kind == "attack" and event.has("projectile"): return event.projectile.shape
	if kind == "damage" and int(event.get("hp_loss",event.get("amount",0))) <= 0: return ""
	if kind in ["attack","damage"]:
		var attacker: Dictionary = engine.unit(event.get("actor" if kind == "attack" else "source",""))
		var archetype := str(attacker.get("type","")).trim_prefix("hollow_").trim_prefix("bound_")
		return WASTELAND_WEAPONS.get(archetype,{}).get(kind,kind)
	return kind

func play_wasteland_event(event: Dictionary):
	if wasteland_effects == null or not wasteland_effects.playing: return
	var cue := wasteland_sound_for_event(event)
	if not WASTELAND_SOUNDS.has(cue): return
	var playback := wasteland_effects.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback == null: return
	var volume := -13.0 if cue == "move" else -8.0
	playback.play_stream(WASTELAND_SOUNDS[cue],0.0,volume,wasteland_audio_rng.randf_range(0.91,1.08))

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
	create_victory_overlay()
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
	end_button.pressed.connect(func(): request_action({"kind":"END_TURN"}))
	hud.add_child(end_button)
	end_all_button = Button.new()
	end_all_button.text = "结束所有单位行动"
	end_all_button.position = Vector2(1180,694)
	end_all_button.size = Vector2(248,52)
	end_all_button.tooltip_text = "结束本轮己方所有剩余单位（包括自动行动的单位），结算回合结束效果后进入敌方回合。"
	end_all_button.pressed.connect(func(): request_action({"kind":"END_ALL"}))
	hud.add_child(end_all_button)
	wait_button = Button.new()
	wait_button.text = "等待"
	wait_button.size = Vector2(248,52)
	wait_button.tooltip_text = "每轮一次，保留剩余 AP，移到本轮行动队列最后。"
	wait_button.pressed.connect(func(): request_action({"kind":"WAIT","actor":engine.active_undead()}))
	hud.add_child(wait_button)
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
				campaign_runs[1] = campaign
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
	update_ui_toggle()
	get_tree().paused = true
	pause_return_button.grab_focus()

func close_pause_menu():
	pause_overlay.hide()
	get_tree().paused = false

func leave_paused_battle():
	motion_path.clear()
	actor_effect = ""
	hit_effect = ""
	protected_effect = ""
	motion_id = ""
	attack_cells.clear()
	ai_generation += 1
	ai_steps.clear()
	busy = false
	mode = ""
	close_pause_menu()
	show_main_menu()

func restart():
	if busy: return
	if flow != null: flow.hide()
	engine = Rules.new(-1,true,level,configured_test_setup(level) if not campaign_mode else {})
	install_battle(engine)

func install_battle(next_engine):
	motion_path.clear()
	motion_id = ""
	set_battle_ui_visible(true)
	ai_generation += 1
	ai_steps.clear()
	last_active_actor = ""
	victory_overlay.hide()
	fleeing_unit = {}
	flee_line = ""
	if next_engine == null:
		if campaign_mode and campaign != null: show_route_state()
		return
	engine = next_engine
	hide_host_labels = not campaign_mode and level in [BREACH_TEST,MARCH_TEST,LIGHT_TEST,ASH_TEST,CARVED_TEST,PAINTED_TEST,MIXED_TEST,SKIRMISH_TEST,OUTLAW_TEST,RELIEF_TEST,MATERIAL_TEST,CLEAN_VIEW_TEST]
	if heath != null:
		heath.free()
		heath = null
	if is_gallows():
		heath = HeathBoard.new(engine.width,engine.height)
		heath.classic = route_two_art() or level in [HOST_TEST,CLASSIC_TEST,MARCH_TEST,LIGHT_TEST,ASH_TEST,CARVED_TEST,PAINTED_TEST,MIXED_TEST,SKIRMISH_TEST,OUTLAW_TEST,RELIEF_TEST,MATERIAL_TEST,CLEAN_VIEW_TEST]
		heath.dusk = not campaign_mode and level in [MARCH_TEST,LIGHT_TEST]
		heath.light_test = not campaign_mode and level == LIGHT_TEST
		heath.painted_busts = route_two_art() or level in [PAINTED_TEST,MIXED_TEST,SKIRMISH_TEST,OUTLAW_TEST,RELIEF_TEST,MATERIAL_TEST,CLEAN_VIEW_TEST]
		heath.carved = route_two_art() or level in [CARVED_TEST,PAINTED_TEST,MIXED_TEST,SKIRMISH_TEST,OUTLAW_TEST,RELIEF_TEST,MATERIAL_TEST,CLEAN_VIEW_TEST]
		heath.ash_figures = level == ASH_TEST or heath.carved
		heath.outlaw_road = not campaign_mode and level == OUTLAW_TEST
		heath.relief_test = route_two_art() or level in [RELIEF_TEST,MATERIAL_TEST,CLEAN_VIEW_TEST]
		heath.material_test = route_two_art() or level in [MATERIAL_TEST,CLEAN_VIEW_TEST]
		if heath.material_test:
			heath.framed_field = route_two_art() or level == CLEAN_VIEW_TEST
			heath.campaign_figures = route_two_art()
			if route_two_art(): heath.play_obstacles = engine.obstacles.duplicate(true)
			for cell in engine.obstacles + engine.setup.get("terrain_cells",[]):
				heath.reserved_ground[Rules.cell(cell)] = true
		if not campaign_mode and heath.carved and level not in [SKIRMISH_TEST,OUTLAW_TEST,RELIEF_TEST,MATERIAL_TEST,CLEAN_VIEW_TEST]:
			# Art preview only. Keep the front rank's original combat rules.
			var knight:Dictionary = engine.unit("scavenger_3")
			knight.name = "圣光女骑士"
			knight.figure = "sun_knight"
		heath.moor_figures = not campaign_mode and level in [HOST_TEST,MARCH_TEST,LIGHT_TEST]
		if not campaign_mode and level == BREACH_TEST: heath.wall_cells = engine.obstacles
		add_child(heath)
	set_battle_panels(not is_gallows())
	set_wasteland_audio((is_gallows() or (not campaign_mode and level == 16)) and engine.setup.get("terrain","") == "wasteland")
	projectiles.clear()
	floating_text.clear()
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
	opening_dialogue = pick_opening_dialogue(shown.units)
	opening_until = elapsed
	selected = ""
	mode = ""
	if heath != null or (not campaign_mode and engine.setup.get("terrain","") == "wasteland"): fit_battle_camera(true)
	else: focus_opening_camera()
	opening_until = elapsed+OPENING_SECONDS
	logs = [engine.setup.name, "亡灵先手", "敌方顺序：" + " → ".join(engine.human_order.map(func(id): return Rules.log_unit(engine.unit(id)))), "架镰响应进入／区内移动／离开，移动先扣本步费用。"]
	refresh()
	if engine.winner == "undead":
		show_victory_overlay()
	elif engine.winner == "human" and campaign_mode and campaign != null and campaign.resolve(engine):
		show_defeat()

static func pick_opening_dialogue(units: Array) -> Dictionary:
	var lines := {}
	for u in units:
		if not u.alive or u.corpse: continue
		var archetype := Campaign.Traits.source(str(u.type))
		var line: String = OPENING_LINES.get(archetype,{}).get(u.team,"")
		if not line.is_empty(): lines[u.id] = line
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
	for u in shown.units:
		if not u.alive or u.corpse: continue
		if Rules.unity_bonus(u,shown.units) > 0:
			trait_glows[u.id] = Color(0.2,1.0,0.35)

func refresh():
	army_ratio_bar.update_units(shown.get("units",[]))
	if not busy:
		var current: String = engine.active_undead()
		if current != last_active_actor:
			last_active_actor = current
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

	end_button.disabled = busy or engine.winner != "" or not engine.player_turn()
	end_all_button.disabled = end_button.disabled
	wait_button.disabled = busy or not engine.can_wait(engine.active_undead())
	restart_button.disabled = busy
	result_label.text = "" if busy or engine.winner == "" else ("胜利！敌方已被击败" if engine.winner == "undead" else "战败")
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
		detail.text = "选择一个单位查看属性与动作"
	else:
		detail.text = "%s\nHP %d / %d\n" % [u.name,u.hp,u.max_hp]
		if u.corpse:
			detail.text += "尸体 · 占据格子\n可以被攻击和摧毁\n不受状态和护卫影响"
		else:
			var d: Dictionary = engine.unit_definition(u)
			detail.text += "%s · 基础伤害%d\n" % [d.role,d.damage]
			detail.text += ("独立AP %d/%d（每回合恢复）" % [u.ap,u.max_ap]) if u.team == "undead" else ("AP %d/%d · 速度%d\n众志成城：每名正交邻格王国军友军使伤害+1（当前+%d）" % [u.ap,u.max_ap,u.speed,engine.bonus(u)])
			if u.get("autonomous",false):
				detail.text = "%s\nHP %d/%d · 基础伤害%d\n%s · 自动行动\n独立AP %d/%d（每回合恢复）" % [u.name,u.hp,u.max_hp,d.damage,Rules.follower_prefix(u),u.ap,u.max_ap]
			if u.get("faction", "") == "bandit":
				detail.text = "%s\nHP %d/%d · AP %d/%d\n强盗 · 速度%d · 基础伤害%d" % [u.name,u.hp,u.max_hp,u.ap,u.max_ap,u.speed,d.damage]
			if d.has("trait_description") and (u.team != "undead" or u.type == "hollow_ghoul" or d.get("ranged_shield",false)): detail.text += "\n"+str(d.trait_description)
			if u.has("morale"):
				detail.text += "\n士气 %d/%d" % [u.morale,u.max_morale]
				if u.get("morale_collapsed",false): detail.text += " · 崩溃：跳过一回合，下次己方回合开始恢复一半士气"
			if int(u.get("blessing",0)) > 0: detail.text += "\n冥祝：最大生命与基础伤害各+%d" % u.blessing
			for key in u.get("sacrifice_traits",[]):
				if Campaign.Traits.EFFECTS.has(key): detail.text += "\n献祭词条："+Campaign.Traits.EFFECTS[key].text
			if u.get("temporary",false): detail.text += "\n临时召唤：%s，战后消失" % ("自动行动" if u.get("autonomous",false) else "可直接操控")
			if u.type == "pale_lady": detail.text += "\n主角必须上场，阵亡即战败"
			if d.has("evolve_to"): detail.text += "\n蝇王之赐：%d/%d次%s；达标后战后进化，继承献祭" % [int(u.get("growth_hits",0)),int(d.evolve_hits),"进攻" if d.get("growth_on_attack",false) else "伤害"]
			if d.get("extra_corpse",0) > 0: detail.text += "\n死亡后在八邻空格额外产生一具尸体"
			if int(u.get("wounds",0)) > 0: detail.text += "\n创伤%d层：回合结束固定扣1血，层数减半向下取整" % u.wounds
			if int(u.get("bruises",0)) > 0: detail.text += "\n挫伤（不可叠加）：基础伤害降至%d" % maxi(0,int(d.damage)-1)
			for pair in [["braced","架镰中"],["protecting","护卫中"],["disarmed","缴械：无法攻击"],["stunned","眩晕：无法行动"],["rooted","定身：无法主动移动"],["entangled","纠缠：双方无法主动移动"]]:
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
				add_action("额外动作：%s · %dAP\n%s" % [d.special_name,d.special_cost,special_action_description(d.special)],d.special,has_kind(d.special),"无目标／资源不足")
		add_action("取消", "", true, "")
	queue_redraw()

func special_action_description(kind: String) -> String:
	return {
		"DISARM":"十字一格 · 基础伤害×1，缴械一回合",
		"SHACKLE":"十字一格 · 基础伤害×1，定身一回合（只能禁止主动移动）",
		"BASH":"十字一格 · 基础伤害×1，眩晕一回合",
	}.get(kind,"")

func normal_action_text(d: Dictionary) -> String:
	var normal_text: String = "%s · %d%s\n" % [d.normal_name,d.normal_cost,"AP"]
	match d.normal:
		"SCREAM": normal_text = "尖啸 · 4AP\n八邻格所有敌人：基础伤害×1，额外士气伤害1＋基础伤害，不影响友军"
		"DETONATE": normal_text = "自爆 · 1AP\n八邻格非亡灵单位：基础伤害×1及等量额外士气伤害，含尸体；自身死亡且不留尸体"
		"PLAGUE": normal_text = "蝇灾 · 6AP\n周围1格（3×3）敌人：基础伤害×1及等量创伤；自身回复一次基础伤害生命"
		"SWEEP": normal_text = "横扫 · %dAP\n周围8格各%d伤害，含友伤" % [d.normal_cost,d.damage]
		"BRACE": normal_text = "架镰 · 10AP\n先击八邻格一名单位：1基础伤害\n点自身可空放；移动触发%d基础伤害\n移动解除" % d.damage
		"BLESSING": normal_text += "9×9内一名友军（可选自己）\n当前生命、最大生命与基础伤害各+%d，持续一轮" % d.damage
		"SLASH", "SCRATCH": normal_text += "十字一格单体 · 基础伤害×1"
		"EXECUTION": normal_text += "十字一格 · 基础伤害×1＋目标全部创伤层数，并消耗这些创伤"
		"LACERATE": normal_text += "十字一格 · 基础伤害×1；目标已有创伤时额外造成4伤害"
		"BITE": normal_text += "十字一格 · 基础伤害×1"
		"CRUSH_ADVANCE": normal_text += "十字一格 · 基础伤害×1、挫伤并击退；受阻时目标受到1点碰撞伤害"
		"REND": normal_text += "十字一格 · 一名敌人，基础伤害×1"
		"SLAUGHTER": normal_text += "选择十字方向：前方及其两侧3格\n各基础伤害×1＋2创伤，含友伤"
		"CARVE": normal_text = "割肉 · %d%s\n十字一格单体 · %d基础伤害＋1创伤" % [d.normal_cost,"AP",d.damage]
		"STONE": normal_text = "飞石 · %d%s\n八向直线%d格 · %d基础伤害＋挫伤（不可叠加）\n单位与障碍阻挡，含友伤" % [d.normal_cost,"AP",d.ranged_range,d.damage]
		"CHOP": normal_text = "双劈 · %d%s\n十字一格 · 连续2次%d基础伤害" % [d.normal_cost,"AP",d.damage]
		"BLOOD_HOOK": normal_text = "血钩 · 6AP\n八向5格 · 基础伤害×1，拉到自身前方空格；障碍阻挡，首个单位挡射"
		"HAMSTRING": normal_text = "断筋 · %d%s\n八方向直线5格 · %d基础伤害＋4创伤\n障碍阻挡；命中首个单位，含友伤" % [d.normal_cost,"AP",d.damage]
		"SHOOT": normal_text += "八方向直线%d格 · 基础伤害×1\n障碍阻挡；命中首个单位，含友伤" % int(d.ranged_range)
		_: normal_text = "护卫 · 5AP\n承受八邻格友军伤害\n移动解除"
	if d.get("wound_scale",false): normal_text = "%s · %dAP\n%s · 基础伤害×1及等量创伤" % [d.normal_name,d.normal_cost,"八方向直线3格，障碍阻挡、首个单位拦截" if d.has("ranged_range") else "十字一格单体"]
	if d.get("heal_scale",false): normal_text += "\n回复基础伤害×1生命，不超过上限"
	if d.get("push_on_hit",false): normal_text = "%s · %dAP\n十字一格单体 · 基础伤害×1并击退，受阻时目标受到1点碰撞伤害" % [d.normal_name,d.normal_cost]
	if d.get("root_on_hit",false): normal_text += "并定身一回合"
	if d.get("entangle_on_hit",false): normal_text += "\n纠缠：双方无法主动移动，至施放者下次回合开始；任一方死亡或强制位移即解除"
	if d.get("follow_push",false): normal_text += "；成功击退后跟进到目标原格"
	if d.get("pull_on_hit",false): normal_text = "%s · %dAP\n十字两格单个敌人，基础伤害×1；向自身拖拽一格，落点被占则不拖拽" % [d.normal_name,d.normal_cost]
	if d.normal == "SHOOT" and d.get("enemy_only",false) and not d.get("wound_scale",false):
		normal_text = "%s · %dAP\n八方向直线%d格 · 基础伤害×1；障碍阻挡，首个单位拦截" % [d.normal_name,d.normal_cost,d.ranged_range]
	if Rules.Elite.DESCRIPTIONS.has(d.normal): normal_text = "%s · %dAP\n%s" % [d.normal_name,d.normal_cost,Rules.Elite.DESCRIPTIONS[d.normal]]
	return normal_text

func extra_action_description(d: Dictionary, kind: String) -> String:
	if kind == "REVIVE_CORPSE":
		return "4AP，选择自身四格内的一具尸体，摧毁后原地召唤%s。无需召唤次数；召唤物自动寻找敌人战斗，战后消失，不占永久队伍名额。" % d.extra_actions[kind].get("summon_name","骷髅（剑盾）")
	if kind == "SUMMON_SKELETON":
		return "剩余 %d 次\n在自身三格内选择空格，召唤%s。召唤物自动寻找敌人战斗，战后消失，不占永久队伍名额。" % [int(d.extra_actions[kind].remaining),d.extra_actions[kind].get("summon_name","骷髅（剑盾）")]
	var description: String = {
		"CLEAVE":"十字一格单体 · 基础伤害×1",
		"EXECUTION":"十字一格单体 · 基础伤害×1＋目标全部创伤层数，并消耗这些创伤",
		"SHACKLE":"十字一格 · 基础伤害×1，定身1回合；不能主动步行，仍可攻击",
		"DEVOUR":"摧毁十字相邻的一具尸体，恢复等于尸体当前生命值的生命，不超过自身生命上限",
		"GUARD_ALLY":"守护十字相邻一格一回合；自身位置改变即解除",
		"SWAP":"与八向相邻一名存活友军交换位置；位移解除护主",
	}.get(kind,"")
	if Rules.Elite.DESCRIPTIONS.has(kind): description = Rules.Elite.DESCRIPTIONS[kind]
	return description

func has_kind(kind: String) -> bool:
	for a in legal:
		if a.kind == kind: return true
	return false

# Each stroke uses a 16×16 icon grid.
const ACTION_STROKES := {
	"SUMMON_SKELETON": [[2,8,14,8],[8,2,8,14],[2,14,2,11],[14,14,14,11]],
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
	action_tray.visible = motion_path.is_empty()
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
	if not engine.player_turn(): return
	if a.has("actor") and engine.unit(a.actor).get("autonomous",false): return
	if not engine.validate(a): return
	if a.has("target") and a.kind not in ["REVIVE_CORPSE","BLESSING","GUARD_ALLY","SWAP","HEAL","CORPSE_AID","AWAKEN","FERRY"] and not skip_warning:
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

# Only join uninterrupted steps. Reactions must play at their actual tile.
func walk_segment(events: Array, first: int) -> Dictionary:
	var step: Dictionary = events[first]
	var path := [Rules.cell(step.from),Rules.cell(step.to)]
	var last := first
	for i in range(first+1,events.size()):
		var next: Dictionary = events[i]
		if next.kind == "resource": continue
		if next.kind != "move" or next.get("animation","walk") != "walk": break
		if next.actor != step.actor or Rules.cell(next.from) != path.back(): break
		path.append(Rules.cell(next.to))
		last = i
	return {"path":path,"last":last}

func run_action(a: Dictionary, continuation: Array = []):
	if busy: return
	busy = true
	mode = ""
	var before_phase: String = engine.phase
	var generation := ai_generation
	var events: Array = engine.execute(a)
	for step in continuation:
		if step.key != JSON.stringify(engine.observation()) or not engine.validate(step.action):
			ai_steps.clear()
			break
		events.append_array(engine.execute(step.action))
	if campaign_mode and campaign != null: campaign.sync_summons(engine)
	refresh()
	var index := 0
	while index < events.size():
		var e: Dictionary = events[index]
		motion_path.clear()
		if e.kind == "move" and e.get("animation","walk") == "walk":
			var segment := walk_segment(events,index)
			motion_path = segment.path
			while index < segment.last:
				if not e.message.is_empty(): logs.append(e.message)
				index += 1
				e = events[index]
		index += 1
		play_wasteland_event(e)
		if not e.message.is_empty(): logs.append(e.message)
		actor_effect = ""
		hit_effect = ""
		protected_effect = ""
		motion_id = ""
		attack_cells.clear()
		if e.kind in ["move","collision"]:
			motion_kind = "collision" if e.kind == "collision" else str(e.get("animation","walk"))
			motion_id = e.actor
			motion_from = Vector2(motion_path.front() if not motion_path.is_empty() else Rules.cell(e.from))
			motion_to = Vector2(Rules.cell(e.to))
			if e.kind == "collision":
				impact_distance = collision_travel(Vector2i(motion_from),Vector2i(motion_to),e.state.units)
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
			hit_direction = Vector2.RIGHT
			var victim := Vector2.ZERO
			var source := Vector2.ZERO
			for u in e.state.units:
				if u.id == e.target: victim = Vector2(Rules.cell(u.position))
				if u.id == e.get("source",""): source = Vector2(Rules.cell(u.position))
			if victim != source: hit_direction = (victim-source).normalized()
			var loss := int(e.get("hp_loss",0))
			if loss > 0: show_floating_text(e,"-%d" % loss,Color("ff8c7d"),DAMAGE_NUMBER_MS,24)
		elif e.kind == "flee":
			fleeing_unit = engine.unit(e.target)
			flee_line = "撤！再待下去都得死！" if fleeing_unit.type != "dog" else "呜呜……"
		elif e.kind == "morale_skip":
			show_floating_text(e,"跳过回合",Color("ffd086"),950,21)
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
		if not motion_path.is_empty(): duration = 0.38+minf(0.42,motion_from.distance_to(motion_to)*0.075)
		elif e.kind == "move": duration = 0.28 if motion_kind == "knockback" else 0.16
		elif e.kind == "collision": duration = 0.46
		elif e.kind in ["attack", "damage", "protected"]: duration = 0.24 / ATTACK_ANIMATION_SPEED
		elif e.kind == "stance": duration = 0.15
		elif e.kind == "morale_skip": duration = 0.30
		elif e.kind == "flee": duration = 1.55
		if duration > 0:
			progress = 0
			var tween := create_tween()
			tween.tween_method(func(value: float):
				if generation == ai_generation: progress = value
			,0.0,1.0,duration)
			await tween.finished
			if generation != ai_generation: return
		if e.kind == "flee":
			fleeing_unit = {}
			flee_line = ""
	actor_effect = ""
	hit_effect = ""
	protected_effect = ""
	motion_id = ""
	motion_path.clear()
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
	if engine.winner == "undead":
		show_victory_overlay()
	elif campaign_mode and campaign != null and engine.winner != "" and campaign.resolve(engine):
		show_defeat()

func _process(delta: float):
	update_ui_toggle()
	collect_ai()
	if engine == null or flow.visible: return
	elapsed += delta
	var now := Time.get_ticks_msec()
	for i in range(floating_text.size()-1,-1,-1):
		if now-int(floating_text[i].start) >= int(floating_text[i].duration): floating_text.remove_at(i)
	if not warning.visible and not route_window.visible:
		var direction := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		if direction != Vector2.ZERO:
			offset -= direction * delta * 380 / scale.x
			clamp_camera()
	if not busy and not victory_overlay.visible and not warning.visible and not route_window.visible:
		if engine.player_turn():
			var actor: Dictionary = engine.unit(engine.active_undead())
			if actor.stunned or actor.get("morale_collapsed",false): run_action({"kind":"END_TURN"})
		elif engine.active_hollow() != "":
			advance_ai(true)
		elif engine.phase == "human" and engine.winner == "":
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
	wait_button.position = Vector2(1180,756)+extra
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

func fit_battle_camera(opening: bool = false):
	if heath != null:
		heath.reset_view(opening)
		scale = Vector2.ONE*(0.87 if heath.large else 1.28)
		offset = Vector2.ZERO
		queue_redraw()
		return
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
	if heath != null:
		heath.pan(offset*scale.x)
		offset = Vector2.ZERO
		return
	var area := battle_view_rect()
	var bounds := projected_board_bounds()
	var padding := Vector2(40,unit_visual_height)
	var lower := area.end/scale.x-bounds.end-padding
	var upper := area.position/scale.x-bounds.position+padding
	offset.x = clampf(offset.x,minf(lower.x,upper.x),maxf(lower.x,upper.x))
	offset.y = clampf(offset.y,minf(lower.y,upper.y),maxf(lower.y,upper.y))

func zoom_battle(factor: float, cursor: Vector2):
	if heath != null:
		heath.magnify(factor,cursor)
		hover = screen_to_cell(get_local_mouse_position())
		queue_redraw()
		return
	var old_zoom := scale.x
	var point := cursor/old_zoom-offset
	var new_zoom := clampf(old_zoom*factor,0.15,2.25)
	scale = Vector2.ONE*new_zoom
	offset = cursor/new_zoom-point
	clamp_camera()
	hover = screen_to_cell(get_local_mouse_position())
	queue_redraw()

func _input(event):
	if (flow != null and flow.visible) or victory_overlay.visible: return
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
	if engine == null or flow.visible or victory_overlay.visible or warning.visible or route_window.visible: return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_battle(1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.15,event.position)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		dragging = event.pressed
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_C and heath != null and heath.large:
		heath.switch_angle()
		queue_redraw()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V and heath != null and heath.large:
		heath.switch_light()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H and heath != null and heath.large:
		hide_host_labels = not hide_host_labels
		queue_redraw()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if is_gallows() and event.keycode == KEY_TAB:
			set_battle_panels(not stat_panel.visible)
			get_viewport().set_input_as_handled()
			return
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
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["SUMMON_SKELETON","SLAUGHTER","ORDER_ATTACK","ORDER_DEFEND"]:
			request_action({"actor":selected,"kind":mode,"cell":Rules.packed(p)})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["SWEEP","SCREAM","DETONATE","PLAGUE"]:
			if engine.attack_range(selected_unit(),p,false,mode): request_action({"actor":selected,"kind":mode})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["REVIVE_CORPSE","SWAP","DEVOUR","REND","GUARD_ALLY","CLEAVE","DISARM","BASH","CHOP","SHOOT","SLASH","SCRATCH","CARVE","STONE","HAMSTRING","BLOOD_HOOK","SHACKLE","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","BLESSING"]:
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
	if heath != null: return heath.project(p)/scale.x
	return offset+Vector2(p.x+p.y,p.y-p.x)*projection_scale()

func screen_to_cell(point: Vector2) -> Vector2i:
	if heath != null: return Vector2i(heath.pick(point*scale.x).floor())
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
	if heath != null:
		heath.fill(p,color)
		return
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
	if heath != null:
		heath.border(cells,color)
		return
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

func has_tabletop_view() -> bool:
	return not campaign_mode and level == SKELETON_SUMMON_TEST

func battlefield_terrain_rect() -> Rect2:
	var bounds := projected_board_bounds()
	bounds.position += offset
	var bleed := bounds.size*0.035
	return bounds.grow_individual(bleed.x,bleed.y,bleed.x,bleed.y)

func draw_tabletop_surface():
	if engine == null or not has_tabletop_view(): return
	var terrain := battlefield_terrain_rect()
	var mat := terrain.grow(maxf(terrain.size.x,terrain.size.y)*0.7)
	tabletop_surface.draw_texture_rect(WASTELAND_GROUND,mat,false,Color("554c47"))
	var corners := PackedVector2Array([
		screen(Vector2i.ZERO),screen(Vector2i(engine.width,0)),
		screen(Vector2i(engine.width,engine.height)),screen(Vector2i(0,engine.height)),
	])
	var uv := PackedVector2Array()
	for point in corners:
		uv.append((point-terrain.position)/terrain.size)
	tabletop_surface.draw_polygon(corners,PackedColorArray([Color.WHITE]),uv,WASTELAND_GROUND)

func draw_tabletop_rim():
	var front := screen(Vector2i(engine.width,engine.height))
	var left := screen(Vector2i(0,engine.height))
	var right := screen(Vector2i(engine.width,0))
	var thickness := Vector2(0,13)
	var shade := thickness+Vector2(8,6)
	draw_colored_polygon(PackedVector2Array([left,front,front+shade,left+shade]),Color("161211a0"))
	draw_colored_polygon(PackedVector2Array([front,right,right+shade,front+shade]),Color("161211a0"))
	draw_colored_polygon(PackedVector2Array([left,front,front+thickness,left+thickness]),Color("594434"))
	draw_colored_polygon(PackedVector2Array([front,right,right+thickness,front+thickness]),Color("3e3027"))
	draw_line(left,front,Color("a58a67"),1.4,true)
	draw_line(front,right,Color("76604a"),1.4,true)
	draw_line(left+thickness*0.72,front+thickness*0.72,Color("453226"),1.1,true)
	draw_line(front+thickness*0.72,right+thickness*0.72,Color("30241e"),1.1,true)

func _draw():
	if engine == null: return
	var font := ThemeDB.fallback_font
	var terrain_rect := battlefield_terrain_rect()
	var tabletop := has_tabletop_view()
	tabletop_surface.visible = tabletop
	if heath != null:
		heath.sync(self)
	elif tabletop:
		tabletop_surface.queue_redraw()
		draw_tabletop_rim()
	else:
		draw_texture_rect(WASTELAND_GROUND,terrain_rect,false)
	var drawing_units := ordered_visible_units()
	if hud.visible: draw_battle_tiles(tabletop,drawing_units)
	if hud.visible and not motion_path.is_empty():
		for p in motion_path: fill_tile(p,Color("86c9d5",0.46))
		outline(motion_path,Color("a0dae2",0.88),2.0)
	draw_current_actor_tile(drawing_units)
	if heath != null: heath.flush_tiles()
	var acting_id := visible_active_unit(drawing_units)
	var props := battle_scenery()
	props.sort_custom(func(a,b): return scenery_foot(a).y < scenery_foot(b).y)
	var next_prop := 0
	for u in drawing_units:
		var tile := Rect2(unit_screen_position(u),cell_size())
		var foot_y := tile.position.y+tile.size.y*0.85
		while next_prop < props.size() and scenery_foot(props[next_prop]).y <= foot_y:
			draw_wasteland_prop(props[next_prop])
			next_prop += 1
		if u.id == fleeing_unit.get("id",""):
			draw_fleeing_unit(u,tile,font)
		else:
			draw_unit_card(u,tile,font,u.team == "undead" and u.id == acting_id)
	while next_prop < props.size():
		draw_wasteland_prop(props[next_prop])
		next_prop += 1
	draw_projectiles()
	if not hud.visible: return
	# Bars stay readable even where a foreground portrait overlaps a rear unit.
	var turn_labels := unit_turn_labels()
	var acted := completed_turn_units()
	for u in drawing_units:
		if u.id == fleeing_unit.get("id",""): continue
		if hide_host_labels and (level not in [MARCH_TEST,LIGHT_TEST,ASH_TEST,CARVED_TEST,PAINTED_TEST,MIXED_TEST,SKIRMISH_TEST,OUTLAW_TEST,RELIEF_TEST,MATERIAL_TEST,CLEAN_VIEW_TEST] or Rules.cell(u.position) != hover): continue
		draw_unit_bars(u,unit_card_rect(Rect2(unit_screen_position(u),cell_size())),font,turn_labels.get(u.id,""),acted.has(u.id),u.id == acting_id)
	if not flee_line.is_empty() or (elapsed < opening_until) or Time.get_ticks_msec() < maxi(last_death_until,last_morale_until):
		draw_battle_dialogue(font)
	draw_floating_text(font)
	if not busy and mode in ["", "MOVE"] and reachable.has(hover):
		var text := "%d%s" % [reachable[hover].size(), "AP"]
		var cursor := get_local_mouse_position()+Vector2(16,-20)
		draw_rect(Rect2(cursor-Vector2(5,19),Vector2(110,28)),Color(0.02,0.04,0.06,0.95))
		draw_string(font,cursor,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)

func draw_battle_tiles(tabletop:bool,drawing_units:Array):
	var move_ink := Color("76b5c5") if tabletop else BLUE
	if is_gallows(): move_ink = Color("98b2c2",0.72)
	for cell in engine.obstacles:
		if heath == null or (level != BREACH_TEST and not route_two_art()): fill_tile(Rules.cell(cell),Color(1.0,0.57,0.57,0.29))
	# Draw shared edges once, after all fills. Adjacent tile fills must not
	# overwrite thin borders when the camera sits between physical pixels.
	var grid_color := Color(0.69,0.62,0.49,0.34)
	if not is_gallows():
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
	if not busy and selected != "" and engine.winner == "":
		if mode in ["", "MOVE"]:
			if is_gallows():
				outline(reachable.keys(),Color("9abac8",0.62),1.4)
				for p in reachable: fill_tile(p,Color(move_ink,0.06))
				if reachable.has(hover): outline([hover],Color("b5d6e5",0.75),1.1)
			else: outline(reachable.keys(),move_ink)
			if reachable.has(hover): fill_tile(hover,Color(move_ink,0.34) if tabletop or is_gallows() else Color(0.2,0.6,1,0.4))
		elif mode in ["SUMMON_SKELETON","REVIVE_CORPSE"] or Rules.Elite.handles(mode):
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
			var color := RED if mode in Rules.Elite.ATTACKS else move_ink
			outline(cells,color)
			if hover in cells:
				if mode == "SOOTHE":
					for p in around(hover,true)+[hover]: fill_tile(p,Color(color,0.3))
				else: fill_tile(hover,Color(color,0.3))
			if mode == "FERRY" and ferry_target != "": outline([Rules.cell(engine.unit(ferry_target).position)],Color.WHITE,3)
		elif mode in ["REVIVE_CORPSE","SWAP","DEVOUR","REND","GUARD_ALLY", "SLAUGHTER", "SWEEP", "SCREAM", "DETONATE", "PLAGUE", "CLEAVE", "DISARM", "BASH", "BRACE", "CHOP", "SHOOT",   "SLASH", "SCRATCH",   "CARVE", "STONE","HAMSTRING","BLOOD_HOOK","SHACKLE","CRUSH_ADVANCE","LACERATE","BITE","EXECUTION","BLESSING"]:
			var range_cells := attack_preview_cells(selected_unit(),mode)
			var range_color := move_ink if mode in ["BLESSING","GUARD_ALLY","SWAP"] else RED
			outline(range_cells,range_color)
			if hover in range_cells:
				var preview: Array = range_cells if mode in ["SWEEP","SCREAM","DETONATE","PLAGUE"] else [hover]
				if mode == "SLAUGHTER": preview = engine.slaughter_cells(selected_unit(),hover)
				for p in preview: fill_tile(p,Color(range_color,0.33))
	if not busy and mode in ["ORDER_ATTACK","ORDER_DEFEND"] and engine.inside(hover):
		draw_order_marker(hover,mode == "ORDER_DEFEND")
	elif command.get("kind","") in ["ORDER_ATTACK","ORDER_DEFEND"] and command.has("cell"):
		draw_order_marker(Rules.cell(command.cell),command.kind == "ORDER_DEFEND")
	if not attack_cells.is_empty():
		for p in attack_cells: fill_tile(p,Color(1,0.11,0.16,0.55))
		outline(attack_cells,Color("3a0a10"),8.0)
		outline(attack_cells,Color("ff544d"),4.5)
	for u in drawing_units:
		if u.id == selected:
			draw_selected_tile(u)
			break

func draw_current_actor_tile(drawing_units: Array):
	# Independent of selection: the actor keeps its ground marker throughout its turn.
	var active := visible_active_unit(drawing_units)
	for u in drawing_units:
		if u.id != active: continue
		var p := Rules.cell(u.position)
		var color := Color("ffd76a") if u.team == "undead" else Color("ff8a62")
		fill_tile(p,Color(color,0.30))
		outline([p],color,4.0)
		break

func attack_preview_cells(actor: Dictionary, kind: String) -> Array:
	var cells := []
	var special: bool = kind == engine.definitions[actor.type].special
	var projectile := kind in ["SHOOT","STONE","HAMSTRING","BLOOD_HOOK"]
	for y in engine.height:
		for x in engine.width:
			var p := Vector2i(x,y)
			if not engine.attack_range(actor,p,special,kind): continue
			if projectile:
				var trace: Dictionary = engine.shot_trace(actor,p)
				if trace.get("blocked",true) or trace.get("cell",[]) != Rules.packed(p): continue
			cells.append(p)
	return cells

func battle_scenery() -> Array:
	if heath != null and (level == BREACH_TEST or route_two_art()): return []
	var props: Array = engine.setup.get("scenery",[]).duplicate()
	var represented := {}
	for prop in props: represented[Rules.cell(prop.position)] = true
	for cell in engine.obstacles:
		if not represented.has(Rules.cell(cell)):
			props.append({"kind":"rock","position":cell})
	return props

func scenery_foot(prop: Dictionary) -> Vector2:
	return project_grid(Vector2(Rules.cell(prop.position))+Vector2(0.5,0.5))

func draw_wasteland_prop(prop: Dictionary):
	var spec: Array = WASTELAND_ART[prop.kind]
	var region: Rect2 = spec[0]
	var factor: float = spec[2]/region.size.y
	var foot := scenery_foot(prop)
	var anchor: Vector2 = spec[1]-region.position
	var rect := Rect2(foot-anchor*factor,region.size*factor)
	if has_tabletop_view():
		draw_tabletop_contact(foot,Vector2(spec[2]*0.22,spec[2]*0.065))
		draw_tabletop_cast_shadow(WASTELAND_PROPS,rect,region,PackedVector2Array(),PackedVector2Array(),foot,1.0,1.0)
	draw_texture_rect_region(WASTELAND_PROPS,rect,region)

# Push the figure visibly into the blocking silhouette, not merely its base rim.
# Narrow, ground-level blockers need extra travel; this never changes occupancy.
func collision_travel(origin: Vector2i, blocked: Vector2i, units: Array) -> float:
	if not engine.inside(blocked): return 0.32
	var obstacle: int = engine.obstacles.find(Rules.packed(blocked))
	if obstacle >= 0:
		if route_two_art() and obstacle % 2 == 1: return 0.86
		return 0.78 if origin.y == blocked.y else 0.82
	for other in units:
		if other.alive and Rules.cell(other.position) == blocked and other.corpse: return 0.86
	return 0.72

func piece_lift(id: String) -> float:
	if id != motion_id or motion_path.is_empty(): return 0.0
	return PICKUP_HEIGHT * (smoothstep(0.0,0.24,progress)-smoothstep(0.76,1.0,progress))

# Shared display-only cell coordinates keep miniatures, labels and 2D fallback aligned.
func animated_cell(u: Dictionary) -> Vector2:
	var cell := Vector2(Rules.cell(u.position))
	var t := clampf(progress,0.0,1.0)
	if u.id == motion_id:
		if motion_kind == "collision":
			var bounce := minf(t/IMPACT_START,1.0)
			if t > IMPACT_END: bounce = pow((1.0-t)/(1.0-IMPACT_END),2)
			cell = motion_from+(motion_to-motion_from)*impact_distance*bounce
		else:
			var travel := 1.0-pow(1.0-t,3) if motion_kind == "knockback" else t
			if not motion_path.is_empty(): travel = smoothstep(0.24,0.76,t)
			cell = motion_from.lerp(motion_to,travel)
	if u.id == hit_effect:
		cell += hit_direction*sin(t*PI)*0.10
		cell += hit_direction.orthogonal()*sin(t*TAU*3)*sin(t*PI)*0.045
	return cell

func unit_screen_position(u: Dictionary) -> Vector2:
	if u.id == motion_id or u.id == hit_effect:
		var cell := animated_cell(u)
		var origin := portrait_origin(cell)
		var lift := piece_lift(u.id)
		if lift == 0.0: return origin
		if heath == null: return origin + Vector2.UP*cell_size().y*lift
		var foot: Vector3 = heath.world(cell+Vector2(0.5,0.5))
		return origin + (heath.camera.unproject_position(foot+Vector3.UP*lift)-heath.camera.unproject_position(foot))/scale.x
	return portrait_origin(Vector2(Rules.cell(u.position)))

func ordered_visible_units() -> Array:
	var result: Array = shown.units.filter(func(u): return u.alive)
	if not fleeing_unit.is_empty(): result.append(fleeing_unit)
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
	if heath != null:
		var foot := tile.position+tile.size*Vector2(0.5,0.85)
		var pos := heath.pick(foot*scale.x)
		var top := heath.camera.unproject_position(heath.world(pos)+Vector3.UP*(0.97 if heath.low_view else 1.33))/scale.x
		size = Vector2(62,maxf(50,foot.y-top.y+20))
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

func draw_follower_portrait(u: Dictionary, body: Rect2, kind: String, canvas: CanvasItem = self, opacity := 1.0):
	var texture: Texture2D = ZOMBIE_ART if kind == "zombie" else VAGRANT_ART
	var region: Rect2 = ZOMBIE_REGION if kind == "zombie" else VAGRANT_REGION
	if kind == "scavenger":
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
	if canvas == self and has_tabletop_view():
		var foot := Vector2(body.get_center().x,body.end.y)
		draw_tabletop_cast_shadow(texture,art,region,points,uvs,foot,facing,opacity)
		tint *= Color("f2eadd")
	if canvas == self and int(u.get("blessing",0)) > 0:
		var phase := blessing_phase(u.id)
		var flash := smoothstep(0.32,0.57,phase)*(1.0-smoothstep(0.57,0.91,phase))
		var breath := 0.5+0.5*sin(elapsed*2.8)
		for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var halo := Color(0.60,0.44,0.76,0.27+0.48*flash+0.08*breath)
			draw_set_transform(origin+direction*(2.0+2.8*flash),0,Vector2(facing,1))
			paint_portrait(canvas,texture,art,region,points,uvs,halo)
		tint = tint.lerp(Color("e5d4f9"),0.12+0.36*flash)
	tint.a *= opacity
	canvas.draw_set_transform(origin,0,Vector2(facing,1))
	paint_portrait(canvas,texture,art,region,points,uvs,tint)
	canvas.draw_set_transform(Vector2.ZERO)

func paint_portrait(canvas: CanvasItem, texture: Texture2D, art: Rect2, region: Rect2, points: PackedVector2Array, uvs: PackedVector2Array, tint: Color):
	if points.is_empty():
		canvas.draw_texture_rect_region(texture,art,region,tint)
	else:
		canvas.draw_polygon(points,PackedColorArray([tint]),uvs,texture)

func draw_tabletop_cast_shadow(texture: Texture2D, art: Rect2, region: Rect2, points: PackedVector2Array, uvs: PackedVector2Array, foot: Vector2, facing: float, opacity: float):
	var horizontal := Vector2(facing*0.83,0)
	var vertical := Vector2(-0.65,-0.27)
	var anchor := foot-horizontal*foot.x-vertical*foot.y
	for offset_px in [Vector2(-1.7,0.6),Vector2(1.7,1.2),Vector2.ZERO]:
		draw_set_transform_matrix(Transform2D(horizontal,vertical,anchor+offset_px))
		paint_portrait(self,texture,art,region,points,uvs,Color(0.037,0.029,0.021,0.16*opacity))
	draw_set_transform(Vector2.ZERO)

func draw_tabletop_contact(foot: Vector2, size: Vector2):
	draw_set_transform(foot,0,Vector2(1,size.y/size.x))
	for i in 5:
		draw_circle(Vector2.ZERO,size.x*(1.0-float(i)*0.10),Color(0.048,0.035,0.028,0.13),true,-1.0,true)
	draw_set_transform(Vector2.ZERO)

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

func visible_active_unit(visible_units: Array) -> String:
	if shown.get("winner","") != "": return ""
	var undead_turn: bool = shown.get("phase","") == "undead"
	var queue: Array = shown.get("undead_order" if undead_turn else "human_order",[])
	var index := int(shown.get("undead_index" if undead_turn else "human_index",0))
	for i in range(index,queue.size()):
		var id: String = queue[i]
		if visible_units.any(func(u): return u.id == id and u.alive and not u.corpse): return id
	return ""

func draw_selected_tile(u: Dictionary):
	var cell := Rules.cell(u.position)
	var corners := tile_polygon(cell)
	var motion_offset := unit_screen_position(u)-portrait_origin(Vector2(cell))
	for i in corners.size():
		corners[i] += motion_offset
	if heath != null:
		fill_tile(cell,Color("ce8d41",0.33))
		outline([cell],Color("efbc71",0.85))
		return
	draw_colored_polygon(corners,Color("a17348",0.48))
	corners.append(corners[0])
	draw_polyline(corners,Color("c5a374",0.9),2.4,true)

func draw_active_turn_marker(foot: Vector2):
	var marker := PackedVector2Array([foot+Vector2(-6,15),foot+Vector2(0,9),foot+Vector2(6,15)])
	draw_polyline(marker,Color("142126"),4.5,true)
	draw_polyline(marker,Color("7cddd5"),2.0,true)

func draw_unit_card(u: Dictionary, tile: Rect2, font: Font, acting := false):
	if heath != null and heath.supports(u.type) and (not u.corpse or route_two_art()):
		if int(u.get("blessing",0)) > 0 and blessing_phase(u.id) < 1.0:
			draw_blessing_convergence(unit_card_rect(tile),blessing_phase(u.id))
		return
	var card := unit_card_rect(tile)
	var color := Color("7cddd5") if u.team == "undead" else Color("edb953")
	if u.corpse: color = Color("969c9e")
	var foot := Vector2(card.get_center().x,card.end.y)
	var blessed := int(u.get("blessing",0)) > 0
	var phase := blessing_phase(u.id) if blessed else 1.0
	var tabletop: bool = has_tabletop_view() and not u.corpse
	if tabletop: draw_tabletop_contact(foot+Vector2(1,2),Vector2(31,8))
	draw_set_transform(foot,0,Vector2(1,0.25))
	draw_circle(Vector2.ZERO,25,Color("211b16") if tabletop else Color(0.02,0.04,0.05,0.65))
	draw_arc(Vector2.ZERO,27,0,TAU,48,color.darkened(0.24) if tabletop else color,1.6 if tabletop else 2.0,true)
	draw_set_transform(Vector2.ZERO)
	if acting: draw_active_turn_marker(foot)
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

func draw_fleeing_unit(u: Dictionary, tile: Rect2, font: Font):
	var opacity := 1.0-smoothstep(0.58,1.0,progress)
	if heath != null and heath.supports(u.type):
		return
	var card := unit_card_rect(tile)
	draw_set_transform(Vector2(card.get_center().x,card.end.y),0,Vector2(1,0.25))
	draw_circle(Vector2.ZERO,25,Color(0.02,0.04,0.05,0.65*opacity))
	draw_arc(Vector2.ZERO,27,0,TAU,48,Color(Color("edb953"),opacity),2,true)
	draw_set_transform(Vector2.ZERO)
	var kind := portrait_kind(u)
	if not kind.is_empty():
		draw_follower_portrait(u,Rect2(card.position+Vector2(5,23),card.size-Vector2(10,25)),kind,self,opacity)
	else:
		draw_rect(card,Color(0.06,0.11,0.12,0.75*opacity))
		draw_string(font,card.position+Vector2(4,40),u.name,HORIZONTAL_ALIGNMENT_CENTER,card.size.x-8,12,Color(Color.WHITE,opacity))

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
	var ally_rank := 0
	for id in shown.undead_order:
		if not living.has(id): continue
		ally_rank += 1
		labels[id] = str(ally_rank)
	var enemy_rank := 0
	for id in shown.human_order:
		if not living.has(id): continue
		enemy_rank += 1
		labels[id] = str(enemy_rank)
	return labels

func completed_turn_units() -> Dictionary:
	var acted := {}
	for id in shown.undead_order.slice(0,int(shown.undead_index)):
		acted[id] = true
	for id in shown.human_order.slice(0,int(shown.human_index)):
		acted[id] = true
	return acted

func draw_unit_bars(u: Dictionary, card: Rect2, font: Font, turn_label: String, acted := false, acting := false):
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
				if acting:
					order_color = Color("ffd170")
				elif acted:
					order_color = Color("a2a4a5")
				elif int(u.get("waited_round",-1)) == int(shown.round):
					order_color = Color("c4a7ed")
				else:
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
	if not u.corpse:
		var bottom: Rect2 = bars[1] if u.has("morale") else hp_bar
		draw_set_transform(Vector2(bottom.get_center().x,bottom.end.y+9),0,Vector2.ONE*0.8)
		draw_status_icons(u,Vector2.ZERO)
		draw_set_transform(Vector2.ZERO)

func show_floating_text(event: Dictionary, text: String, ink: Color, duration: int, font_size: int):
	for target in event.state.units:
		if target.id != event.target: continue
		floating_text.append({"cell":Rules.cell(target.position),"text":text,"ink":ink,"duration":duration,"font_size":font_size,"start":Time.get_ticks_msec()})
		return

func draw_floating_text(font: Font):
	var now := Time.get_ticks_msec()
	for entry in floating_text:
		var time := float(now-int(entry.start))/int(entry.duration)
		if time >= 1.0: continue
		var tile := Rect2(portrait_origin(Vector2(entry.cell)),cell_size())
		var card := unit_card_rect(tile)
		var text_width := font.get_string_size(entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,entry.font_size).x
		var baseline := Vector2(card.get_center().x-text_width/2,card.position.y-27-36*ease(time,0.65))
		var opacity := 1.0-smoothstep(0.45,1.0,time)
		draw_string_outline(font,baseline,entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,entry.font_size,5,Color(0.12,0.025,0.035,opacity))
		draw_string(font,baseline,entry.text,HORIZONTAL_ALIGNMENT_LEFT,-1,entry.font_size,Color(entry.ink,opacity))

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
		if u.id == fleeing_unit.get("id",""):
			line = flee_line
			opacity = 1.0-smoothstep(0.68,1.0,progress)
		elif not speech.is_empty() and now < int(speech.until):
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
	if u.get("rooted",false) or u.get("entangled",false): result.append({"kind":"rooted","count":1,"color":Color("94b6df")})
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

func show_main_menu():
	if busy: return
	set_wasteland_audio(false)
	flow.reset("EXILED NECROMANCER / 流放死亡法师", "她已死去，却仍与你同行。", "率领亡灵穿过荒野，带领随从继续前行。")
	var columns = flow.row()
	var route = flow.card("路线一 · 荒野", "11个节点：集结、战斗、祭坛与商店。\n法师独自出发，在节点1选择3僵尸或2食尸鬼。",columns)
	flow.button("start","开始游戏",show_opening_story,route)
	if campaign_runs.has(1):
		flow.button("continue","继续路线一",resume_campaign.bind(1),route)
	var route_two = flow.card("路线二 · 荒野旅途", "11个单线程节点 · 5场战斗\n开局获得3种骷髅，再自选1名随机种族仆从；战后获得尸体残骸。",columns)
	flow.button("start_route_two","开始路线二",start_campaign.bind(2),route_two)
	if campaign_runs.has(2):
		flow.button("continue_route_two","继续路线二",resume_campaign.bind(2),route_two)
	var route_three = flow.card("路线三 · 荒野歧途","12层分支地图 · 4–6场战斗\n树林、宝箱与墓穴；终点挑战捕人者·戈尔。",flow.row())
	flow.button("start_route_three","开始路线三",start_campaign.bind(3),route_three)
	if campaign_runs.has(3):
		flow.button("continue_route_three","继续路线三",resume_campaign.bind(3),route_three)
	var tests = flow.card("测试关卡", "独立战斗，不影响路线进度、队伍。",columns)
	flow.button("tests","进入测试关卡",show_tests,tests)
	flow.label("开始新游戏会重新建立该路线的队伍。各路线进度保存在本次运行中。",15,Color("829696"))

func show_opening_story():
	if flow_layer.has_node("OpeningStory"): return
	set_wasteland_audio(false)
	var story = preload("res://scripts/OpeningStory.gd").new()
	story.name = "OpeningStory"
	story.finished.connect(start_campaign.bind(1))
	flow_layer.add_child(story)

func start_campaign(selected_route := 1):
	campaign = preload("res://scripts/RouteTwo.gd").new() if selected_route == 2 else (preload("res://scripts/RouteThree.gd").new(3) if selected_route == 3 else Campaign.new())
	campaign_runs[selected_route] = campaign
	campaign_mode = true
	level = 101
	install_battle(campaign.start_new())

func resume_campaign(route_id: int):
	campaign = campaign_runs.get(route_id)
	if campaign == null: return
	campaign_mode = true
	level = 100 + campaign.stage
	show_route_state()

const MAGGOT_TEST_FIRST := 9
const SKELETON_TEST := 15
const GALLOWS_TEST := 18
const HOST_TEST := 19
const BREACH_TEST := 20
const CLASSIC_TEST := 21
const MARCH_TEST := 22
const LIGHT_TEST := 23
const ASH_TEST := 24
const CARVED_TEST := 25
const PAINTED_TEST := 26
const MIXED_TEST := 27
const SKIRMISH_TEST := 28
const OUTLAW_TEST := 29
const RELIEF_TEST := 30
const MATERIAL_TEST := 31
const CLEAN_VIEW_TEST := 32
func route_two_art() -> bool:
	return campaign_mode and campaign != null and campaign.route_id == 2

func is_gallows() -> bool:
	return route_two_art() or not campaign_mode and level in [GALLOWS_TEST,HOST_TEST,BREACH_TEST,CLASSIC_TEST,MARCH_TEST,LIGHT_TEST,ASH_TEST,CARVED_TEST,PAINTED_TEST,MIXED_TEST,SKIRMISH_TEST,OUTLAW_TEST,RELIEF_TEST,MATERIAL_TEST,CLEAN_VIEW_TEST]

func set_battle_panels(open: bool):
	log_box.get_parent().visible = open
	detail.get_parent().get_parent().visible = open
	stat_panel.visible = open

const SKELETON_SUMMON_TEST := 17
const SKELETON_FORMATION_COLUMNS := 15
const SKELETON_TYPES := ["hollow_skeleton","hollow_skeleton_bow","hollow_skeleton_spear"]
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
			{"id":"maggot_0","type":"hollow_maggot","team":"undead","autonomous":false,"position":[5,4]},
			{"id":"maggot_1","type":"hollow_maggot","team":"undead","autonomous":false,"position":[5,6]},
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
			enemies[kind] = int(enemies.get(kind,0))+2
	var entries: Array = []
	var first_rows := [10,7,3]
	for index in SKELETON_TYPES.size():
		var column := Campaign.ALLY_REAR_COLUMN if index == 1 else Campaign.ALLY_FRONT_COLUMN
		for row in range(first_rows[index],first_rows[index]+4):
			entries.append({"id":"skeleton_%d_%d" % [column,row],"type":SKELETON_TYPES[index],"team":"undead","autonomous":false,"position":[column,row]})
	var board_rows := SKELETON_FORMATION_COLUMNS+2
	entries.append_array(route.scattered_bandit_deployment(enemies,board_rows,seed_value))
	var setup := {"name":"三种骷髅混编 · 随机强盗","width":20,"height":board_rows,"obstacles":[],"seed":seed_value,"units":entries}
	route.configure_battle_terrain(setup)
	return setup

func show_tests():
	set_wasteland_audio(false)
	flow.reset("测试关卡", "战斗测试", "")
	flow.button("test32","荒野古道 · 隐藏 UI 14×10   |   C 视角",start_test.bind(CLEAN_VIEW_TEST))
	flow.button("test31","荒野古道 · 手涂沙盘材质 14×10   |   C 视角",start_test.bind(MATERIAL_TEST))
	flow.button("test30","荒野古道 · 2D 棋子 14×10   |   C 视角",start_test.bind(RELIEF_TEST))
	flow.button("test29","失序之地 · 荒野古道 14×10   |   10 对 10 · H 名牌 · C 视角",start_test.bind(OUTLAW_TEST))
	flow.button("test28","荒野古道 · 骷髅遭遇战 14×10   |   10 对 10 · H 名牌 · C 视角",start_test.bind(SKIRMISH_TEST))
	flow.button("test27","荒野古道 · 新旧棋子混编 25×15   |   12 对 12 · H 名牌 · C 视角",start_test.bind(MIXED_TEST))
	flow.button("test26","荒野古道 · 2D 彩绘棋子 25×15   |   12 对 12 · H 名牌",start_test.bind(PAINTED_TEST))
	flow.button("test25","荒野大会战 · 雕刻棋子 25×15   |   12 对 12 · H 名牌",start_test.bind(CARVED_TEST))
	flow.button("test24","荒野大会战 · 黑袍亡灵 25×15   |   12 对 12 · H 名牌",start_test.bind(ASH_TEST))
	flow.button("test23","暮光荒野 25×15   |   V 对比棋子受光",start_test.bind(LIGHT_TEST))
	flow.button("test22","荒野大会战 25×15   |   10 对 10 · H 名牌",start_test.bind(MARCH_TEST))
	flow.button("test21","荒野大会战 · 旧版   |   10 对 10 · H 名牌",start_test.bind(CLASSIC_TEST))
	flow.button("test20","断墙遭遇战   |   10 对 10 · H 名牌 · C 视角 · V 光照 · Tab 详情",start_test.bind(BREACH_TEST))
	flow.button("test19","荒野大会战   |   10 对 10 · C 切换视角 · V 光照 · H 名牌 · Tab 详情",start_test.bind(HOST_TEST))
	flow.button("test18","刑场 · 微缩战棋   |   2 对 2 · 召唤骷髅 · Tab 查看详情",start_test.bind(GALLOWS_TEST))
	var wasteland = flow.card("荒野断路","三种骷髅随法师迎战强盗，枯树、板车和破栅栏会挡路。")
	flow.button("test16","开始荒野场景测试",start_test.bind(16),wasteland)
	var skeletons = flow.card("三种骷髅混编","钩镰、弓箭、长矛骷髅各 4 名。己方由玩家操控，敌方自动行动。\n敌方 4 名Ⅱ阶、8 名Ⅰ阶强盗。")
	flow.button("test%d" % SKELETON_TEST,"开始三种骷髅混编测试",start_test.bind(SKELETON_TEST),skeletons)
	flow.button("formation_test%d" % SKELETON_TEST,"调整站位",open_test_formation.bind(SKELETON_TEST),skeletons)
	var summoning = flow.card("召唤骷髅测试","法师与三种骷髅各 2 名，均可直接操控。\n敌方：2 猎命者、2 屠夫、2 刽子手、1 恶犬。")
	flow.button("test%d" % SKELETON_SUMMON_TEST,"开始召唤骷髅测试",start_test.bind(SKELETON_SUMMON_TEST),summoning)
	var columns = flow.row()
	for destination in [7,8]:
		var setup := read_test_setup(destination)
		var party: Array = setup.units.filter(func(u): return u.team == "undead")
		var enemies: Array = setup.units.filter(func(u): return u.team == "human")
		var title := "原通关阵容一 · 新Boss敌阵" if destination == 7 else "原通关阵容二 · 新Boss敌阵"
		var card = flow.card(title,"己方%d名 · 敌方%d名\n保留原通关强化\n观察血钩拖人后，强盗是否包围并集火。" % [party.size(),enemies.size()],columns)
		flow.button("test%d" % destination,"开始Boss测试",start_test.bind(destination),card)
		flow.button("formation_test%d" % destination,"调整站位",open_test_formation.bind(destination),card)
	var maggots = flow.card("双蛆对战","法师率领2只巨大的蛆，对战2名Ⅰ阶强盗。")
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
		if destination in [7,8,SKELETON_TEST]: editor.route_id = 3
		if destination == SKELETON_TEST:
			editor.formation_limits = [8,4]
			editor.formation_columns = SKELETON_FORMATION_COLUMNS
		editor.unified_formation = false
		if destination != SKELETON_TEST: editor.formation_columns = Campaign.FORMATION_COLUMNS
		editor.state = "camp"
		var setup := read_test_setup(destination)
		for unit in setup.units:
			if unit.team == "undead":
				if destination == SKELETON_TEST: unit.formation_rank = 0 if unit.position[0] == 5 else 1
				editor.roster.append(unit)
				# Match the test's flank deployment when opening the editor.
				editor.formation[unit.id] = int(unit.position[1])-(1 if editor.route_id >= 2 else 0)
		test_formations[destination] = editor
	formation_campaign = test_formations[destination]
	formation_test_level = destination
	formation_dirty = false
	show_formation()

func read_test_setup(destination: int) -> Dictionary:
	if destination in [MATERIAL_TEST,CLEAN_VIEW_TEST]:
		var setup := read_test_setup(RELIEF_TEST)
		setup.name = "手涂沙盘 · C 视角"
		return setup
	if destination == RELIEF_TEST:
		var setup := read_test_setup(SKIRMISH_TEST)
		setup.name = "荒野古道 · C 视角"
		return setup
	if destination == OUTLAW_TEST:
		var setup := read_test_setup(SKIRMISH_TEST)
		setup.name = "失序之地 · 荒野古道 14×10"
		return setup
	if destination in [CARVED_TEST,PAINTED_TEST]:
		var setup := read_test_setup(ASH_TEST)
		setup.name = "荒野古道 · 2D 彩绘棋子 25×15" if destination==PAINTED_TEST else "荒野大会战 · 雕刻棋子 25×15"
		return setup
	if destination == LIGHT_TEST:
		var setup := read_test_setup(MARCH_TEST)
		setup.name = "暮光荒野 · V 对比棋子受光"
		return setup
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
		"battle","reward": install_battle(campaign.battle)
		"map": show_route_map()
		"event": show_route_event()
		"defeated": show_defeat()
		"choice","relic","shop": show_route_node()
		"complete": show_completion()
		_: show_camp()
	show_acquisition_notice.call_deferred()

func show_relic_summary(parent: Node = null):
	if campaign.route_id >= 2: return
	var card = flow.card("遗物 %d/3" % campaign.relics.size(),"同名不重复、不叠加。" if not campaign.relics.is_empty() else "尚未获得遗物",parent)
	for key in campaign.relics:
		var relic: Dictionary = campaign.relic_definitions[key]
		flow.label(relic.name,20,Color("d6c18b"),card)
		flow.label(relic.description,16,Color("bbc8c7"),card)

func show_route_node():
	set_wasteland_audio(false)
	var node: Dictionary = campaign.node()
	flow.reset(campaign.route_name+" / 第%d节点" % campaign.stage,node.title,"新增随从均为无主；超出出战名额的单位进入候补，仍可在队伍管理中调整。")
	if not campaign.uses_branching_map: flow.route_progress(campaign.completed,campaign.stage,campaign.nodes)
	if campaign.pending_relic != "":
		var incoming: String = campaign.pending_relic
		flow.label("遗物已满，请丢弃一件。新获得："+campaign.relic_definitions[incoming].name,22)
		for key in campaign.relics:
			flow.button("discard_"+key,"丢弃 "+campaign.relic_definitions[key].name,func():
				if campaign.accept_relic(key): show_route_state()
			,null,incoming in campaign.relics and key != incoming)
		flow.button("discard_incoming","丢弃新遗物",func():
			if campaign.accept_relic("incoming"): show_route_state())
	elif campaign.route_id == 2 and node.has("recruit_mode"):
		show_linear_recruits(node)
	elif campaign.state == "shop":
		var columns = flow.row()
		for kind in node.goods:
			var d: Dictionary = campaign.definitions["hollow_"+kind]
			var sold: bool = kind in campaign.shop_bought
			var price: int = campaign.shop_price(kind)
			var title: String = ["Ⅰ阶","Ⅱ阶","Ⅲ阶"][price/5-1] if campaign.uses_branching_map else d.name
			var card = flow.card(title+(" · 已购买" if sold else ""),"价格 %d 残骸 · 持有 %d" % [price,campaign.corpse_remains],columns)
			add_recruit_bundle(card,{kind:1})
			flow.button("buy_"+kind,"购买",func():
				if campaign.buy(kind): show_route_node()
			,card,sold or campaign.corpse_remains < price)
		flow.button("advance","离开商店 · 返回地图" if campaign.uses_branching_map else "离开商店 · 前往第10节点",advance_campaign)
	else:
		var columns: Container
		if campaign.uses_branching_map:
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
			var title: String = campaign.SYSTEM_NAMES[i] if campaign.uses_branching_map else "获得 "+campaign.bundle_label(offers[i])
			var card = flow.card(title,"悬浮画像查看单位详情",columns)
			add_recruit_bundle(card,offers[i])
			flow.button("choose_%d" % i,"选择此项",func():
				if campaign.choose_followers(i): show_route_state()
			,card)
		if campaign.state == "relic":
			var card = flow.card("献祭换遗物","选择3名随从永久献祭，随机获得1件未持有的遗物。与领取僵尸二选一。",columns)
			flow.button("relic_payment","选择3名祭品",show_route_payment.bind("relic",[]),card,campaign.roster.size()<4)
	flow.button("manage","管理队伍",show_team)
	show_relic_summary()
	flow.button("main","返回主菜单",show_main_menu)

func show_linear_recruits(node: Dictionary):
	var recruit_mode: String = node.recruit_mode
	if recruit_mode == "opening":
		flow.label("目前仅开放骷髅系。选择后随机获得3种不同的Ⅰ阶骷髅。",20)
	elif recruit_mode == "choose_unit":
		flow.label("本次种族：%s · 选择1名Ⅰ阶仆从" % campaign.SYSTEM_NAMES[int(node.system)],20)
	else:
		flow.label("选择种族，随机获得该种族的1名Ⅰ阶仆从。",20)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",18)
	grid.add_theme_constant_override("v_separation",18)
	flow.body.add_child(grid)
	for i in node.offers.size():
		var offer: Dictionary = node.offers[i]
		var title: String = campaign.bundle_label(offer) if recruit_mode == "choose_unit" else campaign.SYSTEM_NAMES[int(node.systems[i])]
		var card = flow.card(title,"悬浮画像查看单位详情" if recruit_mode == "choose_unit" else "获得3种不同的Ⅰ阶骷髅" if recruit_mode == "opening" else "随机获得1名Ⅰ阶仆从",grid)
		if recruit_mode == "choose_unit": add_recruit_bundle(card,offer)
		else:
			var pool_names: Array = []
			for kind in campaign.SYSTEM_POOLS[int(node.systems[i])]:
				pool_names.append(str(campaign.definitions["hollow_"+kind].name))
			flow.label("兵种池："+"、".join(pool_names),16,Color("bbc8c7"),card)
		flow.button("choose_%d" % i,"选择此项",func():
			if campaign.choose_followers(i): show_route_state()
		,card)
	if recruit_mode == "opening":
		for system in campaign.SYSTEM_NAMES.size():
			if system == 3: continue
			var card = flow.card(campaign.SYSTEM_NAMES[system],"暂未开放，后续补全兵种。",grid)
			flow.button("locked_system_%d" % system,"暂未开放",func(): pass,card,true)

func show_route_payment(_product: String, selected_ids: Array):
	const COUNT := 3
	flow.reset(campaign.route_name,"献祭换遗物","选择 3 名随从。确认后祭品将永久离队。")
	flow.button("confirm_payment","确认献祭 · %d/%d" % [selected_ids.size(),COUNT],func():
		if campaign.sacrifice_for_relic(selected_ids): show_route_state()
	,null,not campaign.valid_payment(selected_ids,COUNT))
	flow.button("cancel_payment","返回",show_route_node)
	show_sacrifice_roster("pay_",selected_ids,
		func(member): return member.type != "pale_lady" and (member.id in selected_ids or selected_ids.size() < COUNT),
		func(id):
			var next := selected_ids.duplicate()
			if id in next: next.erase(id)
			else: next.append(id)
			show_route_payment("relic",next))

func create_victory_overlay():
	victory_overlay = ColorRect.new()
	victory_overlay.color = Color(0.018,0.027,0.035,0.58)
	hud.add_child(victory_overlay)
	victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	victory_overlay.hide()

func show_victory_overlay():
	if campaign_mode and campaign != null and campaign.state == "battle":
		campaign.resolve(engine)
	for child in victory_overlay.get_children():
		victory_overlay.remove_child(child)
		child.queue_free()
	var center := CenterContainer.new()
	victory_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var window := panel(Rect2())
	window.reparent(center,false)
	window.custom_minimum_size.x = minf(680.0,get_viewport_rect().size.x-32.0)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",12)
	window.add_child(body)

	var title := Label.new()
	title.text = "战斗胜利"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",28)
	body.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var sections := VBoxContainer.new()
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.add_theme_constant_override("separation",8)
	scroll.add_child(sections)
	for team in ["human","undead"]:
		var heading := Label.new()
		heading.text = "阵亡强盗" if team == "human" else "己方阵亡"
		heading.add_theme_color_override("font_color",Color("d6c18b"))
		heading.add_theme_font_size_override("font_size",21)
		sections.add_child(heading)
		var counts := {}
		var remains := {}
		for unit in engine.battle_casualties(team):
			counts[unit.type] = int(counts.get(unit.type,0))+1
			remains[unit.type] = int(remains.get(unit.type,0))+engine.casualty_remains(unit)
		if counts.is_empty():
			var empty := Label.new()
			empty.text = "无阵亡"
			sections.add_child(empty)
		var portraits := HFlowContainer.new()
		portraits.add_theme_constant_override("h_separation",16)
		portraits.add_theme_constant_override("v_separation",12)
		sections.add_child(portraits)
		for kind in counts:
			add_casualty_portrait(portraits,kind,int(counts[kind]),team,int(remains[kind]))
	var total := Label.new()
	total.text = "尸体残骸总计：%d" % engine.earned_corpse_remains()
	total.add_theme_color_override("font_color",Color("d6c18b"))
	total.add_theme_font_size_override("font_size",23)
	body.add_child(total)
	if campaign_mode and campaign != null:
		for evolution in campaign.last_evolutions:
			var notice := Label.new()
			notice.text = "蝇王之赐 · %s" % evolution
			body.add_child(notice)
	var confirm := Button.new()
	confirm.text = "继续" if campaign_mode else "关闭"
	confirm.custom_minimum_size.y = 42
	confirm.pressed.connect(func():
		victory_overlay.hide()
		if campaign_mode and campaign != null and campaign.confirm_rewards():
			show_route_state())
	body.add_child(confirm)

	# Draw above the battle HUD even if another panel was added after this overlay.
	hud.move_child(victory_overlay,-1)
	victory_overlay.show()
	var shown_battle = engine
	await get_tree().process_frame
	if engine != shown_battle or not victory_overlay.visible or not is_instance_valid(scroll): return
	scroll.custom_minimum_size.y = minf(sections.get_combined_minimum_size().y,get_viewport_rect().size.y*0.58)
	confirm.grab_focus()

func add_casualty_portrait(parent: Control, unit_type: String, count: int, team := "human", remains := -1):
	var tile := VBoxContainer.new()
	tile.custom_minimum_size.x = 118
	parent.add_child(tile)
	var definitions: Dictionary = campaign.definitions if campaign != null else engine.definitions
	var art := preload("res://scripts/visual/PiecePortrait.gd").new()
	art.unit_type = unit_type
	art.team = team
	art.tier = int(definitions[unit_type].get("tier",1))
	art.custom_minimum_size = Vector2(118,112)
	tile.add_child(art)
	var caption := Label.new()
	caption.text = "%s ×%d" % [definitions[unit_type].name,count]
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.add_child(caption)
	if remains >= 0:
		var amount := Label.new()
		amount.text = "残骸：%d" % remains
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		amount.add_theme_color_override("font_color",Color("d6c18b"))
		tile.add_child(amount)

var acquisition_dialog: AcceptDialog

func show_acquisition_notice():
	if campaign == null or campaign.pending_acquisitions.is_empty(): return
	if is_instance_valid(acquisition_dialog) and acquisition_dialog.visible and not acquisition_dialog.is_queued_for_deletion(): return
	var received: Dictionary = campaign.pending_acquisitions.duplicate()
	campaign.pending_acquisitions.clear()
	acquisition_dialog = AcceptDialog.new()
	var dialog := acquisition_dialog
	dialog.title = "获得随从"
	dialog.ok_button_text = "确认"
	dialog.min_size = Vector2i(520,260)
	flow_layer.add_child(dialog)
	var portraits := HFlowContainer.new()
	portraits.add_theme_constant_override("h_separation",16)
	dialog.add_child(portraits)
	for kind in received: add_casualty_portrait(portraits,kind,int(received[kind]),"undead")
	dialog.visibility_changed.connect(func():
		if dialog.visible: return
		dialog.queue_free()
		if acquisition_dialog == dialog:
			acquisition_dialog = null
			show_acquisition_notice.call_deferred())
	dialog.confirmed.connect(dialog.queue_free)
	dialog.popup_centered()


func show_camp():
	if campaign.uses_branching_map and campaign.state == "camp" and campaign.completed == campaign.stage and campaign.stage < campaign.last_stage:
		advance_campaign()
		return
	set_wasteland_audio(false)
	flow.reset(campaign.route_name+" / 节点完成", "整顿队伍", "调整出战阵型，或花费尸体召唤单位。" if campaign is LinearRoute else "阵亡和献祭都会永久移除成员。可调整出战阵型，也可向献祭石献祭。")
	flow.route_progress(campaign.completed,campaign.stage,campaign.nodes)
	var columns = flow.row()
	var team = flow.card("队伍 · %d名随从" % campaign.roster.size(),"最多出战6名随从，另加法师。\n其余单位留在候补。",columns)
	flow.button("manage","管理队伍",show_team,team)
	if campaign.stage < campaign.last_stage:
		var next: Dictionary = campaign.nodes[str(campaign.stage+1)]
		var card = flow.card("下一节点", "第%d节点 · %s" % [campaign.stage+1,next.title],columns)
		flow.button("advance","继续前进",advance_campaign,card)
	show_relic_summary()
	flow.button("main","返回主菜单",show_main_menu)

func show_completion():
	set_wasteland_audio(false)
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

var formation_dirty := false
var formation_campaign: Campaign
var formation_test_level := 0
var test_formations: Dictionary = {}

func open_formation():
	formation_campaign = campaign
	formation_test_level = 0
	formation_dirty = false
	show_team()

func show_formation():
	flow.reset("测试关卡" if formation_test_level > 0 else campaign.route_name+" / 队伍管理","初始布阵","左键点击兵牌打开单位详情。拖动兵牌调整位置，同排可交换。")
	var slots: Array = formation_campaign.formation_slots()
	var by_id := {}
	for member in formation_campaign.roster: by_id[member.id] = member
	for row in formation_campaign.formation_row_order():
		flow.label(formation_campaign.formation_row_label(row),19)
		var grid := GridContainer.new()
		grid.columns = formation_campaign.formation_columns
		grid.add_theme_constant_override("h_separation",4)
		flow.body.add_child(grid)
		for column in formation_campaign.formation_columns:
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
			if slot.member_id != "":
				slot.pressed.connect(show_formation_member.bind(slot.member_id))
			grid.add_child(slot)
	var reserves := formation_campaign.reserve_members()
	if not reserves.is_empty():
		var reserve_list := HFlowContainer.new()
		flow.card("候补随从","左键点击查看单位详情。").add_child(reserve_list)
		for member in reserves:
			var name_text := str(formation_campaign.definitions[member.type].name)
			flow.button("formation_reserve_"+member.id,name_text,show_formation_member.bind(member.id),reserve_list)
	if formation_test_level > 0:
		flow.button("formation_start","开始测试",start_test.bind(formation_test_level))
		flow.button("formation_back","返回测试关卡",show_tests)
	else:
		flow.button("formation_back","返回队伍",finish_formation)

func show_formation_member(id: String):
	var entry: Dictionary = formation_campaign.trait_member(id)
	if entry.is_empty(): return
	var definitions: Dictionary = formation_campaign.definitions
	var d := Rules.effective_definition(definitions,entry)
	var columns = open_member_popup("测试关卡 / 初始布阵",str(d.name),show_formation)
	add_member_skills(columns,d,int(entry.get("hp",d.hp)),int(entry.get("max_hp",d.hp)),int(entry.get("growth_hits",0)),definitions)

func move_formation_slot(id: String, row: int, column: int):
	if not formation_campaign.move_formation_member(id,row,column): return
	formation_dirty = true
	if formation_test_level > 0: show_formation()
	else:
		if campaign.state == "battle": install_battle(campaign.retry())
		show_team()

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
		return editable and data is Dictionary and data.has("team_member") and data.team_member != member_id
	func _drop_data(_position: Vector2, data: Variant):
		drop_member.call(str(data.team_member),-1 if in_reserve else rank,column)

func team_slot(parent: Node, member: Dictionary, rank: int, column: int) -> Button:
	var slot := TeamSlot.new()
	slot.member_id = str(member.get("id",""))
	slot.required = member.get("type","") == "pale_lady"
	slot.rank = rank
	slot.in_reserve = rank < 0
	slot.column = column
	slot.editable = campaign.can_edit_formation()
	slot.drop_member = move_team_member
	configure_roster_card(slot,member,-1 if slot.in_reserve else column,false)
	if slot.member_id != "":
		slot.tooltip_text += "\n左键查看单位详情。"
		slot.pressed.connect(show_team_member.bind(slot.member_id))
	slot.tooltip_text += "\n拖至出战格上场或换位；拖至候补区下场。"
	parent.add_child(slot)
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
		text = "%s\n%s\n%d/%d" % [Rules.follower_prefix(member),campaign.definitions[member.type].name,hp,member.max_hp]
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
	for rank in campaign.formation_row_order():
		var count: int = campaign.formation_columns-slots[rank].count("")
		flow.label(campaign.formation_row_label(rank)+" · %d" % count,19,Color("d6c18b"))
		var grid := GridContainer.new()
		grid.columns = campaign.formation_columns
		grid.add_theme_constant_override("h_separation",5)
		flow.body.add_child(grid)
		for column in campaign.formation_columns:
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
	show_team()

func show_team(id: String = ""):
	show_acquisition_notice.call_deferred()
	if campaign_mode and campaign is LinearRoute:
		show_inventory_team(id)
		return
	if id == "" and is_instance_valid(member_dialog): member_dialog.hide()
	if campaign == null or not campaign_mode:
		flow.reset("测试关卡", "队伍管理仅用于正式路线", "测试战斗不生成永久队伍。")
		flow.button("back","返回战斗",func(): flow.hide())
		return
	if not campaign.trait_member(id).is_empty():
		show_team_member(id)
		return
	flow.reset(campaign.route_name+" / 队伍管理", "亡者名册", "左键点击兵牌打开单位详情。拖动兵牌可调整出战位置或在出战与候补间切换。")
	var toolbar = flow.row()
	flow.button("back","返回战斗" if campaign.state == "battle" else "返回旅程",func():
		if campaign.state == "battle": flow.hide()
		else: show_route_state()
	,toolbar)
	flow.buttons["formation_back"] = flow.buttons.back
	flow.button("sacrifice_entry","亡灵仪式",show_sacrifice_menu,toolbar,not campaign.can_attribute())
	flow.button("formation","调整站位：拖动兵牌",open_formation,toolbar,not campaign.can_edit_formation())
	var count_label = flow.label("出战 %d/6 · 尸体残骸 %d" % [maxi(0,campaign.formation_positions().size()-1),campaign.corpse_remains],18,Color("d6c18b"))
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slots: Array = campaign.formation_slots()
	for rank in campaign.formation_row_order():
		var count: int = campaign.formation_columns-slots[rank].count("")
		flow.label(campaign.formation_row_label(rank)+" · %d" % count,19,Color("d6c18b"))
		var grid := GridContainer.new()
		grid.columns = campaign.formation_columns
		grid.add_theme_constant_override("h_separation",5)
		flow.body.add_child(grid)
		for column in campaign.formation_columns:
			team_slot(grid,campaign.trait_member(slots[rank][column]),rank,column)
	var reserves: Array = campaign.reserve_members()
	var stash = flow.card("候补随从 · %d人" % reserves.size(),"拖入出战单位可将其移至候补。")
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

func show_team_member(id: String):
	if campaign is LinearRoute:
		if is_instance_valid(team_inventory): team_inventory.show_member(id)
		else: show_inventory_team(id)
		return
	var member: Dictionary = campaign.trait_member(id)
	if member.is_empty():
		show_team()
		return
	var columns = open_member_popup(campaign.route_name+" / 亡者名册",follower_label(member),show_team)
	var live: Dictionary = campaign.battle.unit(id) if campaign.state == "battle" and campaign.battle != null else {}
	var d: Dictionary = campaign.member_definition(member) if live.is_empty() else campaign.battle.unit_definition(live)
	var stats: Dictionary = live if not live.is_empty() else member
	add_member_skills(columns,d,int(stats.hp),int(stats.max_hp),int(stats.get("growth_hits",0)),campaign.definitions)
	var management: VBoxContainer = flow.card("队伍管理","持有尸体残骸 %d" % campaign.corpse_remains,columns)
	if member.type == "pale_lady":
		flow.label("法师必须上场，阵亡即战败。",17,Color("bbc8c7"),management)
		flow.button("buy_summon_charge","补充召唤 1 次 · 3 残骸",func():
			if campaign.buy_skeleton_summon(): show_team_member(id)
		,management,not campaign.can_attribute() or campaign.corpse_remains < 3)
		flow.label("用掉的召唤次数需要重新补充。",16,Color("bbc8c7"),management)
		add_mage_summon_controls(management,func(): show_team_member(id))
	show_member_upgrades(management,member)
	var remains: int = campaign.corpse_return_value(id)
	if remains > 0:
		flow.button("return_servant","返还尸体 · +%d 残骸" % remains,func():
			attribute_dialog("返还尸体","将%s返还为%d个尸体残骸？该仆从将永久离队。" % [follower_label(member),remains],"确认返还",func():
				if campaign.return_servant_to_remains(id): show_team())
		,management,not campaign.can_attribute())

func open_member_popup(context: String, unit_name: String, back: Callable) -> HBoxContainer:
	var scroll_position := member_scroll.scroll_vertical if is_instance_valid(member_scroll) and member_dialog.visible else 0
	if not is_instance_valid(member_dialog):
		member_dialog = AcceptDialog.new()
		member_dialog.name = "MemberDetails"
		member_dialog.ok_button_text = "关闭"
		member_dialog.exclusive = true
		member_dialog.dialog_hide_on_ok = true
		add_child(member_dialog)
		member_dialog.confirmed.connect(close_member_popup)
		member_dialog.canceled.connect(close_member_popup)
	member_dialog.set_meta("back",back)
	member_dialog.set_meta("team_scroll",flow.scroll.scroll_vertical)
	member_dialog.title = unit_name + " · 单位详情"
	if is_instance_valid(member_scroll):
		member_dialog.remove_child(member_scroll)
		member_scroll.queue_free()
	for key in ["upgrade_hp","upgrade_damage","upgrade_ap","buy_summon_charge","return_servant"]:
		flow.buttons.erase(key)
	member_scroll = ScrollContainer.new()
	member_scroll.name = "DetailsScroll"
	member_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	member_dialog.add_child(member_scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",14)
	member_scroll.add_child(content)
	flow.label(context,16,Color("d6c18b"),content)
	flow.label(unit_name,26,Color.WHITE,content)
	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation",16)
	content.add_child(columns)
	var viewport_size := get_viewport_rect().size
	member_dialog.popup_centered(Vector2i(int(minf(1020,viewport_size.x*0.9)),int(minf(760,viewport_size.y*0.88))))
	member_scroll.set_deferred("scroll_vertical",scroll_position)
	return columns

func close_member_popup():
	if not is_instance_valid(member_dialog): return
	member_dialog.hide()
	var back: Callable = member_dialog.get_meta("back")
	var scroll_position: int = member_dialog.get_meta("team_scroll",0)
	back.call()
	flow.scroll.set_deferred("scroll_vertical",scroll_position)

func add_member_skills(parent: Node, d: Dictionary, hp: int, max_hp: int, growth_hits: int, definitions: Dictionary):
	var info: VBoxContainer = flow.card("属性与技能","生命 %d/%d · 基础伤害 %d · %d AP · 速度 %d" % [hp,max_hp,d.damage,d.ap,d.speed],parent)
	flow.label(normal_action_text(d),18,Color("c2eee7"),info)
	for kind in d.get("extra_actions",{}):
		var action: Dictionary = d.extra_actions[kind]
		flow.label("%s · %dAP\n%s" % [action.name,action.cost,extra_action_description(d,kind)],18,Color("c2eee7"),info)
	if d.has("command_costs"):
		var costs: Dictionary = d.command_costs
		flow.label("进攻命令 · %dAP\n全地图选目标格，指挥仆从推进并攻击沿路敌人。" % costs.ORDER_ATTACK,18,Color("c2eee7"),info)
		flow.label("防御命令 · %dAP\n全地图选目标格，指挥仆从前去守卫。" % costs.ORDER_DEFEND,18,Color("c2eee7"),info)
	if d.special != "":
		flow.label("%s · %dAP\n%s" % [d.special_name,d.special_cost,special_action_description(d.special)],18,Color("c2eee7"),info)
	if d.has("evolve_to"):
		flow.label("蝇王之赐：%d/%d次；战后进化为%s" % [growth_hits,int(d.evolve_hits),definitions[d.evolve_to].name],17,Color("bbc8c7"),info)
	if d.has("trait_description"):
		flow.label("被动："+str(d.trait_description),17,Color("d6c18b"),info)
	if int(d.get("extra_corpse",0)) > 0:
		flow.label("被动：死亡后在八邻空格额外生成%d具尸体。" % int(d.extra_corpse),17,Color("d6c18b"),info)

func show_member_upgrades(info: VBoxContainer, member: Dictionary):
	var id: String = member.id
	for upgrade in Campaign.CORPSE_UPGRADES:
		var cost: int = campaign.upgrade_cost(id,upgrade)
		if cost <= 0: continue
		var title: String = {"hp":"最大生命 +5","damage":"基础伤害 +1","ap":"最大 AP +1"}[upgrade]
		var used := int(member.get("corpse_upgrades",{}).get(upgrade,0))
		flow.button("upgrade_"+upgrade,"%s · %d 残骸 · %d/%d" % [title,cost,used,Campaign.CORPSE_UPGRADES[upgrade].size()],func():
			if campaign.upgrade_with_remains(id,upgrade): show_team_member(id)
		,info,not campaign.can_attribute() or campaign.corpse_remains < cost)

func show_sacrifice_menu():
	if campaign is LinearRoute:
		show_linear_recruitment()
		return
	if campaign == null or not campaign.can_attribute(): return
	flow.reset("队伍管理","亡灵仪式","持有尸体残骸 %d" % campaign.corpse_remains)
	var columns = flow.row()
	var recruit = flow.card("召唤仆从","召唤 1 名随机Ⅰ阶仆从，来自所选体系，永久加入队伍。",columns)
	flow.button("recruit_servant","召唤 · 5 残骸",func():
		if campaign.recruit_with_remains(): show_sacrifice_menu()
	,recruit,campaign.corpse_remains < 5 or campaign.summon_pool().is_empty())
	var summon = flow.card("召唤亲信","累计献祭 10 名仆从。当前 %d/10。" % campaign.elite_sacrifice_progress,columns)
	flow.button("summon_elite","召唤",show_elite_summoning,summon)
	flow.button("back_sacrifice","返回队伍",show_team)

func retry_current():
	if busy: return
	if campaign_mode and campaign != null:
		var next = campaign.retry()
		if next != null: install_battle(next)
		elif campaign.state == "defeated": show_defeat()
	else: restart()

func show_defeat():
	set_wasteland_audio(false)
	var can_retry: bool = not campaign.trait_member("pale_lady").is_empty()
	flow.reset(campaign.route_name+" / 战败", "旅途在此中断", "阵亡成员已永久离队。可用剩余成员重试本关。" if can_retry else "法师已阵亡。")
	if can_retry: flow.button("retry","重试本关",retry_current)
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
	if unit_type == "hollow_ghoul" or d.get("ranged_shield",false): lines.append(str(d.trait_description))
	if int(d.get("extra_corpse",0)) > 0: lines.append("死亡后在八邻空格额外生成一具尸体。")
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
	if campaign is LinearRoute:
		show_linear_recruitment()
		return
	if campaign == null or not campaign.can_attribute(): return
	var limit := Campaign.ELITE_SACRIFICE_COST
	flow.reset("献祭石 / 召唤", "召唤亲信", "每累计献祭%d名仆从，召唤一位亲信。亲信占用随从出战名额。" % limit)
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
	if campaign.elite_sacrifice_progress >= limit:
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
		return str(member.type).begins_with("hollow_") and (member.id in selected_ids or selected_ids.size() < limit-int(campaign.elite_sacrifice_progress))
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
	if is_instance_valid(member_dialog) and member_dialog.visible: member_dialog.add_child(dialog)
	else: add_child(dialog)
	dialog.canceled.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		dialog.hide()
		dialog.queue_free()
		action.call()
	)
	dialog.popup_centered(Vector2i(560,200))
	return dialog

func show_route_map():
	set_wasteland_audio(false)
	flow.reset(campaign.route_name,"荒野歧途 · 第%d节点" % campaign.stage,"沿连线向上前进。只能查看当前位置和接下来两层。")
	flow.scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if campaign.event_result != "": flow.label(campaign.event_result,18,Color("d6c18b"))
	var controls = flow.row()
	flow.button("manage","管理队伍",show_team,controls)
	flow.button("main","返回主菜单",show_main_menu,controls)
	flow.label("尸体残骸 %d" % campaign.corpse_remains,20,Color("d6c18b"),controls)
	var map = preload("res://scripts/RouteMap.gd").new()
	map.build(campaign)
	map.location_chosen.connect(func(lane):
		if campaign.choose_location(lane): show_route_state())
	flow.body.add_child(map)

func show_route_event():
	if campaign is LinearRoute:
		show_linear_event()
		return
	set_wasteland_audio(false)
	flow.reset(campaign.route_name+" / 第%d节点" % campaign.stage,campaign.node().title,campaign.event_description())
	if int(campaign.node().event) == 8:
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
		,sacrifice,not campaign.roster.any(Campaign.is_confidant))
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

func show_inventory_team(id := ""):
	if is_instance_valid(member_dialog): member_dialog.hide()
	flow.reset(campaign.route_name+" / 队伍管理","出战阵型与候补","")
	var toolbar = flow.row()
	flow.button("back","返回战斗" if campaign.state == "battle" else "返回旅程",func():
		if campaign.state == "battle": flow.hide()
		else: show_route_state()
	,toolbar)
	flow.button("sacrifice_entry","召唤单位",show_linear_recruitment,toolbar,not campaign.can_attribute())
	team_inventory = preload("res://scripts/TeamInventory.gd").new()
	flow.body.add_child(team_inventory)
	team_inventory.setup(campaign,self)
	if not id.is_empty(): team_inventory.show_member(id)

func show_linear_recruitment():
	show_acquisition_notice.call_deferred()
	if campaign.pending_servant_summon:
		show_servant_species()
		return
	flow.reset(campaign.route_name,"召唤单位","持有 %d尸体 · 亲信召唤价格按整局累计次数递增，返还不降价。" % campaign.corpse_remains)
	flow.button("recruit_servant","献祭3尸体 · 选择种族召唤Ⅰ阶仆从",func():
		if campaign.recruit_with_remains(): show_linear_recruitment()
	,null,not campaign.can_attribute() or campaign.corpse_remains < 3)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	flow.body.add_child(grid)
	for kind in Campaign.ELITE_TYPES:
		var d: Dictionary = campaign.definitions[kind]
		var owned: bool = campaign.roster.any(func(m): return m.type == kind)
		var card = flow.card(str(d.name),"生命%d · 基础伤害%d · %dAP · 速度%d" % [d.hp,d.damage,d.ap,d.speed],grid)
		flow.button("summon_"+kind,"已拥有" if owned else "召唤 · %d尸体" % campaign.confidant_price(),func():
			if campaign.buy_confidant(kind): show_linear_recruitment()
		,card,owned or not campaign.can_attribute() or campaign.corpse_remains < campaign.confidant_price())
	flow.button("back","返回队伍",show_team)

func show_linear_event():
	flow.reset(campaign.route_name+" / 第%d节点" % campaign.stage,campaign.node().title,"奖励每个节点只能领取一次。")
	flow.label("掷一枚六面骰，点数即获得的尸体数。",22)
	flow.button("roll_remains","掷骰子",func():
		var amount: int = campaign.roll_remains()
		if amount > 0:
			show_route_state()
			var result := AcceptDialog.new()
			result.title = "尸体骰子"
			result.dialog_text = "⚄  掷出%d点，获得%d尸体。" % [amount,amount]
			result.ok_button_text = "收下"
			add_child(result)
			result.confirmed.connect(result.queue_free)
			result.canceled.connect(result.queue_free)
			result.popup_centered(Vector2i(420,180)))
	flow.button("manage","管理队伍",show_team)

func show_servant_species():
	flow.reset(campaign.route_name,"选择召唤种族","已献祭3具尸体。选择一个种族，随机获得该种族的一名Ⅰ阶仆从；不会再次扣费。")
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	flow.body.add_child(grid)
	for system in campaign.SYSTEM_POOLS.size():
		var pool: Array = campaign.SYSTEM_POOLS[system]
		var names: Array = pool.map(func(kind): return campaign.definitions["hollow_"+kind].name)
		var card = flow.card(campaign.SYSTEM_NAMES[system],"随机获得1名：\n"+"、".join(names),grid)
		flow.button("summon_species_%d" % system,"选择此种族",func():
			if campaign.choose_recruit_system(system):
				var obtained: String = campaign.definitions[campaign.roster.back().type].name
				show_linear_recruitment()
				show_acquisition_notice()
				flow.label("召唤成功："+obtained,22,Color("d6c18b"))
		,card)
	flow.button("back","返回队伍（保留本次召唤）",show_team)

func add_mage_summon_controls(parent: Node, changed: Callable):
	var names: Array = preload("res://scripts/RouteThree.gd").SYSTEM_NAMES
	var pools: Array = preload("res://scripts/RouteThree.gd").SYSTEM_POOLS
	for from_corpse in [false,true]:
		var current: String = campaign.corpse_summon_type if from_corpse else campaign.battle_summon_type
		flow.label(("复生尸体" if from_corpse else "召唤骷髅")+" · 当前："+str(campaign.definitions[current].name),18,Color("d6c18b"),parent)
		var species := OptionButton.new()
		species.name = "CorpseSummonSpecies" if from_corpse else "BattleSummonSpecies"
		for name in names: species.add_item(name)
		species.disabled = not campaign.can_attribute()
		parent.add_child(species)
		var units := OptionButton.new()
		units.name = "CorpseSummonUnit" if from_corpse else "BattleSummonUnit"
		units.disabled = not campaign.can_attribute()
		parent.add_child(units)
		var fill_units := func(index: int):
			units.clear()
			units.add_item("请选择具体单位")
			for kind in pools[index]:
				units.add_item(campaign.definitions["hollow_"+kind].name)
				units.set_item_metadata(units.item_count-1,"hollow_"+kind)
		var active := 0
		for index in pools.size():
			if current.trim_prefix("hollow_") in pools[index]: active = index
		species.select(active)
		fill_units.call(active)
		for index in range(1,units.item_count):
			if units.get_item_metadata(index) == current: units.select(index)
		species.item_selected.connect(fill_units)
		units.item_selected.connect(func(index):
			if index > 0 and campaign.configure_mage_summon(str(units.get_item_metadata(index)),from_corpse): changed.call())
