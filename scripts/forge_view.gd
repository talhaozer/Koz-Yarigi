extends Control

const Forge = preload("res://scripts/smithing.gd")
const Inv = preload("res://scripts/inventory.gd")
const Style = preload("res://scripts/inventory_view.gd")
const Relic = preload("res://scripts/relic_art.gd")
const Art = preload("res://scripts/art.gd")
const Smith = preload("res://scripts/blacksmith.gd")
const GOLD = Style.GOLD
const IVORY = Style.IVORY
const MUTED = Style.MUTED
const JADE = Style.JADE
const INK = Style.INK
const RULE = Style.RULE
const RED = Color("ff827b")
const GREEN = Color("102524")
const FACE = Color("172f2b")
const TAB_NAMES = ["Güçlendir","Üretim (Dövme)"]
var hud
var game
var craft := false
var selected := 0
var rows := []
var buttons := []
var tabs := []
var scroll := ScrollContainer.new()
var list := VBoxContainer.new()
var submit: Button
var close: Button
var fingerprint := 0
var flash := 0.0
var notice := ""
var notice_time := 0.0

func _ready():
	hud = get_parent()
	game = hud.game
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(480,270)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in 2:
		tabs.append(button(TAB_NAMES[i],Rect2(17+i*154,39,150,22),switch_tab.bind(i==1)))
	close = button("Kapat  [Esc]",Rect2(389,39,74,22),hud.close_menu)
	submit = button("",Rect2(237,218,220,25),confirm)
	scroll.position = Vector2(18,69)
	scroll.size = Vector2(201,180)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",2)
	scroll.add_child(list)
	set_process(false)

func button(title: String,rect: Rect2,action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",10)
	b.add_theme_color_override("font_color",IVORY)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.add_theme_color_override("font_disabled_color",MUTED)
	b.pressed.connect(action)
	b.position = rect.position
	add_child(b)
	style_button(b,false)
	b.size = rect.size
	return b

func style_button(b: Button,accent: bool):
	for state in ["normal","hover","pressed","disabled"]:
		var box := StyleBoxFlat.new()
		var lit: bool = accent or state=="hover"
		box.bg_color = (Color("245044") if lit else GREEN) if state!="disabled" else Color("172122")
		box.border_color = GOLD if lit and state!="disabled" else RULE
		box.set_border_width_all(1)
		b.add_theme_stylebox_override(state,box)

func open():
	set_process(true)
	switch_tab(false)

func switch_tab(make: bool):
	if game.drops.forge_pending!=0:
		return
	craft = make
	notice = ""
	flash = 0
	selected = 0
	scroll.scroll_vertical = 0
	for i in 2:
		style_button(tabs[i],i==int(craft))
	rebuild()

func stamp() -> int:
	return hash([game.inventory.inventory_data,game.quests.available_hunts(),game.drops.forge_pending,game.drops.pending.size()])

func add_row(kind: String,id: int,slot: int,index: int,count: int):
	var item: Dictionary = hud.inventory_view.describe(kind,id,count,slot>=0)
	item.slot = slot
	item.index = index
	rows.append(item)

func rebuild(follow_id: int=-1,follow_slot: int=-1):
	if follow_id<0 and not craft and selected<rows.size():
		follow_id = rows[selected].id
		follow_slot = rows[selected].slot
	rows.clear()
	if craft:
		for i in Forge.RECIPES.size():
			var recipe: Dictionary = Forge.RECIPES[i]
			var id: int = Forge.Codec.IDS[recipe.kind].find(recipe.id)
			if id>=0:
				add_row(recipe.kind,id,-1,i,1)
	else:
		for slot in game.quests.worn.size():
			var id: int = game.quests.worn[slot]
			if id>=0:
				add_row("owned",id,slot,id,1)
		for entry in game.inventory.entries():
			if entry.kind=="owned":
				add_row("owned",entry.id,-1,entry.id,entry.count)
		for i in rows.size():
			if rows[i].id==follow_id and rows[i].slot==follow_slot:
				selected = i
				break
	while buttons.size()<rows.size():
		var i := buttons.size()
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0,28)
		b.flat = true
		b.pressed.connect(select.bind(i))
		b.draw.connect(draw_row.bind(b,i))
		b.mouse_entered.connect(b.queue_redraw)
		b.mouse_exited.connect(b.queue_redraw)
		list.add_child(b)
		buttons.append(b)
	for i in buttons.size():
		buttons[i].visible = i<rows.size()
	selected = clampi(selected,0,maxi(0,rows.size()-1))
	fingerprint = stamp()
	update_controls()

