extends RefCounted

signal restored

# Each local world owns one inventory. Only JSON primitives belong here.
# Armor IDs stay in owned while equipped. They never appear twice in the bag.
# Keep the original five IDs stable. Both hands accept the same ring type.
const RING = 4
const PART = [0,1,2,3,3, RING,RING, 1,2, 0,1,3]
const MAT = [0,1,2,3,0, 2,3, 0,0, 2,2,2]
const SLOTS = ["Kafa","Gövde","Bacak","Ayak","Sol yüzük","Sağ yüzük"]
var inventory_data := {
	"version": 1,
	"bag": [0,0,0,0],
	"owned": [false,false,false,false,false,false,false,false,false,false,false,false],
	"worn": [-1,-1,-1,-1,-1,-1],
	"books": [false,false,false,false,false,false,false,false],
	"gems": [0,0,0,0]
}

static func fits(id: int,slot: int) -> bool:
	if id<0 or id>=PART.size() or slot<0 or slot>=SLOTS.size():
		return false
	return PART[id]==(RING if slot>=RING else slot)

func preferred_slot(id: int) -> int:
	if not valid("owned",id):
		return -1
	if PART[id]==RING and inventory_data.worn[4]!=-1 and inventory_data.worn[5]==-1:
		return 5
	return PART[id]

# Destination -1 returns the item to the bag. A move between hands
# exchanges their contents. All other replacements go back to the bag.
func place(id: int,destination: int) -> bool:
	if not valid("owned",id) or not inventory_data.owned[id]:
		return false
	var worn: Array = inventory_data.worn
	var source := worn.find(id)
	if destination==source or (destination!=-1 and not fits(id,destination)):
		return false
	if source>=0:
		worn[source] = -1 if destination==-1 else worn[destination]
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
			if count>0 and not (kind=="owned" and inventory_data.worn.has(id)):
				result.append({"kind":kind,"id":id,"count":count})
	return result

func valid(kind: String,id: int) -> bool:
	return kind in ["bag","gems","books","owned"] and id>=0 and id<inventory_data[kind].size()

func can_give(kind: String,id: int) -> bool:
	return valid(kind,id) and int(inventory_data[kind][id])>0 and (kind!="owned" or not inventory_data.worn.has(id))

func can_receive(kind: String,id: int) -> bool:
	return valid(kind,id) and (kind not in ["books","owned"] or not inventory_data[kind][id])

func change(kind: String,id: int,delta: int):
	var group: Array = inventory_data[kind]
	if kind in ["books","owned"]:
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
		if data[key].size()!=inventory_data[key].size() and not (key=="owned" and data[key].size()==5):
			return false
		next[key] = []
		for value in data[key]:
			if key in ["owned","books"]:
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
		next.owned.append(false)
	for slot in next.worn.size():
		var id: int = next.worn[slot]
		if id!=-1 and (not fits(id,slot) or not next.owned[id] or next.worn.count(id)!=1):
			return false
	inventory_data = next
	restored.emit()
	return true
