extends RefCounted
const Art = preload("res://scripts/art.gd")
const ITEMS = ["Can İksiri","Güç İksiri","Hız İksiri","XP Kristali"]
const INFO = ["+40 can","+%30 hasar • 10 sn","+%30 hız • 10 sn","+65 XP"]
const POOLS = [["edge","dash","fire"],["staff","wave","haste"],["twin","shaft","draw","bolt","gears"],["reach","drain","veil"]]
const CARDS = {
	"edge":["Keskin çelik","Kılıç hasarı","+0,5 hasar"],
	"dash":["Hamle","Q mesafesi +2 px","+0,5 hasar"],
	"fire":["Kor yürek","E süresi +0,1 sn","+0,5 hasar"],
	"vigor":["Dayanıklılık","Azami can +4","4 can yenile"],
	"stride":["Hafif adım","Yürüme hızı","+3 px/sn"],
	"staff":["Odak","Asa hasarı +0,8","Çap +0,4 px"],
	"wave":["Yankı","E yarıçapı +2 px","+0,8 hasar"],
	"haste":["Akış","Asa ve E","Bekleme −%2"],
	"twin":["Çifte atış","İki ok • her biri","%52 hasar"],
	"shaft":["Delici uç","Ok hasarı","+0,5 hasar"],
	"draw":["Seri atış","Atış ve Q germe","+%2 hız"],
	"bolt":["Sivri diş","E taret oku","+0,5 hasar"],
	"gears":["Çarklar","E taret atışı","+%3 hız"],
	"reach":["Uzun tırpan","Menzil +1 px","+0,6 hasar"],
	"drain":["Ruh bağı","Her isabette","+0,5 can çal"],
	"veil":["Gece yürüyüşü","Q süresi +0,1 sn","Hız +%1"]
}
var level := 1
var xp := 0
var needed := 100
var pending := 0
var options := []
var ranks := {}
const Inventory = preload("res://scripts/inventory.gd")
var inventory: Inventory
var bag: Array:
	get: return inventory.inventory_data.bag
	set(value): inventory.inventory_data.bag = value
var strength := 0.0
var haste := 0.0

func _init(items: Inventory=Inventory.new()):
	inventory = items

func rank(key: String) -> int:
	return ranks.get(key,0)

func tick(delta: float):
	strength = maxf(0,strength-delta)
	haste = maxf(0,haste-delta)

func gain(n: int):
	xp += n
	while xp>=needed:
		xp -= needed
		level += 1
		pending += 1
		needed += 35

func offer(role: int):
	options = POOLS[role]+["stride","vigor"]
	if rank("twin")>0:
		options.erase("twin")
	options.shuffle()
	if options.size()>3:
		options.resize(3)

func upgrade(index: int,hero):
	if pending<=0 or index>=options.size() or index<0:
		return
	var key: String = options[index]
	ranks[key] = rank(key)+1
	if key=="vigor":
		hero.max_health += 4
		hero.heal(4)
	if key=="reach" and not hero.swing and not hero.casting:
		hero.equip()
	pending -= 1
	options.clear()

func icon(i: int) -> Texture2D:
	if i==3:
		return Art.icon(["....g....","...gWg...","..gWWgT..",".gWWggTT.","gWgggTTTt",".gTggTTt.","..gTgTt..","...gTt...","....t...."],"xp_gem")
	var rows := ["..#BBB#..","..#AAA#..","...#w#...","..#w.W#..",".#wxxxA.#",".#wxxxd#.",".#xxxxd#.",".#dxxxd#.","..#####.."]
	for j in rows.size():
		rows[j] = rows[j].replace("x",["r","o","T"][i])
	return Art.icon(rows,"potion"+str(i))
