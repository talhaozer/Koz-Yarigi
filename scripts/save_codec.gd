extends RefCounted

# The order here maps the old runtime indices to permanent, language-independent IDs.
const IDS = {
	"bag":["health","power","haste","xp_crystal"],
	"books":["flame","shadow","wisdom","nature","storm","armor","death","tide"],
	"gems":["ruby","sapphire","emerald","dark_diamond"],
	"owned":["iron_head","steel_body","gold_legs","diamond_feet","iron_feet",
		"ember_ring","wind_ring","iron_body","iron_legs","gold_head","gold_body","gold_feet"]
}
const SLOTS = ["head","body","legs","feet","left_ring","right_ring"]
const ROLES = ["warrior","mage","archer","reaper"]
const TIMERS = ["dash_cd","flame_cd","orb_cd","shadow_cd","charge_cd","turret_cd","spin_cd"]
const Inventory = preload("res://scripts/inventory.gd")

static func dict(value) -> Dictionary:
	return value if value is Dictionary else {}

static func list(value) -> Array:
	return value if value is Array else []

static func number(value,fallback: float=0.0) -> float:
	return float(value) if (value is int or value is float) and is_finite(value) else fallback

static func amount(value,limit: int=2147483647) -> int:
	return int(clampf(number(value),0,limit))

static func role(row: Dictionary) -> int:
	return maxi(0,ROLES.find(row.get("character","")))

static func point(v: Vector2) -> Dictionary:
	return {"x":v.x,"y":v.y}

static func position(row: Dictionary,fallback: Vector2) -> Vector2:
	var loc := dict(row.get("position"))
	return Vector2(number(loc.get("x"),fallback.x),number(loc.get("y"),fallback.y))

static func inventory(inv) -> Dictionary:
	var data: Dictionary = inv.inventory_data
	var out := {"equipment":{}}
	for kind in IDS:
		out[kind] = {}
		for i in IDS[kind].size():
			var count := int(data[kind][i])
			if count>0:
				out[kind][IDS[kind][i]] = count
	for i in SLOTS.size():
		var id: int = data.worn[i]
		out.equipment[SLOTS[i]] = IDS.owned[id] if id>=0 else ""
	return out

static func read_inventory(inv,row: Dictionary):
	var next := Inventory.new()
	for kind in IDS:
		var group := dict(row.get(kind))
		for i in IDS[kind].size():
			var count := amount(group.get(IDS[kind][i]))
			if count>0:
				next.change(kind,i,count)
	var equipment := dict(row.get("equipment"))
	for i in SLOTS.size():
		var id := IDS.owned.find(equipment.get(SLOTS[i],""))
		if not next.inventory_data.worn.has(id):
			next.place(id,i)
	inv.restore(next.snapshot())

static func layouts(view) -> Array:
	var result := []
	for order in view.layouts:
		var cells := {}
		for i in order.size():
			var key: String = order[i]
			for kind in IDS:
				if key.begins_with(kind):
					cells[kind+"/"+IDS[kind][int(key.trim_prefix(kind))]] = i
		result.append(cells)
	return result

static func read_layouts(view,rows: Array):
	for tab in mini(3,rows.size()):
		var order: Array = view.layouts[tab]
		order.clear()
		var cells := dict(rows[tab])
		for kind in IDS:
			for i in IDS[kind].size():
				var at := int(number(cells.get(kind+"/"+IDS[kind][i]),-1))
				if at<0 or at>4095:
					continue
				while order.size()<=at:
					order.append("")
				order[at] = kind+str(i)

static func personal(q) -> Dictionary:
	return {"stage":q.stage.duplicate(),"active":q.active.duplicate(),"pinned":q.pinned,
		"spent":q.spent,"sacrificed":q.sacrificed,"finished":q.finished}

