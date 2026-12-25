extends Node2D
const Art = preload("res://scripts/art.gd")
const HOME = Vector2(1536,1152)
const Night = preload("res://scripts/night.gd")
const CRYPT = HOME+Vector2(-568,804)
var hearth: PointLight2D
var campfire: Sprite2D
var fireflies: CPUParticles2D
const GATE = HOME+Vector2(790,-793)
const SITES = [HOME+Vector2(-855,-297),HOME+Vector2(949,-241),HOME+Vector2(840,493),HOME+Vector2(-790,487),HOME+Vector2(-775,-774)]
const PEOPLE = [HOME+Vector2(-72,-27),HOME+Vector2(72,-27),HOME+Vector2(-1170,35),HOME+Vector2(1160,111),HOME+Vector2(-250,808)]
const TROVES = [HOME+Vector2(-281,199),HOME+Vector2(-1125,-523),HOME+Vector2(146,-798),HOME+Vector2(1081,-562),HOME+Vector2(441,804),HOME+Vector2(-1110,690),HOME+Vector2(-326,-531),HOME+Vector2(500,259)]
const HUES = [Color("ffc966"),Color("51e4ff"),Color("ff6844"),Color("c093ff"),Color("ff405e")]
const TITLES = ["Kuş Sürüsü","Mavi Muhafız","Kızıl Dev","Gölge Kurtları","Kül Muhafızı"]
const W = HOME+Vector2(-480,-31)
const E = HOME+Vector2(474,-45)
const N = HOME+Vector2(10,-440)
const S = HOME+Vector2(26,438)
const ROUTES = [
	[HOME,HOME+Vector2(-257,-20),W,HOME+Vector2(-777,42),PEOPLE[2]],
	[HOME,HOME+Vector2(240,25),E,HOME+Vector2(795,83),PEOPLE[3]],
	[HOME,HOME+Vector2(-32,-237),N,HOME+Vector2(339,-555),HOME+Vector2(547,-766),GATE],
	[HOME,HOME+Vector2(71,224),S,HOME+Vector2(-220,612),PEOPLE[4]],
	[W,HOME+Vector2(-576,-253),SITES[0],TROVES[1]],
	[E,HOME+Vector2(644,-290),SITES[1],TROVES[3]],
	[S,HOME+Vector2(399,499),SITES[2]],
	[S,HOME+Vector2(-375,362),SITES[3],TROVES[5]],
	[HOME+Vector2(-375,362),HOME+Vector2(-505,590),CRYPT],
	[N,TROVES[6],HOME+Vector2(-505,-767),SITES[4]],
	[N,TROVES[2]],[HOME+Vector2(-257,-20),TROVES[0]],
	[HOME+Vector2(399,499),TROVES[4]],[E,TROVES[7]]]
const PLAZA_RADIUS := 138
const PLAZA_ASPECT := 0.76
static var atlas: Texture2D
static var rim := PackedVector2Array()
# Share only immutable artwork across runs. Opacity belongs to the local scene.
const TREE_CELL := 192
const TREE_ORIGIN := Vector2i(40,78)
const TREE_SIZE := Vector2i(80,112)
const SHEET_SIZE := 2048
class TreeSheet:
	var texture: Texture2D
	var mask := BitMap.new()

class TreeArt:
	var root: Vector2
	var offset: Vector2
	var region: Rect2i
	var sheet: TreeSheet

static var forest_cells := {}
var local_player: CharacterBody2D
var actor_layer: Node2D
var visible_cells := {}
var fading := {}
var last_cell := Vector2i(-100,-100)
var rng := RandomNumberGenerator.new()
var im: Image
var clock := 0.0
var lamps := [HOME+Vector2(-109,-46),HOME+Vector2(109,-46),HOME+Vector2(-84,64),HOME+Vector2(84,64)]
var flies := PackedVector2Array()
var road: Array[Vector2] = []

