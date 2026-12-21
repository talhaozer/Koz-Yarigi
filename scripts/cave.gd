extends Node2D

const Art = preload("res://scripts/art.gd")
const TORCHES = [Vector2(112,20),Vector2(368,20),Vector2(14,142),Vector2(466,142),Vector2(136,250),Vector2(344,250)]
const CRYSTAL = [
	"......#g#.....",
	".....#wgT#....",
	".....#wgT#.#g#",
	".#g#.#gTt##gT#",
	"#wgT##gTt#gTt#",
	".#gTt#gTt#Tt#.",
	".#gTt#Ttt#Tt#.",
	"..#Tt#Ttttt#..",
	"...#tvttvv#...",
	"....######...."]
var rng := RandomNumberGenerator.new()
var lights: Array[Sprite2D] = []
var clock := 0.0

func box(im: Image,x: int,y: int,w: int,h: int,c: String):
	im.fill_rect(Rect2i(x,y,w,h),Color(c))

func _ready():
	rng.seed = 214
	var im := Image.create(496,286,false,Image.FORMAT_RGBA8)
	im.fill(Color("392532"))
	for i in 1900:
		var x := rng.randi_range(0,493)
		var y := rng.randi_range(0,283)
		var w := rng.randi_range(3,16)
		var h := rng.randi_range(2,7)
		var c := ["412b36","3e2934","35232f","452d36"][rng.randi()%4] as String
		box(im,x,y,w,h,c)
		box(im,x+2,y-1,maxi(1,w-4),h+2,c)
	for i in 650:
		var x := rng.randi_range(0,493)
		var y := rng.randi_range(0,283)
		var w := rng.randi_range(1,4)
		box(im,x,y,w,2,"2c1b2b")
		box(im,x,y,w,1,"62404a")
	for y in 286:
		for x in 496:
			var d := mini(mini(x,495-x),mini(y,285-y))
			if d < 46:
				im.set_pixel(x,y,im.get_pixel(x,y).darkened((46-d)*0.013))
	for row in [0,1]:
		for x in range(-10,496,18):
			for side in [0,1]:
				rock(im,x+rng.randi_range(-3,3), (18-row*16 if side==0 else 251+row*16))
		for y in range(-6,286,16):
			rock(im,10-row*17,y)
			rock(im,465+row*17,y)
	var ground := Sprite2D.new()
	ground.centered = false
	ground.show_behind_parent = true
	ground.position = Vector2(-8,-8)
	ground.texture = ImageTexture.create_from_image(im)
	add_child(ground)
	for p in [Vector2(44,23),Vector2(230,19),Vector2(430,23),Vector2(14,77),Vector2(464,199),Vector2(65,249),Vector2(405,248)]:
		Art.glow(self,p,Color("20c5cb95"),53)
		for j in 2:
			var gem := Sprite2D.new()
			gem.texture = Art.icon(CRYSTAL,"gem")
			gem.position = p + Vector2(j*10,j*3)
			gem.scale = Vector2.ONE*(1.5-j*0.7)
			add_child(gem)
	for p in TORCHES:
		lights.append(Art.glow(self,p,Color("ff8621cc"),78))
	for rect in [Rect2(0,0,480,29),Rect2(0,243,480,27),Rect2(0,0,21,270),Rect2(459,0,21,270)]:
		var wall := StaticBody2D.new()
		wall.collision_layer = 1
		wall.collision_mask = 6
		wall.position = rect.get_center()
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		col.shape = shape
		wall.add_child(col)
		add_child(wall)

func rock(im: Image,x: int,y: int):
	var w := rng.randi_range(18,25)
	var h := rng.randi_range(14,19)
	var c := "493044" if rng.randf()<0.5 else "38263c"
	box(im,x-1,y+2,w+2,h,"160f21")
	box(im,x+2,y,w-4,h+4,"160f21")
	box(im,x,y+4,w,h-4,"26192e")
	box(im,x+2,y+2,w-4,h-5,c)
	box(im,x+4,y+1,w-9,2,"775062")
	box(im,x+2,y+3,3,3,"624056")
	box(im,x+w-7,y+7,5,h-8,"2c1e32")

func _process(delta):
	clock += delta
	for i in lights.size():
		lights[i].scale = Vector2.ONE*(1.6+0.09*sin(clock*14+i)+0.05*sin(clock*23+i))
	queue_redraw()

func _draw():
	for p in TORCHES:
		var n := roundi(sin(clock*16+p.x)*2)
		draw_rect(Rect2(p+Vector2(-2,0),Vector2(4,9)),Color("27152a"))
		draw_rect(Rect2(p+Vector2(-4,-2),Vector2(8,3)),Color("703533"))
		draw_rect(Rect2(p+Vector2(-3,-8+n),Vector2(6,6-n)),Color("ff671d"))
		draw_rect(Rect2(p+Vector2(-1+n,-11+n),Vector2(2,6)),Color("ffae29"))
		draw_rect(Rect2(p+Vector2(-1,-6),Vector2(3,4)),Color("fff8ad"))
	for i in 46:
		var p := Vector2(fposmod(i*73+sin(clock+i)*5,480),fposmod(31*i-clock*(3+i%5),270))
		draw_rect(Rect2(p,Vector2.ONE),Color(1,0.72,0.36,0.42+0.3*sin(i+clock*2)))
