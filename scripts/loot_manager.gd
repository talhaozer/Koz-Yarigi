extends Node

# Only this node assigns loot IDs. A reliable award removes its record
# before any callbacks, so a second request cannot spend the same item.
const Drop = preload("res://scenes/world_drop.tscn")
const Inventory = preload("res://scripts/inventory.gd")
const Quests = preload("res://scripts/quests.gd")
var game
var net
var ring_rng := RandomNumberGenerator.new()
var guest := Inventory.new()
var guest_quests := Quests.new(guest)
var live := {}
var next_id := 1
var last_id := 0
var clock := 0.0
var pending := {}
var serial := 0
var last_request := 0
const Smithing = preload("res://scripts/smithing.gd")
var forge_pending := 0
var last_forge := 0

func _ready():
	game = get_parent()
	net = game.coop

func begin():
	last_request = 0
	last_forge = 0
	forge_pending = 0
	if multiplayer.is_server():
		guest_quests.contracts = game.quests.contracts.duplicate(true)
		send_contracts.call_deferred()

func send_contracts():
	if net.active:
		contracts.rpc_id(net.other_id,guest_quests.contracts)

@rpc("authority","call_remote","reliable")
func contracts(plan: Array):
	game.quests.contracts = plan

func from_guest() -> bool:
	return net.active and multiplayer.is_server() and multiplayer.get_remote_sender_id()==net.other_id

func account(peer: int) -> Inventory:
	return game.inventory if peer==multiplayer.get_unique_id() else guest

func area_of(peer: int) -> int:
	return game.region() if peer==1 else net.remote_region

func location(peer: int) -> Vector2:
	return game.player.position if peer==1 else net.goal

func allowed(peer: int,area: int) -> bool:
	if area!=area_of(peer) or net.traveling.has(peer):
		return false
	if peer==1:
		return game.player.hp>0 and not game.locked and not game.won
	return peer==net.other_id and not net.remote_down and net.partner.hp>0

# Reproduce local spending and earned rewards on the host. Never accept a
# client-provided item count, death manifest, gear bonus or loot table.
func record(action: String,index: int,destination: int=-1,source: int=-2):
	if net.active and not multiplayer.is_server():
		transaction.rpc_id(1,action,index,destination,source)

@rpc("any_peer","call_remote","reliable")
func transaction(action: String,index: int,destination: int,source: int):
	if not from_guest() or net.remote_down:
		return
	match action:
		"use":
			if guest.can_give("bag",index):
				guest.change("bag",index,-1)
		"equip":
			guest.place(index,destination,source)
		"reward","trade":
			var npc := index if action=="reward" else 0
			if npc<0 or npc>=game.villagers.size() or net.remote_region!=0:
				return
			if location(net.other_id).distance_to(game.villagers[npc].position)>90:
				return
			guest_quests.clears = game.quests.clears
			guest_quests.dragons = game.quests.dragons
			guest_quests.slain = game.quests.slain
			guest_quests.active[npc] = true
			guest_quests.act(npc,0 if npc!=0 else index,game,true)

# A client submits an item key and a source slot, never a price, tier or reward.
func forge(craft: bool,index: int,slot: int):
	if forge_pending!=0 or not pending.is_empty() or not game.near_smith() or not game.hud.forge.visible:
		return
	if multiplayer.is_server():
		finish_forge(Smithing.execute(game.quests,craft,index,slot),craft,index,slot)
	elif net.active:
		serial += 1
		forge_pending = serial
		request_forge.rpc_id(1,serial,craft,index,slot)

@rpc("any_peer","call_remote","reliable")
func request_forge(ticket: int,craft: bool,index: int,slot: int):
	if not from_guest() or ticket<=last_forge:
		return
	last_forge = ticket
	var near: bool = allowed(net.other_id,0) and location(net.other_id).distance_to(game.smith.position)<=game.smith.REACH+4
	var success: bool = near and Smithing.execute(guest_quests,craft,index,slot)
	forge_result.rpc_id(net.other_id,ticket,success,craft,index,slot,guest.snapshot(),guest_quests.spent)
	if success:
		SaveManager.autosave()