func extend_land(p: Vector2, radius: float):
	road.append(p)
	if atlas:
		return
	var disk := PackedVector2Array()
	for j in 16:
		disk.append(p+Vector2.from_angle(TAU*j/16)*radius*(1+0.038*sin(j*32.5+p.x)))
	if rim.is_empty():
		rim = disk
	else:
		rim = Geometry2D.merge_polygons(rim,disk)[0]

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.seed = 41412
	extend_land(HOME,160)
	for route in ROUTES:
		for i in range(1,route.size()):
			var a: Vector2 = route[i-1]
			var b: Vector2 = route[i]
			var steps := ceili(a.distance_to(b)/40)
			for j in range(1,steps+1):
				var t := float(j)/steps
				var p := a.lerp(b,t)+a.direction_to(b).orthogonal()*sin(t*TAU)*18
				extend_land(p,81+7*cos(t*TAU))
	for site in SITES:
		extend_land(site,164)
		lamps.append(site+Vector2(-92,-42))
		lamps.append(site+Vector2(92,-42))
	for p in PEOPLE.slice(2)+[GATE,CRYPT]:
		extend_land(p,114)
	var wall := StaticBody2D.new()
	add_child(wall)
	var fence := CollisionPolygon2D.new()
	fence.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
	fence.polygon = rim
	wall.add_child(fence)
	if atlas==null:
		paint()
	var bg := Sprite2D.new()
	bg.texture = atlas
	bg.centered = false
	bg.show_behind_parent = true
	add_child(bg)
	add_details()
	for p in lamps:
		Night.light(self,p-Vector2(0,15),107,Color("ffb464"),1.08)
		Art.glow(self,p+Vector2(0,-9),Color("ffa63c9a"),57)
	for i in SITES.size():
		Art.glow(self,SITES[i],Color(HUES[i],0.22),116)
	for p in road:
		for i in 3:
			flies.append(p+Vector2(rng.randf_range(-99,99),rng.randf_range(-99,99)))

func safe_center(at: Vector2, margin: float) -> Vector2:
	if Geometry2D.is_point_in_polygon(at,rim):
		var clear := true
		for i in rim.size():
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at,rim[i-1],rim[i]))<margin:
				clear = false
				break
		if clear:
			return at
	var best := HOME
	for p in road:
		if at.distance_squared_to(p)<at.distance_squared_to(best):
			best = p
	return best

func box(p: Vector2,w: int,h: int,c: Color):
	im.fill_rect(Rect2i(Vector2i(p),Vector2i(w,h)),c)

func oval(p: Vector2,w: int,h: int,c: Color):
	for y in range(-h,h+1):
		var r := roundi(w*sqrt(maxf(0,1.0-float(y*y)/(h*h))))
		box(p+Vector2(-r,y),2*r+1,1,c)

func tree(p: Vector2,species: int):
	if species==0:
		pine(p)
		return
	if species==1:
		deadwood(p)
		return
	var trunk := 28
	var rad := 23
	box(p-Vector2(6,trunk),12,trunk,Color("131321"))
	box(p-Vector2(4,trunk),4,trunk,Color("483240"))
	box(p-Vector2(1,trunk),2,trunk,Color("271d30"))
	for i in 4:
		var root := p+Vector2(rng.randi_range(-13,12),1)
		for j in 9:
			box(root.lerp(p-Vector2(0,13),j/9.0),3,2,Color("332538"))
	var key := rng.randi_range(0,2)
	var colors: Array = [["091423","0e2330","12393d","205547","408060"],["0c1124","151d35","193043","234857","356568"],["0c1723","0d242b","143735","1a4740","31614b"]][key]
	var crown := p-Vector2(0,trunk+7)
	oval(crown,rad+7,rad,Color(colors[0]))
	for j in 12:
		var a := TAU*j/12
		var at := crown+Vector2.from_angle(a)*rad*0.84
		oval(at,rad/2+3,rad/2,Color(colors[0]))
		if species==2 and j%2==0:
			var len := rng.randi_range(26,48)
			box(at,1,len,Color("245040"))
			for k in range(4,len,5):
				box(at+Vector2(-1,k),3,2,Color("337454"))
	for layer in 3:
		for j in 8:
			var a := j*TAU/8+layer*0.6
			var at := crown+Vector2.from_angle(a)*rad*(0.96-layer*0.32)-Vector2(0,layer*4)
			var r := rng.randi_range(rad/3,rad/2+1)
			oval(at,r+3,r,Color(colors[layer+1]))
			oval(at-Vector2(2,3),r,r/2,Color(colors[layer+2]))
			for k in 3:
				box(at+Vector2(rng.randi_range(-r,3),-r+rng.randi_range(-1,4)),4,2,Color(colors[layer+2]))

