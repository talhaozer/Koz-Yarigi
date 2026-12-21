extends RefCounted
const Art = preload("res://scripts/art.gd")
const BIRD = [
	".......#y#..#o#.....",
	"..#...#yro##r#...#..",
	".#r#..#rrroo#...#r#.",
	"#or###BBrrBBB###ro#.",
	"#rrr#BrroorrBB#rrr#.",
	".#Bo#b#wBBw#Bb#oB#..",
	".#rr#BbbyybbbB#rr#..",
	"..#b#BbywwybBB#b#...",
	"..#BBbByyyBbbBB#....",
	"...#BbBwooBbbB#.....",
	"....#bbBooBbb#......",
	".....##bbbb##.......",
	".....#y####y#.......",
	"....#yy#..#yy#......"]
const STONE = [
	"......#T#.....#T#......",
	".....#TgT#...#TgT#.....",
	"....#aAtA#####AtAa#....",
	"..##aAAaaAAAAaaaAAa##..",
	".#AAaatt#aaaaa#ttaaAA#.",
	"#AAaTta#ggtttgg#atTaAA#",
	"#aatTTa#atTTTta#aTTtaa#",
	"#aaataA#aaaaaaa#Aataaa#",
	".##a##aAAaTgTaAAa##a##.",
	".#aAa#aatTgWgTtaa#aAa#.",
	"#AAaa#vatTgggTtav#aaAA#",
	"#aaat#vaaatTtaaav#taaa#",
	"#tTta##vaaataaaV##atTt#",
	"#aaa#..#AaaaaaA#..#aaa#",
	".###..#aAa###aAa#..###.",
	".....#aatA#.#Ataa#.....",
	".....#aaaa#.#aaaa#.....",
	"......####...####......"]
const THORN = [
	"...#o#...........#o#...",
	"...#yo#..#r#....#oy#...",
	"#o#.#yr##ror###ory#.#o#",
	"#yo##brBBrorBBBrb##oy#",
	".#rrbBBrBBoBBBrBBbrr#..",
	"..#bB#bBbbbbbBb#Bb#....",
	".#rBB#byybrbyyb#BBr#...",
	"#rBbbB#bbrrrbb#BbbBr#..",
	".#Bbb#b#w###w#b#bbB#...",
	"#oBb#BrbBwwwBbrB#bBo#..",
	"#rBb#bBrroyorrBb#bBr#..",
	"#bbr#bbBroWorBbb#rbb#..",
	"#rBB#bbBbrobrBbb#BBr#..",
	"#BbB##bbBBBbbbbb##BbB#.",
	".#bb#.#bBBbbbBb#.#bb#..",
	"..##.#bBBb###bBBb#.##..",
	"....#bbrb#...#brbb#....",
	"....#####.....#####...."]
const WOLF = [
	"...##..........##...",
	"...#V##......##V#...",
	"...#vaV######Vav#...",
	".#.#vaAAAAAAaav#.#..",
	"#V##vaavvvvvaav##V#.",
	"#avvvvVvvvvVvvvvva#.",
	".#vva#ppvvpp#avvv#..",
	"..#vaavAaaAvaavv#...",
	".#VvvaAw##wAavvvV#..",
	".##vvaAwwwwAavvv##..",
	"..#vvvaAwwAavvv#....",
	"...#vvvaAAvvvv#.....",
	"....#avvvvvva#......",
	"....#Aa####aA#......",
	"...#aaa#..#aaa#.....",
	"...####....####....."]
static func sprite(kind: int) -> Texture2D:
	if kind==4:
		var titan := STONE.duplicate()
		for j in titan.size():
			titan[j] = titan[j].replace("T","r").replace("g","y").replace("A","B").replace("t","b")
		titan[0] = "..#y#.....#y#.....#y#.."
		titan[1] = "..#oy#..##oyo##..#yo#.."
		return Art.icon(titan,"warden")
	return Art.icon([BIRD,STONE,THORN,WOLF][kind],"beast"+str(kind))
