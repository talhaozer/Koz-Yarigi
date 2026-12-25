extends RefCounted
const Art = preload("res://scripts/art.gd")
const NAMES = ["Mira • Tüccar","Eren • Bilge","Bora • Kılıç Ustası","Lale • Simyacı","Saye • Kâhin"]
const Relic = preload("res://scripts/relic_art.gd")
const BOOKS = Relic.BOOKS
const SHORT = ["Mira","Eren","Bora","Lale","Saye"]
const ROADS = ["Meydan","Meydan","Batı","Doğu","Güney"]
const GEM_CHANCE = 0.04
const TITLES = [
	["Kayıp sayfalar","Mühürlü raf","Ejderhanın mirası"],
	["Hudut nöbeti","Külün kalbi","Kızıl sancak"],
	["Şifalı öz","Cam şişeler","Simyacının sırrı"],
	["Eski yankılar","Ruhun bedeli","Gece yemini"]]
# Each pattern draws unique book IDs. Each final contract uses a different gem.
const POOLS = [
	[["book book","book potion","book camps"],["book book camps","book guard","book book potion"],["dragon gem book","dragon gem camps","dragon gem potion"]],
	[["camps book","kills book","camps potion"],["guard book","guard potion","guard book book"],["camps gem potion","kills book gem","guard gem camps"]],
	[["potion book","potion kills","potion camps"],["book book potion","book potion camps","book potion kills"],["book book gem potion","book gem potion","camps gem potion"]],
	[["book kills","book camps","book book"],["book book book cost","book book cost","camps book cost"],["book gem camps","kills gem potion","book book gem"]]]
const REWARDS = [["2 XP Kristali ve Köz Yüzüğü","Elmas ayakkabı","Üstün güç +%15"],["Demir başlık ve ayakkabı","2 Güç İksiri","Demir gövde, bacak ve +1 savunma"],["Çelik gövde","3 Can İksiri","Kalıcı +8 azami can"],["2 Hız İksiri ve Yel Yüzüğü","Altın bacaklık","Altın başlık, gövde, çizme ve +4 hız"]]
const COLORS = [Color("ffbd60"),Color("7df8ce"),Color("ff7862"),Color("d698ff"),Color("8acfff")]
const METAL = ["Demir","Çelik","Altın","Elmas"]
const Inventory = preload("res://scripts/inventory.gd")
const SLOTS = Inventory.SLOTS
var inventory: Inventory
const GEAR = [["Miğfer","Zırh","Baldır Zırhı","Çizme"],["Şapka","Cübbe","Şalvar","Bot"],["Başlık","Yelek","Dizlik","Çizme"],["Maske","Pelerin","Baldırlık","Çizme"]]
const PART = Inventory.PART
const MAT = Inventory.MAT
const TRADES = [[0,1,1],[1,1,2],[3,2,0]]
var stage := [0,0,0,0,0]
var active := [false,false,false,false,false]
var pinned := 0
var contracts := [[]]
var gems: Array:
	get: return inventory.inventory_data.gems
	set(value): inventory.inventory_data.gems = value
var book_order := [0,1,2,3,4,5,6,7]
var clears := 0
var dragons := 0
var sacrificed := false
var rng := RandomNumberGenerator.new()
var finished := false
var slain := false
var books: Array:
	get: return inventory.inventory_data.books
	set(value): inventory.inventory_data.books = value
var owned: Array:
	get: return inventory.inventory_data.owned
	set(value): inventory.inventory_data.owned = value
var worn: Array:
	get: return inventory.inventory_data.worn
	set(value): inventory.inventory_data.worn = value
var kills := 0
var spent := 0
var note := ""

func available_hunts() -> int:
	return maxi(0,kills-spent)

func defense() -> int:
	return int(inventory.total("defense"))+int(stage[2]==3)

func speed() -> int:
	return 4*int(stage[4]==3)+int(inventory.total("speed"))

func title(id: int,role: int) -> String:
	var suffix := " +%d" % Inventory.level(id) if Inventory.level(id)>0 else ""
	return base_title(Inventory.base(id),role)+suffix

func base_title(id: int,role: int) -> String:
	if Inventory.catalog_ring(id):
		return Inventory.Rings.item(id).title
	if PART[id]==Inventory.RING:
		return "Köz Yüzüğü" if id==5 else "Yel Yüzüğü"
	var material: String = METAL[MAT[id]]
	if PART[id]==Inventory.SHIELD:
		return material+" Kalkan"
	if PART[id]==Inventory.CHARM:
		return material+" Tılsım"
	return material+" "+GEAR[role][PART[id]]

