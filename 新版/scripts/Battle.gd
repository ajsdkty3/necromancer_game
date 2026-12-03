extends Node2D
const Rules = preload("res://scripts/Rules.gd")
const HollowPolicy = preload("res://scripts/HollowPolicy.gd")
const Policy = preload("res://scripts/HumanPolicy.gd")
const SIZE := 52.0
const BLUE := Color(0.22, 0.68, 1.0)
const RED := Color(1.0, 0.25, 0.31)
var engine
var level := 1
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

func _ready():
	create_ui()
	restart()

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
	menu.add_item("重新开始", 0)
	menu.add_item("第一关 · 荒野遭遇", 1)
	menu.add_item("第二关 · 强盗伏击", 2)
	menu.id_pressed.connect(func(id):
		if id > 0: level = id
		restart())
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

func restart():
	if busy: return
	engine = Rules.new(-1,true,level)
	restart_button.text = engine.setup.name + "　▾"
	shown = engine.observation()
	selected = ""
	mode = ""
	offset = Vector2(350,185)
	logs = [engine.setup.name, "亡灵先手：30支配力，每回合恢复10。", "人类顺序：" + " → ".join(engine.human_order.map(func(id): return Rules.log_unit(engine.unit(id)))), "架镰响应进入／区内移动／离开，移动先扣本步费用。"]
	refresh()

func selected_unit() -> Dictionary:
	return engine.unit(selected)

func refresh():
	legal = engine.actions(selected) if selected != "" else []
	reachable = engine.paths(selected) if selected != "" and not selected_unit().get("autonomous",false) else {}
	if selected != "" and not selected_unit().alive:
		selected = ""
		mode = ""
	status.text = "第%d回合 · %s\n支配力 %d/%d　每回合+%d\n速度高者先行动（同速顺序开局固定）\n%s" % [shown.round, "亡灵" if shown.phase == "undead" else "人类", shown.domination, shown.cap, shown.regen, "残魂自动行动" if engine.active_hollow() != "" else ("动画播放中" if busy else "选择单位查看详情")]
	end_button.disabled = busy or not engine.player_turn() or engine.winner != ""
	restart_button.disabled = busy
	result_label.text = "" if busy or engine.winner == "" else ("胜利！人类已被击败" if engine.winner == "undead" else "战败 · 在菜单中重新开始")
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
			detail.text += ("共享支配力 %d/%d\n魂归主宰：死亡恢复5支配力" % [engine.domination,engine.cap]) if u.team == "undead" else ("AP %d/%d · 速度%d\n众志成城：每名正交邻格人类友军使伤害+1（当前+%d）" % [u.ap,u.max_ap,u.speed,engine.bonus(u)])
			if u.get("autonomous",false):
				detail.text = "%s\nHP %d/%d · 基础伤害%d\n残魂 · 自动行动\n独立AP %d/%d（每回合恢复）\n魂归主宰：死亡恢复5支配力" % [u.name,u.hp,u.max_hp,d.damage,u.ap,u.max_ap]
			if u.get("faction", "") == "bandit":
				detail.text = "%s\nHP %d/%d · AP %d/%d\n强盗 · 速度%d · 基础伤害%d\n恃众凌弱：攻击被包围目标，基础伤害+1，再计算倍率与次数。" % [u.name,u.hp,u.max_hp,u.ap,u.max_ap,u.speed,d.damage]
			for pair in [["braced","架镰中"],["protecting","护卫中"],["disarmed","缴械：无法攻击"],["stunned","眩晕：无法行动"]]:
				if u[pair[0]]: detail.text += "\n" + pair[1]
			add_action("移动 · 每格1点", "MOVE", not reachable.is_empty(), "没有可达空格／无法行动")
			var normal_text: String
			match d.normal:
				"SWEEP": normal_text = "横扫 · 20支配力\n周围8格各10伤害，含友伤"
				"BRACE": normal_text = "架镰 · 10点\n先击八邻格敌人：1基础伤害\n点自身可空放；移动触发%d基础伤害\n移动解除" % d.damage
				"CHOP": normal_text = "重劈 · 4AP\n十字一格 · 3基础伤害"
				"SHOOT": normal_text = "速射 · 6AP\n八方向直线5格 · 3基础伤害\n障碍阻挡；命中首个单位，含友伤"
				_: normal_text = "护卫 · 5AP\n承受八邻格友军伤害\n移动解除"
			add_action(normal_text, d.normal, has_kind(d.normal), "资源不足／无目标／当前状态不可用")
			var special_text: String = "%s · %d点\n" % [d.special_name,d.special_cost]
			match d.special:
				"CLEAVE": special_text += "十字一格 · 20伤害"
				"DISARM": special_text += "十字一格 · %d伤害＋缴械" % d.damage
				"BASH": special_text += "十字一格 · 1伤害＋眩晕"
				"FRENZY": special_text += "十字一格 · 连续3次基础伤害"
				"WEAK_SHOT": special_text += "八方向直线5格 · 基础伤害×2\n障碍阻挡；命中首个单位，含友伤"
			add_action("优势动作：" + special_text + "\n需三名友军包围目标", d.special, has_kind(d.special), "未满足包围／无目标／资源不足")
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
	if busy or not engine.player_turn(): return
	if kind != "" and selected_unit().get("autonomous",false): return
	mode = kind
	if kind == "PROTECT": request_action({"actor":selected,"kind":kind})
	queue_redraw()

func request_action(a: Dictionary):
	if busy or warning.visible or not engine.player_turn() or engine.winner != "": return
	if a.has("actor") and engine.unit(a.actor).get("autonomous",false): return
	if not engine.validate(a): return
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

