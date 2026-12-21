extends RefCounted

const COLORS = {
	"#":"070611","n":"100e1c","b":"1f1b30","m":"38304c","r":"645288",
	"v":"9d74ff","p":"dc99ff","w":"fff8ea","s":"bdb7c6","a":"716980",
	"g":"d79249","y":"ffe798"
}
const HOOD = [
	"........##........",
	"......##rm##......",
	".....#rmmmbb#.....",
	"....#rmbbbbnn#....",
	"...#rmbn##bnnn#...",
	"...#mb##ss##nn#...",
	"..#rm#swwwwsa#n#..",
	"..#mb#swwwwsa#n#..",
	"..#bn#v#ss#vv#n#..",
	"..#bn#p#aa#pv#n#..",
	"..#bn#as##sa#nb#..",
	".#mbbn#sasa#nbbm#.",
	".#rmmnb####nbmmr#.",
	"..#bbmrgyygrmbb#..",
	".#rmnbb#gg#bbbnm#.",
	".#mbas#bvvbn#sa#b#",
	"#mbn##mbnnbbm##nb#",
	"#bnnbmbnnnnbbmbnn#",
	"#nbmbbnn#nbnnbmbn#",
	"#bmnbn##n#nb#nbbr#",
	"#bn#n#bb#bb#n#nn#.",
	".##.#.##.##.#.##.."
]
static var cache := {}

static func hero(direction: int,step: int) -> Texture2D:
	var key := direction*3+step
	if cache.has(key):
		return cache[key]
	var rows := HOOD.duplicate()
	if direction==1:
		rows[5] = "...#mbbbnn###n#..."
		rows[6] = "..#rmbbbn#swsa##.."
		rows[7] = "..#mbbbnn#swwsa#.."
		rows[8] = "..#mbbnnn#av#p##.."
		rows[9] = "..#mbbbnn#av#p##.."
		rows[10] = "..#nbbnnnn#ssa##.."
		rows[11] = ".#rmbbmbnn#asa#..."
		rows[15] = ".#mbnbb#ssab##bn#."
	elif direction==2:
		for i in range(5,12):
			rows[i] = "..#rmbbbnnnnbbm#.."
		rows[11] = ".#rmbbbnnnnbbbbm#."
		rows[12] = ".#mmrmbbbnbbmrmm#."
		rows[13] = "..#bnmrmmmmrmnb#.."
		rows[14] = ".#mbnbbrrrrbbnbm#."
		rows[15] = ".#mbbbnbbbbnbbbm#."
		rows[16] = "#mbnbbnbbbbnbbnbm#"
	if step!=0:
		rows[21] = ".##.#.##....#.##.." if step>0 else "..#.#....##.#.##.."
	var image := Image.create(18,22,false,Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			var c: String = rows[y][x]
			if c!=".":
				image.set_pixel(x,y,Color(COLORS[c]))
	cache[key] = ImageTexture.create_from_image(image)
	return cache[key]
