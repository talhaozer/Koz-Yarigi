extends RefCounted

signal restored

# Each local world owns one inventory. Only JSON primitives belong here.
# Armor IDs stay in owned while equipped. They never appear twice in the bag.
const PART = [0,1,2,3,3]
const MAT = [0,1,2,3,0]
const SLOTS = ["Kafa","Gövde","Bacak","Ayak","Sol yüzük","Sağ yüzük"]
var inventory_data := {
	"version": 1,
	"bag": [0,0,0,0],
	"owned": [false,false,false,false,false],
	"worn": [-1,-1,-1,-1,-1,-1],
	"books": [false,false,false,false,false,false,false,false],
	"gems": [0,0,0,0]
}

func conflict(id: int, worn: Array) -> bool:
	for old in worn:
		if old>=0 and PART[old]!=PART[id] and MAT[old]==MAT[id]:
			return true
	return false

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
		if not data.get(key) is Array or data[key].size()!=inventory_data[key].size():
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
	for slot in next.worn.size():
		var id: int = next.worn[slot]
		if id!=-1 and (id>=PART.size() or PART[id]!=slot or not next.owned[id]):
			return false
	for id in next.worn:
		if id>=0 and conflict(id,next.worn):
			return false
	inventory_data = next
	restored.emit()
	return true
