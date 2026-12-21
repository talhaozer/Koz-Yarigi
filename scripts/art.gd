extends RefCounted

const PALETTE = {
	"#":"1b1327", "b":"623541", "B":"ac5535", "o":"ef8838", "y":"ffce59",
	"w":"fff5cd", "s":"eea678", "d":"aa604f", "t":"277477", "T":"51cec1",
	"g":"aeffcb", "v":"543872", "V":"9460bc", "p":"ed81b5", "r":"e44449",
	"a":"58607f", "A":"a0c4d8", "W":"efffff", "l":"60732e", "L":"a5ce4c"
}
const HERO = [
	".....######.....",
	"...##oooooo##...",
	"..#oyyyyyyyyo#..",
	"..#yyo#ww#oyy#..",
	".#oooB#wy#Booo#.",
	".#BBBB####BBBB#.",
	"..#bbssssssbb#..",
	"..#bs#ssss#sb#..",
	"..#ds#ssss#sd#..",
	"...#dssssssd#...",
	"..##rrrrrrr##...",
	".#tT#rrr#TTTt#..",
	".#ss#tTtTt#ss#..",
	"..###bbybb###...",
	"....#aa##aa#....",
	"...#bb#..#bb#...",
	"...####..####..."]
const SLIME = [
	"......#L#..#L#..",
	"......#lL##l#...",
	".....#######....",
	"...##ggTTTTt#...",
	"..#gwwTTTTTTt#..",
	".#TwwTTTTTTTT#..",
	".#TTT##TTT##Tt#.",
	"#tTTT##TTT##Tt#.",
	"#tTTpTTTTTTpTt#.",
	"#ttTTTTTTTTTtt#.",
	".#vtttttttttv#..",
	"..###########..."]
const BAT = [
	"..##..##....##..##..",
	".#V#..#V####V#..#V#.",
	"#VpV###vVVVVv###VpV#",
	"#VVpV#vVVVVVVv#VpVV#",
	"#vVVv#vyyVVyyv#vVVv#",
	"#v##v#v##VV##v#v##v#",
	"##..###vwwwwv###..##",
	"......#vwvvwv#......",
	".......######......."]
const SWORD = [
	".......#.....................",
	"......#y###################..",
	"..####yo#WWWWWWWWWWWWWWWWWW#.",
	"#ybbbbwy#AAAAAAAAAAAAAAAWWWw#",
	".#####yo#aaaaaaaaaaaaaaaa##..",
	"......#y#################....",
	".......#....................."]
static var cache := {}