func rock(p: Vector2,r: int):
	shade(p+Vector2(0,r-2),r,2)
	oval(p,r+1,r,Color("0b1221"))
	oval(p-Vector2(1,2),r-1,r-2,Color("293043"))
	oval(p-Vector2(2,r*0.6),r-3,r/3,Color("485165"))
	box(p-Vector2(r-1,r-1),r,3,Color("3c7157"))

func shade(p: Vector2,w: int,h: int):
	for k in [3,2,1]:
		oval(p+Vector2(2,1),w+2*k,h+k,Color(["050c15","0a141c","101e24","142728"][k]))

func twig(a: Vector2,b: Vector2,width: int,c: Color):
	var n := ceili(a.distance_to(b))
	for j in n+1:
		box(a.lerp(b,float(j)/maxi(n,1)),width,width,c)

func pine(p: Vector2):
	var size := rng.randf_range(0.78,1.13)
	box(p-Vector2(4,28),8,30,Color("241d28"))
	box(p-Vector2(2,24),2,21,Color("764b39"))
	for i in 5:
		var r := roundi((25-3*i)*size)
		var v := p-Vector2(0,(12+i*11)*size)
		for j in r:
			var span := r-j
			var c := Color("0a1727") if j<5 else Color("15323c")
			box(v-Vector2(span,j),2*span+1,2,c)
			if j>5:
				box(v-Vector2(span,j),span+2,2,Color("1b514d"))
		for side in [-1,1]:
			for j in 5:
				var a := v+Vector2(side*r*j*0.19,-r*0.72+j*r*0.13)
				twig(a,a+Vector2(-3*side,5),2,Color("47816a") if side<0 else Color("24615b"))

func deadwood(p: Vector2):
	var bark := Color("362839")
	for side in [-1,1]:
		twig(p-Vector2(1,10),p+Vector2(15*side,1),4,bark)
		var fork := p+Vector2(side*16,-32+rng.randi_range(-8,4))
		twig(p-Vector2(0,21),fork,5,bark)
		twig(fork,fork+Vector2(side*3,-14),3,Color("725252"))
		twig(fork+Vector2(0,-4),fork+Vector2(side*13,-9),2,Color("635057"))
		twig(fork+Vector2(6*side,-6),fork+Vector2(side*8,-13),1,Color("947061"))
	box(p-Vector2(5,39),11,41,bark)
	box(p-Vector2(4,39),3,34,Color("7e5a4c"))
	twig(p-Vector2(4,36),p+Vector2(6,-51),5,bark)
	twig(p-Vector2(1,36),p+Vector2(-7,-49),3,Color("594047"))
	for i in 6:
		box(p+Vector2(rng.randi_range(-6,4),rng.randi_range(-30,-4)),3,3,Color("477052"))

func fern(p: Vector2):
	shade(p,7,2)
	for side in [-1,1]:
		for j in 3:
			for i in 8:
				var a := p+Vector2(side*i*(0.52+0.65*j),-sin(i*0.28)*(11-j*3))
				box(a,2,2,Color("286147") if j!=1 else Color("398655"))
				if i%2==1:
					box(a-Vector2(0,2),3,2,Color("76ab5d"))

func bush(p: Vector2):
	shade(p,14,3)
	for i in 8:
		var a := p+Vector2(rng.randi_range(-9,9),-3-i)
		oval(a,7,5,Color("113030"))
		oval(a-Vector2(0,2),6,4,Color("20523b"))
		box(a-Vector2(3,5),5,2,Color("489254"))
		box(a+Vector2(1,-4),2,2,Color("86a958") if i%3 else Color("dc6750"))

func column(p: Vector2):
	shade(p,13,4)
	var h := rng.randi_range(17,37)
	box(p-Vector2(9,h),18,h,Color("363748"))
	for j in 3:
		box(p+Vector2(-7+j*5,-h),4,h,Color("616176"))
		box(p+Vector2(-7+j*5,-h),1,h,Color("91919a"))
	for y in [-h,-4]:
		box(p+Vector2(-12,y),24,5,Color("444858"))
		box(p+Vector2(-11,y),22,2,Color("91919a"))
	for j in 5:
		box(p+Vector2(-11+j*4,-h-2),5,rng.randi_range(3,11),Color("4c7147"))
	twig(p+Vector2(-8,-h/2.0),p+Vector2(-1,-h/2.0+5),2,Color("1b2631"))
	rock(p+Vector2(10,1),6)