static func read_personal(q,row: Dictionary):
	var stages := list(row.get("stage"))
	var active := list(row.get("active"))
	for i in range(1,5):
		q.stage[i] = amount(stages[i],3) if i<stages.size() else 0
		q.active[i] = i<active.size() and active[i]==true and q.stage[i]<3
	q.pinned = amount(row.get("pinned"),4)
	q.spent = amount(row.get("spent"))
	q.sacrificed = row.get("sacrificed",q.stage[4]>=2)==true
	q.finished = row.get("finished",q.stage[1]==3)==true

static func plan(raw) -> Array:
	var groups := list(raw)
	if groups.size()!=5:
		return []
	var result := [[]]
	var bounds := {"gem":4,"book":8,"potion":4,"guard":1,"camps":1,"kills":1,"dragon":1,"cost":1}
	for i in range(1,5):
		var tiers := list(groups[i])
		if tiers.size()!=3:
			return []
		var chain := []
		for tier in tiers:
			var reqs := []
			for req in list(tier):
				if not req is Array or req.size()!=3 or not bounds.has(req[0]):
					return []
				reqs.append([req[0],amount(req[1],bounds[req[0]]-1),maxi(1,amount(req[2]))])
			if reqs.is_empty():
				return []
			chain.append(reqs)
		result.append(chain)
	return result

static func fog(game) -> String:
	if not game.crypt:
		return ""
	# Pack one bit per map cell. Colours come from the current map on load.
	var image: Image = game.crypt.revealed
	var bytes := PackedByteArray()
	bytes.resize(660)
	for y in 66:
		for x in 80:
			if image.get_pixel(x,y).a>0:
				bytes[y*10+(x>>3)] |= 1<<(x&7)
	return Marshalls.raw_to_base64(bytes)

static func reveal(game,value):
	if not value is String or value.length()!=880:
		return
	var bytes := Marshalls.base64_to_raw(value)
	if bytes.size()!=660:
		return
	game.load_crypt()
	var zone = game.crypt
	for y in 66:
		for x in 80:
			if bytes[y*10+(x>>3)] & (1<<(x&7)):
				zone.revealed.set_pixel(x,y,zone.floor_map.get_pixel(x,y))
	zone.fog.update(zone.revealed)

static func player(game) -> Dictionary:
	var p = game.player
	var s = game.stats
	var down: bool = game.reviving or p.hp<=0
	var victory: bool = game.in_arena and (not is_instance_valid(game.boss) or game.boss.health<=0)
	var row := {"character":ROLES[p.role],"level":s.level,"xp":s.xp,"needed":s.needed,
		"pending":s.pending,"options":s.options.duplicate(),"ranks":s.ranks.duplicate(),
		"hp":p.max_health if down else p.hp,"max_health":p.max_health,"energy":p.energy,
		"strength":s.strength,"haste":s.haste,"cooldowns":{},"quests":personal(game.quests),
		"inventory_data":inventory(game.inventory),"layouts":layouts(game.hud.inventory_view),
		"current_zone":"jungle" if down or victory else game.current_zone,
		"position":point(game.BASE if down else (game.RECOVERY if victory else p.position))}
	for key in TIMERS:
		row.cooldowns[key] = p.get(key)
	return row

static func read_player(game,row: Dictionary):
	if row.is_empty():
		return
	var s = game.stats
	var p = game.player
	s.level = maxi(1,amount(row.get("level",1),100000))
	s.needed = maxi(1,amount(row.get("needed",100+35*(s.level-1))))
	s.xp = amount(row.get("xp"),s.needed-1)
	s.pending = amount(row.get("pending"),s.level-1)
	var ranks := dict(row.get("ranks"))
	for key in s.CARDS:
		if ranks.has(key):
			s.ranks[key] = amount(ranks[key],100000)
	for key in list(row.get("options")):
		if s.options.size()<3 and s.CARDS.has(key):
			s.options.append(key)
	s.strength = clampf(number(row.get("strength")),0,10)
	s.haste = clampf(number(row.get("haste")),0,10)
	read_personal(game.quests,dict(row.get("quests")))
	read_inventory(game.inventory,dict(row.get("inventory_data")))
	read_layouts(game.hud.inventory_view,list(row.get("layouts")))
	p.max_health = maxi(1,amount(row.get("max_health",game.quests.maximum(p)),1000000))
	p.hp = clampf(number(row.get("hp"),p.max_health),0.001,p.max_health)
	p.energy = clampf(number(row.get("energy")),0,100)
	var timers := dict(row.get("cooldowns"))
	for key in TIMERS:
		p.set(key,clampf(number(timers.get(key)),0,60))
	p.equip()

