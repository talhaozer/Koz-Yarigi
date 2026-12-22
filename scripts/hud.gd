extends Control

const Reaper = preload("res://scripts/reaper_art.gd")
const ACCENTS = [Color("ffce68"),Color("74fff0"),Color("bbef72"),Color("ce9aff")]
var portrait := TextureRect.new()
var portraits: Array[Texture2D] = []
var faces: Array[AtlasTexture] = []
const Ranger = preload("res://scripts/ranger_art.gd")
const Art = preload("res://scripts/art.gd")
const INK = Color("160f21")
const GOLD = Color("ffce68")
const WHITE = Color("fff0ce")
var game
var enter_button: Button
var return_button: Button
var victory_restart: Button
var retry := Button.new()

enum Menu { CLOSED, PAUSE, SELECT, BAG, LEVEL, TALK }
const Relic = preload("res://scripts/relic_art.gd")
var collection_button: Button
var collection := false
var talk_button: Button
var speaker := 0
var responses := []
var armor := []
var parts := []
var selected := 0
var start_button: Button
var address := LineEdit.new()
var host_button: Button
var join_button: Button
var cancel_button: Button
var menu_button: Button
var loot_button: Button
var close_button: Button
var slots := []
var upgrades := []
const Land = preload("res://scripts/jungle.gd")
const NAMES = ["Savaşçı","Büyücü","Okçu","Cellat"]
var menu := Menu.CLOSED
var resume_button: Button
var reset_button: Button
var cards: Array[Button] = []
var full_button: Button
var window_button: Button
var last_mode := -1
var restore_window := false
var restore_deadline := 0
const WINDOW_SIZE := Vector2i(1152,648)

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(480,270)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	portraits.assign([Art.hero(0,0),Art.mage(0,0),Ranger.hero(0,0),Reaper.hero(0,0)])
	for i in portraits.size():
		var face := AtlasTexture.new()
		face.atlas = portraits[i]
		face.region = Rect2(1,2 if i==1 else 0,14,14)
		if i==3:
			face.region.position.x = 2
		faces.append(face)
	portrait.name = "Portrait"
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.size = Vector2(28,28)
	portrait.texture = faces[game.player.role]
	add_child(portrait)
	retry.text = "Yeniden başla  [R]"
	retry.position = Vector2(175,154)
	retry.size = Vector2(130,25)
	retry.add_theme_font_size_override("font_size",11)
	for state in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("713948") if state=="normal" else Color("b25539")
		style.border_color = GOLD
		style.set_border_width_all(2)
		retry.add_theme_stylebox_override(state,style)
	retry.hide()
	add_child(retry)
	enter_button = button("Gir",Rect2(218,5,44,20),game.enter_arena)
	return_button = button("Ormana dön",Rect2(160,138,160,25),game.leave_arena)
	victory_restart = button("Yeniden Başlat",Rect2(160,169,160,25),game.restart)
	resume_button = button("Devam Et",Rect2(166,116,148,24),close_menu)
	reset_button = button("Yeniden Başlat",Rect2(166,146,148,24),game.restart)
	full_button = button("Tam Ekran",Rect2(144,88,92,22),change_mode.bind(true))
	window_button = button("Pencereli",Rect2(244,88,92,22),change_mode.bind(false))
	for b in [full_button,window_button]:
		b.add_theme_font_size_override("font_size",10)
	sync_mode()
	start_button = button("Tek Oyunculu Başla",Rect2(15,219,137,26),start_run)
	host_button = button("Oda Kur",Rect2(290,219,84,26),open_room)
	join_button = button("Odaya Katıl",Rect2(380,219,85,26),join_room)
	cancel_button = button("İptal",Rect2(380,219,85,26),NetworkManager.leave)
	for b in [host_button,join_button]:
		highlight(b,false)
	address.name = "IP"
	address.text = "127.0.0.1"
	address.placeholder_text = "IP adresi"
	address.alignment = HORIZONTAL_ALIGNMENT_CENTER
	address.max_length = 45
	address.add_theme_font_size_override("font_size",11)
	address.position = Vector2(168,219)
	address.size = Vector2(116,26)
	address.process_mode = Node.PROCESS_MODE_ALWAYS
	address.text_submitted.connect(func(_value): join_room())
	add_child(address)
	NetworkManager.status_changed.connect(refresh_lobby)
	highlight(start_button,true)
	for b in [start_button,host_button,join_button,cancel_button]:
		b.add_theme_font_size_override("font_size",10)
		b.size = Vector2(137 if b==start_button else (84 if b==host_button else 85),26)
	menu_button = button("Ana Menüye Dön",Rect2(166,176,148,24),game.reset_world)
	loot_button = button("Aç  [F]",Rect2(0,0,54,20),game.interact)
	close_button = button("Kapat  [Tab]",Rect2(182,231,116,21),close_menu)
	close_button.add_theme_font_size_override("font_size",9)
	for i in 4:
		slots.append(tile(Rect2(14,41+i*31,134,28),game.consume.bind(i)))
	collection_button = button("Koleksiyon",Rect2(14,231,139,21),flip_collection)
	collection_button.add_theme_font_size_override("font_size",9)
	talk_button = button("Konuş  [E]",Rect2(0,0,68,20),talk)
	for i in 4:
		responses.append(button("",Rect2(95,102+i*26,290,22),respond.bind(i)))
		parts.append(tile(Rect2(Vector2(168+107*(i%2),54+60*floori(i/2.0)),Vector2(33,33)),remove_gear.bind(i)))
	for i in 5:
		armor.append(tile(Rect2(14+i*91,184,88,44),toggle_gear.bind(i)))
	for i in 3:
		upgrades.append(tile(Rect2(42+i*134,91,128,101),pick.bind(i)))
	for i in 4:
		var card := button("",Rect2(15+114*i,39,108,157),select_class.bind(i))
		card.flat = true
		for state in ["normal","hover","pressed","focus"]:
			card.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		card.mouse_entered.connect(queue_redraw)
		card.mouse_exited.connect(queue_redraw)
		cards.append(card)

