extends HBoxContainer
## One viewport for roster, left detail overlay, and right item inventory: drag works across all three.
var campaign
var owner_ui
var selected_id := ""
var left: Control
var board: VBoxContainer
var details: PanelContainer
var bag: VBoxContainer
var notice: Label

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

class BagDrop extends VBoxContainer:
	var accepts: Callable
	var receive: Callable
	func _can_drop_data(_position: Vector2, data) -> bool:
		return data is Dictionary and accepts.is_valid() and accepts.call(data)
	func _drop_data(_position: Vector2, data): receive.call(data)

func setup(run, ui):
	campaign = run
	owner_ui = ui
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size.y = maxf(360,ui.get_viewport_rect().size.y-370)
	add_theme_constant_override("separation",18)
	left = Control.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 2.0
	left.custom_minimum_size.x = 550
	add_child(left)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	board = VBoxContainer.new()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.add_theme_constant_override("separation",12)
	scroll.add_child(board)
	var bag_panel := PanelContainer.new()
	bag_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_panel.custom_minimum_size.x = 280
	add_child(bag_panel)
	var bag_scroll := ScrollContainer.new()
	bag_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bag_panel.add_child(bag_scroll)
	bag = BagDrop.new()
	bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag.add_theme_constant_override("separation",10)
	bag.accepts = func(data): return campaign.can_attribute() and data.has("equipped_member")
	bag.receive = func(data): unload_part(str(data.equipped_member),int(data.slot))
	bag_scroll.add_child(bag)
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

func refresh(message := ""):
	clear(board)
	clear(bag)
	label(board,"队伍 · %d人出战 / 7人 · 尸体 %d" % [campaign.formation_positions().size(),campaign.corpse_remains],20)
	notice = label(board,message,16)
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
	label(bag,"部件背包 · %d件" % campaign.unequipped_parts.size(),23)
	label(bag,"拖动部件调整格子；拖到已有部件上可交换。",16)
	label(bag,"选中单位后点击部件装备；已装备部件可拖回空格。右键部件可返还尸体。",16)
	var item_grid := GridContainer.new()
	item_grid.columns = 4
	item_grid.add_theme_constant_override("h_separation",5)
	item_grid.add_theme_constant_override("v_separation",5)
	bag.add_child(item_grid)
	var inventory: Array = campaign.inventory_slots()
	for slot in inventory.size():
		inventory_tile(item_grid,slot,int(inventory[slot]))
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
		if data.has("inventory_part"): return campaign.can_attribute() and not member.is_empty() and campaign.free_part_slot(id) >= 0
		if not data.has("roster_member") or not campaign.can_edit_formation(): return false
		return not (row < 0 and str(data.roster_member) == "pale_lady")
	tile.receive = func(data):
		if data.has("inventory_part"): equip_part(id,int(data.inventory_part))
		else:
			var moved: bool = campaign.bench_member(str(data.roster_member),col) if row < 0 else campaign.move_formation_member(str(data.roster_member),row,col)
			if moved:
				if campaign.state == "battle": owner_ui.install_battle(campaign.retry())
				refresh()
	tile.pressed.connect(func():
		if not id.is_empty(): show_member(id))
	parent.add_child(tile)

func equip_part(id: String, index: int):
	if id.is_empty():
		notice.text = "请先点击左侧单位，或把部件拖到目标单位上。"
		return
	if campaign.equip_inventory_part(id,index): refresh("已装备部件。")
	else: notice.text = "无法装备：没有空槽，或当前不能更改装备。"

func unload_part(id: String, slot: int):
	if campaign.change_part(id,slot): refresh("部件已放回背包。")

func show_member(id: String):
	var member: Dictionary = campaign.trait_member(id)
	if member.is_empty():
		close_member()
		return
	selected_id = id
	if is_instance_valid(details):
		left.remove_child(details)
		details.queue_free()
	details = PanelContainer.new()
	details.name = "LeftMemberDetails"
	details.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	left.add_child(details)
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
	label(body,"装备槽",22)
	var parts: Array = campaign.equipped_parts(member)
	var capacity: int = campaign.part_capacity(member)
	if capacity == 0: label(body,"法师没有部件装备槽。")
	for slot in capacity:
		var part = parts[slot] if slot < parts.size() else null
		var tile := Tile.new()
		tile.name = "EquippedPart_%d" % slot
		tile.custom_minimum_size.y = 60
		tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tile.text = "空槽 · 可点击右侧背包装备" if part == null else str(campaign.Traits.EFFECTS[part].get("name",part))+"\n"+str(campaign.Traits.EFFECTS[part].text)
		if part != null and campaign.can_attribute():
			tile.payload = {"equipped_member":id,"slot":slot}
			tile.pressed.connect(unload_part.bind(id,slot))
		tile.accepts = func(data): return data.has("inventory_part") and part == null and campaign.can_attribute()
		tile.receive = func(data):
			if campaign.change_part(id,slot,int(data.inventory_part)): refresh("已装备部件。")
		body.add_child(tile)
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
			owner_ui.attribute_dialog("返还单位","返还%s获得%d尸体？该单位将永久离队，已装备部件回到背包。" % [d.name,value],"确认返还",func():
				if campaign.return_servant_to_remains(id):
					close_member()
					refresh())
		,not campaign.can_attribute() or value <= 0)

func close_member():
	selected_id = ""
	if is_instance_valid(details):
		left.remove_child(details)
		details.queue_free()
		details = null

func inventory_tile(parent: Node, slot: int, index: int):
	var tile := Tile.new()
	tile.name = "BagPart_%d" % index if index >= 0 else "BagEmpty_%d" % slot
	tile.custom_minimum_size = Vector2(68,82)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tile.add_theme_font_size_override("font_size",14)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1d3032") if index >= 0 else Color("111d24")
	style.border_color = Color("887b56") if index >= 0 else Color("40545b")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	tile.add_theme_stylebox_override("normal",style)
	if index >= 0:
		var key: String = campaign.unequipped_parts[index]
		var effect: Dictionary = campaign.Traits.EFFECTS[key]
		tile.text = "%d\n%s" % [slot+1,effect.get("name",key)]
		tile.tooltip_text = str(effect.text)+"\n点击装备 · 拖动换格 · 右键返还1尸体"
		tile.payload = {"inventory_part":index} if campaign.can_attribute() else {}
		tile.pressed.connect(func(): equip_part(selected_id,index))
		tile.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and campaign.can_attribute():
				tile.accept_event()
				owner_ui.attribute_dialog("返还部件","将%s返还为1具尸体？" % effect.get("name",key),"确认返还",func():
					if campaign.return_part(index): refresh("部件已返还，获得1尸体。")))
	else:
		tile.text = str(slot+1)
		tile.tooltip_text = "空格：拖入背包部件，或拖入已装备部件卸下。"
	tile.accepts = func(data):
		if not campaign.can_attribute(): return false
		if data.has("inventory_part"): return int(data.inventory_part) != index
		return index == -1 and data.has("equipped_member")
	tile.receive = func(data):
		if data.has("inventory_part"):
			if campaign.move_inventory_part(int(data.inventory_part),slot): refresh()
		elif campaign.unload_part_to_inventory(str(data.equipped_member),int(data.slot),slot): refresh("部件已放入指定格子。")
	parent.add_child(tile)
