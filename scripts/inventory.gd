extends RefCounted

signal restored

# Each local world owns one inventory. Only JSON primitives belong here.
# Armor IDs stay in owned while equipped. They never appear twice in the bag.
# Keep the original five IDs stable. Both hands accept the same ring type.
const Rings = preload("res://scripts/ring_catalog.gd")
const RING = 4
const SHIELD = 5
const CHARM = 6
const BASE_PART = [0,1,2,3,3, RING,RING, 1,2, 0,1,3, SHIELD,SHIELD,SHIELD,SHIELD, CHARM,CHARM,CHARM,CHARM, RING,RING,RING,RING,RING,RING, 0,2,3]
const BASE_MAT = [0,1,2,3,0, 2,3, 0,0, 2,2,2, 0,1,2,3, 0,1,2,3]+Rings.TIERS+[1,1,1]
# A stack key is local to the current catalog. Only the permanent item name
# and upgrade level are persisted, so adding base items never shifts a save.
const MAX_LEVEL = 3
const PART = BASE_PART+BASE_PART+BASE_PART+BASE_PART
const MAT = BASE_MAT+BASE_MAT+BASE_MAT+BASE_MAT
const SLOTS = ["Kafa","Gövde","Bacak","Ayak","Sol yüzük","Sağ yüzük"]
# One source of truth for both the combat calculations and item descriptions.
const BONUSES = [
	{"defense":[1,2,3,4]},
	{"health":[5,9,13,17]},
	{"defense":[1,1,2,2],"speed":[1,2,3,4]},
	{"speed":[2,4,6,8]},
	{},
	{"defense":[1,2,3,4],"health":[2,4,6,8]},
	{"damage":[1,2,3,4],"drain":[0.25,0.50,0.75,1.0]}
]
const RINGS = {5:{"health":2,"damage":2},6:{"speed":4,"drain":0.5}}
const EXTRA = {11:14,12:15,20:12,21:13,30:16,31:17,40:18,41:19}
const LABELS = {"defense":"savunma","health":"azami can","speed":"hız","damage":"hasar","drain":"can çalma",
	"flat":"hasar","move_pct":"hız","attack_pct":"saldırı hızı","cdr":"bekleme azaltma"}
var inventory_data := {
	"version": 1,
	"bag": [0,0,0,0],
	"owned": [],
	"worn": [-1,-1,-1,-1,-1,-1],
	"books": [false,false,false,false,false,false,false,false],
	"gems": [0,0,0,0]
}

func _init():
	inventory_data.owned.resize(PART.size())
	inventory_data.owned.fill(0)

static func base(id: int) -> int:
	return id%BASE_PART.size()

static func level(id: int) -> int:
	return floori(float(id)/BASE_PART.size())

static func stack(index: int,upgrade_level: int) -> int:
	if index<0 or index>=BASE_PART.size() or upgrade_level<0 or upgrade_level>MAX_LEVEL:
		return -1
	return index+BASE_PART.size()*upgrade_level

static func catalog_ring(id: int) -> bool:
	return id>=0 and base(id)>=Rings.FIRST and base(id)<Rings.FIRST+Rings.IDS.size()

func passives() -> int:
	var bits := 0
	for id in inventory_data.worn:
		if catalog_ring(id):
			bits |= int(Rings.item(base(id)).get("passive",0))
	return bits

static func extra_reward(npc: int,tier: int) -> int:
	return EXTRA.get(npc*10+tier,-1)

static func bonus(id: int,key: String) -> float:
	if id<0 or id>=PART.size():
		return 0.0
	var value := base_bonus(base(id),key)
	if value<=0.0 or level(id)==0:
		return value
	var step := maxf(1.0,value*0.20)
	if key in ["health","defense","speed"]:
		step = ceilf(step)
	return snappedf(value+step*level(id),0.01)

static func base_bonus(id: int,key: String) -> float:
	if catalog_ring(id):
		return Rings.item(id).stats.get(key,0.0)
	if PART[id]==RING:
		return RINGS[id].get(key,0.0)
	var stats: Dictionary = BONUSES[PART[id]]
	return stats[key][MAT[id]] if stats.has(key) else 0.0

func total(key: String) -> float:
	var sum := 0.0
	for id in inventory_data.worn:
		sum += bonus(id,key)
	return sum

static func description(id: int) -> String:
	var parts := PackedStringArray()
	for key in LABELS:
		var value := bonus(id,key)
		if value>0:
			var prefix := "+%" if key in ["damage","move_pct","attack_pct","cdr"] else "+"
			parts.append(prefix+String.num(value,2).trim_suffix(".0").replace(".",",")+" "+LABELS[key])
	return "  •  ".join(parts)