func pond(p: Vector2):
	var r := rng.randi_range(12,22)
	oval(p,r+2,8,Color("182228"))
	oval(p,r,7,Color("3b7776"))
	oval(p-Vector2(0,1),r,6,Color("15415a"))
	oval(p-Vector2(2,2),r-4,4,Color("152941"))
	for i in 6:
		box(p+Vector2(rng.randi_range(-10,6),rng.randi_range(-3,3)),rng.randi_range(2,6),1,Color("71b8bd"))
	fern(p-Vector2(r,0))

func undergrowth():
	for p in road:
		for i in 35:
			var v := p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(27,92)
			oval(v,rng.randi_range(4,12),rng.randi_range(2,7),Color(["223c35","204536","27463a","203734","2e503d"][i%5]))
		for i in 22:
			var v := p+Vector2(rng.randi_range(-27,27),rng.randi_range(-18,18))
			var w := rng.randi_range(2,6)
			oval(v,w,2,Color("342933"))
			oval(v-Vector2(0,1),w,2,Color(["665444","756052","574943"][i%3]))
			box(v-Vector2(1,3),w,1,Color("94775a"))
		for i in 38:
			var v := p+Vector2(rng.randi_range(-57,57),rng.randi_range(-57,57))
			box(v,3,1,Color("b06937") if i%3 else Color("ac913e"))
			box(v+Vector2(2,-1),2,1,Color("844223"))
		if p.distance_to(HOME)<166:
			continue
		var at := p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(38,68)
		var clear := true
		for target in PEOPLE+TROVES+[GATE,CRYPT]:
			if at.distance_to(target)<58:
				clear = false
		if not clear:
			continue
		match rng.randi_range(0,10):
			0: column(at)
			1: pond(at)
			2,3: rock(at,12)
			4,5: bush(at)
			_: fern(at)

func on_stone(at: Vector2) -> bool:
	# Decorative trail stones are painted into soil. Only the plaza is paved.
	var axes := Vector2(PLAZA_RADIUS,roundi(PLAZA_RADIUS*PLAZA_ASPECT))
	return ((at-HOME)/axes).length_squared()<=1.0

func plaza():
	for ring in [PLAZA_RADIUS,133,128,115]:
		oval(HOME,ring,roundi(ring*PLAZA_ASPECT),Color("34313a") if ring in [PLAZA_RADIUS,128] else Color("86705d"))
	for y in range(-96,97):
		for x in range(-132,133):
			var p := Vector2(x,y/PLAZA_ASPECT)
			var r := p.length()
			if r>131:
				continue
			var band := floori(r/11)
			var n := (band+1)*5
			var s := (p.angle()/TAU+0.5)*n+0.5*(band%2)
			var tone := 0.08*sin(floor(s)*22.1+band*75.0)
			var c := Color("70605a") if band not in [2,9,11] else Color("a48a67")
			c = c.lightened(tone)
			if fposmod(r,11)<1.5 or fposmod(s,1)<0.11:
				c = Color("312a34")
			elif fposmod(r,11)<3:
				c = c.lightened(0.16)
			im.set_pixelv(Vector2i(HOME)+Vector2i(x,y),c)
	for i in 410:
		var p := HOME+Vector2.from_angle(rng.randf()*TAU)*Vector2(127,95)*sqrt(rng.randf())
		box(p,2,1,Color("4a393c"))
		if i%18==0:
			twig(p,p+Vector2(3,-4),1,Color("382f37"))
			twig(p+Vector2(3,-4),p+Vector2(-2,-6),1,Color("382f37"))
	for i in 30:
		var p := HOME+Vector2.from_angle(i*TAU/30)*Vector2(147,111)
		if absf(p.x-HOME.x)>36 and absf(p.y-HOME.y)>28:
			if i%3==1:
				column(p)
			else:
				bush(p)
	shade(HOME,20,6)
	for i in 12:
		var p := HOME+Vector2.from_angle(i*TAU/12)*Vector2(15,7)
		rock(p,4)
	for side in [-1,1]:
		twig(HOME+Vector2(-10,side*4),HOME+Vector2(10,-side*4),4,Color("572b22"))