static func owner_name(peer: int) -> String:
	return "" if peer==0 else ("host" if peer==1 else "client")

static func peer_id(game,key) -> int:
	if key=="client":
		if not game.coop.active:
			return -1
		return game.coop.other_id if game.multiplayer.is_server() else game.multiplayer.get_unique_id()
	return 1 if key=="host" else 0

static func world(game,live_join: bool=false) -> Dictionary:
	var q = game.quests
	var data := {"kills":game.kills,"clears":q.clears,"dragons":q.dragons,"slain":q.slain,
		"contracts":q.contracts.duplicate(true),"book_order":q.book_order.duplicate(),
		"opened_chests":[],"death_bags":[],"drops":[],"camps":{},"fog":{},"orbs":[]}
	data.loot_order = []
	for id in game.loot:
		data.loot_order.append(IDS.bag[id])
	for chest in game.chests+game.crypt_chests:
		if chest.opened:
			data.opened_chests.append(chest.chest_id)
	for entry in game.drops.live.values():
		var obj = entry.node
		if obj.taken or (entry.kind=="heart" and not live_join):
			continue
		var item := {"position":point(obj.position),"region":obj.region,"owner":owner_name(obj.owner_peer)}
		if live_join:
			item.loot_id = obj.loot_id
		if entry.kind=="death":
			item.contents = {}
			for stack in obj.contents:
				if not item.contents.has(stack.kind):
					item.contents[stack.kind] = {}
				item.contents[stack.kind][IDS[stack.kind][stack.id]] = stack.count
			data.death_bags.append(item)
		else:
			item.kind = entry.kind
			item.id = IDS[entry.kind][entry.index] if entry.kind!="heart" else "heart"
			item.giver = owner_name(entry.giver)
			data.drops.append(item)
	for area in 3:
		var root = game.effects_for(area)
		if not root:
			continue
		for item in root.get_children():
			if item.get_script()==game.RelicDrop and not item.taken:
				var kind := "books" if item.id<8 else "gems"
				data.drops.append({"position":point(item.position),"region":area,"kind":kind,"id":IDS[kind][item.id%8]})
			elif item.has_method("collect_orb") and not item.collected:
				data.orbs.append({"position":point(item.position),"region":area,"value":item.value,
					"owner":owner_name(item.owner_peer),"shared":item.shared_victory})
				if live_join:
					data.orbs.back().net_id = item.net_id
	for camp in game.coop.families.values():
		var health := {}
		for enemy in camp.fighters:
			health[str(enemy.net_id%10)] = enemy.health/enemy.max_health
		data.camps[str(camp.family)] = {"health":health,"cooldown":camp.cooldown}
		if live_join:
			data.camps[str(camp.family)].generation = camp.generation
	if is_instance_valid(game.boss) and game.boss.health>0:
		data.dragon = {"health":game.boss.health/game.boss.max_health,"position":point(game.boss.position)}
	return data

