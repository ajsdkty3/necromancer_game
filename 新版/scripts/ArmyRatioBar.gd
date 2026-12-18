extends Control
## Displayed-event snapshot keeps the count in sync with death/summon animations.
var allied_count := 0
var enemy_count := 0

func update_units(units: Array):
	allied_count = 0
	enemy_count = 0
	for u in units:
		if not u.get("alive",false) or u.get("corpse",false): continue
		if u.team == "undead": allied_count += 1
		else: enemy_count += 1
	tooltip_text = "存活单位人数比（含临时召唤，不含尸体），不代表伤害或实际战力"
	queue_redraw()

func _draw():
	var rect := Rect2(Vector2.ZERO,size)
	draw_rect(rect,Color("102026"))
	var total := allied_count+enemy_count
	if total > 0:
		var split := size.x*float(allied_count)/total
		if split > 0: draw_rect(Rect2(0,0,split,size.y),Color("267c80"))
		if split < size.x: draw_rect(Rect2(split,0,size.x-split,size.y),Color("923b46"))
		if split > 0 and split < size.x: draw_line(Vector2(split,0),Vector2(split,size.y),Color("e6d5ad"),2)
	draw_rect(rect,Color("b3bab4"),false,1)
	var font := ThemeDB.fallback_font
	var baseline := (size.y-font.get_height(16))/2+font.get_ascent(16)
	draw_string(font,Vector2(10,baseline),"己方 %d" % allied_count,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
	draw_string(font,Vector2(0,baseline),"%d : %d" % [allied_count,enemy_count],HORIZONTAL_ALIGNMENT_CENTER,size.x,16,Color.WHITE)
	draw_string(font,Vector2(0,baseline),"敌方 %d" % enemy_count,HORIZONTAL_ALIGNMENT_RIGHT,size.x-10,16,Color.WHITE)