static func fits(id: int,slot: int) -> bool:
	if id<0 or id>=PART.size() or slot<0 or slot>=SLOTS.size():
		return false
	if PART[id] in [SHIELD,CHARM]:
		return slot==4
	return PART[id]==(RING if slot>=RING else slot)

func preferred_slot(id: int) -> int:
	if not valid("owned",id):
		return -1
	if PART[id] in [SHIELD,CHARM]:
		return 4
	if PART[id]==RING and inventory_data.worn[4]!=-1 and (inventory_data.worn[5]==-1 or inventory_data.worn[4]==id):
		return 5
	return PART[id]

# Only exchange compatible equipment between hands. A displaced shield
# or talisman stays owned and returns to the bag. -1 unequips an item.
func place(id: int,destination: int,source: int=-2) -> bool:
	if not valid("owned",id) or not inventory_data.owned[id]:
		return false
	var worn: Array = inventory_data.worn
	if source==-2:
		source = -1 if destination>=0 and can_give("owned",id) else worn.find(id)
	if not can_discard("owned",id,source):
		return false
	if destination==source or (destination!=-1 and not fits(id,destination)):
		return false
	if source>=0:
		var previous: int = worn[destination] if destination>=0 else -1
		worn[source] = previous if fits(previous,source) else -1
	if destination>=0:
		worn[destination] = id
	return true

func can_discard(kind: String,id: int,slot: int) -> bool:
	if slot==-1:
		return can_give(kind,id)
	return kind=="owned" and fits(id,slot) and inventory_data.owned[id] and inventory_data.worn[slot]==id

func debit(kind: String,id: int,slot: int):
	if slot>=0:
		inventory_data.worn[slot] = -1
	change(kind,id,-1)

func entries() -> Array:
	var result := []
	for kind in ["bag","owned","books","gems"]:
		var group: Array = inventory_data[kind]
		for id in group.size():
			var count := int(group[id])
			if kind=="owned":
				count -= inventory_data.worn.count(id)
			if count>0:
				result.append({"kind":kind,"id":id,"count":count})
	return result

func valid(kind: String,id: int) -> bool:
	return kind in ["bag","gems","books","owned"] and id>=0 and id<inventory_data[kind].size()

func can_give(kind: String,id: int) -> bool:
	return valid(kind,id) and int(inventory_data[kind][id])>(inventory_data.worn.count(id) if kind=="owned" else 0)

func can_receive(kind: String,id: int) -> bool:
	return valid(kind,id) and (kind!="books" or not inventory_data.books[id])

func change(kind: String,id: int,delta: int):
	var group: Array = inventory_data[kind]
	if kind=="books":
		group[id] = delta>0
	else:
		group[id] = maxi(0,int(group[id])+delta)

# Equipment is never considered, including spare, unequipped armor.
func get_droppable_loot() -> Array:
	var result := []
	for key in ["bag","gems"]:
		var group: Array = inventory_data[key]
		for id in group.size():
			var amount := int(group[id]) >> 1
			if amount>0:
				result.append({"kind":key,"id":id,"count":amount})
	var books := []
	for id in inventory_data.books.size():
		if inventory_data.books[id]:
			books.append(id)
	books.shuffle()
	for i in range(books.size() >> 1):
		result.append({"kind":"books","id":books[i],"count":1})
	return result

func apply_loot(items: Array,sign_value: int):
	for item in items:
		change(item.kind,item.id,sign_value*item.count)

func clear_droppable_loot() -> Array:
	var loot := get_droppable_loot()
	apply_loot(loot,-1)
	return loot

func recover_loot(loot: Array):
	apply_loot(loot,1)
	loot.clear()

func snapshot() -> Dictionary:
	return inventory_data.duplicate(true)

# JSON decodes numbers as floats. Validate everything before replacing live data.
func restore(data: Dictionary) -> bool:
	if data.get("version")!=1:
		return false
	var next := {"version":1}
	for key in ["bag","books","gems","owned","worn"]:
		if not data.get(key) is Array:
			return false
		if data[key].size()!=inventory_data[key].size() and not (key=="owned" and data[key].size() in [5,12,20,26]):
			return false
		next[key] = []
		for value in data[key]:
			if key=="owned" and typeof(value)==TYPE_BOOL:
				next.owned.append(int(value))
			elif key=="books":
				if typeof(value)!=TYPE_BOOL:
					return false
				next[key].append(value)
			else:
				if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(value) or value!=floor(value):
					return false
				if value<(-1 if key=="worn" else 0) or value>2147483647:
					return false
				next[key].append(int(value))
	while next.owned.size()<PART.size():
		next.owned.append(0)
	for slot in next.worn.size():
		var id: int = next.worn[slot]
		if id!=-1 and (not fits(id,slot) or not next.owned[id] or next.worn.count(id)>int(next.owned[id])):
			return false
	inventory_data = next
	restored.emit()
	return true