func open_room():
	if menu==Menu.SELECT:
		NetworkManager.host(selected)

func join_room():
	if menu==Menu.SELECT:
		address.release_focus()
		NetworkManager.join(address.text,selected)

func refresh_lobby():
	var lobby := menu==Menu.SELECT
	var waiting := NetworkManager.peer!=null
	address.visible = lobby
	address.editable = not waiting
	host_button.visible = lobby and not waiting
	join_button.visible = host_button.visible
	cancel_button.visible = lobby and waiting
	start_button.disabled = waiting
	for card in cards:
		card.disabled = waiting
	queue_redraw()

func tile(rect: Rect2,action: Callable) -> Button:
	var b := button("",rect,action)
	for state in ["normal","hover","pressed","focus"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	return b

func button(title: String,rect: Rect2,callback: Callable) -> Button:
	var b := Button.new()
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.focus_mode = Control.FOCUS_NONE
	b.text = title
	b.add_theme_constant_override("h_separation",0)
	b.add_theme_font_size_override("font_size",11)
	for state in ["normal","hover","pressed"]:
		b.add_theme_stylebox_override(state,retry.get_theme_stylebox(state))
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(callback)
	b.hide()
	add_child(b)
	return b

func highlight(b: Button,selected: bool):
	for state in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		var hot: bool = state!="normal"
		style.bg_color = (Color("ffe092") if hot else GOLD) if selected else (Color("633950") if hot else Color("281a31"))
		style.border_color = WHITE if selected else Color("a96b66")
		style.set_border_width_all(2)
		b.add_theme_stylebox_override(state,style)
	for key in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color"]:
		b.add_theme_color_override(key,INK if selected else WHITE)

func sync_mode():
	var mode := DisplayServer.window_get_mode()
	if mode==last_mode:
		return
	last_mode = mode
	var full := mode in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	highlight(full_button,full)
	highlight(window_button,not full)

func change_mode(full: bool):
	restore_window = not full
	if full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		# macOS can finish leaving fullscreen several frames later.
		restore_deadline = Time.get_ticks_msec()+3000
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED:
			center_window()
	sync_mode()

func center_window():
	DisplayServer.window_set_size(WINDOW_SIZE)
	get_window().move_to_center()
	restore_window = false

func flip_collection():
	collection = not collection
	collection_button.text = "Ekipman ve iksirler" if collection else "Kitaplar ve mücevherler"
	for b in slots+armor+parts:
		b.visible = not collection
	queue_redraw()

func talk():
	var npc = game.near_npc()
	if menu!=Menu.CLOSED or npc==null:
		return
	speaker = npc.id
	game.quests.note = ""
	set_menu(Menu.TALK)
	refresh_talk()

func refresh_talk():
	var rows: Array = game.quests.dialogue(speaker,game)[1]
	for i in 4:
		var row: Button = responses[i]
		row.position = Vector2(95,102+i*26) if speaker==0 else Vector2(76+222*i,179)
		row.add_theme_font_size_override("font_size",11 if speaker==0 else 10)
		row.size = Vector2(290 if speaker==0 else (212 if i==0 else 106),24)
		responses[i].visible = i<rows.size()
		if i<rows.size():
			responses[i].text = rows[i]
	queue_redraw()

func respond(index: int):
	if menu==Menu.TALK:
		game.quests.act(speaker,index,game)
		refresh_talk()

func toggle_gear(id: int):
	if menu==Menu.BAG:
		game.quests.equip(id,game)
		queue_redraw()

func remove_gear(slot: int):
	if game.quests.worn[slot]>=0:
		toggle_gear(game.quests.worn[slot])

func _process(_delta):
	var npc = game.near_npc()
	talk_button.visible = menu==Menu.CLOSED and npc!=null
	if talk_button.visible:
		talk_button.position = npc.get_global_transform_with_canvas().origin-Vector2(34,65)
	enter_button.visible = menu==Menu.CLOSED and game.can_enter()
	if enter_button.visible:
		var dest: Area2D = game.entry()
		enter_button.text = ("Ormana dön" if game.depths else "Zindana gir") if dest!=game.gate else "Gir"
		enter_button.size = Vector2(84 if dest!=game.gate else 44,22)
		var pos := dest.get_global_transform_with_canvas().origin
		var offset := Vector2(enter_button.size.x/2,96 if dest!=game.gate else 84)
		if game.depths:
			offset = Vector2(138,37)
		enter_button.position = (pos-offset).clamp(Vector2(8,5),Vector2(340,196))
	var chest = game.nearest_chest()
	loot_button.visible = menu==Menu.CLOSED and chest!=null
	if loot_button.visible:
		loot_button.position = chest.get_global_transform_with_canvas().origin-Vector2(27,46)
	return_button.visible = game.won and not game.locked
	victory_restart.visible = return_button.visible
	if restore_window:
		if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED:
			center_window()
		elif Time.get_ticks_msec()>restore_deadline:
			restore_window = false
	if menu==Menu.PAUSE:
		sync_mode()

func _input(event):
	if menu==Menu.SELECT:
		if event.is_action_pressed("pause") and NetworkManager.peer:
			NetworkManager.leave()
			get_viewport().set_input_as_handled()
			return
		if address.has_focus() or NetworkManager.peer:
			return
	if game.ended or game.locked or game.won:
		return
	if game.coop.active and game.player.hp<=0 and not event.is_action_pressed("pause"):
		return
	if event.is_action_pressed("cycle_quest") and menu in [Menu.CLOSED,Menu.BAG]:
		game.quests.cycle()
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	if menu==Menu.CLOSED and game.near_npc()!=null:
		var npc = game.near_npc()
		var on_npc := Rect2(npc.get_global_transform_with_canvas().origin-Vector2(18,32),Vector2(36,49))
		if event.is_action_pressed("talk") or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and on_npc.has_point(event.position)):
			get_viewport().set_input_as_handled()
			talk()
			return
	if menu==Menu.TALK and (event.is_action_pressed("talk") or event.is_action_pressed("inventory")):
		close_menu()
		get_viewport().set_input_as_handled()
		return
	if menu==Menu.SELECT or menu==Menu.LEVEL:
		if menu==Menu.SELECT and event.is_action_pressed("ui_accept"):
			start_run()
		else:
			for i in 4:
				if event.is_action_pressed("card_"+str(i+1)):
					if menu==Menu.SELECT:
						select_class(i)
					elif i<game.stats.options.size():
						pick(i)
					get_viewport().set_input_as_handled()
					return
			return
	elif event.is_action_pressed("pause"):
		set_menu(Menu.PAUSE if menu==Menu.CLOSED else Menu.CLOSED)
	elif event.is_action_pressed("inventory") and menu in [Menu.CLOSED,Menu.BAG]:
		set_menu(Menu.CLOSED if menu==Menu.BAG else Menu.BAG)
	else:
		return
	get_viewport().set_input_as_handled()

