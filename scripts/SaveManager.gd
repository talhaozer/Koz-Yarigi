extends Node

const Codec = preload("res://scripts/save_codec.gd")
const DIRECTORY = "user://saves"
const SETTINGS = "user://settings.json"
const WINDOW_SIZE = Vector2i(1152,648)
const VERSION = 1
var settings := {"master":100,"sfx":100,"fullscreen":false}
var game
var slot := 0
var baseline := ""
var session := {}
var cached_client := {}
var client_fog := ""
var dirty := false
var manual := false
var exiting := false
var writing := false
var deadline := 0
var serial := 0
var waiting := 0
var next_sample := 0
var resizing := 0
var settings_dirty := false
var settings_deadline := 0
var failure := ""

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	if AudioServer.get_bus_index("SFX")<0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,"SFX")
		AudioServer.set_bus_send(AudioServer.bus_count-1,"Master")
	var saved := Codec.dict(JSON.parse_string(read_text(SETTINGS)) if FileAccess.file_exists(SETTINGS) else {})
	for key in ["master","sfx"]:
		settings[key] = Codec.amount(saved.get(key,100),100)
		apply_audio(key)
	settings.fullscreen = saved.get("fullscreen",false)==true
	if settings.fullscreen:
		display(true)

func attach(world):
	game = world
	slot = 0
	session = {}
	baseline = ""
	cached_client = {}
	client_fog = ""
	dirty = false
	exiting = false
	manual = false
	writing = false
	waiting = 0
	next_sample = 0

func read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)

func path_for(index: int) -> String:
	return DIRECTORY+"/slot_%d.json"%index

func read_slot(index: int) -> Dictionary:
	if index not in range(1,4):
		return {"error":"Geçersiz yuva"}
	var path := path_for(index)
	if not FileAccess.file_exists(path):
		return {}
	var raw := read_text(path)
	var obj := Codec.dict(JSON.parse_string(raw))
	if obj.get("version")!=VERSION or not obj.get("host_player") is Dictionary or not obj.get("world") is Dictionary:
		return {"error":"Kayıt okunamadı"}
	for key in ["host_player","client_player"]:
		if not obj.has(key) and key=="client_player":
			continue
		var row := Codec.dict(obj.get(key))
		if row.get("character") not in Codec.ROLES:
			return {"error":"Bilinmeyen karakter"}
	return obj

func select(index: int,expected: Dictionary) -> bool:
	var current := read_slot(index)
	if current.has("error") or current!=expected:
		return false
	slot = index
	session = current
	baseline = read_text(path_for(index))
	return true

func erase(index: int,expected: String) -> bool:
	if index not in range(1,4) or expected!=read_text(path_for(index)):
		return false
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path_for(index)))==OK

func atomic_write(path: String,value: String) -> bool:
	var absolute := ProjectSettings.globalize_path(path)
	if DirAccess.make_dir_recursive_absolute(absolute.get_base_dir())!=OK:
		return false
	var tmp := absolute+".%d.tmp"%OS.get_process_id()
	var file := FileAccess.open(tmp,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(value)
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	if ok and read_text(tmp)==value and DirAccess.rename_absolute(tmp,absolute)==OK:
		return true
	DirAccess.remove_absolute(tmp)
	return false

func apply_audio(key: String):
	var bus := AudioServer.get_bus_index("Master" if key=="master" else "SFX")
	var gain: float = settings[key]/100.0
	AudioServer.set_bus_mute(bus,gain<=0)
	AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(gain,0.0001)))

func set_option(key: String,value):
	if key=="fullscreen":
		if not display(value):
			return
		settings[key] = value
	else:
		settings[key] = clampi(roundi(value),0,100)
		apply_audio(key)
	settings_dirty = true
	settings_deadline = Time.get_ticks_msec()+180

func flush_settings():
	if settings_dirty:
		settings_dirty = false
		if not atomic_write(SETTINGS,JSON.stringify(settings,"  ")):
			notify("Ayarlar kaydedilemedi")

func display(full: bool) -> bool:
	if DisplayServer.get_name()=="headless" or get_window().is_embedded() or OS.get_cmdline_args().has("--wid"):
		notify("Tam ekran için oyunu ayrı pencerede aç.")
		return false
	resizing = 0
	if full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		resizing = Time.get_ticks_msec()+3000
	return true

func notify(message: String):
	if is_instance_valid(game) and game.is_inside_tree():
		game.hud.front.toast(message)