func select(i: int):
	if game.drops.forge_pending!=0 or i>=rows.size():
		return
	selected = i
	notice = ""
	flash = 0.0
	update_controls()

func offer() -> Dictionary:
	if rows.is_empty():
		return {}
	var item: Dictionary = rows[selected]
	return Forge.quote(game.quests,craft,item.index,item.slot)

func update_controls():
	var deal := offer()
	var waiting: bool = game.drops.forge_pending!=0 or not game.drops.pending.is_empty()
	submit.disabled = waiting or not Forge.affordable(game.quests,deal)
	submit.text = "Bekleniyor" if waiting else ("Üret" if craft else "Güçlendir")
	if not waiting and not craft and not rows.is_empty():
		submit.text = "En yüksek seviye" if deal.is_empty() else ("+%d  •  Güçlendir" % Inv.level(deal.id))
	style_button(submit,true)
	for b in buttons:
		b.queue_redraw()
	queue_redraw()

func confirm():
	if stamp()!=fingerprint:
		rebuild()
		return
	if not visible or submit.disabled or rows.is_empty():
		return
	var row: Dictionary = rows[selected]
	game.drops.forge(craft,row.index,row.slot)
	update_controls()

func finished(ok: bool,make: bool,index: int,slot: int):
	if not visible:
		return
	if ok:
		flash = 0.52
		notice = "Eşya çantaya eklendi" if make else "Güçlendirme başarılı"
	else:
		notice = "İşlem yapılamadı"
	notice_time = 1.6
	if ok and not make:
		rebuild(Inv.stack(Inv.base(index),Inv.level(index)+1),slot)
		scroll.ensure_control_visible.call_deferred(buttons[selected])
	else:
		rebuild()

func _process(delta):
	if not visible:
		set_process(false)
		return
	if stamp()!=fingerprint:
		rebuild()
	if flash>0 or notice_time>0:
		flash = maxf(0,flash-delta)
		notice_time = maxf(0,notice_time-delta)
		if notice_time<=0:
			notice = ""
		queue_redraw()

func text(canvas: Control,x: float,y: float,width: int,value: String,tint: Color,px: int=10,align: int=HORIZONTAL_ALIGNMENT_LEFT):
	var font := ThemeDB.fallback_font
	while px>7 and font.get_string_size(value,0,-1,px).x>width:
		px -= 1
	canvas.draw_string(font,Vector2(x,y),value,align,width,px,tint)

func frame(rect: Rect2,edge: Color,inside: Color):
	draw_rect(rect,edge)
	draw_rect(rect.grow(-1),inside)

func draw_row(b: Button,i: int):
	if i>=rows.size():
		return
	var item: Dictionary = rows[i]
	var hue: Color = Style.TINT[item.rarity]
	var box := Rect2(Vector2.ZERO,b.size)
	b.draw_rect(box,GOLD if selected==i else RULE)
	b.draw_rect(box.grow(-1),Color("234638") if selected==i else (FACE if b.is_hovered() else GREEN))
	b.draw_rect(Rect2(3,3,22,22),hue)
	b.draw_rect(Rect2(4,4,20,20),INK)
	b.draw_texture_rect(item.icon,Rect2(5,5,18,18),false)
	text(b,30,12,int(b.size.x)-33,item.title,IVORY)
	var line: String = Style.RARITY[item.rarity]
	if not craft:
		line += "  •  "+(Inv.SLOTS[item.slot] if item.slot>=0 else "Çanta ×%d" % item.count)
	text(b,30,23,int(b.size.x)-33,line,hue,8)