func select_class(index: int):
	if menu==Menu.SELECT and not NetworkManager.peer:
		address.release_focus()
		selected = index
		queue_redraw()

func start_run():
	if menu==Menu.SELECT and not NetworkManager.peer:
		game.begin(selected)
		portrait.texture = faces[selected]

func pick(index: int):
	if menu!=Menu.LEVEL:
		return
	game.stats.upgrade(index,game.player)
	close_menu()
	if game.stats.pending>0:
		game.show_upgrade()

func close_menu():
	set_menu(Menu.CLOSED)

func set_menu(next: int):
	menu = next
	collection = false
	collection_button.visible = menu==Menu.BAG
	collection_button.text = "Kitaplar ve mücevherler"
	game.player.buffered = 0
	game.player.wait_release = Input.is_action_pressed("attack")
	get_tree().paused = menu!=Menu.CLOSED and not game.coop.active
	refresh_lobby()
	if game.coop.active:
		if menu!=Menu.CLOSED and game.player.charging:
			game.player.interrupt_attack()
		retry.text = "Ana menü  [R]"
		victory_restart.text = "Odadan Ayrıl"
		menu_button.text = "Odadan Ayrıl"
	start_button.visible = menu==Menu.SELECT
	close_button.visible = menu in [Menu.BAG,Menu.TALK]
	close_button.text = "Kapat  [Esc]" if menu==Menu.TALK else "Kapat  [Tab]"
	talk_button.hide()
	for row in responses:
		row.hide()
	for b in armor+parts:
		b.visible = menu==Menu.BAG
	if menu==Menu.BAG:
		game.quests.note = ""
	menu_button.visible = menu==Menu.PAUSE
	enter_button.hide()
	loot_button.hide()
	for i in 4:
		slots[i].visible = menu==Menu.BAG
	for i in 3:
		upgrades[i].visible = menu==Menu.LEVEL and i<game.stats.options.size()
		if upgrades[i].visible:
			upgrades[i].position.x = 240-0.5*(game.stats.options.size()*134-6)+134*i
	resume_button.visible = menu==Menu.PAUSE
	reset_button.visible = menu==Menu.PAUSE and not game.coop.active
	full_button.visible = menu==Menu.PAUSE
	window_button.visible = menu==Menu.PAUSE
	if menu==Menu.PAUSE:
		sync_mode()
	for card in cards:
		card.visible = menu==Menu.SELECT
	queue_redraw()

