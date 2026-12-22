extends Area2D
const Art = preload("res://scripts/art.gd")
var clock := 0.0

func _ready():
	var rng := RandomNumberGenerator.new()
	rng.seed = 247
	var stone := Image.create(136,85,false,Image.FORMAT_RGBA8)
	for y in 80:
		for x in 136:
			var p := Vector2(x-68,y-74)
			var edge := p.length()+sin(x*0.32)*4+cos(y*0.37)*2
			if edge<68:
				var c := Color("181929")
				if absf(p.x)<23+sin(y*0.26)*2 and p.y>-27-sqrt(maxf(0,529-p.x*p.x)):
					c = Color("060511").lerp(Color("772029"),pow(y/82.0,7))
				elif edge<66:
					var slab := floori(y/11.0)
					var offset := (x+slab*9)%19
					c = Color(["292839","373544","433e4c","252535"][(slab+floori((x+slab*9)/19.0))%4])
					if offset<2 or y%11<2:
						c = Color("151622")
					elif y%11==2:
						c = Color("535165") if edge<54 else Color("357156")
				stone.set_pixel(x,y,c)
	for i in 42:
		var x := rng.randi_range(8,126)
		var y := roundi(78-sqrt(4200-pow(x-68,2)))
		stone.fill_rect(Rect2i(x,y,2,rng.randi_range(4,20)),Color("23513f"))
	var sprite := Sprite2D.new()
	sprite.texture = ImageTexture.create_from_image(stone)
	sprite.position.y = -36
	sprite.show_behind_parent = true
	add_child(sprite)
	for x in [-29,29]:
		preload("res://scripts/night.gd").light(self,Vector2(x,-14),91,Color("ff714b"),1.45)
		Art.glow(self,Vector2(x,-14),Color("ff3917b0"),38)
		Art.sparks(self,Color("ff5212"),12).position = Vector2(x,-14)
	Art.glow(self,Vector2(0,-6),Color("dd131454"),65)

func _process(delta):
	clock += delta
	queue_redraw()

func _draw():
	for x in [-29,29]:
		draw_rect(Rect2(x-3,-15,6,16),Color("45212a"))
		draw_rect(Rect2(x-4,-21+sin(clock*13+x)*2,8,9),Color("fa4d1b"))
		draw_rect(Rect2(x-2,-18,4,5),Color("ffcd59"))
