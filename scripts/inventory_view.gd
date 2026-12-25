extends Control

const Inventory = preload("res://scripts/inventory.gd")
const Slot = preload("res://scripts/inventory_slot.gd")
const Art = preload("res://scripts/art.gd")
const Relic = preload("res://scripts/relic_art.gd")
const GOLD = Color("ffcf73")
const IVORY = Color("fff1d2")
const MUTED = Color("9fbfbd")
const JADE = Color("79efd0")
const INK = Color("0a101b")
const RULE = Color("355355")
const RARITY = ["Sıradan","Nadir","Destansı","Efsanevi"]
const TINT = [Color("adbbc6"),Color("68b8ff"),Color("cb8aff"),Color("ffc859")]
const COLUMN_COUNT = 4
const MIN_ROWS = 6
const TAB_NAMES = ["Tümü","Tüketilebilir","Ekipman &\nKoleksiyon"]
const TAB_BOUNDS = [Rect2(13,33,34,23),Rect2(49,33,55,23),Rect2(106,33,62,23)]
const BAG_ICON = ["...yyy...","..y...y..",".BBBBBBB.","oyyyyyyyo","BBBywyBBB","BBByyyBBB","BoooooooB","bBBBBBBBb",".bbbbbbb."]
const RING_ICON = ["...aaa...","..aAAAa..","..aaaaa..",".a.....a.","a.......a","a.......a","a.......a",".a.....a.","..aaaaa.."]
var hud
var game
var bag_scroll := ScrollContainer.new()
var grid := GridContainer.new()
var buff_scroll := ScrollContainer.new()
var buffs := Label.new()
var tabs: Array[Button] = []
var gear: Array[Button] = []
var items: Array = []
var equipped := []
# Order is cosmetic and local to this player. Each filter keeps its own
# empty cells and positions, indexed by stable item keys, never stack counts.
var layouts := [[],[],[]]
var catalog := {}
var item_count := 0
var pinned := ""
var context := PanelContainer.new()
var choices := VBoxContainer.new()
var popup_key := ""
var popup_slot := -1
var dragging := {}
var selected := 0
var fingerprint := 0
var hover: Button
var notice := ""
var notice_time := 0.0
var close: Button

func _ready():
	hud = get_parent()
	game = hud.game
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(480,270)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in TAB_BOUNDS.size():
		tabs.append(make_button(self,TAB_BOUNDS[i],select_tab.bind(i)))
	setup_scroll(bag_scroll,Rect2(14,61,155,177))
	grid.columns = COLUMN_COUNT
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",3)
	bag_scroll.add_child(grid)
	for i in game.inventory.SLOTS.size():
		var rect := Rect2(181+98*(i%2),48+49*floori(i/2.0),30,30)
		var slot := make_slot(self,rect,i,true)
		gear.append(slot)
	setup_scroll(buff_scroll,Rect2(321,133,145,28))
	buffs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buffs.add_theme_font_size_override("font_size",9)
	buffs.add_theme_constant_override("line_spacing",0)
	buffs.add_theme_color_override("font_color",JADE)
	buff_scroll.add_child(buffs)
	close = make_button(self,Rect2(399,244,68,16),hud.close_menu)
	setup_context()
	set_process(false)

