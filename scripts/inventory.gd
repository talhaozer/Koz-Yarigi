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

# Quest books and worn gear stay with the hero. Neither helper runs on death yet.
func get_droppable_loot() -> Array:
	return entries().filter(func(item): return item.kind!="books")

func clear_droppable_loot() -> Array:
	var loot := get_droppable_loot()
	for item in loot:
		if item.kind=="owned":
			inventory_data.owned[item.id] = false
		else:
			inventory_data[item.kind][item.id] = 0
	return loot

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
