extends Control
var campaign
var owner_ui
var selected_id := ""
var board: VBoxContainer
var details: PanelContainer

class Tile extends Button:
	var payload: Dictionary = {}
	var accepts: Callable
	var receive: Callable
	func _get_drag_data(_position: Vector2):
		if payload.is_empty(): return null
		var label := Label.new()
		label.text = text
		set_drag_preview(label)
		return payload.duplicate()
	func _can_drop_data(_position: Vector2, data) -> bool:
		return data is Dictionary and accepts.is_valid() and accepts.call(data)
	func _drop_data(_position: Vector2, data): receive.call(data)

func setup(run, ui):
	campaign = run
	owner_ui = ui
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = maxf(360,ui.get_viewport_rect().size.y-370)
	custom_minimum_size.x = 550
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	board = VBoxContainer.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_constant_override("separation",12)
	scroll.add_child(board)
	refresh()

func clear(container: Node):
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()

func label(parent: Node, text: String, size := 17):
	return owner_ui.flow.label(text,size,Color("d6c18b"),parent)

func button(parent: Node, text: String, action: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 36
	b.disabled = disabled
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func refresh():
	clear(board)
	label(board,"队伍 · %d人出战 / 7人 · 尸体 %d" % [campaign.formation_positions().size(),campaign.corpse_remains],20)
	label(board,"拖动调整阵型和候补，点击查看单位详情。",16)
	var slots: Array = campaign.formation_slots()
	for row in campaign.formation_row_order():
		label(board,campaign.formation_row_label(row))
		var grid := GridContainer.new()
		grid.columns = campaign.formation_columns
		grid.add_theme_constant_override("h_separation",3)
		board.add_child(grid)
		for col in campaign.formation_columns: unit_tile(grid,str(slots[row][col]),row,col)
	label(board,"候补随从",20)
	var reserve_grid := GridContainer.new()
	reserve_grid.columns = 8
	reserve_grid.add_theme_constant_override("h_separation",3)
	board.add_child(reserve_grid)
	var reserves: Array = campaign.reserve_slots()
	for index in reserves.size(): unit_tile(reserve_grid,str(reserves[index]),-1,index)
	if not selected_id.is_empty(): show_member(selected_id)

func unit_tile(parent: Node, id: String, row: int, col: int):
	var member: Dictionary = campaign.trait_member(id)
	var tile := Tile.new()
	if not id.is_empty(): tile.name = "UnitTile_"+id
	tile.custom_minimum_size = Vector2(64,80)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.clip_text = true
	tile.add_theme_font_size_override("font_size",12)
	tile.text = "+" if member.is_empty() else "%s\n%d/%d" % [campaign.definitions[member.type].name,member.hp,member.max_hp]
	tile.tooltip_text = tile.text
	if campaign.can_edit_formation() and not id.is_empty(): tile.payload = {"roster_member":id}
	tile.accepts = func(data):
		if not data.has("roster_member") or not campaign.can_edit_formation(): return false
		return not (row < 0 and str(data.roster_member) == "pale_lady")
	tile.receive = func(data):
		var moved: bool = campaign.bench_member(str(data.roster_member),col) if row < 0 else campaign.move_formation_member(str(data.roster_member),row,col)
		if moved:
			if campaign.state == "battle": owner_ui.install_battle(campaign.retry())
			refresh()
	tile.pressed.connect(func():
		if not id.is_empty(): show_member(id))
	parent.add_child(tile)

func show_member(id: String):
	var member: Dictionary = campaign.trait_member(id)
	if member.is_empty():
		close_member()
		return
	selected_id = id
	if is_instance_valid(details):
		remove_child(details)
		details.queue_free()
	details = PanelContainer.new()
	details.name = "MemberDetails"
	details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(details)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101e25")
	style.border_color = Color("c5ac76")
	style.set_border_width_all(2)
	style.set_content_margin_all(14)
	details.add_theme_stylebox_override("panel",style)
	var shell := VBoxContainer.new()
	details.add_child(shell)
	button(shell,"关闭单位详情",close_member)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	label(body,str(campaign.definitions[member.type].name),24)
	var live: Dictionary = campaign.battle.unit(id) if campaign.state == "battle" and campaign.battle != null else {}
	var d: Dictionary = campaign.member_definition(member) if live.is_empty() else campaign.battle.unit_definition(live)
	var stats: Dictionary = member if live.is_empty() else live
	owner_ui.add_member_skills(body,d,int(stats.hp),int(stats.max_hp),int(stats.get("growth_hits",0)),campaign.definitions)
	if member.type == "pale_lady":
		label(body,"法师必须保留；法师死亡，游戏结束。")
		owner_ui.add_mage_summon_controls(body,func(): refresh())
		button(body,"补充召唤1次 · 3尸体",func():
			if campaign.buy_skeleton_summon(): refresh()
		,not campaign.can_attribute() or campaign.corpse_remains < 3)
	else:
		for upgrade in campaign.CORPSE_UPGRADES:
			var cost: int = campaign.upgrade_cost(id,upgrade)
			if cost <= 0: continue
			var text: String = {"hp":"最大生命+5","damage":"基础伤害+1","ap":"最大AP+1"}[upgrade]
			button(body,"%s · %d尸体" % [text,cost],func():
				if campaign.upgrade_with_remains(id,upgrade): refresh()
			,not campaign.can_attribute() or campaign.corpse_remains < cost)
		var value: int = campaign.corpse_return_value(id)
		button(body,"返还单位 · %d尸体" % value,func():
			owner_ui.attribute_dialog("返还单位","返还%s获得%d尸体？该单位将永久离队。" % [d.name,value],"确认返还",func():
				if campaign.return_servant_to_remains(id):
					close_member()
					refresh())
		,not campaign.can_attribute() or value <= 0)

func close_member():
	selected_id = ""
	if is_instance_valid(details):
		remove_child(details)
		details.queue_free()
		details = null
