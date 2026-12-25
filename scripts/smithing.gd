extends RefCounted

const Inventory = preload("res://scripts/inventory.gd")
const Codec = preload("res://scripts/save_codec.gd")
# Costs always follow the four gem IDs in SaveCodec, then unspent hunts.
# Each recipe references a permanent catalog ID. New outputs need no UI code.
const RECIPES = [
	{"kind":"bag","id":"health","cost":[1,0,0,0,2]},
	{"kind":"owned","id":"steel_head","cost":[0,1,0,0,6]},
	{"kind":"owned","id":"steel_body","cost":[1,1,0,0,8]},
	{"kind":"owned","id":"steel_legs","cost":[0,1,1,0,7]},
	{"kind":"owned","id":"steel_feet","cost":[0,0,1,0,6]},
	{"kind":"owned","id":"gold_head","cost":[1,1,0,1,14]},
	{"kind":"owned","id":"gold_body","cost":[2,0,1,1,18]},
	{"kind":"owned","id":"gold_legs","cost":[1,1,1,0,15]},
	{"kind":"owned","id":"gold_feet","cost":[0,1,2,0,14]},
	{"kind":"owned","id":"ring_bloodstone","cost":[2,0,1,0,12]},
	{"kind":"owned","id":"ring_ancient_guard","cost":[0,1,2,1,20]}
]
const COSTS = [[1,0,0,0,5],[1,1,1,0,12],[2,1,1,2,24]]

static func quote(q,craft: bool,index: int,slot: int) -> Dictionary:
	var inv = q.inventory
	if craft:
		if index<0 or index>=RECIPES.size() or slot!=-1:
			return {}
		var row: Dictionary = RECIPES[index]
		var id: int = Codec.IDS[row.kind].find(row.id)
		if not inv.can_receive(row.kind,id):
			return {}
		return {"kind":row.kind,"id":id,"cost":row.cost}
	if not inv.can_discard("owned",index,slot):
		return {}
	var rank := Inventory.level(index)
	if rank>=Inventory.MAX_LEVEL:
		return {}
	return {"kind":"owned","id":Inventory.stack(Inventory.base(index),rank+1),"cost":COSTS[rank]}

static func funds(q) -> Array:
	return q.gems+[q.available_hunts()]

static func affordable(q,offer: Dictionary) -> bool:
	if offer.is_empty():
		return false
	var wallet := funds(q)
	for i in wallet.size():
		if wallet[i]<offer.cost[i]:
			return false
	return true

# Recompute all pricing and the actual source slot before mutating either ledger.
static func execute(q,craft: bool,index: int,slot: int) -> bool:
	var offer := quote(q,craft,index,slot)
	if not affordable(q,offer):
		return false
	for i in 4:
		q.gems[i] -= offer.cost[i]
	q.spent += offer.cost[4]
	var inv = q.inventory
	if not craft:
		inv.debit("owned",index,slot)
	inv.change(offer.kind,offer.id,1)
	if slot>=0:
		q.worn[slot] = offer.id
	return true
