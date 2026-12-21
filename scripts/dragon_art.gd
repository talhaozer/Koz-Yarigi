extends RefCounted
const Art = preload("res://scripts/art.gd")
const HEAD = [
	"#w#...............#w#",
	"#yw#.....#y#.....#wy#",
	".#yo#...#oyo#...#oy#.",
	".#Byo###BoyoB###oyB#.",
	"..#BBrrrBoBoBrrrBB#..",
	"##brrroorrrrroorrrb##",
	"#obBBrrrrooorrrrBBbo#",
	".#bByy#rrooor#yyBb#..",
	"..#bwyy#rrBr#yywb#...",
	".#Bb###BrooorB###bB#.",
	"#obbbBrrBBBBBrrBbbbo#",
	".##bbBrBBbBbBBrBbb##.",
	"...#bBBB##B##BBBb#...",
	"...#wwBBoooooBBww#...",
	"....#w#########w#....",
	".....#bryyyyrbb#.....",
	"......#########......"]
const CHEST = [
	"......##y##......",
	"....##BroBrB##....",
	"..##rrrroBrrrr##..",
	".#rorBByyyBBBror#.",
	"#rrBBoywwwyoBBrr#",
	"#rBbByoooooyBbBr#",
	"#BBbBoyyyyyoBbBB#",
	".#bbBoooooooBbb#.",
	".#bbBoyyyyyoBbb#.",
	".#BBbBoooooBbBB#.",
	"#BrrBbyyyyybBrrB#",
	"#bbBB#boooBb#BBbb#",
	"#wwww#bbybb#wwww#",
	".####.#####.####."]
const WING = [
	".....................#w#",
	"...................##yy#",
	".................##roB#.",
	"..............###roBrB#.",
	"............##rorBBrrB#.",
	"..........##roBBrrBBrb#.",
	"........##roBrrBrbrBBb#.",
	"......##roBrrrBrrbrbBb#.",
	".....#roBBrrrBrrrbrbBb#.",
	"...##roBrrrrBBrrrbrbbB#.",
	"..#roBrrbrBrBBrBrrrbrbbb#.",
	".#roBrrbrrBBrBrrrrbrbbB#.",
	"#roBrrbbBrBBrrrbbbbrbbb#.",
	"#BBrrbbrBBrrbb###bbbbb#.",
	"#BrrbbBBrbbb##...##bbb#.",
	"#BrbbBBbbb##.......#bb#.",
	"#bbbBBbb##..........#b#.",
	".#bbBb##.............##.",
	"..#BB#..................",
	"...##..................."]
const CLAW = ["..####..",".#rroB#.","#rrBBbb#","#BBBbbb#","#y#yy#y#","#w#ww#w#",".#.#..#."]
const FLAME = ["....o....","..ororo..",".oryyyro.","orywwwyro","rywwwwwyr","orywwwyro",".oryyyro.","..ororo..","....o...."]

static func part(parent: Node,rows: Array,key: String,at: Vector2,mirror: bool=false) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = Art.icon(rows,key)
	sp.position = at
	sp.flip_h = mirror
	sp.scale = Vector2(2,2)
	parent.add_child(sp)
	return sp