func add_details():
	var rr := RandomNumberGenerator.new()
	rr.seed = 921
	for i in range(1,road.size(),3):
		var p := road[i]+Vector2.from_angle(rr.randf()*TAU)*56
		if p.distance_to(HOME)<148 or p.distance_to(CRYPT)<74:
			continue
		var prop := Sprite2D.new()
		var lantern := i%4==0
		if lantern:
			prop.texture = Art.icon(["...###...","..#byb#..",".#######.",".#oywyo#.",".#oywyo#.",".#oywyo#.",".#######.","...#b#...","..#####.."],"pathlight")
		else:
			prop.texture = Art.icon(["...###........","..#ggT#.......",".#gTgTT#..##..","#TTTTgt#.#gT#.","..#g#...#TgTt#","..#T#....#g#..","..#t#....#T#.."],"mushrooms")
		prop.material = Night.unlit()
		prop.position = p
		prop.scale = Vector2.ONE*1.28
		add_child(prop)
		var tint := Color("ffb34e") if lantern else Color("4bffcc")
		Night.light(self,p,78 if lantern else 45,tint,1.25)
		Art.glow(self,p,Color(tint,0.43),32)
	Night.light(self,HOME,180,Color("ffcea0"),0.47)
	hearth = Night.light(self,HOME-Vector2(0,7),85,Color("ff933b"),1.05)
	Night.motes(self,HOME-Vector2(0,8),true)
	var fire := Sprite2D.new()
	fire.texture = Art.icon([".......r......","......ro......","......ro..r...","..r..rooo.r...","..or.royoro...","..rooooyyoo.r.",".rooyoyyyoyro.",".ooyyoywyyyo..",".royyywwyyoo..","..ooywwwyyo...","...royyyoor..."],"bonfire")
	fire.scale = Vector2.ONE*1.65
	fire.position = HOME-Vector2(0,8)
	fire.material = Night.unlit()
	add_child(fire)
	campfire = fire
	fireflies = Night.motes(self,HOME,false)

# Keep the same random sequence, roots and ground shadows as the original map.
# Crop each tree before packing it. No physics nodes are created for the art.
func paint_forest(roots: Array[Vector2]):
	var ground := im
	var positions := PackedVector2Array()
	var images: Array[Image] = []
	for p in roots:
		if p.distance_to(GATE)<101 or p.distance_to(CRYPT)<104:
			continue
		if rng.randf()<0.14:
			rock(p,22)
			continue
		var species := rng.randi_range(0,3)
		match species:
			0: shade(p,20,5)
			1: shade(p,14,4)
			_:
				shade(p,26,7)
				oval(p,28,8,Color("0a1420"))
		var stamp := Image.create(TREE_SIZE.x,TREE_SIZE.y,false,Image.FORMAT_RGBA8)
		im = stamp
		tree(Vector2(TREE_ORIGIN)+(p-p.floor()),species)
		im = ground
		positions.append(p)
		images.append(stamp)
	pack_trees(positions,images)

# Opaque pixel art only needs the frontmost tree at each world pixel. Mask out
# hidden pixels in reverse Y order so overlapping 40% crowns don't stack.
func pack_trees(positions: PackedVector2Array,images: Array[Image]):
	var covered := Image.create(im.get_width(),im.get_height(),false,Image.FORMAT_RGBA8)
	var blank := Image.create(TREE_SIZE.x,TREE_SIZE.y,false,Image.FORMAT_RGBA8)
	blank.fill(Color.TRANSPARENT)
	var whole := Rect2i(Vector2i.ZERO,blank.get_size())
	var page := Image.create(SHEET_SIZE,SHEET_SIZE,false,Image.FORMAT_RGBA8)
	var sheet := TreeSheet.new()
	var cursor := Vector2i.ZERO
	var row_height := 0
	for i in range(positions.size()-1,-1,-1):
		var p := positions[i]
		var stamp := images.pop_back() as Image
		var corner := Vector2i(p.floor())-TREE_ORIGIN
		var mask := covered.get_region(Rect2i(corner,whole.size))
		stamp.blit_rect_mask(blank,mask,whole,Vector2i.ZERO)
		var used := stamp.get_used_rect()
		if not used.has_area():
			continue
		covered.blit_rect_mask(stamp,stamp,used,corner+used.position)
		if cursor.x+used.size.x>SHEET_SIZE:
			cursor = Vector2i(0,cursor.y+row_height+1)
			row_height = 0
		if cursor.y+used.size.y>SHEET_SIZE:
			finish_sheet(sheet,page,SHEET_SIZE)
			sheet = TreeSheet.new()
			page = Image.create(SHEET_SIZE,SHEET_SIZE,false,Image.FORMAT_RGBA8)
			cursor = Vector2i.ZERO
			row_height = 0
		page.blit_rect(stamp,used,cursor)
		var art := TreeArt.new()
		art.root = p
		art.offset = p.floor()-p+Vector2(used.position-TREE_ORIGIN)
		art.region = Rect2i(cursor,used.size)
		art.sheet = sheet
		var cell := tree_cell(p)
		if not forest_cells.has(cell):
			forest_cells[cell] = []
		forest_cells[cell].append(art)
		cursor.x += used.size.x+1
		row_height = maxi(row_height,used.size.y)
	finish_sheet(sheet,page,cursor.y+row_height)

