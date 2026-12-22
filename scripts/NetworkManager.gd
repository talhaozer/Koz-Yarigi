extends Node

signal status_changed
signal party_ready
signal session_ended
const PORT := 7777
const HOST := 1
const PROTOCOL := 13
var players := {}
var peer: ENetMultiplayerPeer
var selected := 0
var running := false
var hosting := false
var status := ""
var deadline := 0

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

func arrived(_id: int):
	if hosting and not running:
		arm_timeout()

func arm_timeout():
	deadline = Time.get_ticks_msec()+9000
	set_process(true)

func _process(_delta):
	if Time.get_ticks_msec()>deadline:
		end("Yanıt alınamadı. IP adresini ve odayı kontrol et.")

func connected():
	if peer and not hosting:
		register.rpc_id(HOST,selected,PROTOCOL)

@rpc("any_peer","call_remote","reliable")
func register(role: int,version: int):
	var id := multiplayer.get_remote_sender_id()
	if not hosting or running or id<=1 or not multiplayer.is_server():
		return
	if role<0 or role>=4 or version!=PROTOCOL or players.size()!=1:
		peer.disconnect_peer(id)
		return
	players[id] = role
	peer.refuse_new_connections = true
	start_party.rpc(players.duplicate())

@rpc("authority","call_local","reliable")
func start_party(roster: Dictionary):
	if not peer or running or roster.size()!=2 or not roster.has(HOST) or not roster.has(multiplayer.get_unique_id()):
		return
	for role in roster.values():
		if typeof(role)!=TYPE_INT or role<0 or role>=4:
			return
	players = roster.duplicate()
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
	if hosting and running and players.has(id):
		end("Diğer oyuncu ayrıldı. Oda kapandı.")
	elif hosting and not running:
		set_process(false)

func leave():
	if running and peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		farewell.rpc()
		peer.host.flush()
	end("")

@rpc("any_peer","call_remote","reliable")
func farewell():
	if running and players.has(multiplayer.get_remote_sender_id()):
		end("Diğer oyuncu ayrıldı. Oda kapandı.")

func end(reason: String):
	var active := running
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
	if active:
		session_ended.emit()
