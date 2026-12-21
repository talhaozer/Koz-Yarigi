extends Node2D
const Art = preload("res://scripts/art.gd")
var flames: Array[Vector2] = []
var time := 0.0

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rng := RandomNumberGenerator.new()
	rng.seed = 9871
	var im := Image.create(672,392,false,Image.FORMAT_RGBA8)
	im.fill(Color("191321"))
	for y in range(0,392,16):
		for x in range(-16 if y%32==0 else 0,672,32):
			var c := Color("302638").darkened(rng.randf_range(0,0.25))
			if y<48 or y>=344 or x<32 or x>=608:
				c = Color("493246").darkened(rng.randf_range(0,0.32))
			im.fill_rect(Rect2i(x+1,y,31,15),c)
			im.fill_rect(Rect2i(x+3,y,26,1),c.lightened(0.075))
			im.fill_rect(Rect2i(x+1,y+13,31,2),c.darkened(0.18))
			for j in 4:
				im.fill_rect(Rect2i(x+rng.randi_range(2,26),y+rng.randi_range(2,12),3,1),c.darkened(0.17))
	var floor_sprite := Sprite2D.new()
	floor_sprite.texture = ImageTexture.create_from_image(im)
	floor_sprite.position = Vector2(240,135)
	floor_sprite.show_behind_parent = true
	add_child(floor_sprite)
	for rect in [Rect2(-96,-61,672,45),Rect2(-96,286,672,45),Rect2(-96,-61,44,392),Rect2(532,-61,44,392)]:
		var wall := StaticBody2D.new()
		wall.position = rect.get_center()
		wall.collision_layer = 1
		wall.collision_mask = 6
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		col.shape = shape
		wall.add_child(col)
		add_child(wall)
	for y in [-22,295]:
		for x in [-12,114,240,366,492]:
			flames.append(Vector2(x,y))
	for x in [-60,540]:
		for y in [57,135,213]:
			flames.append(Vector2(x,y))
	for p in flames:
		Art.glow(self,p,Color("ff551dd9"),105)
		var soot := Art.sparks(self,Color("ff9c33"),11)
		soot.position = p
		soot.gravity = Vector2(0,-520)

func _process(delta):
	time += delta
	queue_redraw()

func _draw():
	var center := Vector2(240,135)
	for r in [68,72,110,121]:
		draw_arc(center,r,0,TAU,96,Color("774048"),1.5)
	for i in 24:
		var u := Vector2.from_angle(i*TAU/24)
		draw_line(center+u*112,center+u*119,Color("d57a53"),2)
		if i%4==0:
			draw_line(center+u*68,center+u.rotated(TAU/3)*68,Color("623443"),2)
	for p in flames:
		draw_rect(Rect2(p+Vector2(-7,2),Vector2(14,9)),Color("170f22"))
		draw_rect(Rect2(p+Vector2(-9,1),Vector2(18,3)),Color("b77242"))
		for j in 5:
			var h := 11+roundi(sin(time*12+j*3+p.x)*4)-absi(j-2)*2
			draw_rect(Rect2(p+Vector2(-7+j*3,-h),Vector2(3,h+1)),Color("ff541d"))
			draw_rect(Rect2(p+Vector2(-7+j*3,-h*0.55),Vector2(3,h*0.55+1)),Color("ffde73"))
