extends Area2D
const Night = preload("res://scripts/night.gd")
const Art = preload("res://scripts/art.gd")
var returning := false
var time := 0.0
var tint: Color
var lamp: PointLight2D

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	collision_layer = 0
	collision_mask = 2
	z_index = 1
	var collider := CollisionShape2D.new()
	collider.shape = CircleShape2D.new()
	collider.shape.radius = 40
	add_child(collider)
	tint = Color("ffe08d") if returning else Color("9c91ff")
	var im := Image.create(110,78,false,Image.FORMAT_RGBA8)
	for y in 74:
		for x in 110:
			var p := Vector2(x-55,minf(0,y-44))
			var r := p.length()
			var a := atan2(p.y,p.x)
			var c := Color("080617")
			if r>47:
				continue
			if r>23:
				var layer := floori((r-23)/9)
				var k := (a+PI)*5+layer*0.5 if y<44 else y/12.0
				c = Color(["72708b","424463","282746"][layer]).darkened(0.16*sin(floor(k)*11))
				if fposmod(r-23,9)<1.5 or fposmod(k,1)<0.09:
					c = Color("141429")
				elif fposmod(r-23,9)>7:
					c = c.lightened(0.16)
			else:
				c = c.lerp(tint,pow(y/74.0,6)*0.76)
				if y<38+sin(x)*3 and x%7<3:
					c = Color("65647e")
			im.set_pixel(x,y,c)
	for i in 4:
		im.fill_rect(Rect2i(25-i*4,68+i*2,60+i*8,2),Color("504c61") if i%2==0 else Color("878097"))
	var face := Sprite2D.new()
	face.texture = ImageTexture.create_from_image(im)
	face.position.y = -35
	face.show_behind_parent = true
	add_child(face)
	for side in [-1,1]:
		var at := Vector2(side*35,-24)
		Art.glow(self,at,Color(tint,0.38),26)
		Night.light(self,at,55,tint,0.76)
	lamp = Night.light(self,Vector2(0,-12),104,tint,0.92)
	Art.glow(self,Vector2(0,-5),Color(tint,0.31),52)
	var sigil := Sprite2D.new()
	sigil.texture = Art.icon(["....W....","...WTW...","..WT.TW..",".WT.W.TW.","..WT.TW..","...WTW...","....W...."],"door_seal")
	sigil.material = Night.unlit()
	sigil.modulate = tint
	sigil.position.y = -57
	sigil.scale = Vector2.ONE*1.7
	add_child(sigil)

func _process(delta):
	time += delta
	lamp.energy = 0.69+sin(time*3)*0.13
	queue_redraw()

func _draw():
	for side in [-1,1]:
		var p := Vector2(side*35,-24)
		draw_rect(Rect2(p+Vector2(-4,1),Vector2(8,10)),Color("17182d"))
		draw_rect(Rect2(p+Vector2(-6,0),Vector2(12,3)),Color("ce9862"))
		draw_rect(Rect2(p+Vector2(-3,-9+sin(time*14)*2),Vector2(6,9)),tint)
		draw_rect(Rect2(p+Vector2(-1,-5),Vector2(2,5)),Color.WHITE)