static func icon(rows: Array, key: String) -> Texture2D:
	if cache.has(key):
		return cache[key]
	var width := 0
	for row in rows:
		width = maxi(width, row.length())
	var im := Image.create(width,rows.size(),false,Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			var pixel: String = rows[y][x]
			if pixel != ".":
				im.set_pixel(x,y,Color(PALETTE[pixel]))
	cache[key] = ImageTexture.create_from_image(im)
	return cache[key]

static func hero(direction: int, step: int) -> Texture2D:
	var rows := HERO.duplicate()
	if direction == 1:
		rows[6] = "..#bbbbsssss##.."
		rows[7] = "..#bbbdsss#ss#.."
		rows[8] = "..#bbbdsss#ss#.."
		rows[9] = "...#bddsssss#..."
		rows[11] = "..#bB#TTTtt#...."
		rows[12] = "..#bb#ss#tt#...."
	elif direction == 2:
		for i in range(6,10):
			rows[i] = "..#bbbbbbbbbb#.."
		rows[11] = ".#t#BBBBBB#Tt#.."
		rows[12] = ".#s#BByyBB#ss#.."
	if step != 0:
		rows[16] = "...####........." if step > 0 else ".........####..."
	return icon(rows,"h%d/%d" % [direction,step])

static func weapon(slot: int) -> Texture2D:
	if slot==2:
		return icon(STAFF,"staff")
	return icon(SWORD,"sword") if slot==0 else reaper()

static func glow(parent: Node, at: Vector2, tint: Color, radius: float) -> Sprite2D:
	if not cache.has("light"):
		var im := Image.create(96,96,false,Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var f := maxf(0,1.0-Vector2(x-48,y-48).length()/48.0)
				im.set_pixel(x,y,Color(1,1,1,f*f))
		cache.light = ImageTexture.create_from_image(im)
	var light := Sprite2D.new()
	light.texture = cache.light
	light.position = at
	light.scale = Vector2.ONE * radius/48.0
	light.modulate = tint
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	light.material = mat
	parent.add_child(light)
	return light

const MAGE = [
	"..........###...",
	"........##VVv#..",
	".......#Vppv##..",
	"......#VVvv#....",
	".....#VVyVv#....",
	"....#VVyyyvv#...",
	"...#vvvvyvvvv#..",
	".##VVVVVVVVVV##.",
	"#vvvvvvvvvvvvvv#",
	".###bbssssbb###.",
	"...#sTssssTs#...",
	"...#dTssssTd#...",
	"....#dssssd#....",
	"...#TVVggVVT#...",
	"..#VVv#yy#vVV#..",
	"..#ssvVyyVvss#..",
	"...##VVyyVV##...",
	"...#VvVyyVvV#...",
	"..#vVvVyyVvVv#..",
	"..#TTTTyyTTTT#..",
	"...####..####..."]
const STAFF = [
	"......................##...#...",
	"......................#y#.#g#..",
	".......................#y#gTg#.",
	".#########################TwgT#",
	"#yBBobBBobBBobBBoVVVyVyyygwwgg#",
	".#########################TwgT#",
	".......................#y#gTg#.",
	"......................#y#.#g#..",
	"......................##...#..."]
const HEART = [
	".###...###.",
	"#ppr#.#rrr#",
	"#wprr#rrrr#",
	"#prrrrrrrr#",
	".#rrrrrrb#.",
	"..#rrrrb#..",
	"...#rrb#...",
	"....#b#....",
	".....#....."]
static func mage(direction: int,step: int) -> Texture2D:
	var rows := MAGE.duplicate()
	if direction==1:
		rows[9] = ".###bbbbsss###.."
		rows[10] = "...#bbdsssTs#..."
		rows[11] = "...#bbdsssTd#..."
		rows[14] = "...#VVVvyVV#...."
		rows[15] = "...#VVssyVV#...."
	elif direction==2:
		for i in range(9,13):
			rows[i] = "...#bbbbbbbb#..."
		rows[14] = "..#VVVVggVVVV#.."
		rows[15] = "..#ssvVggVvss#.."
	if step!=0:
		rows[20] = "...####........." if step>0 else ".........####..."
	return icon(rows,"mage%d/%d" % [direction,step])

static func sphere(charged: bool) -> Texture2D:
	var key := "nova" if charged else "pulse"
	if cache.has(key):
		return cache[key]
	var r := 12 if charged else 9
	var im := Image.create(2*r+1,2*r+1,false,Image.FORMAT_RGBA8)
	var colors := ["7738bd","efacff","a74bee","ffcaff"] if charged else ["16659d","86fff3","1cbfcf","b3fffb"]
	for y in im.get_height():
		for x in im.get_width():
			var v := Vector2(x-r,y-r)
			var d := v.length()/r
			if d>1.03:
				continue
			var index := 0 if d>0.94 else (1 if d>0.80 else (2 if d>0.57 else 3))
			var c := Color(colors[index])
			if (v+Vector2(2,2)).length()<r*0.36 or (absf(v.x)*absf(v.y)<1 and d<0.73):
				c = Color.WHITE
			im.set_pixel(x,y,c)
	cache[key] = ImageTexture.create_from_image(im)
	return cache[key]

static func sparks(parent: Node2D,tint: Color,count: int) -> CPUParticles2D:
	var fx := CPUParticles2D.new()
	fx.local_coords = false
	fx.amount = count
	fx.lifetime = 0.22
	fx.gravity = Vector2.ZERO
	fx.spread = 180
	fx.initial_velocity_min = 6
	fx.initial_velocity_max = 31
	fx.scale_amount_min = 1
	fx.scale_amount_max = 3
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE,tint,Color(tint,0)])
	ramp.offsets = PackedFloat32Array([0.0,0.28,1.0])
	fx.color_ramp = ramp
	parent.add_child(fx)
	return fx

static func reaper() -> Texture2D:
	if cache.has("reaper"):
		return cache.reaper
	var im := Image.create(46,41,false,Image.FORMAT_RGBA8)
	im.fill_rect(Rect2i(0,18,43,5),Color("190f2a"))
	im.fill_rect(Rect2i(1,19,40,3),Color("77404a"))
	im.fill_rect(Rect2i(1,19,40,1),Color("df8b52"))
	for x in [1,7,9,11,27,29,31,36,38]:
		im.fill_rect(Rect2i(x,19,1,3),Color("ffc577"))
	# Curved cutting edge follows the positive angular direction.
	for i in 26:
		var t := i/25.0
		var outer := roundi(45-14*pow(t,2.7))
		var w := roundi(7*(1-t*t))
		for j in w+2:
			var c := "241634"
			if j==1:
				c = "fffaff"
			elif j>1 and j<w+1:
				c = "c8c5ef" if j<4 else "8263b4"
			im.set_pixel(outer-j,15+i,Color(c))
	im.fill_rect(Rect2i(38,18,5,5),Color("49265f"))
	im.fill_rect(Rect2i(39,19,3,3),Color("e39dff"))
	im.set_pixel(40,20,Color.WHITE)
	cache.reaper = ImageTexture.create_from_image(im)
	return cache.reaper