func finish_sheet(sheet: TreeSheet,page: Image,height: int):
	page.crop(SHEET_SIZE,height)
	sheet.mask.create_from_image_alpha(page)
	sheet.texture = ImageTexture.create_from_image(page)

func tree_cell(at: Vector2) -> Vector2i:
	return Vector2i((at/TREE_CELL).floor())

func bind_forest(actors: Node2D,hero: CharacterBody2D):
	actor_layer = actors
	local_player = hero
	update_cells(tree_cell(hero.position))
	visibility_changed.connect(reset_canopies)

func reset_canopies():
	for sprite in fading:
		if is_instance_valid(sprite):
			sprite.modulate.a = 1.0
	fading.clear()

# Nested Y-sorting puts both players and all visible trees in one depth order.
# Only the camera neighbourhood needs sprite nodes, even on a very large map.
func update_cells(center: Vector2i):
	if center==last_cell:
		return
	last_cell = center
	var nearby := Rect2i(center-Vector2i(2,2),Vector2i(5,5))
	for key in visible_cells.keys():
		if not nearby.has_point(key):
			var old: Node2D = visible_cells[key]
			for sprite in old.get_children():
				fading.erase(sprite)
			old.hide()
			old.queue_free()
			visible_cells.erase(key)
	for y in range(nearby.position.y,nearby.end.y):
		for x in range(nearby.position.x,nearby.end.x):
			var key := Vector2i(x,y)
			if visible_cells.has(key) or not forest_cells.has(key):
				continue
			var group := Node2D.new()
			group.y_sort_enabled = true
			actor_layer.add_child(group)
			visible_cells[key] = group
			for art: TreeArt in forest_cells[key]:
				var sprite := Sprite2D.new()
				sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				sprite.texture = art.sheet.texture
				sprite.region_enabled = true
				sprite.region_rect = Rect2(art.region)
				sprite.centered = false
				sprite.offset = art.offset
				sprite.position = art.root
				group.add_child(sprite)

func covers_body(art: TreeArt,body: Rect2i) -> bool:
	var top_left := Vector2i((art.root+art.offset).round())
	var area := Rect2i(top_left,art.region.size).intersection(body)
	if not area.has_area():
		return false
	var start := area.position-top_left+art.region.position
	for y in range(start.y,start.y+area.size.y):
		for x in range(start.x,start.x+area.size.x):
			if art.sheet.mask.get_bit(x,y):
				return true
	return false

func update_canopies(delta: float):
	for sprite in fading:
		fading[sprite] = 1.0
	if local_player.is_multiplayer_authority() and local_player.is_visible_in_tree():
		var feet := local_player.position
		var body: Sprite2D = local_player.body
		var bounds := (body.transform*body.get_rect()).grow(-2.0)
		var rect := Rect2i((feet+bounds.position).floor(),bounds.size.ceil())
		# Only roots to the south can draw over this player.
		var first := tree_cell(feet-Vector2(56,0))
		var last := tree_cell(feet+Vector2(56,94))
		for y in range(first.y,last.y+1):
			for x in range(first.x,last.x+1):
				var key := Vector2i(x,y)
				if not visible_cells.has(key):
					continue
				var trees: Array = forest_cells[key]
				for i in trees.size():
					var art: TreeArt = trees[i]
					if feet.y>=art.root.y or absf(feet.x-art.root.x)>56:
						continue
					if covers_body(art,rect):
						fading[visible_cells[key].get_child(i)] = 0.4
	for sprite in fading.keys():
		var target: float = fading[sprite]
		var alpha := lerpf(sprite.modulate.a,target,1.0-exp(-18.0*delta))
		if absf(alpha-target)<0.005:
			alpha = target
			if target==1.0:
				fading.erase(sprite)
		sprite.modulate.a = alpha