func stat_card(x: int,heading: String,id: int,highlight: bool):
	var edge: Color = JADE if highlight else RULE
	frame(Rect2(x,111,107,53),edge,GREEN)
	text(self,x+5,124,97,heading,JADE if highlight else MUTED,9)
	var y := 140
	for key in Inv.LABELS:
		var value := Inv.bonus(id,key)
		if value<=0:
			continue
		var prefix := "+%" if key in ["damage","move_pct","attack_pct","cdr"] else "+"
		var line: String = prefix+String.num(value,2).replace(".",",")+" "+Inv.LABELS[key]
		text(self,x+5,y,97,line,IVORY,10)
		y += 14

func _draw():
	draw_rect(Rect2(0,0,480,270),Color("02090ed9"))
	frame(Rect2(9,7,462,256),GOLD,INK)
	frame(Rect2(11,9,458,252),RULE,Color("0d1b1b"))
	draw_texture_rect(Art.icon(Smith.ANVIL,"smith_anvil"),Rect2(19,17,20,14),false)
	text(self,46,29,82,"DEMİRCİ",GOLD,13)
	var funds := Forge.funds(game.quests)
	for i in 4:
		var x := 139+56*i
		draw_texture_rect(Relic.icon(8+i),Rect2(x,16,14,14),false)
		text(self,x+17,28,37,str(funds[i]),IVORY)
	text(self,366,28,93,"Av  "+str(funds[4]),GOLD,11,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(18,35),Vector2(462,35),RULE)
	frame(Rect2(16,67,205,185),RULE,INK)
	frame(Rect2(226,67,238,185),RULE,INK)
	if rows.is_empty():
		text(self,23,145,191,"Güçlendirilecek eşya yok.",MUTED,10,HORIZONTAL_ALIGNMENT_CENTER)
		text(self,235,120,220,"İlk ekipmanını üret.",GOLD,12,HORIZONTAL_ALIGNMENT_CENTER)
		text(self,235,141,220,"Üretim sekmesinden bir tarif seç.",MUTED,10,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var item: Dictionary = rows[selected]
	var hue: Color = Style.TINT[item.rarity]
	frame(Rect2(236,75,31,31),hue,INK.lerp(hue,0.17))
	draw_texture_rect(item.icon,Rect2(239,78,25,25),false)
	text(self,274,87,182,item.title,IVORY,11)
	text(self,274,101,182,item.type+"  •  "+Style.RARITY[item.rarity],hue,9)
	var deal := offer()
	if craft:
		frame(Rect2(236,111,221,53),RULE,GREEN)
		text(self,242,125,209,"ÜRETİM SONUCU",MUTED,9)
		text(self,242,141,209,item.effect,IVORY,10)
		text(self,242,156,209,item.get("passive",""),hue,9)
	else:
		stat_card(236,"Mevcut  +%d" % Inv.level(item.id),item.id,false)
		if not deal.is_empty():
			stat_card(350,"Sonraki  +%d" % Inv.level(deal.id),deal.id,true)
		else:
			text(self,350,140,107,"En yüksek seviye",GOLD,10,HORIZONTAL_ALIGNMENT_CENTER)
	var headline := "Gerekli malzemeler" if not deal.is_empty() else "Güçlendirme tamamlandı"
	if not deal.is_empty() and not Forge.affordable(game.quests,deal):
		headline = "Eksik malzemeler kırmızı gösterilir"
	text(self,237,178,220,notice if notice!="" else headline,GOLD if notice!="" else MUTED,9)
	if not deal.is_empty():
		var x := 237
		for i in 5:
			var cost: int = deal.cost[i]
			if cost<=0:
				continue
			var color := RED if funds[i]<cost else JADE
			if i<4:
				draw_texture_rect(Relic.icon(8+i),Rect2(x,187,14,14),false)
				text(self,x+16,199,24,"×"+str(cost),color)
				x += 39
			else:
				text(self,x,199,63,"%d av" % cost,color)
	if flash>0:
		draw_rect(Rect2(227,68,236,183),Color(GOLD,0.36*flash/0.52))
		for i in 12:
			var at := Vector2(251,90)+Vector2.from_angle(TAU*i/12)*(1.0-flash/0.52)*27
			draw_rect(Rect2(at,Vector2(2,2)),Color(GOLD,flash/0.52))
