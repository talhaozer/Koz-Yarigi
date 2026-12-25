extends Node

signal status_changed
signal party_ready
signal session_ended
signal guest_left(peer_id: int)
const PORT := 7777
const HOST := 1
const PROTOCOL := 26
var players := {}
var peer: ENetMultiplayerPeer
var selected := 0
var running := false
var hosting := false
var status := ""
var deadline := 0
var quit_after_save := false
var candidate := 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(connected)
	multiplayer.connection_failed.connect(failed)
	multiplayer.server_disconnected.connect(lost_host)
	multiplayer.peer_disconnected.connect(departed)
	multiplayer.peer_connected.connect(arrived)
	set_process(false)

func message(value: String):
	status = value
	status_changed.emit()

func host(role: int):
	if peer or role not in range(4):
		return
	var socket := ENetMultiplayerPeer.new()
	if socket.create_server(PORT,1)!=OK:
		message("Oda açılamadı. UDP 7777 kullanımda olabilir.")
		return
	peer = socket
	hosting = true
	selected = role
	players = {1:role}
	multiplayer.multiplayer_peer = peer
	message("Oda hazır  •  1/2  •  İkinci oyuncu bekleniyor")

func join(address: String,role: int):
	if peer or role not in range(4):
		return
	address = address.strip_edges()
	if not address.is_valid_ip_address():
		message("Geçerli bir IP adresi yaz.")
		return
	var socket := ENetMultiplayerPeer.new()
	if socket.create_client(address,PORT)!=OK:
		message("Bağlantı açılamadı.")
		return
	selected = role
	peer = socket
	multiplayer.multiplayer_peer = peer
	message("Odaya bağlanılıyor…")
	arm_timeout()

func arrived(id: int):
	if hosting and players.size()==1:
		candidate = id
		arm_timeout()

func arm_timeout():
	deadline = Time.get_ticks_msec()+9000
	set_process(true)

func _process(_delta):
	if Time.get_ticks_msec()>deadline:
		if hosting:
			set_process(false)
			if candidate and peer and not players.has(candidate):
				peer.disconnect_peer(candidate)
			candidate = 0
		else:
			end("Yanıt alınamadı. IP adresini ve odayı kontrol et.")

func connected():
	if peer and not hosting:
		register.rpc_id(HOST,selected,PROTOCOL)

@rpc("any_peer","call_remote","reliable")
func register(role: int,version: int):
	var id := multiplayer.get_remote_sender_id()
	if not hosting or id<=1 or not multiplayer.is_server() or players.has(id):
		return
	if role<0 or role>=4 or version!=PROTOCOL or players.size()!=1:
		peer.disconnect_peer(id)
		return
	var saves = get_node("/root/SaveManager")
	if running:
		# A transition can be in progress when the guest reconnects.
		while saves.running() and saves.game.locked and not saves.exiting:
			await get_tree().process_frame
			if not hosting or not peer or id!=candidate or players.size()!=1:
				return
		if saves.exiting or not saves.running():
			peer.disconnect_peer(id)
			return
	candidate = 0
	var data: Dictionary = saves.prepare_party()
	players[id] = saves.Codec.role(data.client_player) if data.has("client_player") else role
	peer.refuse_new_connections = true
	start_party.rpc(players.duplicate(),data)

@rpc("authority","call_local","reliable")
func start_party(roster: Dictionary,data: Dictionary):
	if not peer or (running and (not hosting or players.size()!=2)) or roster.size()!=2 or not roster.has(HOST) or not roster.has(multiplayer.get_unique_id()):
		return
	for role in roster.values():
		if typeof(role)!=TYPE_INT or role<0 or role>=4:
			return
	if not running:
		get_node("/root/SaveManager").session = data
	if not hosting:
		get_tree().auto_accept_quit = false
	players = roster.duplicate()
	selected = players[multiplayer.get_unique_id()]
	set_process(false)
	running = true
	message("")
	party_ready.emit()

func failed():
	if peer and not hosting:
		end("Bağlantı kurulamadı. Oda dolu veya kapalı olabilir.")

func lost_host():
	if peer and not hosting:
		end("Oda bağlantısı kesildi.")

func departed(id: int):
	if not hosting:
		return
	if id==candidate:
		candidate = 0
		set_process(false)
	if running and players.has(id):
		remove_guest(id,false)

# A room lives until its host leaves, even when the roster shrinks to one.
func remove_guest(id: int,final_report: bool):
	if not hosting or not running or id<=HOST or not players.has(id):
		return
	var saves = get_node("/root/SaveManager")
	var saved: bool = saves.store_guest(final_report)
	if final_report and not saved:
		saves.exit_failed.rpc_id(id)
		return
	players.erase(id)
	guest_left.emit(id)
	if final_report and id in multiplayer.get_peers():
		guest_saved.rpc_id(id)
		peer.host.flush()
		peer.disconnect_peer(id)
	peer.refuse_new_connections = false
	if saved:
		saves.notify("İkinci oyuncu ayrıldı. İlerlemesi kaydedildi.")

@rpc("authority","call_remote","reliable")
func guest_saved():
	if running and not hosting:
		end("")

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and running and not hosting:
		quit_after_save = true
		get_node("/root/SaveManager").return_to_menu()

func leave():
	if running and peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		farewell.rpc()
		peer.host.flush()
	end("")

@rpc("any_peer","call_remote","reliable")
func farewell():
	var id := multiplayer.get_remote_sender_id()
	if not running or not players.has(id):
		return
	if hosting:
		remove_guest(id,false)
	elif id==HOST:
		end("Oda sahibi ayrıldı.")

func end(reason: String):
	var active := running
	candidate = 0
	get_tree().auto_accept_quit = true
	if active and hosting:
		get_node("/root/SaveManager").before_disconnect()
	set_process(false)
	running = false
	hosting = false
	players.clear()
	var old := peer
	peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if old:
		old.close()
	message(reason)
	if quit_after_save:
		get_tree().quit()
	elif active:
		session_ended.emit()