func draw_menu():
	draw_rect(Rect2(0,0,480,270),Color("041019cd"))
	if menu==Menu.TALK:
		draw_talk()
		return
	if menu==Menu.BAG:
		draw_bag()
		return
	if menu==Menu.LEVEL:
		draw_level()
		return
	if menu==Menu.PAUSE:
		panel(Rect2(122,36,236,198),GOLD)
		words(Vector2(122,61),"CO-OP" if game.coop.active else "DURAKLATILDI",16,GOLD,236)
		words(Vector2(122,80),"Görüntü Modu",11,WHITE,236)
		if game.coop.active:
			words(Vector2(122,161),"Oyun devam ediyor.",10,GOLD,236)
		words(Vector2(122,219),"ESC   Devam et",10,WHITE,236)
		return
	words(Vector2(0,25),"KÖZ YARIĞI",20,GOLD,480)
	words(Vector2(334,23),"1 – 4   Karakter seç",10,Color("ade8ca"),132)
	for x in [157,323]:
		draw_set_transform(Vector2(x,21),PI/4)
		draw_rect(Rect2(-3,-3,6,6),GOLD)
		draw_set_transform(Vector2.ZERO)
	var names := ["[1] Savaşçı","[2] Büyücü","[3] Okçu","[4] Cellat"]
	var roles := ["Kılıç","Asa","Uzun yay","Tırpan  •  +5 can"]
	var first := ["Q  Atılma","Menzilli büyü","Q  Alevli ok","Q  Gölge Adımı"]
	var second := ["E  Alevli kılıç","E  Enerji dalgası","E  Yay tareti","E  Dönüş"]
	var supers := ["R  Yıldız kesimi","R  Mavi ışın","R  Ok yağmuru","R  Kasırga"]
	for i in cards.size():
		var x := 15+i*114
		var accent: Color = ACCENTS[i]
		var active: bool = selected==i
		var hover := cards[i].get_rect().has_point(get_local_mouse_position())
		draw_set_transform(Vector2.ZERO)
		panel(cards[i].get_rect(),WHITE if hover else (accent if active else Color("416360")))
		draw_set_transform(Vector2(0,-17))
		words(Vector2(x,74),names[i],12,accent,108)
		var sprite := portraits[i]
		var h := sprite.get_height()*2
		draw_circle(Vector2(x+54,105),24,Color(accent,0.11))
		draw_rect(Rect2(x+28,125,50,4),INK)
		draw_texture_rect(sprite,Rect2(x+28,127-h,sprite.get_width()*2,h),false)
		if i==2:
			draw_texture_rect(Ranger.bow(),Rect2(x+61,88,18,38),false)
			draw_line(Vector2(x+62,89),Vector2(x+62,125),WHITE,1)
			draw_texture(Ranger.arrow(false),Vector2(x+61,105))
		elif i==3:
			draw_set_transform(Vector2(x+60,102),-1.21,Vector2.ONE*0.87)
			draw_texture(Art.weapon(1),Vector2(-5,-20))
			draw_set_transform(Vector2.ZERO)
		else:
			draw_set_transform(Vector2(x+56,103),-0.95,Vector2.ONE*1.15)
			draw_texture(Art.weapon(0 if i==0 else 2),Vector2(0,-4))
			draw_set_transform(Vector2.ZERO)
		draw_set_transform(Vector2(0,-17))
		words(Vector2(x,142),roles[i],10,accent,108)
		words(Vector2(x,157),first[i],10,WHITE,108)
		words(Vector2(x,171),second[i],10,WHITE,108)
		words(Vector2(x,185),supers[i],10,WHITE,108)
		draw_rect(Rect2(x+8,190,92,17),Color(accent,0.24 if active or hover else 0.06))
		words(Vector2(x,202),"SEÇİLİ" if active else "SEÇ",10,accent,108)
	draw_set_transform(Vector2.ZERO)
	panel(Rect2(162,202,308,48),Color("407569"))
	words(Vector2(168,215),"IP ADRESİ",9,Color("95e8ce"),116)
	words(Vector2(287,215),"CO-OP   •   2 KİŞİ   •   UDP 7777",9,Color("95e8ce"),178)
	words(Vector2(15,214),"TEK OYUNCU   •   ENTER",9,GOLD,137)
	if NetworkManager.peer:
		words(Vector2(289,236),"Bekleniyor",10,GOLD,86)
	words(Vector2(0,264),NetworkManager.status if NetworkManager.status!="" else "Aynı bilgisayarda ikinci pencere için 127.0.0.1 kullan.",10,WHITE,480)

func panel(rect: Rect2,edge: Color):
	draw_rect(rect.grow(2),INK)
	draw_rect(rect,edge)
	draw_rect(rect.grow(-2),Color("10262c"))
	draw_rect(Rect2(rect.position+Vector2(3,2),Vector2(rect.size.x-6,1)),Color("2b4943"))

func words(at: Vector2,s: String,px: int,c: Color,width: int=-1):
	var align := HORIZONTAL_ALIGNMENT_LEFT if width<0 else HORIZONTAL_ALIGNMENT_CENTER
	draw_string(ThemeDB.fallback_font,at+Vector2(0,1),s,align,width,px,INK)
	draw_string(ThemeDB.fallback_font,at,s,align,width,px,c)

func requirement_icon(req: Array) -> Texture2D:
	match req[0]:
		"book": return Relic.icon(req[1])
		"gem": return Relic.icon(8+req[1])
		"potion": return game.stats.icon(req[1])
		"cost": return Art.icon(Art.HEART,"heart")
		_: return Art.weapon(0)

func draw_talk():
	var q = game.quests
	var tint: Color = q.COLORS[speaker]
	panel(Rect2(29,9,422,253),tint)
	var heading: String = q.NAMES[speaker]
	if speaker!=0:
		heading += "   •   %d/3" % mini(3,q.stage[speaker]+1)
	words(Vector2(0,31),heading,14,tint,480)
	draw_texture_rect(game.villagers[speaker].avatar.texture,Rect2(49,33,29,38),false)
	var title: String = q.dialogue(speaker,game)[0]
	if speaker==0:
		words(Vector2(102,60),title,11,WHITE)
		words(Vector2(102,84),"Can %d    Güç %d    Hız %d    Kristal %d" % game.stats.bag,10,GOLD)
	elif q.stage[speaker]==3:
		words(Vector2(102,65),title,13,WHITE)
		for i in 3:
			words(Vector2(105,104+i*24),q.TITLES[speaker-1][i]+"    •    "+q.REWARDS[speaker-1][i],10,GOLD)
	else:
		words(Vector2(93,51),title,13,WHITE)
		words(Vector2(93,67),"Ödül   •   "+q.REWARDS[speaker-1][q.stage[speaker]],10,GOLD)
		var reqs: Array = q.current(speaker)
		for i in reqs.size():
			var req: Array = reqs[i]
			var done: bool = q.progress(req,game)>=req[2]
			var x := 240-reqs.size()*48+96*i
			var col := Color("86e7b5") if done else Color("d19263")
			panel(Rect2(x+3,75,90,68),col)
			var size := Vector2(36,18) if req[0] in ["kills","guard","dragon","camps"] else Vector2(32,32)
			draw_texture_rect(requirement_icon(req),Rect2(Vector2(x+48,95)-size/2,size),false)
			words(Vector2(x,123),q.label(req,game),10,WHITE,96)
			words(Vector2(x,136),q.status(req,game),10,col,96)
		var hint := "Kitaplar sende kalır. İksir ve mücevher teslimde harcanır."
		if speaker==4 and q.stage[4]==1:
			hint = "Teslim edersen azami canın bu oturum boyunca 10 azalır."
		elif speaker==2 and q.stage[2]==1:
			hint = "Kül Muhafızı için kuzey kavşağından batıya sap."
		words(Vector2(0,161),hint,10,WHITE,480)
	words(Vector2(0,220),q.note,10,GOLD,480)