@rpc("authority","call_remote","reliable")
func forge_result(ticket: int,success: bool,craft: bool,index: int,slot: int,ledger: Dictionary,spent: int):
	if ticket!=forge_pending or not net.active:
		return
	forge_pending = 0
	# Reliable loot messages share this channel. Apply the confirmed inventory
	# once, including a correction if a request raced a pickup or a death.
	var accepted: bool = game.inventory.restore(ledger)
	if accepted:
		game.quests.spent = spent
	finish_forge(success and accepted,craft,index,slot)

func finish_forge(ok: bool,craft: bool,index: int,slot: int):
	if ok:
		if not craft and slot==-1:
			game.hud.inventory_view.upgraded_stack(index)
		game.quests.refresh_health(game.player)
		game.sound.play("anvil")
		if multiplayer.is_server():
			SaveManager.autosave()
	game.hud.forge.finished(ok,craft,index,slot)
	game.hud.queue_redraw()

func chest_at(id: int):
	if id>=100 and id-100<game.crypt_chests.size():
		return game.crypt_chests[id-100]
	if id>=0 and id<game.chests.size():
		return game.chests[id]
	return null

func open_chest(id: int):
	if multiplayer.is_server():
		unlock_chest(1,id)
	else:
		request_open.rpc_id(1,id)

@rpc("any_peer","call_remote","reliable")
func request_open(id: int):
	if from_guest():
		unlock_chest(net.other_id,id)

func unlock_chest(peer: int,id: int):
	var chest = chest_at(id)
	if chest==null or chest.opened:
		return
	var area := int(chest.hidden_cache)
	if not allowed(peer,area) or location(peer).distance_to(chest.position)>46:
		return
	var q = game.quests if peer==1 else guest_quests
	var book: int = q.missing_book() if chest.hidden_cache else chest.book
	if book<0:
		book = game.quests.rng.randi_range(8,11)
	var bonus: bool = book<8 and q.books[book]
	opened.rpc(id,peer,game.next_loot(),bonus)
	if not bonus:
		relic(book,chest.position+Vector2(17,6),area,0)
	if chest.hidden_cache:
		roll_dungeon(chest.position)

func roll_dungeon(at: Vector2):
	if not multiplayer.is_server():
		return
	var ring := Inventory.Rings.roll(false,ring_rng)
	if ring>=0:
		spawn("owned",ring,at+Vector2(-16,5),1)

@rpc("authority","call_local","reliable")
func opened(id: int,peer: int,item: int,bonus: bool):
	var chest = chest_at(id)
	if chest==null or chest.opened:
		return
	var mine := peer==multiplayer.get_unique_id()
	chest.reveal(item,mine)
	if mine or multiplayer.is_server():
		account(peer).change("bag",item,1)
		if bonus:
			account(peer).change("bag",3,1)

func relic(index: int,at: Vector2,area: int,owner_id: int):
	if index>=0 and index<12:
		spawn("books" if index<8 else "gems",index%8,at,area,owner_id)

func death(peer: int,area: int,at: Vector2):
	if not multiplayer.is_server():
		return
	var contents := account(peer).get_droppable_loot()
	if contents.is_empty():
		return
	if area==2 and (not is_instance_valid(game.boss) or game.boss.health<=0):
		area = 0
		at = game.RECOVERY
	spawn("death",-1,at,area,peer,0,contents)

func discard(kind: String,index: int,slot: int=-1) -> bool:
	var me := multiplayer.get_unique_id()
	if game.locked or game.won or game.player.hp<=0 or not game.inventory.can_discard(kind,index,slot):
		return false
	var dir: Vector2 = game.player.facing.normalized()
	if dir.is_zero_approx():
		dir = Vector2.DOWN
	if multiplayer.is_server():
		return toss(me,kind,index,dir,slot)
	# Reserve one unit until acceptance to prevent simultaneous use or double taps.
	serial += 1
	pending[serial] = [kind,index,slot]
	debit(me,kind,index,slot)
	request_drop.rpc_id(1,serial,kind,index,dir,slot)
	return true