func prepare_party() -> Dictionary:
	# Rejoining clients need the current world, not the host's last disk save.
	if running():
		game.coop.prepare_rejoin()
		var data := snapshot(true)
		data.world.fog.erase("host")
		return data
	if session.is_empty():
		return {"world":{"contracts":game.quests.contracts,"book_order":game.quests.book_order}}
	return session

func resume_world():
	var host := multiplayer.is_server()
	var data := Codec.dict(session.get("world"))
	var me := Codec.dict(session.get("host_player" if host else "client_player"))
	var other := Codec.dict(session.get("client_player" if host else "host_player"))
	var net = game.coop
	var fog := Codec.dict(data.get("fog"))
	client_fog = str(fog.get("client",""))
	if host:
		cached_client = other.duplicate(true)
	Codec.restore_world(game,data)
	Codec.read_player(game,me)
	Codec.reveal(game,fog.get("host" if host else "client",""))
	var here: int = maxi(0,game.ZONES.find(me.get("current_zone","jungle")))
	var there: int = maxi(0,game.ZONES.find(other.get("current_zone","jungle"))) if net.active else 0
	if here==1 or there==1:
		game.load_crypt()
	if here==2 or there==2:
		game.load_arena()
	if net.active:
		if host:
			Codec.read_inventory(game.drops.guest,Codec.dict(other.get("inventory_data")))
			Codec.read_personal(game.drops.guest_quests,Codec.dict(other.get("quests")))
			game.drops.guest_quests.contracts = game.quests.contracts.duplicate(true)
		net.remote_region = there
		net.partner.current_zone = game.ZONES[there]
		net.zones[net.other_id] = net.partner.current_zone
		net.zones[multiplayer.get_unique_id()] = game.ZONES[here]
		net.partner.max_health = maxi(1,Codec.amount(other.get("max_health",100)))
		net.partner.hp = clampf(Codec.number(other.get("hp"),net.partner.max_health),0.001,net.partner.max_health)
		net.goal = safe_position(other,there,net.goal)
		net.partner.position = net.goal
	if not me.is_empty():
		var spawn := safe_position(me,here,game.BASE)
		if here!=0:
			game.select_room(here,spawn)
			game.unlock()
		else:
			game.player.position = spawn
			game.focus_point = spawn
			game.camera.position = spawn
	if net.active:
		game.sync_simulation()
	game.player.immunity = 1.0
	if game.stats.pending>0:
		game.show_upgrade.call_deferred()
	if host and (not session.has("host_player") or (net.active and other.is_empty())):
		autosave()

func safe_position(row: Dictionary,area: int,fallback: Vector2) -> Vector2:
	var pos := Codec.position(row,fallback)
	if area==2:
		return pos if Rect2(-55,-20,590,310).has_point(pos) else Vector2(240,218)
	if area==1:
		return pos if Geometry2D.is_point_in_polygon(pos,game.crypt.rim) else game.Crypt.SPAWN
	return pos if Geometry2D.is_point_in_polygon(pos,game.jungle.rim) else game.BASE

func running() -> bool:
	return is_instance_valid(game) and game.is_inside_tree() and game.started and not game.is_queued_for_deletion()

func autosave():
	if running():
		dirty = true

func request_save(leave: bool=false):
	if not running() or exiting or not multiplayer.is_server() or slot==0:
		return
	manual = true
	exiting = leave
	autosave()

func return_to_menu():
	flush_settings()
	if not running() or exiting:
		return
	if game.coop.active and not multiplayer.is_server():
		# Keep ENet open until the owner has received our final reliable report.
		exiting = true
		deadline = Time.get_ticks_msec()+7000
		send_client(-1,false)
	elif slot>0:
		request_save(true)
	else:
		game.reset_world()

func _process(_delta):
	var now := Time.get_ticks_msec()
	if resizing!=0:
		if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_size(WINDOW_SIZE)
			get_window().move_to_center()
			resizing = 0
		elif now>resizing:
			resizing = 0
	if settings_dirty and now>=settings_deadline:
		flush_settings()
	if not running() or writing:
		return
	if not multiplayer.is_server():
		if exiting:
			if now>deadline:
				exiting = false
				get_node("/root/NetworkManager").quit_after_save = false
				notify("Kayıt onayı alınamadı. Tekrar dene.")
			return
		if game.coop.active and (dirty or now>=next_sample):
			send_client(0,dirty)
			dirty = false
			next_sample = now+650
		return
	if waiting!=0:
		if now>deadline:
			waiting = 0
			if manual:
				notify("Oyuncu yanıt vermedi. Tekrar dene.")
			exiting = false
			manual = false
		return
	if dirty and slot>0 and (not game.locked or game.reviving):
		dirty = false
		if game.coop.active:
			serial += 1
			waiting = serial
			deadline = now+7000
			sample.rpc_id(game.coop.other_id,serial)
		else:
			commit()