func draw_collection():
	var q = game.quests
	panel(Rect2(6,6,468,258),GOLD)
	words(Vector2(16,26),"KADİM KİTAPLAR   %d / 8" % q.books.count(true),12,GOLD)
	words(Vector2(277,25),"Her sandıkta farklı bir kitap",10,WHITE)
	for i in 8:
		var at := Vector2(16+113*(i%4),35+42*floori(i/4.0))
		var tone := Relic.color(i)
		var has_book: bool = q.books[i]
		panel(Rect2(at,Vector2(108,38)),tone if has_book else Color("465b61"))
		draw_texture_rect(Relic.icon(i),Rect2(at+Vector2(3,3),Vector2(30,30)),false,Color.WHITE if has_book else Color(0.8,0.83,0.9,0.65))
		words(at+Vector2(34,16),Relic.BOOKS[i],10,WHITE)
		words(at+Vector2(34,29),"Bulundu" if has_book else "Eksik",9,tone.lightened(0.48) if has_book else Color("8ba1a3"))
	words(Vector2(16,134),"NADİR MÜCEVHERLER",11,GOLD)
	words(Vector2(276,134),"Her avda toplam %4 şans",10,WHITE)
	for i in 4:
		var at := Vector2(16+113*i,142)
		panel(Rect2(at,Vector2(108,38)),Relic.color(8+i).lightened(0.2))
		draw_texture_rect(Relic.icon(i+8),Rect2(at+Vector2(1,3),Vector2(32,32)),false)
		words(at+Vector2(32,16),Relic.GEMS[i],9,WHITE)
		words(at+Vector2(32,30),"× %d" % q.gems[i],11,GOLD)
	words(Vector2(16,196),"GÖREVLER   %d / 12" % (q.stage[1]+q.stage[2]+q.stage[3]+q.stage[4]),10,GOLD)
	for i in range(1,5):
		var text: String = q.SHORT[i]+"   %d/3" % q.stage[i]
		if q.active[i]:
			text += "  ◆" if q.pinned==i else "  •"
		words(Vector2(16+(i-1)*113,216),text,11,q.COLORS[i])
	words(Vector2(309,247),"J   Takibi değiştir",9,WHITE)

func draw_bag():
	if collection:
		draw_collection()
		return
	var h = game.player
	var s = game.stats
	var q = game.quests
	panel(Rect2(6,6,468,258),GOLD)
	words(Vector2(14,29),"ÇANTA",12,GOLD)
	words(Vector2(151,29),NAMES[h.role]+"   •   Lv. "+str(s.level),13,ACCENTS[h.role],170)
	words(Vector2(328,29),"%d / %d XP" % [s.xp,s.needed],11,Color("83f3c1"))
	for i in 4:
		var rect: Rect2 = slots[i].get_rect()
		var at := rect.position
		var color: Color = WHITE if s.bag[i]>0 else Color("84a19e")
		panel(rect,GOLD if slots[i].is_hovered() else Color("45655c"))
		draw_texture_rect(s.icon(i),Rect2(at+Vector2(5,6),Vector2(16,16)),false,color)
		words(at+Vector2(25,12),s.ITEMS[i],10,color)
		words(at+Vector2(25,23),s.INFO[i],8,Color("98cdb7"))
		words(at+Vector2(110,17),"×"+str(s.bag[i]),10,GOLD)
		var piece: int = q.worn[i]
		var r: Rect2 = parts[i].get_rect()
		words(r.position+Vector2(-5,-3),q.SLOTS[i],9,WHITE,43)
		panel(r,GOLD if parts[i].is_hovered() or piece>=0 else Color("45655c"))
		if piece>=0:
			draw_texture_rect(q.icon(piece),r.grow(-5),false)
		else:
			words(r.position+Vector2(0,20),"—",11,Color("587073"),33)
	draw_circle(Vector2(238,96),36,Color(ACCENTS[h.role],0.12))
	draw_texture_rect(portraits[h.role],Rect2(206,56,64,78),false)
	var dmg: float = h.scaled_damage(h.basic_damage())
	var val := "%.2f × 2" % (dmg*0.52) if h.rank("twin") else "%.2f" % dmg
	var stats := ["Can   %s / %d" % [String.num(h.hp,1),h.max_health],"Hasar   "+val,"Hız   %d    Sav.  %d" % [roundi(93*h.speed_factor()),q.defense()]]
	if h.archer:
		stats.append("Taret   %.1f  •  %.2f sn" % [h.scaled_damage(15+0.5*h.rank("bolt")),0.74/(1+0.03*h.rank("gears"))])
	for key in s.ranks:
		stats.append(s.CARDS[key][0]+"   ×"+str(s.rank(key)))
	for i in stats.size():
		words(Vector2(328,44+11*i),stats[i],9,WHITE if i<3 else Color("8be2ca"))
	for i in 5:
		var r: Rect2 = armor[i].get_rect()
		var worn: bool = q.worn.has(i)
		panel(r,GOLD if armor[i].is_hovered() or worn else Color("415c61"))
		if q.owned[i]:
			draw_texture_rect(q.icon(i),Rect2(r.position+Vector2(6,5),Vector2(15,13)),false)
			words(r.position+Vector2(23,15),"Takılı" if worn else "Kuşan",9,GOLD)
			words(r.position+Vector2(0,28),q.title(i,h.role),9,WHITE,88)
			words(r.position+Vector2(0,39),q.BONUS[i],8,Color("7ce8c7"),88)
		else:
			words(r.position+Vector2(0,18),["Bora","Lale","Saye","Bilge","Bora"][i],10,Color("84a19e"),88)
			words(r.position+Vector2(0,32),"Görev ödülü",9,Color("638087"),88)
	if q.note!="":
		words(Vector2(0,175),q.note,10,GOLD,480)
	else:
		for i in 8:
			draw_texture_rect(Relic.icon(i),Rect2(12+i*18,162,16,16),false,Color.WHITE if q.books[i] else Color(1,1,1,0.29))
		for i in 4:
			draw_texture_rect(Relic.icon(i+8),Rect2(164+i*39,162,16,16),false)
			words(Vector2(180+i*39,175),str(q.gems[i]),9,WHITE)
		if q.finished:
			words(Vector2(328,175),"Üstün güç +%15",10,GOLD)