@rpc("any_peer","call_remote","reliable")
func request_drop(ticket: int,kind: String,index: int,dir: Vector2,slot: int):
	if not from_guest() or ticket<=last_request:
		return
	last_request = ticket
	var accepted := dir.is_finite() and toss(net.other_id,kind,index,dir,slot)
	receipt.rpc_id(net.other_id,ticket,accepted)

@rpc("authority","call_remote","reliable")
func receipt(ticket: int,accepted: bool):
	if not pending.has(ticket):
		return
	var item: Array = pending[ticket]
	pending.erase(ticket)
	if not accepted:
		game.inventory.change(item[0],item[1],1)
		if item[2]>=0 and game.quests.worn[item[2]]==-1:
			game.inventory.place(item[1],item[2])
			game.quests.refresh_health(game.player)
		game.hud.inventory_view.say("Eşya geri verildi.")

func debit(peer: int,kind: String,index: int,slot: int):
	account(peer).debit(kind,index,slot)
	if slot>=0 and peer==multiplayer.get_unique_id():
		game.quests.refresh_health(game.player)

func toss(peer: int,kind: String,index: int,dir: Vector2,slot: int) -> bool:
	var area := area_of(peer)
	if not allowed(peer,area) or not account(peer).can_discard(kind,index,slot):
		return false
	var base := location(peer)
	var at := base
	for i in range(26,0,-2):
		var point := base+dir.normalized()*i
		if area==2:
			if not Rect2(-46,-10,572,290).has_point(point):
				continue
		else:
			var rim: PackedVector2Array = game.crypt.rim if area==1 else game.jungle.rim
			if not Geometry2D.is_point_in_polygon(point,rim) or not net.close_enough(area,base,point):
				continue
		at = point
		break
	debit(peer,kind,index,slot)
	spawn(kind,index,at,area,0,peer)
	return true

func spawn(kind: String,index: int,at: Vector2,area: int,owner_id: int=0,giver: int=0,contents: Array=[]):
	if not multiplayer.is_server():
		return
	var uid := next_id
	next_id += 1
	if net.active:
		land.rpc(uid,kind,index,at,area,owner_id,giver,contents)
	else:
		land(uid,kind,index,at,area,owner_id,giver,contents)

@rpc("authority","call_local","reliable")
func land(uid: int,kind: String,index: int,at: Vector2,area: int,owner_id: int,giver: int,contents: Array):
	if uid<=last_id:
		return
	last_id = uid
	create_drop(uid,kind,index,at,area,owner_id,giver,contents,false)

# The loaded inventory already reflects the original debit.
func place_saved(kind: String,index: int,at: Vector2,area: int,owner_id: int,giver: int,contents: Array,saved_id: int=0):
	var uid := saved_id if saved_id>0 else last_id+1
	last_id = maxi(last_id,uid)
	next_id = last_id+1
	create_drop(uid,kind,index,at,area,owner_id,giver,contents,true)

func create_drop(uid: int,kind: String,index: int,at: Vector2,area: int,owner_id: int,giver: int,contents: Array,restored: bool):
	var obj
	if kind=="death":
		if not restored and (multiplayer.is_server() or owner_id==multiplayer.get_unique_id()):
			account(owner_id).apply_loot(contents,-1)
		obj = game.DeathBag.instantiate()
		obj.contents = contents.duplicate(true)
	else:
		obj = Drop.instantiate()
		obj.kind = kind
		obj.item_id = index
		obj.giver = giver
	obj.game = game
	obj.position = at
	obj.loot_id = uid
	obj.region = area
	obj.owner_peer = owner_id
	var radius := 17.0
	if kind in ["gems","books"] and giver==0:
		radius = 46.0
	var delay := 0.68 if giver==0 and kind in ["gems","books","owned"] else 0.0
	live[uid] = {"node":obj,"kind":kind,"index":index,"giver":giver,"born":clock,"delay":delay,"radius":radius,"retry":0.0}
	game.effects_for(area).add_child(obj)

