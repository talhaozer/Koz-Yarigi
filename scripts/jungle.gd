extends Node2D
const Art = preload("res://scripts/art.gd")
const HOME = Vector2(1536,1152)
const GATE = HOME+Vector2(790,-793)
const SITES = [HOME+Vector2(-855,-297),HOME+Vector2(949,-241),HOME+Vector2(840,493),HOME+Vector2(-790,487),HOME+Vector2(-775,-774)]
const PEOPLE = [HOME+Vector2(-56,-17),HOME+Vector2(56,-17),HOME+Vector2(-1170,35),HOME+Vector2(1160,111),HOME+Vector2(-250,808)]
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
	[N,TROVES[6],HOME+Vector2(-505,-767),SITES[4]],
	[N,TROVES[2]],[HOME+Vector2(-257,-20),TROVES[0]],
	[HOME+Vector2(399,499),TROVES[4]],[E,TROVES[7]]]
static var atlas: Texture2D
static var rim := PackedVector2Array()
var rng := RandomNumberGenerator.new()
var im: Image
var clock := 0.0
var lamps := [HOME+Vector2(-95,-35),HOME+Vector2(95,-35)]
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
	for p in PEOPLE.slice(2)+[GATE]:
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
	for p in lamps:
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

func tree(p: Vector2,large: bool):
	var trunk := 28 if large else 7
	var rad := 23 if large else 13
	oval(p,rad+5,8,Color("0a1420"))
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
		if large and j%2==0:
			var len := rng.randi_range(10,29)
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
	oval(p,r+1,r,Color("0b1221"))
	oval(p-Vector2(1,2),r-1,r-2,Color("293043"))
	oval(p-Vector2(2,r*0.6),r-3,r/3,Color("485165"))
	box(p-Vector2(r-1,r-1),r,3,Color("3c7157"))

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
	for p in SITES+PEOPLE.slice(2)+[GATE,HOME]:
		oval(p,110,82,Color("273333"))
		oval(p,98,72,Color("403436"))
	for p in TROVES:
		oval(p,47,36,Color("333835"))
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
	for p in forest:
		if p.distance_to(GATE)<101:
			continue
		if rng.randf()<0.14:
			rock(p,22)
		else:
			tree(p,true)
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
	for i in 10:
		var p := HOME+Vector2.from_angle(TAU*i/10)*Vector2(51,33)
		oval(p,7,4,Color("2b2831"))
		oval(p-Vector2(1,2),6,3,Color("69595a"))
		box(p-Vector2(3,3),5,1,Color("968173"))
	atlas = ImageTexture.create_from_image(im)
	im = null

func _process(delta):
	clock += delta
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