func draw_level():
	var s = game.stats
	panel(Rect2(19,38,442,189),GOLD)
	words(Vector2(0,63),"SEVİYE "+str(s.level)+"   •   "+NAMES[game.player.role].to_upper(),16,GOLD,480)
	words(Vector2(0,79),"Bir yükseltme seç",10,WHITE,480)
	var count: int = s.options.size()
	for i in count:
		var b: Button = upgrades[i]
		var data: Array = s.CARDS[s.options[i]]
		var c: Color = ACCENTS[game.player.role]
		panel(b.get_rect(),WHITE if b.is_hovered() else c)
		var x := b.position.x
		words(Vector2(x,113),"[ "+str(i+1)+" ]",11,c,128)
		words(Vector2(x,135),data[0],12,GOLD,128)
		words(Vector2(x,156),data[1],10,WHITE,128)
		words(Vector2(x,172),data[2],10,WHITE,128)
	words(Vector2(0,213),"Seçimin bu oyun boyunca geçerli.",10,WHITE,480)

func pin(p: Vector2) -> Vector2:
	return Vector2(419,48)+(p-Land.HOME)*0.044

func draw_tracker(at: Vector2):
	var q = game.quests
	var id: int = q.pinned
	if id==0:
		if game.depths:
			panel(Rect2(at,Vector2(118,21)),Color("685574"))
			words(at+Vector2(0,14),"Çıkış   •   Güney  [F]",10,GOLD,118)
		elif not game.in_arena:
			panel(Rect2(at,Vector2(118,21)),Color("496660"))
			words(at+Vector2(0,14),"Görevler tamam" if q.stage.count(3)==4 else "NPC ile konuş  [E]",10,GOLD,118)
		return
	var reqs: Array = q.current(id)
	panel(Rect2(at,Vector2(118,41+17*reqs.size())),Color("496660"))
	words(at+Vector2(5,13),q.SHORT[id]+" • "+q.ROADS[id],10,q.COLORS[id])
	words(at+Vector2(100,13),"J",10,GOLD)
	for i in reqs.size():
		var req: Array = reqs[i]
		var row := at+Vector2(3,18+i*17)
		var col := Color("94ffbb") if q.progress(req,game)>=req[2] else WHITE
		var weapon: bool = req[0] in ["guard","kills","camps","dragon"]
		draw_texture_rect(requirement_icon(req),Rect2(row+Vector2(0,4 if weapon else 0),Vector2(16,8 if weapon else 16)),false)
		words(row+Vector2(17,12),q.label(req,game),9,col)
		words(row+Vector2(84,12),q.status(req,game),8,col,29)
	words(at+Vector2(0,33+17*reqs.size()),"Teslime hazır" if q.ready(id,game) else q.TITLES[id-1][q.stage[id]],9,GOLD,118)

func crypt_map():
	var zone = game.crypt
	var origin := Vector2(365,8)
	var scale_map := Vector2(107,80)
	var ratio: Vector2 = scale_map/Vector2(zone.SIZE)/zone.TILE
	panel(Rect2(360,4,117,88),Color("917793"))
	draw_rect(Rect2(origin,scale_map),Color("050512"))
	draw_texture_rect(zone.fog,Rect2(origin,scale_map),false)
	if zone.known(zone.EXIT):
		draw_rect(Rect2(origin+zone.EXIT*ratio-Vector2(2,2),Vector2(4,4)),GOLD)
	for chest in game.crypt_chests:
		if zone.known(chest.position) and not chest.opened:
			draw_rect(Rect2(origin+chest.position*ratio-Vector2.ONE,Vector2(2,2)),GOLD)
	for drop in game.get_tree().get_nodes_in_group("relics"):
		if drop.is_visible_in_tree() and zone.known(drop.position):
			draw_circle(origin+drop.position*ratio,2,Relic.color(drop.id).lightened(0.4))
	draw_circle(origin+game.player.position*ratio,2.2,Color.WHITE)
	draw_tracker(Vector2(359,97))

func draw_map():
	panel(Rect2(360,4,117,88),Color("507569"))
	for route in Land.ROUTES:
		var points := PackedVector2Array()
		for p in route:
			points.append(pin(p))
		draw_polyline(points,Color("34605b"),6)
		draw_polyline(points,Color("92ab83"),1)
	draw_circle(pin(Land.HOME),6,Color("916537"))
	draw_arc(pin(Land.HOME),6,0,TAU,20,GOLD,1)
	var entrance := pin(Land.CRYPT)
	draw_rect(Rect2(entrance-Vector2(3,3),Vector2(6,6)),Color("c299ff"))
	draw_rect(Rect2(entrance-Vector2(1,1),Vector2(2,4)),INK)
	for npc in game.villagers:
		draw_rect(Rect2(pin(npc.position)-Vector2(1.5,1.5),Vector2(3,3)),game.quests.COLORS[npc.id])
	draw_tracker(Vector2(359,97))
	if game.quests.pinned:
		draw_arc(pin(game.villagers[game.quests.pinned].position),4.5,0,TAU,16,GOLD,1)
	for drop in game.get_tree().get_nodes_in_group("relics"):
		if not drop.is_visible_in_tree():
			continue
		draw_circle(pin(drop.position),2.1,Relic.color(drop.id).lightened(0.3))
	for camp in game.camps:
		var at := pin(camp.position)
		draw_circle(at,3.6,INK)
		draw_circle(at,2.6,Land.HUES[camp.kind] if not camp.fighters.is_empty() else Color("607468"))
	for chest in game.chests:
		if not chest.opened:
			draw_rect(Rect2(pin(chest.position)-Vector2.ONE,Vector2(2,2)),GOLD)
	var gate := pin(Land.GATE)
	draw_set_transform(gate,PI/4)
	draw_rect(Rect2(-3,-3,6,6),Color("ff4336"))
	draw_rect(Rect2(-1,-1,2,2),INK)
	draw_set_transform(Vector2.ZERO)
	draw_circle(pin(game.player.position),2.2,Color.WHITE)