func dragon_reward(at: Vector2):
	if not multiplayer.is_server():
		return
	var uid := next_id
	spawn("owned",Inventory.Rings.roll(true,ring_rng),at,2)
	# The arena freezes during victory. Carry this same drop to the exit.
	await get_tree().create_timer(0.55,false).timeout
	if not live.has(uid):
		return
	if net.active:
		carry_reward.rpc(uid)
	else:
		carry_reward(uid)

@rpc("authority","call_local","reliable")
func carry_reward(uid: int):
	if live.has(uid):
		var obj = live[uid].node
		if obj.region==2:
			obj.reparent(game.home_effects)
			obj.region = 0
			obj.position = game.RECOVERY+Vector2(-22,-16)

func move_arena_items():
	for entry in live.values():
		var obj = entry.node
		if obj.region==2:
			obj.reparent(game.home_effects)
			obj.region = 0
			obj.position = game.RECOVERY

func _physics_process(delta):
	clock += delta
	if not multiplayer.is_server():
		return
	for uid in live.keys():
		var entry: Dictionary = live[uid]
		if entry.kind=="heart" and clock-entry.born>=9.0:
			finish(uid,0)

func eligible(entry: Dictionary,peer: int) -> bool:
	var obj = entry.node
	if obj.owner_peer!=0 and obj.owner_peer!=peer:
		return false
	if clock-entry.born<(0.8 if entry.giver==peer else entry.delay):
		return false
	if entry.kind=="death":
		return true
	if entry.kind=="heart":
		var hero = game.player if peer==multiplayer.get_unique_id() else net.partner
		return not hero.reaper or hero.hp<hero.max_health
	return account(peer).can_receive(entry.kind,entry.index)

func nearby(uid: int):
	if not live.has(uid) or game.locked or game.player.hp<=0 or game.won:
		return
	var entry: Dictionary = live[uid]
	var obj = entry.node
	if obj.region!=game.region() or clock<entry.retry or obj.position.distance_to(game.player.position)>entry.radius:
		return
	var me := multiplayer.get_unique_id()
	if not eligible(entry,me):
		return
	entry.retry = clock+0.14
	if multiplayer.is_server():
		claim(uid,me)
	else:
		request_claim.rpc_id(1,uid)

@rpc("any_peer","call_remote","reliable")
func request_claim(uid: int):
	if from_guest():
		claim(uid,net.other_id)

func claim(uid: int,peer: int):
	if not multiplayer.is_server() or not live.has(uid):
		return
	var entry: Dictionary = live[uid]
	var obj = entry.node
	var at := location(peer)
	if not allowed(peer,obj.region) or not eligible(entry,peer):
		return
	if at.distance_to(obj.position)>entry.radius+4 or not net.close_enough(obj.region,at,obj.position):
		return
	finish(uid,peer)

func finish(uid: int,peer: int):
	if net.active:
		award.rpc(uid,peer)
	else:
		award(uid,peer)

@rpc("authority","call_local","reliable")
func award(uid: int,peer: int):
	if not live.has(uid):
		return
	var entry: Dictionary = live[uid]
	live.erase(uid)
	var obj = entry.node
	obj.taken = true
	obj.hide()
	obj.queue_free()
	var mine := peer==multiplayer.get_unique_id()
	if peer==0 or (not mine and not multiplayer.is_server()):
		return
	if entry.kind=="death":
		account(peer).recover_loot(obj.contents)
	elif entry.kind!="heart":
		account(peer).change(entry.kind,entry.index,1)
	if not mine:
		return
	var at: Vector2 = game.player.position
	if entry.kind=="heart":
		if game.player.hp>0:
			game.on_healed(at,game.player.heal(25))
		return
	var text := "Eşyalar geri alındı"
	if entry.kind!="death":
		text = game.hud.inventory_view.describe(entry.kind,entry.index,1).title
	game.sound.play("chest" if entry.kind=="death" else "trade")
	game.burst(at,Color("ffcb66"),15)
	game.popup(at,text,Color("ffdc83"))