func setup_scroll(box: ScrollContainer,rect: Rect2):
	box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.position = rect.position
	box.size = rect.size
	box.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var bar := box.get_v_scroll_bar()
	for key in ["scroll","grabber","grabber_highlight","grabber_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = INK if key=="scroll" else (Color("ad8853") if key=="grabber" else GOLD)
		style.content_margin_left = 3
		style.content_margin_right = 3
		bar.add_theme_stylebox_override(key,style)
	add_child(box)

func make_slot(parent: Control,rect: Rect2,index: int,is_gear: bool) -> Slot:
	var slot := Slot.new()
	slot.board = self
	slot.index = index
	slot.gear = is_gear
	configure_button(slot,parent,rect)
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	return slot

func make_button(parent: Control,rect: Rect2,pressed: Callable) -> Button:
	var b := Button.new()
	configure_button(b,parent,rect)
	b.pressed.connect(pressed)
	return b

func configure_button(b: Button,parent: Control,rect: Rect2):
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for key in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	b.custom_minimum_size = rect.size
	b.size = rect.size
	b.position = rect.position
	parent.add_child(b)

func open():
	selected = 0
	notice = ""
	notice_time = 0
	buff_scroll.scroll_vertical = 0
	select_tab(0)
	set_process(true)

func _notification(what):
	if what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		set_process(false)
		hover = null
		pinned = ""
		close_context()
		if not dragging.is_empty() and is_inside_tree() and get_viewport().gui_is_dragging():
			get_viewport().gui_cancel_drag()
		dragging = {}
	elif what==NOTIFICATION_DRAG_END:
		dragging = {}
		refresh_cells()

func select_tab(index: int):
	selected = index
	pinned = ""
	close_context()
	bag_scroll.scroll_vertical = 0
	rebuild()

func describe(kind: String,id: int,count: int,taken: bool=false) -> Dictionary:
	var s = game.stats
	var q = game.quests
	var item := {"key":kind+str(id),"kind":kind,"id":id,"count":count,"taken":taken}
	match kind:
		"bag":
			item.icon = s.icon(id)
			item.title = s.ITEMS[id]
			item.type = "Kristal" if id==3 else "İksir"
			item.rarity = [0,1,1,2][id]
			item.effect = s.INFO[id]
			item.hint = "Sağ tık  •  Kullan / Yere At"
		"owned":
			item.icon = q.icon(id)
			item.title = q.title(id,game.player.role)
			match q.PART[id]:
				Inventory.RING: item.type = "Yüzük"
				Inventory.SHIELD: item.type = "Kalkan / Sol el"
				Inventory.CHARM: item.type = "Tılsım / Sol el"
				_: item.type = "Zırh / "+q.SLOTS[q.PART[id]]
			item.rarity = q.MAT[id]
			item.effect = game.inventory.description(id)
			item.upgrade_level = Inventory.level(id)
			if Inventory.catalog_ring(id):
				item.type = Inventory.Rings.item(Inventory.base(id)).type
				item.passive = Inventory.Rings.passive_text(Inventory.base(id))
			item.hint = "Sağ tık  •  Çıkar / Yere At" if taken else "Sağ tık  •  Kuşan / Yere At"
		"books":
			item.icon = Relic.icon(id)
			item.title = Relic.BOOKS[id]+" Kitabı"
			item.type = "Kadim kitap"
			item.rarity = 2
			item.effect = "Görev koşulunu karşılar."
			item.hint = "Sağ tık  •  Yere At"
		"gems":
			item.icon = Relic.icon(id+8)
			item.title = Relic.GEMS[id]
			item.type = "Mücevher"
			item.rarity = 3
			item.effect = "Görevlerde ve demircide kullanılır."
			item.hint = "Sağ tık  •  Yere At"
	return item

func upgraded_stack(id: int):
	# Keep the player's hand-arranged grid when the final spare copy moves up.
	if game.inventory.can_give("owned",id):
		return
	var after := "owned"+str(Inventory.stack(Inventory.base(id),Inventory.level(id)+1))
	for tab in [0,2]:
		var at: int = layouts[tab].find("owned"+str(id))
		if at>=0 and not layouts[tab].has(after):
			layouts[tab][at] = after

func reconcile(order: Array,keys: Array):
	# Keep holes deliberately left by the player. New loot fills the
	# earliest available cell without shifting a selected or dragged item.
	var incoming := keys.duplicate()
	for i in order.size():
		if incoming.has(order[i]):
			incoming.erase(order[i])
		else:
			order[i] = ""
	for key in incoming:
		place_in_bag(order,key,order.find(""))
	var used := order.size()
	while used>0 and order[used-1]=="":
		used -= 1
	var cells := COLUMN_COUNT*maxi(MIN_ROWS,ceili(float(used+1)/COLUMN_COUNT))
	while order.size()<cells:
		order.append("")
	order.resize(cells)

func place_in_bag(order: Array,key: String,at: int):
	if at<0:
		order.append(key)
		return
	while order.size()<=at:
		order.append("")
	var old := order.find(key)
	if old==at:
		return
	var displaced: String = order[at]
	order[at] = key
	if old>=0:
		order[old] = displaced
	elif displaced!="":
		var free := order.find("")
		if free<0:
			order.append(displaced)
		else:
			order[free] = displaced

func rebuild():
	hover = null
	items.clear()
	equipped.clear()
	catalog.clear()
	var groups := [[],[],[]]
	for entry in game.inventory.entries():
		var info := describe(entry.kind,entry.id,entry.count)
		catalog[info.key] = info
		groups[0].append(info.key)
		groups[1 if entry.kind=="bag" else 2].append(info.key)
	for tab in layouts.size():
		reconcile(layouts[tab],groups[tab])
	item_count = groups[selected].size()
	for key in layouts[selected]:
		items.append(catalog.get(key,{}))
	for slot in game.quests.worn.size():
		var id: int = game.quests.worn[slot]
		var info := {} if id<0 else describe("owned",id,1,true)
		equipped.append(info)
		if id>=0:
			info.slot = slot
			info.key += "@"+str(slot)
			catalog[info.key] = info
	while grid.get_child_count()<items.size():
		var index := grid.get_child_count()
		var b := make_slot(grid,Rect2(0,0,33,33),index,false)
		b.draw.connect(draw_slot.bind(b,index))
	if not catalog.has(pinned):
		pinned = ""
	if context.visible and (not catalog.has(popup_key) or slot_for(catalog[popup_key])!=popup_slot):
		close_context()
	fingerprint = hash(game.inventory.inventory_data)
	refresh_cells()

func refresh_cells():
	for b in grid.get_children():
		b.visible = b.get_index()<items.size()
		b.queue_redraw()
	queue_redraw()

func say(text: String):
	notice = text
	notice_time = 2.8

func item_at(slot: Slot) -> Dictionary:
	var list: Array = equipped if slot.gear else items
	return list[slot.index] if slot.index<list.size() else {}

func slot_for(item: Dictionary) -> int:
	return item.get("slot",-1)

func select_slot(slot: Slot,right: bool,at: Vector2):
	close_context()
	var item := item_at(slot)
	pinned = item.get("key","")
	refresh_cells()
	if right and not item.is_empty():
		show_context(item,slot.global_position+at-global_position)

func begin_drag(slot: Slot,item: Dictionary) -> Dictionary:
	close_context()
	pinned = item.key
	dragging = {"source":slot,"key":item.key,"tab":selected}
	refresh_cells()
	return dragging

func accepts_drop(target: Slot,data: Variant) -> bool:
	if not visible or dragging.is_empty() or not data is Dictionary or data!=dragging:
		return false
	var src: Slot = data.source
	if src==target or data.tab!=selected or item_at(src).get("key","")!=data.key:
		return false
	if hash(game.inventory.inventory_data)!=fingerprint:
		return false
	var item := item_at(src)
	if not target.gear:
		return true
	return item.kind=="owned" and game.inventory.fits(item.id,target.index)

func equip_item(item: Dictionary,to: int,from_cell: int=-1):
	if not game.quests.equip(item.id,game,to,slot_for(item)):
		return
	if to>=0 and from_cell>=0:
		var old: Dictionary = equipped[to]
		if not old.is_empty() and item.count==1:
			var key: String = old.kind+str(old.id)
			if not layouts[selected].has(key):
				layouts[selected][from_cell] = key
	say(game.quests.note)

func place_drop(target: Slot,data: Dictionary):
	var src: Slot = data.source
	var item := item_at(src)
	if target.gear:
		equip_item(item,target.index,-1 if src.gear else src.index)
	else:
		if src.gear:
			if not game.quests.equip(item.id,game,-1,src.index):
				return
			say(game.quests.note)
			if selected==1:
				selected = 0
		place_in_bag(layouts[selected],item.kind+str(item.id),target.index)
	rebuild()

func setup_context():
	context.name = "Options"
	context.process_mode = Node.PROCESS_MODE_ALWAYS
	context.mouse_filter = Control.MOUSE_FILTER_STOP
	context.z_index = 30
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a141b")
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_content_margin_all(3)
	style.shadow_color = Color("000000aa")
	style.shadow_offset = Vector2(2,2)
	style.shadow_size = 1
	context.add_theme_stylebox_override("panel",style)
	choices.add_theme_constant_override("separation",1)
	context.add_child(choices)
	add_child(context)
	context.hide()

func show_context(item: Dictionary,at: Vector2):
	popup_key = item.key
	popup_slot = slot_for(item)
	if item.kind=="bag":
		add_choice("Kullan")
	elif item.kind=="owned":
		add_choice("Çıkar" if item.taken else "Kuşan")
	add_choice("Yere At")
	context.show()
	context.reset_size()
	var offset := Vector2(3,3)
	if at.x+offset.x+context.size.x>size.x*0.65:
		offset.x = -context.size.x-3
	context.position = (at+offset).round().clamp(Vector2(4,4),size-context.size-Vector2(4,4))

func add_choice(label: String):
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(79,20)
	b.add_theme_font_size_override("font_size",10)
	for mode in ["normal","hover","pressed","hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("12282c") if mode=="normal" else Color("594021")
		b.add_theme_stylebox_override(mode,style)
	b.add_theme_color_override("font_color",Color("ffae83") if label=="Yere At" else IVORY)
	b.add_theme_color_override("font_hover_color",GOLD)
	b.pressed.connect(choose.bind(label))
	choices.add_child(b)

func close_context():
	context.hide()
	popup_key = ""
	for child in choices.get_children():
		if hover==child:
			hover = null
		choices.remove_child(child)
		child.queue_free()

func _input(event: InputEvent):
	if not is_visible_in_tree() or not context.visible:
		return
	if event.is_action_pressed("pause"):
		close_context()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not context.get_global_rect().has_point(event.position):
		close_context()
		if event.button_index==MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()

func choose(label: String):
	var item: Dictionary = catalog.get(popup_key,{})
	var source := popup_slot
	close_context()
	if item.is_empty() or slot_for(item)!=source or not visible or game.locked:
		return
	if not game.inventory.can_discard(item.kind,item.id,source):
		rebuild()
		return
	match label:
		"Kullan":
			var before: int = game.stats.bag[item.id]
			game.consume(item.id)
			say(item.title+" kullanıldı." if game.stats.bag[item.id]<before else "Canın zaten dolu.")
		"Kuşan":
			equip_item(item,game.inventory.preferred_slot(item.id),layouts[selected].find(item.key))
		"Çıkar":
			equip_item(item,-1)
			if selected==1:
				selected = 0
		"Yere At":
			if game.drops.discard(item.kind,item.id,source):
				say(item.title+" yere bırakıldı.")
			else:
				say("Bu eşyayı şu an bırakamazsın.")
	rebuild()


func _process(delta):
	if not visible:
		return
	if hash(game.inventory.inventory_data)!=fingerprint:
		rebuild()
	if not dragging.is_empty():
		var at := bag_scroll.get_local_mouse_position()
		if Rect2(Vector2.ZERO,bag_scroll.size).has_point(at):
			var shift := -1 if at.y<13 else (1 if at.y>bag_scroll.size.y-13 else 0)
			if shift!=0:
				bag_scroll.get_v_scroll_bar().value += shift*delta*135
	var current := get_viewport().gui_get_hovered_control() as Button
	if current!=hover:
		if hover:
			hover.queue_redraw()
		hover = current
		if hover:
			hover.queue_redraw()
	notice_time = maxf(0,notice_time-delta)
	var s = game.stats
	var lines := PackedStringArray()
	for key in s.ranks:
		lines.append("%s   ×%d" % [s.CARDS[key][0],s.rank(key)])
	if game.quests.finished:
		lines.append("Üstün güç   +%15")
	if s.strength>0:
		lines.append("Güç   +%%30   %d sn" % ceili(s.strength))
	if s.haste>0:
		lines.append("Hız   +%%30   %d sn" % ceili(s.haste))
	if lines.is_empty():
		lines.append("Henüz yükseltme yok")
	var summary := "\n".join(lines)
	if buffs.text!=summary:
		buffs.text = summary
	queue_redraw()

func text_at(x: float,y: float,value: String,px: int,tone: Color,width: int=-1,align: int=HORIZONTAL_ALIGNMENT_CENTER):
	if width<0:
		align = HORIZONTAL_ALIGNMENT_LEFT
	var font := ThemeDB.fallback_font
	while width>0 and px>7 and font.get_string_size(value,0,-1,px).x>width:
		px -= 1
	draw_string(font,Vector2(x,y),value,align,width,px,tone)

func frame(rect: Rect2,edge: Color,bg: Color):
	draw_rect(rect,edge)
	draw_rect(rect.grow(-1),bg)

func crystal(x: int,y: int,tone: Color):
	draw_rect(Rect2(x-1,y-3,2,6),tone)
	draw_rect(Rect2(x-2,y-2,4,4),tone)
	draw_rect(Rect2(x-3,y-1,6,2),tone)
	draw_rect(Rect2(x-1,y-1,2,2),IVORY)

func cell(canvas: Control,r: Rect2,item: Dictionary,hot: bool):
	var rim: Color = RULE if item.is_empty() else TINT[item.rarity]
	canvas.draw_rect(r,IVORY if hot else rim)
	canvas.draw_rect(r.grow(-1),INK)
	if item.is_empty():
		canvas.draw_rect(r.grow(-2),Color("254044") if hot else Color("112227"))
		canvas.draw_rect(Rect2(r.position+Vector2(2,2),Vector2(3,1)),RULE)
		canvas.draw_rect(Rect2(r.end-Vector2(5,3),Vector2(3,1)),RULE)
		return
	canvas.draw_rect(r.grow(-2),INK.lerp(rim,0.29 if hot else 0.13))
	canvas.draw_rect(Rect2(r.position+Vector2(2,2),Vector2(r.size.x-4,1)),rim.darkened(0.4))
	var side := 22 if r.size.x>30 else 21
	var pos := (r.get_center()-Vector2.ONE*side*0.5).floor()
	canvas.draw_texture_rect(item.icon,Rect2(pos,Vector2.ONE*side),false)
	if item.get("upgrade_level",0)>0:
		canvas.draw_rect(Rect2(r.position+Vector2(1,1),Vector2(13,10)),INK)
		canvas.draw_string(ThemeDB.fallback_font,r.position+Vector2(1,9),"+"+str(item.upgrade_level),HORIZONTAL_ALIGNMENT_CENTER,13,8,GOLD)
	if not item.taken:
		var count := "×"+str(item.count)
		if item.count>99999:
			count = "×%dK" % floori(item.count/1000.0) if item.count<1000000 else "×%dM" % floori(item.count/1000000.0)
		var font := ThemeDB.fallback_font
		var px := 9 if item.count<1000 else 7
		var w := mini(31,ceili(font.get_string_size(count,0,-1,px).x)+2)
		var end := r.end-Vector2(1,1)
		canvas.draw_rect(Rect2(end-Vector2(w,10),Vector2(w,10)),INK)
		canvas.draw_string(font,end-Vector2(w,1),count,HORIZONTAL_ALIGNMENT_RIGHT,w,px,IVORY)

func draw_slot(b: Button,index: int):
	var item: Dictionary = items[index] if index<items.size() else {}
	var r := Rect2(Vector2.ZERO,b.size)
	cell(b,r,item,b==hover)
	decorate(b,r,b,item)

func decorate(canvas: Control,r: Rect2,slot: Button,item: Dictionary):
	if not dragging.is_empty():
		if dragging.source==slot:
			canvas.draw_rect(r.grow(-1),Color("09111c99"))
		elif slot==hover or (slot in gear and accepts_drop(slot,dragging)):
			var tint := JADE if accepts_drop(slot,dragging) else Color("ff8678")
			canvas.draw_rect(r.grow(-1),Color(tint,0.2))
			canvas.draw_rect(r,tint,false,2.0)
	elif not pinned.is_empty() and item.get("key","")==pinned:
		canvas.draw_rect(r.grow(-1),GOLD,false,1.0)
		for point in [r.position,r.end-Vector2(4,4)]:
			canvas.draw_rect(Rect2(point,Vector2(4,4)),GOLD)

func inspected() -> Dictionary:
	# Preview another item on hover, then return to the pinned selection.
	var slot := gear.find(hover)
	if not context.visible and dragging.is_empty():
		if hover and hover.get_parent()==grid and hover.get_index()<items.size():
			var hovered: Dictionary = items[hover.get_index()]
			if not hovered.is_empty():
				return hovered
		if slot>=0 and not equipped[slot].is_empty():
			return equipped[slot]
	if catalog.has(pinned):
		return catalog[pinned]
	if slot>=0:
		return {"title":game.inventory.SLOTS[slot],"icon":empty_icon(slot),"type":"Aksesuar" if slot>=4 else "Zırh",
			"rarity":0,"effect":"Yüzük, kalkan veya tılsım" if slot==4 else ("Yüzük veya tılsım" if slot==5 else "Boş ekipman yuvası"),
			"hint":"Çantadan kuşan"}
	return {}

func empty_icon(slot: int) -> Texture2D:
	return game.quests.icon(slot) if slot<4 else Art.icon(RING_ICON,"ring_slot")

func _draw():
	if not visible or equipped.is_empty():
		return
	draw_rect(Rect2(0,0,480,270),Color("040912db"))
	frame(Rect2(5,5,470,260),Color("a5703a"),INK)
	frame(Rect2(7,7,466,256),GOLD,Color("102327"))
	for x in [8,472]:
		for y in [8,262]:
			crystal(x,y,GOLD)
	for x in [174,314]:
		draw_rect(Rect2(x,14,1,222),RULE)
		crystal(x,24,GOLD)
	draw_rect(Rect2(13,28,455,1),RULE)
	draw_rect(Rect2(13,241,455,1),RULE)
	draw_bag()
	draw_hero()
	draw_stats()
	draw_info(inspected())
	draw_footer()

func draw_bag():
	draw_texture_rect(Art.icon(BAG_ICON,"inventory_satchel"),Rect2(14,12,14,14),false)
	text_at(32,24,"ÇANTA",12,GOLD)
	text_at(87,23,"%d çeşit" % item_count,9,MUTED,80,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in tabs.size():
		var r := tabs[i].get_rect()
		var active := selected==i
		frame(r,GOLD if active else (IVORY if tabs[i]==hover else RULE),Color("4d3925") if active else INK)
		var lines: PackedStringArray = TAB_NAMES[i].split("\n")
		var y := 43 if lines.size()==2 else 48
		for line in lines:
			text_at(r.position.x,y,line,9,GOLD if active else IVORY,int(r.size.x))
			y += 10
		if active:
			draw_rect(Rect2(r.position.x+1,54,r.size.x-2,2),GOLD)

func draw_hero():
	var p = game.player
	var tone: Color = hud.ACCENTS[p.role]
	text_at(179,24,hud.NAMES[p.role],12,tone,78)
	frame(Rect2(260,12,48,14),RULE,INK)
	text_at(260,23,"Lv. %d" % game.stats.level,10,IVORY,48)
	var center := Vector2(245,109)
	for j in range(32,0,-4):
		draw_circle(center,j,Color(tone,0.026))
	draw_arc(center,31,0,TAU,32,Color(tone,0.34),1)
	for i in 8:
		var point := (center+Vector2.from_angle(i*TAU/8)*31).round()
		draw_rect(Rect2(point-Vector2.ONE,Vector2(2,2)),tone)
	draw_set_transform(Vector2(245,144),0,Vector2(1,0.23))
	draw_circle(Vector2.ZERO,28,INK)
	draw_arc(Vector2.ZERO,28,0,TAU,30,tone,2)
	draw_set_transform(Vector2.ZERO)
	var sprite: Texture2D = hud.portraits[p.role]
	var dims := sprite.get_size()*minf(4.0,63.0/sprite.get_width())
	draw_texture_rect(sprite,Rect2(Vector2(245,144)-Vector2(dims.x*0.5,dims.y),dims),false)
	for i in gear.size():
		var r := gear[i].get_rect()
		text_at(r.position.x-5,r.position.y-4,game.inventory.SLOTS[i],9,MUTED,40)
		cell(self,r,equipped[i],gear[i]==hover)
		if equipped[i].is_empty():
			draw_texture_rect(empty_icon(i),r.grow(-6),false,Color("a1bec68e"))
		decorate(self,r,gear[i],equipped[i])
	draw_rect(Rect2(181,181,128,1),RULE)
	var label: String = ["KILIÇ","ASA","UZUN YAY","TIRPAN"][p.role]
	text_at(181,195,label,11,GOLD,128)
	var first: String
	var second: String
	if p.archer:
		first = "Taret hasarı     "+number(p.scaled_damage(15+0.5*p.rank("bolt")))
		second = "Atış aralığı     %.2f sn" % (0.74/(1+0.03*p.rank("gears")))
	elif p.mage:
		first = "Dalga hasarı     "+number(p.scaled_damage(p.Bolt.BLAST_DAMAGE+0.8*p.rank("wave")))
		second = "Bekleme     %.2f sn" % p.wave_delay()
	elif p.reaper:
		first = "Menzil     %d px" % p.melee_range()
		second = "Gölge adımı     %.1f sn" % (p.SHADOW_TIME+0.1*p.rank("veil"))
	else:
		first = "Atılma hasarı     "+number(p.scaled_damage(30+0.5*p.rank("dash")))
		second = "Alev süresi     %.1f sn" % (3.0+0.1*p.rank("fire"))
	text_at(181,212,first,10,IVORY,128)
	text_at(181,227,second,9,MUTED,128)

func number(value: float) -> String:
	return String.num(value,2).trim_suffix(".0").replace(".",",")

func stat(y: int,label: String,value: String,color: Color=IVORY):
	text_at(321,y,label,9,MUTED)
	text_at(402,y,value,10,color,64,HORIZONTAL_ALIGNMENT_RIGHT)

func draw_stats():
	var p = game.player
	var s = game.stats
	var dmg: float = p.scaled_damage(p.basic_damage())
	text_at(321,24,"NİTELİKLER",12,GOLD)
	var red := Color("ff9587")
	text_at(321,41,"Can  "+number(p.hp)+"/"+str(p.max_health),9,red,70,HORIZONTAL_ALIGNMENT_LEFT)
	text_at(396,41,"XP  %d/%d" % [s.xp,s.needed],9,JADE,70,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(321,45,70,4),INK)
	draw_rect(Rect2(321,45,70.0*p.hp/p.max_health,4),red)
	draw_rect(Rect2(396,45,70,4),INK)
	draw_rect(Rect2(396,45,70.0*s.xp/s.needed,4),JADE)
	stat(60,"Hasar","%.2f × 2" % (p.scaled_damage(p.basic_damage()*0.52)) if p.archer and p.rank("twin") else number(dmg))
	stat(72,"Savunma",str(game.quests.defense()))
	stat(84,"Hareket hızı",number(93*p.speed_factor())+" px/sn")
	stat(96,"Can çalma",number(p.life_per_hit())+" / vuruş")
	var reduction: float = 100*(1-p.wave_delay()/5.0) if p.mage else game.inventory.total("cdr")
	stat(108,"Bekleme (CDR)","%"+number(reduction))
	stat(120,"Saldırı hızı","%.2f / sn" % (1.0/p.action_delay()))
	text_at(321,132,"YÜKSELTMELER",9,GOLD)
	draw_rect(Rect2(401,129,65,1),RULE)

func draw_info(item: Dictionary):
	frame(Rect2(320,163,147,75),Color("8c7049"),INK)
	if item.is_empty():
		crystal(335,173,GOLD)
		text_at(346,177,"İNCELEME",11,GOLD)
		text_at(329,194,"Sol tıkla incelemeyi sabitle.",9,IVORY,130)
		text_at(329,207,"Sürükleyerek taşı veya kuşan.",9,IVORY,130)
		text_at(329,228,"Sağ tık  •  Seçenekler",9,GOLD,130)
		return
	var c: Color = TINT[item.rarity]
	frame(Rect2(326,168,35,35),c,INK.lerp(c,0.14))
	draw_texture_rect(item.icon,Rect2(329,171,29,29),false)
	text_at(365,178,item.title,10,IVORY,98,HORIZONTAL_ALIGNMENT_LEFT)
	text_at(365,190,item.type+("  ×"+str(item.count) if item.get("count",0)>1 else ""),9,MUTED,98,HORIZONTAL_ALIGNMENT_LEFT)
	text_at(365,202,RARITY[item.rarity] if item.has("kind") else "Boş",9,c)
	var passive: String = item.get("passive","")
	if passive.is_empty():
		text_at(327,215,item.effect,10,JADE,133,HORIZONTAL_ALIGNMENT_LEFT)
		text_at(327,230,item.hint,9,GOLD,133)
	else:
		text_at(327,213,item.effect,9,JADE,133,HORIZONTAL_ALIGNMENT_LEFT)
		text_at(327,223,passive,9,c,133,HORIZONTAL_ALIGNMENT_LEFT)
		text_at(327,234,item.hint,9,GOLD,133)

func draw_footer():
	var q = game.quests
	draw_texture_rect(Relic.icon(0),Rect2(13,245,14,14),false)
	text_at(29,256,"%d/8" % q.books.count(true),9,IVORY)
	draw_texture_rect(Relic.icon(9),Rect2(54,245,15,15),false)
	text_at(71,256,str(q.gems.reduce(func(a,b): return a+b,0)),9,IVORY,25,HORIZONTAL_ALIGNMENT_LEFT)
	text_at(98,256,"Görev %d/12" % (q.stage[1]+q.stage[2]+q.stage[3]+q.stage[4]),9,GOLD)
	var hint := "J   Görev takibini değiştir"
	if q.pinned>0:
		hint = "J   "+q.SHORT[q.pinned]+"  •  "+q.TITLES[q.pinned-1][q.stage[q.pinned]]
	if item_count==0:
		hint = "Çanta boş" if selected==0 else "Bu sekmede eşya yok"
	text_at(152,256,notice if notice_time>0 else hint,9,GOLD if notice_time>0 else MUTED,242)
	frame(close.get_rect(),IVORY if close==hover else Color("987a4e"),Color("513528") if close==hover else INK)
	text_at(399,256,"Kapat  [Tab]",9,GOLD,68)