func _draw():
	var hero = game.player
	if menu==Menu.SELECT:
		portrait.hide()
		draw_menu()
		return
	var screen_pos: Vector2 = hero.get_global_transform_with_canvas().origin
	var bar_near := false
	if game.in_arena and is_instance_valid(game.boss):
		var bar_pos: Vector2 = game.boss.get_global_transform_with_canvas().origin
		bar_near = bar_pos.x<206 and bar_pos.y<102
	var shift := 322 if (screen_pos.y<55 and screen_pos.x<166) or bar_near else 0
	portrait.visible = menu==Menu.CLOSED and not game.ended and not game.won
	portrait.texture = faces[hero.role]
	portrait.position = Vector2(shift+9,9)
	panel(Rect2(shift+7,7,32,32),ACCENTS[hero.role])
	draw_rect(Rect2(shift+9,9,28,28),Color(ACCENTS[hero.role],0.16))
	draw_set_transform(Vector2(shift+36,0))
	panel(Rect2(7,7,108,32),Color("b27450"))
	draw_rect(Rect2(13,13,68,9),INK)
	draw_rect(Rect2(14,14,66*hero.hp/hero.max_health,7),Color("df3949"))
	draw_rect(Rect2(14,14,66*hero.hp/hero.max_health,2),Color("ff8c74"))
	words(Vector2(86,21),str(ceili(hero.hp)),10,WHITE)
	words(Vector2(13,34),"Av  %03d" % game.kills,9,GOLD)
	words(Vector2(62,34),"Lv. %d" % game.stats.level,10,Color("8dffce"))
	draw_rect(Rect2(-29,42,144,6),INK)
	draw_rect(Rect2(-28,43,142.0*game.stats.xp/game.stats.needed,4),Color("47dcaf"))
	draw_set_transform(Vector2.ZERO)
	if game.depths:
		crypt_map()
		var room_name := "Taş Koridor"
		for i in game.crypt.rooms.size():
			if game.crypt.rooms[i].has_point(hero.position):
				room_name = game.crypt.NAMES[i]
				break
		words(Vector2(6,245),room_name,11,Color("d9bcff"))
		words(Vector2(6,261),"ZİNDAN    •    TAB",9,WHITE)
	elif not game.in_arena:
		draw_map()
		var place := "Karanlık Orman"
		for camp in game.camps:
			if hero.position.distance_to(camp.position)<138:
				place = Land.TITLES[camp.kind]
		if hero.position.distance_to(Land.HOME)<136:
			place = "Köz Meydanı"
		elif hero.position.distance_to(Land.CRYPT)<120:
			place = "Karanlık Mahzen"
		if hero.position.distance_to(Land.GATE)<119:
			place = "Köz Mağarası"
		words(Vector2(6,245),place,11,GOLD)
		words(Vector2(6,261),"TAB   Envanter",9,WHITE)
	elif menu==Menu.CLOSED and not game.won and not game.ended:
		var left := 7 if shift==0 else 355
		if absf(screen_pos.x-left-59)>75 or screen_pos.y>200:
			draw_tracker(Vector2(left,70))
	var status := ""
	if game.stats.strength>0:
		status += "Güç %ds   " % ceili(game.stats.strength)
	if game.stats.haste>0:
		status += "Hız %ds" % ceili(game.stats.haste)
	words(Vector2(shift+8,62),status,9,GOLD)
	var count := 2 if hero.mage else 3
	var width: int = count*39+72
	var left := roundi((480-width)*0.5)
	if screen_pos.y>204 and absf(screen_pos.x-240)<width*0.5+15:
		left = 474-width if screen_pos.x<240 else 6
	var base := left if hero.mage else left+39
	panel(Rect2(base,229,33,34),ACCENTS[hero.role])
	if hero.archer:
		draw_texture_rect(Ranger.bow(),Rect2(base+12,233,12,26),false)
		draw_line(Vector2(base+12,233),Vector2(base+12,258),WHITE,1)
		draw_texture(Ranger.arrow(false),Vector2(base+8,244))
	elif hero.reaper:
		draw_set_transform(Vector2(base+9,256),-1.23,Vector2.ONE*0.62)
		draw_texture(Art.weapon(1),Vector2(-5,-20))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_set_transform(Vector2(base+6,255),-0.78,Vector2.ONE*(0.83 if hero.mage else 0.94))
		var item := Art.weapon(hero.slot)
		draw_texture(item,Vector2(0,-item.get_height()*0.5))
		draw_set_transform(Vector2.ZERO)
	if hero.cooldown>0:
		draw_rect(Rect2(base+3,259,27*minf(1,hero.cooldown/hero.action_delay()),2),Color("6be2dd"))
	draw_energy(left+count*39,hero.energy)
	if hero.archer:
		skill_box(base-39,"Q",4,hero.charge_cd,hero.charging,hero.tension)
		skill_box(base+39,"E",5,hero.turret_cd,is_instance_valid(game.turret),0)
		if hero.charging:
			var at := (screen_pos-Vector2(19,25)).round()
			var hot := Color("ffdf40").lerp(Color("ff3e0b"),hero.tension)
			draw_rect(Rect2(at-Vector2.ONE,Vector2(40,8)),INK)
			draw_rect(Rect2(at,Vector2(38,6)),WHITE)
			draw_rect(Rect2(at+Vector2.ONE,Vector2(36,4)),Color("341728"))
			draw_rect(Rect2(at+Vector2.ONE,Vector2(36*hero.tension,4)),hot)
	elif hero.mage:
		skill_box(base+40,"E",2,hero.orb_cd,is_instance_valid(hero.active_orb),0)
	elif hero.slot==0:
		skill_box(base-39,"Q",0,hero.dash_cd,hero.dash_time>0,0)
		skill_box(base+39,"E",1,hero.flame_cd,hero.flame_time>0,hero.flame_time/(3.0+0.1*hero.rank("fire")))
	else:
		skill_box(base-39,"Q",6,hero.shadow_cd,hero.hidden_from_enemies(),hero.shadow_time/(hero.SHADOW_TIME+0.1*hero.rank("veil")))
		skill_box(base+39,"E",3,hero.spin_cd,hero.spinning,0)
	if game.coop.active and not game.won and not game.ended and menu==Menu.CLOSED:
		var other = game.coop.partner
		var tag := "P2" if multiplayer.is_server() else "P1"
		words(Vector2(8,77),tag+"   "+str(ceili(other.hp))+" / "+str(other.max_health),10,Color("83e3d4"))
		if hero.hp<=0:
			panel(Rect2(116,90,248,37),GOLD)
			words(Vector2(116,113),"Dirilme   •   %d sn" % ceili(game.coop.respawn),12,GOLD,248)
	if game.won:
		draw_rect(Rect2(0,0,480,270),Color("10091ed9"))
		panel(Rect2(125,65,230,143),GOLD)
		words(Vector2(125,101),"Boss Yenildi!",22,GOLD,230)
		words(Vector2(125,122),"Köz Kanat düştü",11,WHITE,230)
	elif menu!=Menu.CLOSED:
		draw_menu()
	elif game.ended:
		draw_rect(Rect2(0,0,480,270),Color("120c20c9"))
		panel(Rect2(134,78,212,114),GOLD)
		words(Vector2(134,113),"GAME OVER",23,GOLD,212)
		words(Vector2(134,138),"Lv. %d   /   %d av" % [game.stats.level,game.kills],12,WHITE,212)


