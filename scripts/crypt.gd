extends Node2D
const Night = preload("res://scripts/night.gd")
const Vision = preload("res://scripts/crypt_vision.gd")
var vision := Vision.new()
const Arch = preload("res://scripts/arch.gd")
const TILE = 16
const SIZE = Vector2i(80,66)
const CENTERS = [Vector2(640,880),Vector2(640,544),Vector2(208,544),Vector2(1072,544),Vector2(208,176),Vector2(640,176),Vector2(1072,176),Vector2(208,880),Vector2(1072,880)]
const LINKS = [[0,1],[1,2],[1,3],[2,4],[1,5],[3,6],[2,7],[3,8]]
const NAMES = ["Eşik","Zincir Salonu","Mezar Odası","Kara Ocak","Batı Mahzeni","Gece Tapınağı","Kırık Taht","Kayıp Arşiv","Kuyu"]
const CHESTS = [Vector2(111,117),Vector2(1190,931),Vector2(106,956),Vector2(745,112)]
const SPAWN = Vector2(640,880)
const EXIT = Vector2(640,979)
var door := Arch.new()
var rim := PackedVector2Array()
var rooms: Array[Rect2] = []
var passages: Array[Rect2] = []
var routes := AStarGrid2D.new()
var floor_map := Image.create(80,66,false,Image.FORMAT_RGBA8)
var revealed := Image.create(80,66,false,Image.FORMAT_RGBA8)
var fog: ImageTexture
var last := Vector2i(-1,-1)
var lamps: Array[Vector2] = []
var exposed: Array[Vector2] = []
var clock := 0.0
var rng := RandomNumberGenerator.new()
var im: Image

func connect_floor(rect: Rect2):
	var poly := PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)])
	if rim.is_empty():
		rim = poly
	else:
		rim = Geometry2D.merge_polygons(rim,poly)[0]
	floor_map.fill_rect(Rect2i(rect.position/TILE,rect.size/TILE),Color("807799"))

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rng.seed = 3691
	for center in CENTERS:
		rooms.append(Rect2(center-Vector2(144,112),Vector2(288,224)))
	connect_floor(rooms[0])
	for pair in LINKS:
		var a: Vector2 = CENTERS[pair[0]]
		var b: Vector2 = CENTERS[pair[1]]
		var passage := Rect2(a.min(b)-Vector2(48,48),(a-b).abs()+Vector2(96,96))
		passages.append(passage)
		connect_floor(passage)
		connect_floor(rooms[pair[1]])
	build_routes()
	var wall := StaticBody2D.new()
	var fence := CollisionPolygon2D.new()
	fence.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
	fence.polygon = rim
	wall.add_child(fence)
	add_child(wall)
	var stone := paint()
	fog = ImageTexture.create_from_image(revealed)
	door.returning = true
	door.position = EXIT
	add_child(door)
	add_child(vision)
	vision.setup(rim,floor_map,stone)
	vision.view_changed.connect(update_lamps)

func contains(p: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO,SIZE).has_point(p) and floor_map.get_pixelv(p).a>0

func known(p: Vector2) -> bool:
	var cell := Vector2i(p/TILE)
	return contains(cell) and revealed.get_pixelv(cell).a>0

func explore(p: Vector2):
	var cell := Vector2i(p/TILE)
	if cell==last or (last.x<0 and cell==Vector2i(SPAWN/TILE)):
		return
	last = cell
	for y in range(-6,7):
		for x in range(-6,7):
			var v := cell+Vector2i(x,y)
			if x*x+y*y<=36 and contains(v):
				revealed.set_pixelv(v,floor_map.get_pixelv(v))
	fog.update(revealed)

func safe_center(p: Vector2,hero: Vector2,margin: float) -> Vector2:
	var best := SPAWN
	var score := INF
	for room: Rect2 in rooms+passages:
		var pad := Vector2.ONE*minf(margin,minf(room.size.x,room.size.y)*0.5)
		var target := p.clamp(room.position+pad,room.end-pad)
		var d := p.distance_to(target)+hero.distance_to(target)*0.4
		if d<score:
			score = d
			best = target
	return best

func box(x: int,y: int,w: int,h: int,c: Color):
	im.fill_rect(Rect2i(x,y,w,h),c)

# Each inlay is baked into the stone once. The shapes also distinguish rooms in low light.
const SEALS = [
	["...#...","..###..",".#.#.#.","#..#..#","...#...","...#...","..###.."],
	[".##....","#..#...","#..##..",".##.##.","..##..#","...#..#","....##."],
	[".#####.","#.....#","#.....#","#.###.#","#..#..#","#..#..#","#######"],
	["...#...","..##.#.",".###.##","###...#","#..#..#","#.###.#",".#####."],
	["..###..",".#...#.","#.#.#.#","#.....#",".#####.","..#.#..",".#####."],
	["...#...",".#...#.","..###..","#.#.#.#","..###..",".#...#.","...#..."],
	["...#...","#..#..#","##.#.##","#.###.#",".#...#.",".#####.",".#####."],
	["###.###","#..#..#","#..#..#","#..#..#","#..#..#","#######","...#..."],
	["..###..",".#...#.","#..#..#","#.###.#","#..#..#",".#...#.","..###.."]
]
const INK = ["94afaf","bca486","ba818d","d57849","7aafa8","ab94e8","cb9b68","7b9cc4","6aaebf"]

