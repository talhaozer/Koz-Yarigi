extends Control

enum Page { SLOTS, HERO, CONFIRM, WAIT, PAUSE, SETTINGS }
const GOLD = Color("ffcf78")
const MILK = Color("fff1d4")
const PALE = Color("accac0")
const MINT = Color("83e7bd")
const DARK = Color("08171a")
const BRASS = Color("aa8652")
const LINE = Color("386258")
const BERRY = Color("ffab92")
const TAP = ["Kılıç","Asa","Uzun yay","Orak"]
const Q = ["Q   Atılma","Menzilli büyü","Q   Alevli ok","Q   Gölge adımı"]
const E = ["E   Alevli kılıç","E   Enerji dalgası","E   Yay tareti","E   Dönüş"]
const R = ["R   Yıldız kesimi","R   Mavi ışın","R   Ok yağmuru","R   Kasırga"]
var hud
var game
var page := Page.SLOTS
var files := []
var number := 1
var action := "solo"
var picks := []
var empty_cards := []
var custom_host: Button
var solo := []
var host := []
var remove := []
var join: Button
var address := LineEdit.new()
var back: Button
var play: Button
var confirm: Button
var cancel: Button
var resume: Button
var save: Button
var settings: Button
var home: Button
var full: Button
var window: Button
var sliders := {}
var sound_check := AudioStreamPlayer.new()
var sections := {}
var expected := ""
var banner := Label.new()
var countdown := 0.0
var sky: Texture2D
var mode := -1

func _ready():
	hud = get_parent()
	game = hud.game
	name = "FrontMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(480,270)
	sky = backdrop()
	for i in 3:
		var x := 22+i*150
		var card := btn(Page.SLOTS,"",Rect2(x,73,132,58),choose.bind(i,"new"))
		for state in ["normal","hover","pressed","focus"]:
			card.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		card.mouse_entered.connect(queue_redraw)
		card.mouse_exited.connect(queue_redraw)
		empty_cards.append(card)
		solo.append(btn(Page.SLOTS,"Tek Başlat",Rect2(x,135,132,21),choose.bind(i,"solo"),true))
		host.append(btn(Page.SLOTS,"Oda Kur (Co-op)",Rect2(x,159,132,21),choose.bind(i,"host")))
		remove.append(btn(Page.SLOTS,"Sil",Rect2(x+98,52,34,16),erase.bind(i),false,true))
	for i in 4:
		var pick := btn(Page.HERO,"",Rect2(14+i*114,46,110,162),select_hero.bind(i))
		for state in ["normal","hover","pressed","focus"]:
			pick.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		pick.mouse_entered.connect(queue_redraw)
		pick.mouse_exited.connect(queue_redraw)
		picks.append(pick)
	join = btn(Page.SLOTS,"Odaya Katıl",Rect2(347,207,109,22),join_room,true)
	address.text = "127.0.0.1"
	address.name = "IP"
	address.placeholder_text = "IP adresi"
	address.alignment = HORIZONTAL_ALIGNMENT_CENTER
	address.max_length = 45
	address.position = Vector2(177,207)
	address.size = Vector2(164,22)
	address.add_theme_font_size_override("font_size",11)
	address.add_theme_color_override("font_color",MILK)
	address.add_theme_stylebox_override("normal",style(Color("08161a"),LINE))
	address.add_theme_stylebox_override("focus",style(DARK,GOLD))
	address.text_submitted.connect(func(_value): join_room())
	put(Page.SLOTS,address)
	address.size = Vector2(164,22)
	back = btn(Page.HERO,"Geri",Rect2(14,221,106,25),show_slots)
	custom_host = btn(Page.HERO,"Oda Kur (Co-op)",Rect2(134,221,158,25),start_new_host)
	play = btn(Page.HERO,"Başla",Rect2(235,221,231,25),start,true)
	btn(Page.CONFIRM,"Vazgeç",Rect2(125,152,110,24),show_slots,true)
	confirm = btn(Page.CONFIRM,"Kaydı Sil",Rect2(245,152,110,24),delete_file,false,true)
	cancel = btn(Page.WAIT,"İptal",Rect2(168,151,144,24),cancel_room)
	resume = btn(Page.PAUSE,"Devam Et",Rect2(144,84,192,25),hud.close_menu,true)
	save = btn(Page.PAUSE,"Oyunu Kaydet",Rect2(144,113,192,25),SaveManager.request_save)
	settings = btn(Page.PAUSE,"Ayarlar",Rect2(144,142,192,25),show_page.bind(Page.SETTINGS))
	home = btn(Page.PAUSE,"Ana Menüye Dön",Rect2(144,171,192,25),SaveManager.return_to_menu)
	# Give immediate local feedback even when the solo world is paused.
	sound_check.process_mode = Node.PROCESS_MODE_ALWAYS
	sound_check.bus = "SFX"
	sound_check.stream = game.sound.bank["equip"]
	sound_check.volume_db = -10
	add_child(sound_check)
	slider("master",75)
	slider("sfx",116)
	full = btn(Page.SETTINGS,"Tam Ekran",Rect2(129,160,108,22),display.bind(true))
	window = btn(Page.SETTINGS,"Pencereli",Rect2(243,160,108,22),display.bind(false))
	btn(Page.SETTINGS,"Geri",Rect2(129,193,222,23),go_back,true)
	banner.position = Vector2(52,239)
	banner.size = Vector2(376,22)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_theme_font_size_override("font_size",10)
	banner.add_theme_color_override("font_color",GOLD)
	banner.add_theme_stylebox_override("normal",style(DARK,BRASS))
	banner.z_index = 60
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.hide()
	hud.add_child(banner)
	NetworkManager.status_changed.connect(status)
	hide()