func reward_text(npc: int,tier: int) -> String:
	var extra := Inventory.extra_reward(npc,tier)
	var text: String = REWARDS[npc-1][tier]
	return text if extra<0 else text+" + "+title(extra,0)

func equip(id: int,game,destination: int=-2,source: int=-2) -> bool:
	if destination==-2:
		destination = inventory.preferred_slot(id) if inventory.can_give("owned",id) else -1
	if not inventory.place(id,destination,source):
		return false
	refresh_health(game.player)
	note = title(id,game.player.role)+(" çıkarıldı" if destination==-1 else " kuşanıldı")
	game.sound.play("equip")
	game.drops.record("equip",id,destination,source)
	return true

func icon(id: int) -> Texture2D:
	id = Inventory.base(id)
	if Inventory.catalog_ring(id):
		return Inventory.Rings.icon(id)
	if PART[id]==Inventory.RING:
		var ring := ["...###...","..#wrB#..",".#yrrry#.","#wy###yy#","#y#...#o#","#y#...#o#","#oy...yo#",".#oyyyo#.","..#####.."]
		if id==6:
			for i in ring.size():
				ring[i] = ring[i].replace("r","T").replace("B","t").replace("y","A").replace("o","a")
		return Art.icon(ring,"ring"+str(id))
	var rows: Array = [
		["..#####..",".#xxxxx#.","#xwxxxxX#","#xxxxxxX#","#X#####X#","#X#...#X#","##.....##"],
		["###...###","#xx###xx#","#wxxyxxX#","##xxxxx##",".#xxxxX#.",".#XXXXX#.",".#######."],
		[".#######.",".#xxwxx#.",".#xxXxx#.",".#xx#xx#.",".#xX#xX#.",".#XX#XX#.",".#######."],
		["..#####..","..#wxx#..","..#xxX#..","..#xxX##.","..#xxxXX#","..#XXXXX#","..#######"],
		[],
		["...###...","###wxX###","#wwxxxxX#","#xxxyxxX#","#xxywyxX#",".#xxyxX#.",".#xxxXX#.","..#xXX#..","...###..."],
		[".#.....#.",".#x...x#.","..#x.x#..","...#x#...","..#wxX#..",".#xxwxX#.","..#xxX#..","...#X#...","....#...."]][PART[id]]
	for i in rows.size():
		rows[i] = rows[i].replace("x",["a","A","y","T"][MAT[id]]).replace("X",["v","a","o","t"][MAT[id]])
	return Art.icon(rows,"armor"+str(id))

func act(id: int,index: int,game,mirror: bool=false):
	if index<0 or index>=dialogue(id,game)[1].size():
		return
	var bag: Array = inventory.inventory_data.bag
	if id==0:
		if index==3:
			if available_hunts()<6:
				note = "Yeterli av hakkın yok."
				return
			spent += 6
			bag[0] += 1
		else:
			var t: Array = TRADES[index]
			if bag[t[0]]<t[1]:
				note = "Çantanda yeterli eşya yok."
				return
			bag[t[0]] -= t[1]
			bag[t[2]] += 1
		note = "Takas tamamlandı."
		if not mirror:
			game.drops.record("trade",index)
			if index==3:
				SaveManager.autosave()
			game.sound.play("trade")
		return
	if not active[id]:
		active[id] = true
		pinned = id
		note = "Görev alındı. J ile takip ettiğin görevi değiştir."
		return
	if index==1:
		pinned = id
		note = "Bu görev artık ekranda."
		return
	if not ready(id,game):
		note = "Eksik hedefler var. Hiçbir eşya harcanmadı."
		return
	var tier: int = stage[id]
	for req in current(id):
		match req[0]:
			"gem": gems[req[1]] -= 1
			"potion": bag[req[1]] -= req[2]
			"cost": sacrificed = true
	var extra := Inventory.extra_reward(id,tier)
	if extra>=0:
		inventory.change("owned",extra,1)
	stage[id] += 1
	active[id] = false
	match id*10+tier:
		10:
			bag[3] += 2
			inventory.change("owned",5,1)
		11: inventory.change("owned",3,1)
		12: finished = true
		20:
			inventory.change("owned",0,1)
			inventory.change("owned",4,1)
		21: bag[1] += 2
		22:
			inventory.change("owned",7,1)
			inventory.change("owned",8,1)
		30: inventory.change("owned",1,1)
		31: bag[0] += 3
		40:
			bag[2] += 2
			inventory.change("owned",6,1)
		41: inventory.change("owned",2,1)
		42:
			for part in [9,10,11]:
				inventory.change("owned",part,1)
	if mirror:
		return
	game.drops.record("reward",id)
	SaveManager.autosave()
	var hero = game.player
	refresh_health(hero)
	if id==3 and tier==2:
		hero.heal(8)
	note = "Kazandın  •  "+reward_text(id,tier)
	if pinned==id:
		cycle()
	game.sound.play("quest")