func decorate(center: Vector2,room: int):
	var ink := Color(INK[room])
	var cx := int(center.x)
	var cy := int(center.y)
	# Threadbare runners and inset metal along the walking axis.
	if room in [0,5,6,7]:
		var velvet := Color("62293e") if room in [0,6] else Color("372f60")
		for y in range(-108,107):
			var trim := rng.randi_range(0,3)
			box(cx-28+trim,cy+y,56-trim*2,1,velvet.darkened(rng.randf_range(0.03,0.28)))
			for s: int in [-1,1]:
				box(cx+s*22,cy+y,2,1,ink.darkened(0.38))
				if abs(y)%8<4:
					box(cx+s*19,cy+y,1,1,ink.darkened(0.32))
	for y in range(-29,30):
		var w := roundi(36*sqrt(1.0-y*y/900.0))
		box(cx-w,cy+y,2*w,1,ink.darkened(0.36))
		box(cx-w+2,cy+y,2*w-4,1,Color("1c192e"))
		box(cx-w+5,cy+y,2*w-10,1,ink.darkened(0.72))
	for y in 7:
		for x in 7:
			if SEALS[room][y][x]=="#":
				box(cx-17+x*5,cy-13+y*4,5,4,ink.darkened(0.24))
				box(cx-17+x*5,cy-13+y*4,4,1,ink)
	for s: int in [-1,1]:
		# Hanging chains with alternating links, and rubble below the brackets.
		var x := cx+s*68
		var links := rng.randi_range(6,10)
		for j in links:
			var y := cy-145+j*5
			var half := 2 if j%2==0 else 1
			box(x-half-1,y,2*half+3,8,Color("10101a"))
			box(x-half,y,2*half+1,7,Color("797386"))
			box(x-half+1,y+1,2*half-1,4,Color("211e31"))
			box(x-half,y,1,3,Color("bdb6b4"))
		for j in 17:
			var px := cx+s*rng.randi_range(55,136)
			var py := cy-rng.randi_range(55,105)
			var w := rng.randi_range(2,9)
			box(px,py+1,w+2,4,Color("1c1926"))
			box(px,py,w,3,Color("6b6574") if j%4 else ink.darkened(0.3))
			box(px,py,w-1,1,Color("958888"))
		if room in [2,4,7]:
			# Staggered stone sarcophagi or shelves in the archive.
			var px := cx+78*s
			for j in 2:
				var py := cy-54+70*j
				box(px-12,py,26,42,Color("191729"))
				box(px-10,py+2,21,34,Color("4a3942") if room==7 else Color("575166"))
				box(px-9,py+3,19,2,Color("9d8e88"))
				if room==7:
					for k in 3:
						for b in 5:
							box(px-8+b*3,py+7+10*k,2,7,Color(["a2524b","cca464","568595"][(b+k)%3]))
				else:
					box(px-1,py+9,3,18,ink.darkened(0.22))
					box(px-6,py+13,13,3,ink.darkened(0.22))