@rpc("authority","call_remote","reliable")
func sample(ticket: int):
	if running() and game.coop.active and not multiplayer.is_server():
		send_client(ticket,false)

func send_client(ticket: int,save_event: bool):
	var row := Codec.player(game)
	# Item counts never come from the guest. Loot transactions already maintain the ledger.
	row.erase("inventory_data")
	report.rpc_id(1,ticket,save_event,row,Codec.fog(game))

@rpc("any_peer","call_remote","reliable")
func report(ticket: int,save_event: bool,row: Dictionary,fog: String):
	if not running() or not multiplayer.is_server() or not game.coop.active:
		return
	if multiplayer.get_remote_sender_id()!=game.coop.other_id or row.get("character")!=Codec.ROLES[game.coop.partner.role]:
		return
	if fog.length()>880 or row.size()>32:
		return
	cached_client = row
	client_fog = fog
	if ticket==-1:
		get_node("/root/NetworkManager").remove_guest(game.coop.other_id,true)
		return
	if save_event:
		dirty = true
	if waiting==ticket and ticket>0:
		waiting = 0
		commit()

@rpc("authority","call_remote","reliable")
func exit_failed():
	if not multiplayer.is_server():
		exiting = false
		get_node("/root/NetworkManager").quit_after_save = false
		notify("Host kaydedemedi. Oda açık kaldı.")

func client_record() -> Dictionary:
	if not game.coop.active:
		return cached_client.duplicate(true)
	var net = game.coop
	var row := cached_client.duplicate(true)
	row.character = Codec.ROLES[net.partner.role]
	row.inventory_data = Codec.inventory(game.drops.guest)
	var quest := Codec.dict(row.get("quests"))
	var mirror := Codec.personal(game.drops.guest_quests)
	for key in ["stage","spent","finished","sacrificed"]:
		quest[key] = mirror[key]
	row.quests = quest
	if row.get("current_zone") not in game.ZONES or not row.has("position"):
		row.current_zone = game.ZONES[net.remote_region]
		row.position = Codec.point(net.goal)
	if net.remote_down:
		row.current_zone = "jungle"
		row.position = Codec.point(game.BASE)
		row.hp = net.partner.max_health
	return row

func store_guest(final_report: bool) -> bool:
	if not running() or not game.coop.active or not multiplayer.is_server():
		return false
	waiting = 0
	dirty = false
	var net = game.coop
	# An unexpected disconnect has no final RPC. Use the faster pose channel
	# for position and HP, and the host's item ledger for pending transactions.
	if not final_report and not net.remote_down and not net.traveling.has(net.other_id):
		cached_client.position = Codec.point(net.goal)
		cached_client.current_zone = game.ZONES[net.remote_region]
		cached_client.hp = net.partner.hp
		cached_client.max_health = net.partner.max_health
	cached_client = client_record()
	return commit()

func snapshot(live_join: bool=false) -> Dictionary:
	var world := Codec.world(game,live_join)
	world.fog = {"host":Codec.fog(game),"client":client_fog}
	var record := {"version":VERSION,"saved_at":Time.get_datetime_string_from_system(false,true),
		"host_player":Codec.player(game),"world":world}
	var guest := client_record()
	if not guest.is_empty():
		record.client_player = guest
	return record

func commit() -> bool:
	if slot==0 or not running() or not multiplayer.is_server():
		return false
	writing = true
	var record := snapshot()
	var raw := JSON.stringify(record,"  ",true,true)
	var path := path_for(slot)
	var ok := false
	if baseline!=read_text(path):
		failure = "Kayıt başka pencerede değişti. Üzerine yazılmadı."
	elif not atomic_write(path,raw):
		failure = "Kayıt yazılamadı. Disk erişimini kontrol et."
	else:
		failure = ""
		baseline = raw
		session = record
		ok = true
	if not ok:
		notify(failure)
	elif manual and not exiting:
		notify("Oyun Kaydedildi")
	writing = false
	manual = false
	if exiting and ok:
		game.reset_world.call_deferred()
	elif not ok:
		exiting = false
	return ok

func before_disconnect():
	if running() and slot>0 and multiplayer.is_server() and not exiting:
		commit()

func _exit_tree():
	flush_settings()
