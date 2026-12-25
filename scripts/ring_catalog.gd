extends RefCounted

const Art = preload("res://scripts/art.gd")
const FIRST = 20
const POISON = 1
const BURN = 2
const SECONDS = 3
const TICKS = {POISON:5, BURN:9}
const COLORS = {POISON:Color("a1ff58"), BURN:Color("ff812f")}
const NAMES = {POISON:"Zehir", BURN:"Yakma"}

# Append permanent IDs only. Copies share these base definitions, never mutable bonuses.
const IDS = ["ring_bloodstone","ring_wind_seal","ring_time_sand","ring_venom_fang","ring_ancient_guard","ring_ember_heart"]
const TIERS = [1,1,2,2,2,3]
const ITEMS = {
	"ring_bloodstone":{
		"title":"Kan Taşı Yüzüğü","type":"Yüzük","stats":{"drain":3.5},
		"art":[".....#.....","....#r#....","...#wrr#...","..#yprry#..",".#wybrbyo#.","#wy#####yo#","#y#.....#o#","#o#.....#o#",".#oy...yo#.","..#oyyyo#..","...#####..."]},
	"ring_wind_seal":{
		"title":"Rüzgar Mührü","type":"Yüzük","stats":{"move_pct":12,"attack_pct":10},
		"art":[".......###.","..####.#gT#",".#WgggTTt#.","..#TTtt##..","##g###gTT##","#WgTTTtt##.","#A#######A#","#a#.....#a#",".#Ag...gA#.","..#aAAAa#..","...#####..."]},
	"ring_time_sand":{
		"title":"Zaman Kumu Tılsımı","type":"Tılsım","stats":{"cdr":15},
		"art":["..#y#.#y#..","..#oyyo#...","..#######..",".#wyyyyyo#.","..#VpypV#..","...#VyV#...","....#w#....","...#VyV#...","..#VyyyV#..",".#wyyyyyo#.","..#######.."]},
	"ring_venom_fang":{
		"title":"Zehirli Diş Yüzüğü","type":"Yüzük","stats":{"flat":4},"passive":POISON,
		"art":[".###...###.","#gLL###LLg#","#L#gLLLg#L#","#l#W#l#W#l#","#l#A#.#A#l#","#v#.#.#.#v#","#V#.....#V#","#v#.....#v#",".#Vg...gV#.","..#vVVVv#..","...#####..."]},
	"ring_ancient_guard":{
		"title":"Kadim Muhafız Tılsımı","type":"Tılsım","stats":{"health":25,"defense":3},
		"art":[".#y#...#y#.","..#yo#oy#..","..###y###..","##AAAWAAA##","#WattgttaA#","#AatgWgtaA#",".#attgtta#.",".#AatttaA#.","..#AataA#..","...#AWA#...","....###...."]},
	"ring_ember_heart":{
		"title":"Köz Kalbi Yüzüğü","type":"Yüzük","stats":{"flat":8,"attack_pct":10},"passive":BURN,
		"art":["....#o#....",".#..#yo#.#.","#r##oyro#r#","#oroywyory#",".#rywwyor#.","#y#royor#y#","#o##rrr##o#","#B#.###.#B#",".#oy...yo#.","..#ByyyB#..","...#####..."]}
}

static func item(id: int) -> Dictionary:
	return ITEMS[IDS[id-FIRST]]

static func icon(id: int) -> Texture2D:
	return Art.icon(item(id).art,IDS[id-FIRST])

static func passive_text(id: int) -> String:
	var bit: int = item(id).get("passive",0)
	if bit==0:
		return ""
	return "%s • %d hasar/sn • %d sn" % [NAMES[bit],TICKS[bit],SECONDS]

# Explicit pools keep later biome and upgraded IDs out of these sources.
const DUNGEON_RARE = ["ring_bloodstone","ring_wind_seal"]
const DUNGEON_EPIC = ["ring_time_sand","ring_venom_fang","ring_ancient_guard"]
const DRAGON_EPIC = ["ring_time_sand","ring_venom_fang","ring_ancient_guard"]
const DRAGON_LEGENDARY = ["ring_ember_heart"]

static func roll(dragon: bool,rng: RandomNumberGenerator) -> int:
	var pool: Array
	if dragon:
		pool = DRAGON_LEGENDARY if rng.randf()<0.60 else DRAGON_EPIC
	else:
		if rng.randf()>=0.40:
			return -1
		pool = DUNGEON_EPIC if rng.randf()<0.35 else DUNGEON_RARE
	return FIRST+IDS.find(pool[rng.randi_range(0,pool.size()-1)])