func refresh_health(hero):
	hero.max_health = maximum(hero)
	hero.hp = minf(hero.hp,hero.max_health)

func maximum(hero) -> int:
	return 100+4*hero.rank("vigor")-10*int(sacrificed)+int(inventory.total("health"))+8*int(stage[3]==3)

func _init(items: Inventory=Inventory.new()):
	inventory = items
	rng.randomize()
	book_order.shuffle()
	var jewels := [0,1,2,3]
	jewels.shuffle()
	for i in 4:
		var chain := []
		for tier in 3:
			var reqs := []
			var order := book_order.duplicate()
			order.shuffle()
			var pattern: String = POOLS[i][tier].pick_random()
			for kind in pattern.split(" "):
				match kind:
					"book": reqs.append([kind,order.pop_back(),1])
					"gem": reqs.append([kind,jewels[i],1])
					"potion": reqs.append([kind,rng.randi_range(0,2),rng.randi_range(1,2)])
					"camps": reqs.append([kind,0,rng.randi_range(1,2)+tier*2])
					"kills": reqs.append([kind,0,rng.randi_range(3,6)+tier*5])
					"cost": reqs.append([kind,0,10])
					_: reqs.append([kind,0,1])
			chain.append(reqs)
		contracts.append(chain)

func missing_book() -> int:
	var missing := []
	for i in books.size():
		if not books[i]:
			missing.append(i)
	return -1 if missing.is_empty() else missing.pick_random()

func roll_gem() -> int:
	return rng.randi_range(8,11) if rng.randf()<GEM_CHANCE else -1

func current(id: int) -> Array:
	return contracts[id][stage[id]] if id>0 and stage[id]<3 else []

func cycle():
	for i in range(1,5):
		var next := (pinned+i-1)%4+1
		if active[next]:
			pinned = next
			return
	pinned = 0

func progress(req: Array,game) -> int:
	match req[0]:
		"book": return int(books[req[1]])
		"gem": return gems[req[1]]
		"potion": return inventory.inventory_data.bag[req[1]]
		"guard": return int(slain)
		"dragon": return dragons
		"cost": return 10 if game.player.max_health>10 and not sacrificed else 0
		"camps": return clears
		"kills": return game.shared_kills
	return 0

func label(req: Array,game) -> String:
	match req[0]:
		"book": return BOOKS[req[1]]
		"gem": return Relic.GEMS[req[1]]
		"potion": return game.stats.ITEMS[req[1]]
		"guard": return "Kül Muhafızı"
		"dragon": return "Ejderha"
		"cost": return "Azami can −10"
		"camps": return "Kamp temizle"
		"kills": return "Av"
	return ""

func ready(id: int,game) -> bool:
	if current(id).is_empty():
		return false
	for req in current(id):
		if progress(req,game)<req[2]:
			return false
	return true

func status(req: Array,game) -> String:
	if req[0]=="cost":
		return "Onayla"
	return "%d/%d" % [mini(progress(req,game),req[2]),req[2]]

func dialogue(id: int,game) -> Array:
	if id==0:
		return ["Her altı av bir can iksiri eder.",["1 Can İksiri     →     1 Güç İksiri","1 Güç İksiri     →     1 Hız İksiri","2 XP Kristali     →     1 Can İksiri","6 av     →     1 Can İksiri     (%d av hazır)" % available_hunts()]]
	if stage[id]==3:
		return ["Görev zinciri tamamlandı.",[]]
	var title_text: String = TITLES[id-1][stage[id]]
	if not active[id]:
		return [title_text,["Görevi kabul et"]]
	var give := "Teslim et"
	if id==4 and stage[id]==1:
		give = "Teslim et  •  Kalıcı −10 azami can"
	return [title_text,[give,"Bu görevi takip et"]]