func paint() -> Texture2D:
	im = Image.create(1280,1056,false,Image.FORMAT_RGBA8)
	im.fill(Color("060513"))
	for y in SIZE.y:
		for x in SIZE.x:
			var v := Vector2i(x,y)
			if not contains(v):
				continue
			var a := x*TILE
			var b := y*TILE
			var c := Color("656071").darkened(rng.randf_range(0.16,0.46))
			box(a,b,16,16,Color("19192b"))
			box(a+1,b,15,15,c)
			box(a+1,b,14,1,c.lightened(0.15))
			box(a+1,b+13,15,2,c.darkened(0.26))
			for i in 6:
				box(a+rng.randi_range(1,12),b+rng.randi_range(2,13),3,1,c.darkened(0.25))
			if rng.randf()<0.23:
				for j in 10:
					box(a+5+j/2+roundi(sin(j*1.3)*2),b+j,2,1,Color("262037"))
			for dir in [Vector2i.UP,Vector2i.DOWN,Vector2i.RIGHT,Vector2i.LEFT]:
				if contains(v+dir):
					continue
				floor_map.set_pixelv(v,Color("d0b79c"))
				if dir==Vector2i.UP:
					box(a,b-45,16,45,Color("161226"))
					for k in 4:
						var stone := Color("55546a").darkened(rng.randf_range(0,0.38))
						box(a,b-40+10*k,15,9,stone)
						box(a,b-40+10*k,14,1,stone.lightened(0.17))
					if x%9 in [0,1,2]:
						box(a,b-34,16,27,Color("0a0a16"))
						for j in 3:
							box(a+5*j,b-34,3,27,Color("4b495b"))
							box(a+5*j,b-34,1,27,Color("8d8193"))
						box(a,b-12,16,2,Color("95817a"))
				else:
					box(a+16*dir.x,b+16*dir.y,16,16,Color("232039"))
					box(a+16*dir.x,b+16*dir.y,15,3,Color("615d77"))
	for i in CENTERS.size():
		var center: Vector2 = CENTERS[i]
		decorate(center,i)
		for side in [-1,1]:
			var pos := center+Vector2(96*side,-92)
			lamps.append(pos)
			Night.light(self,pos-Vector2(0,8),102,Color("ff9b53"),1.52)
			var x: int = int(center.x)+side*126
			var y := int(center.y)+42
			for j in 3:
				box(x-10,y+6,23,5,Color("171525"))
				for k in 6:
					var h := rng.randi_range(8,21)
					box(x-9+3*k,y+7-h,3,h,Color("825033") if k%2==0 else Color("5a3631"))
				box(x-10,y-1,20,3,Color("232535"))
				box(x-8,y,14,1,Color("a6a4a0"))
				x -= side*12
				y += 13
		for j in 16:
			var p := center+Vector2.from_angle(j*TAU/16)*Vector2(51,39)
			box(p.x-5,p.y,10,5,Color("302636"))
			box(p.x-3,p.y,6,2,Color("987167"))
	for pair in LINKS:
		# A bracket recessed to one side of each threshold. Only rays
		# that clear the jamb reach the passage, even from a hidden flame.
		var end: Vector2 = CENTERS[pair[1]]
		var back := end.direction_to(CENTERS[pair[0]])
		var lateral := back.orthogonal()
		var source := end+back*(103 if back.x!=0 else 68)+lateral*66
		lamps.append(source+Vector2(0,8))
		Night.light(self,source,182,Color("ff9136"),2.0)
		var mid: Vector2 = (CENTERS[pair[0]]+CENTERS[pair[1]])/2
		var n: Vector2 = CENTERS[pair[0]].direction_to(CENTERS[pair[1]]).orthogonal()
		for side in [-1,1]:
			var p: Vector2 = mid+n*43*side
			box(p.x-5,p.y-14,11,21,Color("322d44"))
			box(p.x-6,p.y-15,13,4,Color("83728f"))
			box(p.x-2,p.y-9,4,10,Color("79cdd9"))
			Night.light(self,p,52,Color("60b8e9"),0.76)
	# Local regions keep distant lamps out of the per-item light budget
	# of the Compatibility renderer. All regions share the same texture.
	var stone := ImageTexture.create_from_image(im)
	const STEP = 64
	for y in range(0,im.get_height(),STEP):
		for x in range(0,im.get_width(),STEP):
			var bg := Sprite2D.new()
			bg.texture = stone
			bg.centered = false
			bg.position = Vector2(x,y)
			bg.region_enabled = true
			bg.region_rect = Rect2(x,y,STEP,mini(STEP,im.get_height()-y))
			bg.show_behind_parent = true
			add_child(bg)
	im = null
	return stone

func _process(delta):
	clock += delta
	queue_redraw()

func update_lamps():
	exposed.clear()
	for p in lamps:
		var origin := p-Vector2(0,8)
		if vision.sees(origin):
			exposed.append(p)
	queue_redraw()

func _draw():
	for p in exposed:
		# The flame is a separate visual from its light. Occluding this
		# sprite must never turn off the light that reaches the passage.
		draw_circle(p+Vector2(0,4),5,Color("110f20b0"))
		draw_rect(Rect2(p-Vector2(3,6),Vector2(6,14)),Color("201829"))
		draw_rect(Rect2(p-Vector2(6,6),Vector2(12,3)),Color("d99b4c"))
		draw_rect(Rect2(p-Vector2(4,16+2*sin(clock*14+p.x)),Vector2(8,10)),Color("ff7424"))
		draw_rect(Rect2(p-Vector2(2,12),Vector2(4,6)),Color("fff3aa"))

# Keep one tile of clearance around the walls for the largest guardian.
func build_routes():
	routes.region = Rect2i(Vector2i.ZERO,SIZE)
	routes.cell_size = Vector2.ONE*TILE
	routes.offset = Vector2.ONE*TILE*0.5
	routes.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	routes.update()
	for y in SIZE.y:
		for x in SIZE.x:
			var cell := Vector2i(x,y)
			for offset in [Vector2i.ZERO,Vector2i(-1,-1),Vector2i(1,1),Vector2i(-1,1),Vector2i(1,-1)]:
				if not contains(cell+offset):
					routes.set_point_solid(cell,true)
					break

func route_cell(at: Vector2) -> Vector2i:
	var cell := Vector2i(at/TILE)
	var best := cell
	var distance := INF
	for y in range(-2,3):
		for x in range(-2,3):
			var test := cell+Vector2i(x,y)
			if routes.is_in_boundsv(test) and not routes.is_point_solid(test):
				var gap := at.distance_squared_to(routes.get_point_position(test))
				if gap<distance:
					distance = gap
					best = test
	return best

func route(start: Vector2,finish: Vector2) -> PackedVector2Array:
	var a := route_cell(start)
	var b := route_cell(finish)
	if not routes.is_in_boundsv(a) or not routes.is_in_boundsv(b):
		return PackedVector2Array()
	return routes.get_point_path(a,b)
