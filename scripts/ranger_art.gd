extends RefCounted
const Art = preload("res://scripts/art.gd")
const HOOD = [
	"...##...#####...",
	"...#L###gLLLl#..",
	"....#LggLLLll#..",
	"....#LLLllllll#.",
	"...#LLlllyylll#.",
	"..#LLlllyyyyll#.",
	"..#Lll##bbbb##l#",
	"..#ll#sssssds#l#",
	"..#ll#s#sss#d#l#",
	"..#tl#s#sss#d#t#",
	"...#t#ttTTttt##.",
	"..#LLlyTTTTyl#..",
	".#LTLBByyyyBLl#.",
	".#ls#lBBt#l#sl#.",
	".#lt#tlyBBt#tl#.",
	"#ll##bbbybb##ll#",
	"#tt#aaa##aaa#tt#",
	".##bBb#..#bBb##.",
	"...####..####..."]
const BOW = [
	"y#........",
	"#yo#......",
	".#By#.....",
	"..#Boy#...",
	"...#Boy#..",
	"....#Bo#..",
	"....#Boy#.",
	".....#Bo#.",
	".....#yy#.",
	"......#tT#",
	"......#tg#",
	"......#tT#",
	".....#yy#.",
	".....#Bo#.",
	"....#Boy#.",
	"....#Bo#..",
	"...#Boy#..",
	"..#Boy#...",
	".#By#.....",
	"#yo#......",
	"y#........"]
const SHAFT = [
	"gT.............A...",
	".gT............AWA.",
	"yyooooooooyyyyyWWWW",
	".gT............aAa.",
	"gT.............a..."]
const BLAZE = [
	"....................o....",
	"oo..................yo...",
	".yyo...............oywo..",
	"ooyyooooooooooooooyyWWwy.",
	"yywwwwwwwwwwwwwwwwWWWWWWW",
	"ooyyooooooooooooooyyWWwy.",
	".yyo...............oywo..",
	"oo..................yo...",
	"....................o...."]
const STAND = [
	".....####.....",
	"....#AyyA#....",
	"...#abBBba#...",
	"..#bByyyybB#..",
	".#By#tggt#yB#.",
	".#Bb#tTTt#bB#.",
	"..#BBbyybBB#..",
	"..#yB####By#..",
	".#oB#....#Bo#.",
	"#aAa#....#aAa#",
	"####......####"]

static func hero(direction: int,step: int) -> Texture2D:
	var rows := HOOD.duplicate()
	if direction==1:
		rows[6] = "..#Lllll##bbb##."
		rows[7] = "..#lllll#ssssd#."
		rows[8] = "..#ltlll#ss#sd#."
		rows[9] = "..#tttll#ss#sd#."
		rows[12] = ".#LLt#tBBBt#...."
		rows[13] = ".#llt#ss#tt#...."
	elif direction==2:
		for i in range(6,11):
			rows[i] = "..#Llllllltttt#."
		rows[11] = "..#tggggggggtt#."
		rows[12] = ".#LtttLLLttBBt#."
		rows[13] = ".#ltttLLtBBttl#."
		rows[14] = ".#lttttBBttttl#."
		rows[15] = "#llttBBttttttll#"
	if step!=0:
		rows[18] = "...####........." if step>0 else ".........####..."
	return Art.icon(rows,"ranger%d/%d" % [direction,step])

static func bow() -> Texture2D:
	return Art.icon(BOW,"longbow")

static func arrow(fire: bool) -> Texture2D:
	return Art.icon(BLAZE if fire else SHAFT,"fire_shaft" if fire else "shaft")