func _process(delta: float):
	if engine == null: return
	elapsed += delta
	if not warning.visible:
		var direction := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		offset -= direction * delta * 380
		clamp_camera()
	if engine.active_hollow() != "" and not busy and not warning.visible:
		var action: Dictionary = HollowPolicy.choose_action(engine)
		run_action(action)
	elif engine.phase == "human" and not busy and engine.winner == "" and not warning.visible:
		var id: String = engine.human_order[engine.human_index]
		var action: Dictionary = Policy.choose_action(engine.observation(), engine.actions(id))
		if ai_plan_serial != Policy.plan_serial:
			ai_plan_serial = Policy.plan_serial
			logs.append("人类战术：" + str(Policy.last_plan.get("reason","重新评估")))
		run_action(action)
	queue_redraw()

func clamp_camera():
	offset.x = clampf(offset.x, 1145 - engine.width * SIZE, 380)
	offset.y = clampf(offset.y, 730 - engine.height * SIZE, 230)

func _input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed: dragging = false
	if event is InputEventMouseMotion:
		hover = Vector2i(((get_global_mouse_position() - offset) / SIZE).floor())
		if dragging and not warning.visible:
			offset += event.relative
			clamp_camera()

func _unhandled_input(event):
	if engine == null or warning.visible: return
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
		if event.button_index == MOUSE_BUTTON_LEFT and mode == "SWEEP":
			if Rules.adjacent8(Rules.cell(selected_unit().position),p): request_action({"actor":selected,"kind":"SWEEP"})
			return
		if event.button_index == MOUSE_BUTTON_LEFT and mode in ["CLEAVE","DISARM","BASH","CHOP","SHOOT","FRENZY","WEAK_SHOT"]:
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
				draw_style_box(rock_style(),Rect2(at+Vector2(8,8),Vector2.ONE*(SIZE-16)))
				draw_string(font,at+Vector2(10,32),"障碍",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(0.65,0.7,0.72))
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
		elif mode in ["SWEEP", "CLEAVE", "DISARM", "BASH", "BRACE", "CHOP", "SHOOT", "FRENZY", "WEAK_SHOT"]:
			var range_cells: Array = []
			for y in engine.height:
				for x in engine.width:
					var p := Vector2i(x,y)
					if engine.attack_range(selected_unit(),p,mode == engine.definitions[selected_unit().type].special): range_cells.append(p)
			outline(range_cells,RED)
			if hover in range_cells:
				var preview: Array = range_cells if mode == "SWEEP" else [hover]
				if mode in ["SHOOT","WEAK_SHOT"]:
					var trace: Dictionary = engine.shot_trace(selected_unit(),hover)
					if trace.has("cell"): preview = [Rules.cell(trace.cell)]
				for p in preview: draw_rect(Rect2(screen(p),Vector2.ONE*SIZE),Color(1,0.15,0.22,0.33))
	for p in attack_cells: draw_rect(Rect2(screen(p),Vector2.ONE*SIZE),Color(1,0.15,0.22,0.48))
	for u in shown.units:
		if not u.alive: continue
		var center := screen(Rules.cell(u.position)) + Vector2.ONE*SIZE/2
		if u.id == motion_id: center = offset + motion_from.lerp(motion_to,progress) * SIZE + Vector2.ONE*SIZE/2
		if u.id == actor_effect: center.y -= sin(progress*PI*2)*7
		if u.id == hit_effect: center.x += sin(progress*PI*6)*4
		var color := Color(0.49,0.88,0.85) if u.team == "undead" else Color(0.95,0.75,0.39)
		if u.corpse: color = Color(0.6,0.63,0.65)
		if u.id == hit_effect: color = RED
		if u.id == protected_effect: color = Color.WHITE
		draw_circle(center,22,Color(0.04,0.075,0.09))
		draw_arc(center,22,0,TAU,32,color,1.4,true)
		# 使用正在播放的事件快照，金边随每一步移动／死亡同步变化。
		if Rules.unity_bonus(u, shown.units) > 0:
			draw_arc(center,23,0,TAU,48,Color(1.0,0.7,0.12,0.24),7.0,true)
			draw_arc(center,23,0,TAU,48,Color(1.0,0.78,0.22),2.8,true)
		if u.id == selected: draw_arc(center,26,0,TAU,32,Color(0.8,0.93,1.0),2.0,true)
		var name_text: String = "尸体" if u.corpse else ("禁卫" if u.type == "revenant" else str(u.name))
		var width_text := font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		draw_string(font,center+Vector2(-width_text/2,-2),name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
		var hp_text := "%d/%d" % [u.hp,u.max_hp]
		draw_string(font,center+Vector2(-font.get_string_size(hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x/2,14),hp_text,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color.WHITE if not u.corpse else color)
		if u.braced or u.protecting or u.stunned or u.disarmed:
			var tag := "眩晕" if u.stunned else ("缴械" if u.disarmed else ("架镰" if u.braced else "护卫"))
			draw_string(font,center+Vector2(-16,-28),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color.WHITE)
	if not busy and mode in ["", "MOVE"] and reachable.has(hover):
		var text := "%d%s" % [reachable[hover].size(), "支配力" if selected_unit().team == "undead" else "AP"]
		var cursor := get_global_mouse_position()+Vector2(16,-20)
		draw_rect(Rect2(cursor-Vector2(5,19),Vector2(110,28)),Color(0.02,0.04,0.06,0.95))
		draw_string(font,cursor,text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)

func rock_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.27,0.3,0.31)
	style.set_corner_radius_all(8)
	return style