static func restore_drops(game,data: Dictionary):
	var drops = game.drops
	for category in ["death_bags","drops","orbs"]:
		for element in list(data.get(category)):
			var item := dict(element)
			var area := amount(item.get("region"),2)
			var at := position(item,game.BASE)
			if area==2 and (not game.dungeon or not is_instance_valid(game.boss)):
				area = 0
				at = game.RECOVERY
			var owner := peer_id(game,item.get("owner",""))
			if category=="orbs":
				var orb = game.Orb.instantiate()
				orb.region = area
				orb.game = game
				orb.value = amount(item.get("value"))
				orb.shared_victory = item.get("shared")==true
				orb.position = at
				orb.owner_peer = owner
				orb.visible = owner==0 or owner==game.multiplayer.get_unique_id()
				if game.coop.active:
					orb.net_id = amount(item.get("net_id",game.coop.next_orb))
					game.coop.next_orb = maxi(game.coop.next_orb,orb.net_id+1)
					game.coop.orbs[orb.net_id] = orb
					orb.process_mode = Node.PROCESS_MODE_PAUSABLE
				game.effects_for(area).add_child(orb)
				continue
			var kind: String = "death"
			var id := -1
			var contents := []
			if category=="death_bags":
				var stash := Inventory.new()
				read_inventory(stash,dict(item.get("contents")))
				contents = stash.entries()
				if contents.is_empty() or owner==0:
					continue
			elif item.get("kind")=="heart" and item.has("loot_id"):
				kind = "heart"
				id = 0
			else:
				if not IDS.has(item.get("kind")):
					continue
				kind = item.kind
				id = IDS[kind].find(item.get("id"))
				if id<0:
					continue
			drops.place_saved(kind,id,at,area,owner,peer_id(game,item.get("giver")),contents,amount(item.get("loot_id")))

static func restore_world(game,data: Dictionary):
	var q = game.quests
	game.kills = amount(data.get("kills"))
	game.loot.clear()
	for key in list(data.get("loot_order")):
		var index := IDS.bag.find(key)
		if index>=0 and index not in game.loot:
			game.loot.append(index)
	q.clears = amount(data.get("clears"))
	q.dragons = amount(data.get("dragons"))
	q.slain = data.get("slain")==true
	var contracts := plan(data.get("contracts"))
	if not contracts.is_empty():
		q.contracts = contracts
	var order := []
	for key in list(data.get("book_order")):
		var index := amount(key,7)
		if index not in order:
			order.append(index)
	if order.size()==8:
		q.book_order = order
		for i in game.chests.size():
			game.chests[i].book = order[i]
	var camps := dict(data.get("camps"))
	if camps.has("11"):
		game.load_crypt()
	for key in list(data.get("opened_chests")):
		var index := amount(key)
		if index>=100:
			game.load_crypt()
		var chest = game.drops.chest_at(index)
		if chest:
			chest.opened = true
			chest.lid.position.y = -12
			chest.lid.scale.y = 0.6
			chest.glow.hide()
	for camp in game.coop.families.values():
		var row := dict(camps.get(str(camp.family)))
		if not row.has("health") and not (camp.kind==4 and q.slain):
			continue
		var health := dict(row.get("health"))
		camp.generation = maxi(1,amount(row.get("generation",1)))
		for foe in camp.fighters.duplicate():
			var ratio := number(health.get(str(foe.net_id%10)))
			if ratio<=0:
				game.coop.foes.erase(foe.net_id)
				camp.fighters.erase(foe)
				foe.queue_free()
			else:
				foe.health = foe.max_health*minf(ratio,1.0)
				if camp.generation>1:
					game.coop.foes.erase(foe.net_id)
					foe.net_id = camp.generation*1000+foe.net_id%1000
					game.coop.foes[foe.net_id] = foe
		if camp.fighters.is_empty() and not camp.dark and camp.kind!=4:
			camp.cooldown = clampf(number(row.get("cooldown")),0.01,camp.RESPAWN)
	var boss := dict(data.get("dragon"))
	if not boss.is_empty():
		game.load_arena()
		game.boss.position = position(boss,game.boss.position)
		game.boss.goal = game.boss.position
		game.boss.health = game.boss.max_health*clampf(number(boss.get("health"),1),0.0001,1)
		game.boss.update_health()
	for category in ["death_bags","drops","orbs"]:
		for item in list(data.get(category)):
			if dict(item).get("region")==1:
				game.load_crypt()
				break
	restore_drops(game,data)