func put(section: int,control: Control):
	if not sections.has(section):
		sections[section] = []
	sections[section].append(control)
	add_child(control)

func style(fill: Color,rim: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = rim
	box.set_border_width_all(1)
	return box

func skin(button: Button,primary: bool=false,danger: bool=false):
	button.add_theme_stylebox_override("normal",style(GOLD if primary else Color("142f30"),GOLD if primary else (Color("905948") if danger else LINE)))
	button.add_theme_stylebox_override("hover",style(MILK if primary else (Color("603332") if danger else Color("275047")),GOLD))
	button.add_theme_stylebox_override("pressed",style(Color("db9b50") if primary else DARK,BRASS))
	button.add_theme_stylebox_override("disabled",style(Color("122224"),Color("253f3b")))
	button.add_theme_color_override("font_color",DARK if primary else (BERRY if danger else MILK))
	button.add_theme_color_override("font_hover_color",DARK if primary else GOLD)
	button.add_theme_color_override("font_pressed_color",DARK if primary else MILK)
	button.add_theme_color_override("font_disabled_color",PALE)

func btn(section: int,title: String,rect: Rect2,callback: Callable,primary: bool=false,danger: bool=false) -> Button:
	var b := Button.new()
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.text = title
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",9 if rect.size.y<20 else 10)
	skin(b,primary,danger)
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(callback)
	put(section,b)
	b.size = rect.size
	return b

func slider(key: String,y: int):
	var s := HSlider.new()
	s.process_mode = Node.PROCESS_MODE_ALWAYS
	s.mouse_filter = Control.MOUSE_FILTER_STOP
	s.focus_mode = Control.FOCUS_NONE
	s.position = Vector2(129,y)
	s.size = Vector2(222,15)
	s.max_value = 100
	s.step = 1
	s.value = LocalSettings.values[key]
	var track := style(DARK,LINE)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	s.add_theme_stylebox_override("slider",track)
	for state in ["grabber_area","grabber_area_highlight"]:
		s.add_theme_stylebox_override(state,style(Color("54bb96"),MINT))
	var handle = hud.Art.icon(["..yyy..",".ywwwy.","ywwywwy","ywyoywy","ywwywwy",".ywwwy.","..yyy.."],"sound_knob")
	s.add_theme_icon_override("grabber",handle)
	s.add_theme_icon_override("grabber_highlight",handle)
	s.value_changed.connect(func(value):
		LocalSettings.set_option(key,value)
		queue_redraw())
	s.drag_ended.connect(finish_volume_change)
	sliders[key] = s
	put(Page.SETTINGS,s)

func finish_volume_change(changed: bool):
	LocalSettings.flush()
	if changed and LocalSettings.values.master>0 and LocalSettings.values.sfx>0:
		sound_check.play()

func display(enabled: bool):
	LocalSettings.set_option("fullscreen",enabled)
	sync_mode()

func sync_mode():
	mode = DisplayServer.window_get_mode()
	var is_full := mode in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	skin(full,is_full)
	skin(window,not is_full)

func show_page(next: int):
	page = next
	show()
	for section in sections:
		for control in sections[section]:
			control.visible = section==page
	if page==Page.SETTINGS:
		for key in sliders:
			sliders[key].set_value_no_signal(LocalSettings.values[key])
		sync_mode()
	elif page==Page.PAUSE:
		save.disabled = not multiplayer.is_server()
		save.text = "Kayıt Host’ta" if save.disabled else "Oyunu Kaydet"
	elif page==Page.SLOTS:
		files.clear()
		for i in 3:
			var data := SaveManager.read_slot(i+1)
			files.append(data)
			empty_cards[i].visible = data.is_empty()
			remove[i].visible = not data.is_empty()
			solo[i].disabled = data.has("error")
			host[i].disabled = data.has("error")
	elif page==Page.HERO:
		custom_host.visible = action=="new"
		play.position.x = 303 if custom_host.visible else 235
		play.size.x = 163 if custom_host.visible else 231
		play.text = {"new":"Tek Başlat","join":"Odaya Katıl","solo":"Tek Başlat","host":"Oda Kur (Co-op)"}[action]
	queue_redraw()

func show_slots():
	address.release_focus()
	show_page(Page.SLOTS)

func toast(message: String):
	banner.text = message
	countdown = 2.7
	banner.show()

func _process(delta):
	if countdown>0:
		countdown -= delta
		if countdown<=0:
			banner.hide()
	if visible and page==Page.SETTINGS and mode!=DisplayServer.window_get_mode():
		sync_mode()
	if visible and page==Page.PAUSE:
		for button in [resume,settings,home]:
			button.disabled = SaveManager.exiting
		save.disabled = SaveManager.exiting or not multiplayer.is_server() or SaveManager.waiting!=0

func choose(index: int,kind: String):
	if page!=Page.SLOTS or NetworkManager.peer:
		return
	address.release_focus()
	number = index+1
	action = kind
	if files[index].is_empty():
		show_page(Page.HERO)
	else:
		start()

func erase(index: int):
	number = index+1
	expected = SaveManager.read_text(SaveManager.path_for(number))
	if SaveManager.read_slot(number)!=files[index]:
		show_slots()
		toast("Kayıt değişti. Lütfen tekrar seç.")
		return
	show_page(Page.CONFIRM)

func delete_file():
	if page==Page.CONFIRM and not SaveManager.erase(number,expected):
		toast("Kayıt silinemedi veya başka bir pencerede değişti.")
	show_slots()

func join_room():
	if NetworkManager.peer:
		return
	address.release_focus()
	if not address.text.strip_edges().is_valid_ip_address():
		toast("Geçerli bir IP adresi yaz.")
		return
	action = "join"
	show_page(Page.HERO)

func select_hero(i: int):
	hud.selected = i
	queue_redraw()

func start_new_host():
	action = "host"
	start()

func start():
	if NetworkManager.peer or game.started:
		return
	var ip := address.text.strip_edges()
	LocalSettings.use_second_window(action=="join" and (ip.begins_with("127.") or ip=="::1" or ip in IP.get_local_addresses()))
	if action=="join":
		SaveManager.slot = 0
		SaveManager.session = {}
		NetworkManager.join(address.text,hud.selected)
		return
	if not SaveManager.select(number,files[number-1]):
		show_slots()
		toast("Kayıt değişti. Lütfen tekrar seç.")
		return
	var role: int = hud.selected
	if not SaveManager.session.is_empty():
		role = SaveManager.Codec.role(SaveManager.session.host_player)
	if action=="host":
		NetworkManager.host(role)
	else:
		hud.selected = role
		game.begin(role)
		SaveManager.resume_world()

func status():
	if game.started or NetworkManager.running:
		return
	if NetworkManager.peer:
		show_page(Page.WAIT)
	else:
		show_slots()
		if NetworkManager.status!="":
			toast(NetworkManager.status)

func cancel_room():
	NetworkManager.leave()
	show_slots()

func go_back():
	if page==Page.SETTINGS:
		LocalSettings.flush()
		show_page(Page.PAUSE)
	elif page==Page.PAUSE:
		if not SaveManager.exiting:
			hud.close_menu()
	elif page==Page.WAIT:
		cancel_room()
	else:
		show_slots()

func handle(event: InputEvent):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("pause"):
		go_back()
	elif page==Page.HERO:
		if event.is_action_pressed("ui_accept"):
			start()
		else:
			for i in 4:
				if event.is_action_pressed("card_"+str(i+1)):
					select_hero(i)
	else:
		return
	get_viewport().set_input_as_handled()

func backdrop() -> Texture2D:
	var img := Image.create(480,270,false,Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1805
	for y in 270:
		img.fill_rect(Rect2i(0,y,480,1),Color("071518").lerp(Color("236050"),sin(PI*y/270)))
	for row in 3:
		for x in range(-15,494,9):
			var top := int(6+row*27+rng.randi_range(0,31)+minf(x,480-x)*0.48)
			var color := [Color("164338"),Color("0d2d28"),Color("091f1f")][row] as Color
			img.fill_rect(Rect2i(x-1,top,3,270-top),color)
			for j in 74:
				var w := int((j%16)*0.57+j/8)
				img.fill_rect(Rect2i(x-w,top+j,2*w+1,1),color)
	for i in 185:
		var p := Vector2i(rng.randi_range(0,479),rng.randi_range(1,269))
		img.set_pixelv(p,Color("fcb859") if i%7==0 else Color("39846b"))
	return ImageTexture.create_from_image(img)

func label(x: int,y: int,w: int,value: String,px: int=10,tone: Color=MILK):
	var f := ThemeDB.fallback_font
	while px>7 and f.get_string_size(value,0,-1,px).x>w:
		px -= 1
	draw_string(f,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_CENTER,w,px,tone)

func panel(r: Rect2,rim: Color=BRASS):
	draw_rect(r.grow(2),Color("061113"))
	draw_rect(r,rim)
	draw_rect(r.grow(-1),Color("102827"))
	draw_rect(r.grow(-3),Color("0c1e20"))
	for at in [r.position,Vector2(r.end.x-3,r.position.y),Vector2(r.position.x,r.end.y-3),r.end-Vector2(3,3)]:
		draw_rect(Rect2(at,Vector2(3,3)),GOLD)

func diamond(x: int,y: int,tone: Color):
	for j in range(-3,4):
		var w := 3-absi(j)
		draw_rect(Rect2(x-w,y+j,2*w+1,1),tone)

func header(title: String,sub: String):
	for side in [-1,1]:
		var x: int = 240+side*99
		draw_rect(Rect2(mini(x,x+side*37),18,37,1),BRASS)
		diamond(x,18,GOLD)
		diamond(x+side*42,18,BRASS)
	label(146,24,188,title,19,GOLD)
	label(50,38,380,sub,9,PALE)

func _draw():
	if page in [Page.PAUSE,Page.SETTINGS]:
		draw_rect(Rect2(0,0,480,270),Color("020b10ac"))
		draw_pause()
		return
	draw_texture(sky,Vector2.ZERO)
	if page==Page.SLOTS:
		draw_slots()
	elif page==Page.HERO:
		draw_heroes()
	else:
		panel(Rect2(94,80,292,115))
		if page==Page.CONFIRM:
			label(98,108,284,"Slot %d silinsin mi?"%number,16,GOLD)
			label(98,130,284,"İki oyuncunun ilerlemesi de kalıcı olarak silinir.",10,MILK)
		else:
			label(98,108,284,"Oda Kur (Co-op)" if action=="host" else "Odaya Katıl",16,GOLD)
			label(104,131,272,NetworkManager.status,10,MINT)

func draw_slots():
	header("KÖZ YARIĞI","KAYIT YUVALARI")
	for i in 3:
		var x := 15+150*i
		var data: Dictionary = files[i]
		panel(Rect2(x,46,146,141),LINE if data.is_empty() and not empty_cards[i].is_hovered() else GOLD)
		label(x+6,63,45,"SLOT  %d"%(i+1),10,GOLD)
		draw_rect(Rect2(x+9,71,128,1),LINE)
		if data.is_empty():
			draw_circle(Vector2(x+73,94),15,Color("193535"))
			draw_rect(Rect2(x+66,93,15,3),MINT)
			draw_rect(Rect2(x+72,87,3,15),MINT)
			label(x,124,146,"Boş Kayıt",11,PALE)
		elif data.has("error"):
			label(x+4,104,138,data.error,10,BERRY)
		else:
			var role := SaveManager.Codec.role(data.host_player)
			draw_rect(Rect2(x+10,80,32,32),hud.ACCENTS[role])
			draw_rect(Rect2(x+11,81,30,30),DARK)
			draw_texture_rect(hud.faces[role],Rect2(x+12,82,28,28),false)
			label(x+44,91,97,"%s  Lv. %d"%[hud.NAMES[role],data.host_player.get("level",1)],11,hud.ACCENTS[role])
			if data.has("client_player"):
				var other := SaveManager.Codec.role(data.client_player)
				draw_rect(Rect2(x+46,97,92,15),Color("174136"))
				label(x+46,108,92,"+ %s  Lv. %d"%[hud.NAMES[other],data.client_player.get("level",1)],9,MINT)
			else:
				label(x+46,106,92,"Tek oyuncu",9,PALE)
			label(x,126,146,str(data.get("saved_at","")).left(16),9,PALE)
	panel(Rect2(15,196,446,44),LINE)
	label(19,216,150,"ODAYA KATIL  •  IP",10,MINT)
	label(19,229,150,"Arkadaşının dünyasına gir",9,PALE)
	label(12,259,456,"Oyun, odayı kuran oyuncunun seçtiği yuvaya kaydedilir.",9,PALE)

func draw_heroes():
	header("Karakter Seç","Kayıtlı bir misafir varsa o karakterle devam edersin." if action=="join" else "SLOT %d    •    YENİ DÜNYA"%number)
	for i in 4:
		var x := 14+i*114
		var color: Color = hud.ACCENTS[i]
		var chosen: bool = hud.selected==i
		panel(picks[i].get_rect(),color if chosen or picks[i].is_hovered() else LINE)
		label(x,65,110,hud.NAMES[i],13,color)
		draw_circle(Vector2(x+55,97),26,Color(color,0.11))
		var texture: Texture2D = hud.portraits[i]
		var dim := texture.get_size()*2
		draw_texture_rect(texture,Rect2(Vector2(x+55,119)-Vector2(dim.x*0.5,dim.y),dim),false)
		label(x,133,110,TAP[i],10,color)
		label(x,147,110,Q[i],10)
		label(x,160,110,E[i],10)
		label(x,173,110,R[i],10)
		draw_rect(Rect2(x+8,181,94,19),Color(color,0.23 if chosen else 0.06))
		label(x,194,110,"SEÇİLİ" if chosen else "SEÇ   [%d]"%(i+1),10,color)

func draw_pause():
	panel(Rect2(108,21,264,208),GOLD)
	if page==Page.PAUSE:
		label(112,50,256,"CO-OP" if game.coop.active else "DURAKLATILDI",17,GOLD)
		var place: String = ["Köz Meydanı ve Orman","Karanlık Zindan","Ejderha Mağarası"][game.region()]
		label(115,70,250,"%s   •   %s  Lv. %d"%[place,hud.NAMES[game.player.role],game.stats.level],10,MINT)
		label(112,215,256,"Dünya akmaya devam ediyor" if game.coop.active else "Slot %d   •   ESC ile devam et"%SaveManager.slot,9,PALE)
	else:
		label(112,48,256,"AYARLAR",16,GOLD)
		for i in 2:
			var y := 71+i*41
			var s = sliders[["master","sfx"][i]]
			label(128,y,95,"Ana Ses Düzeyi" if i==0 else "Efekt Sesi (SFX)",10)
			label(312,y,40,"%d%%"%int(s.value),10,MINT)
		label(129,151,222,"Ekran Modu",10,PALE)