func draw_energy(x: int,amount: float):
	var full := amount>=100
	var c := GOLD if full else Color("70d9ff")
	var pulse := 0.5+0.5*sin(Time.get_ticks_msec()*0.008)
	var rect := Rect2(x,232,72,31)
	if full:
		draw_rect(rect.grow(5),Color(GOLD,0.1+pulse*0.18))
		draw_rect(rect.grow(3),Color(GOLD,0.3))
	panel(rect,WHITE if full and pulse>0.5 else c)
	draw_rect(Rect2(x+5,237,15,12),c)
	words(Vector2(x+5,247),"R",10,INK,15)
	words(Vector2(x+21,247),"HAZIR" if full else "%d%%" % floori(amount),10,c,47)
	draw_rect(Rect2(x+5,252,62,7),INK)
	var size_px := floorf(amount*0.6)
	draw_rect(Rect2(x+6,253,size_px,5),c)
	draw_rect(Rect2(x+6,253,size_px,2),Color(WHITE,0.7))
	if full:
		draw_rect(Rect2(x+6+roundf(pulse*56),252,3,7),Color.WHITE)

func skill_box(x: int,key: String,kind: int,seconds: float,active: bool,fraction: float):
	var colors := [Color("7beaff"),Color("ff9749"),Color("d59aff"),Color("c3baff"),Color("ff9f46"),Color("8af4b0"),Color("d6a2ff")]
	var c: Color = colors[kind]
	var edge := WHITE if active else (c if seconds<=0 else Color("765269"))
	panel(Rect2(x,232,32,31),edge)
	words(Vector2(x+4,244),key,10,WHITE)
	var icon := [
		["T...T....","gT..gT...","wgT.wgT..",".wgT.wgT.","wgT.wgT..","gT..gT...","T...T...."],
		["....o....","...oo....","..oyoo.o.",".ooyyyoo.",".oyywyyo.","..oyyyo..","...oro..."],
		["..VppV...","..VppppV.",".VpwggpV.","VpgwwggpV",".VpgwgpV.","..VpppV..","...VVV..."],
		["..VVVV...",".VA..AV..","VA....VV.","V....WWWW","V.......V",".A.....A.","..VAAAV.."],
		["......ooo",".....oywo","...ooyyyo","..oywwyo.","...yyo...",".gyo.....","gT......."],
		["....g....","..gyyyg..",".By.T.yB.","y..yTy..y","..BaaaB..",".B..a..B.","aa..a..aa"],
		["...VVV...","..VvvvV..",".Vv###vV.","Vv#####vV","V#pV.Vp#V","Vv#####vV","v.Vvvvv.v"]
	]
	draw_texture(Art.icon(icon[kind],"skill"+str(kind)),Vector2(x+17,237),Color.WHITE if active or seconds<=0 else Color("ba9cbb"))
	var status := "Hazır" if seconds<=0 else "%.1f" % (ceilf(seconds*10)/10.0)
	if active and kind==2:
		status = "Patlat"
	if active and kind==6:
		status = "%.1f" % (ceilf(game.player.shadow_time*10)/10.0)
	if active and kind==4:
		status = "%d%%" % roundi(fraction*100)
	words(Vector2(x,257),status,9,c if active or seconds<=0 else WHITE,32)
	if active and kind in [1,6]:
		draw_rect(Rect2(x+3,259,26*fraction,2),c)