func paint():
	im = Image.create(3072,2304,false,Image.FORMAT_RGBA8)
	im.fill(Color("0b1620"))
	for p in road:
		oval(p,104,104,Color("19332e"))
	for p in SITES:
		oval(p,175,175,Color("16332e"))
	for p in road:
		oval(p,35,33,Color("2b4036"))
	for route in ROUTES:
		for i in range(1,route.size()):
			var a: Vector2 = route[i-1]
			var b: Vector2 = route[i]
			for j in 72:
				var t := j/71.0
				var v := a.lerp(b,t)+a.direction_to(b).orthogonal()*sin(t*TAU)*18
				oval(v,22,21,Color("3b3535"))
				oval(v,17,16,Color("503f37"))
	for p in SITES+PEOPLE.slice(2)+[GATE,CRYPT,HOME]:
		oval(p,110,82,Color("273333"))
		oval(p,98,72,Color("403436"))
	for p in TROVES:
		oval(p,47,36,Color("333835"))
	undergrowth()
	var forest: Array[Vector2] = []
	for i in rim.size():
		var edge := rim[i]-rim[i-1]
		var normal := edge.orthogonal().normalized()
		if Geometry2D.is_point_in_polygon(rim[i-1]+edge*0.5+normal*2,rim):
			normal = -normal
		for j in ceili(edge.length()/19.0):
			var p := rim[i-1]+edge*j/ceili(edge.length()/19.0)
			forest.append(p+normal*24)
	for i in 4500:
		var p := Vector2(rng.randi_range(66,3006),rng.randi_range(90,2220))
		if im.get_pixelv(Vector2i(p)).r<0.06 and not Geometry2D.is_point_in_polygon(p,rim):
			forest.append(p)
	forest.sort_custom(func(a,b): return a.y<b.y)
	paint_forest(forest)
	for i in 84000:
		var p := Vector2(rng.randi_range(6,3060),rng.randi_range(7,2290))
		var c := im.get_pixelv(Vector2i(p))
		box(p,rng.randi_range(2,7),2,c.lightened(0.067) if i%3 else c.darkened(0.24))
		if c.g>c.b and c.g>c.r and i%2==0:
			box(p-Vector2(0,3),1,4,Color("346749"))
			box(p+Vector2(2,-2),1,3,Color("264c3b"))
			if i%14==0:
				box(p-Vector2(1,4),3,2,Color("ffab64") if i%4 else Color("5bcca3"))
	for i in SITES.size():
		for j in 29:
			var p: Vector2 = SITES[i]+Vector2.from_angle(TAU*j/29)*Vector2(94,67)
			if j%7>1:
				rock(p,6)
				box(p-Vector2(2,4),4,2,HUES[i])
	plaza()
	atlas = ImageTexture.create_from_image(im)
	im = null

func _process(delta):
	clock += delta
	hearth.energy = 0.71+0.13*sin(clock*13)+0.08*cos(clock*29)
	campfire.scale.y = 1.64+0.19*sin(clock*16)
	campfire.flip_h = int(clock*7)%2==1
	var view := get_viewport().get_camera_2d()
	if view:
		fireflies.position = view.global_position
		if actor_layer and is_visible_in_tree():
			update_cells(tree_cell(view.global_position))
			update_canopies(delta)
	queue_redraw()

func _draw():
	var focus := get_viewport().get_camera_2d()
	var eye := focus.global_position if focus else HOME
	for p in lamps:
		draw_rect(Rect2(p-Vector2(3,13),Vector2(6,16)),Color("160f1e"))
		draw_rect(Rect2(p-Vector2(2,12),Vector2(2,14)),Color("875435"))
		draw_rect(Rect2(p-Vector2(5,16),Vector2(10,6)),Color("bb6530"))
		draw_rect(Rect2(p-Vector2(3,20+sin(clock*12+p.x)*2),Vector2(6,9)),Color("ff981e"))
		draw_rect(Rect2(p-Vector2(2,17),Vector2(4,5)),Color("fff5a6"))
	for p in flies:
		if absf(eye.x-p.x)>260 or absf(eye.y-p.y)>160:
			continue
		var at := p+Vector2(sin(clock+p.y),cos(clock*1.7+p.x))*6
		var a := 0.5+0.45*sin(clock*2+p.y)
		draw_circle(at,4,Color(0.32,1,0.65,a*0.14))
		draw_rect(Rect2(at.round(),Vector2(2,2)),Color(0.65,1,0.64,a))
