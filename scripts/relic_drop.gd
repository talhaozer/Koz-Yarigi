extends Node2D
const Art = preload("res://scripts/art.gd")
const Relic = preload("res://scripts/relic_art.gd")
var game
var id: int
var age := 0.0
var taken := false
var sprite := Sprite2D.new()
var aura: Sprite2D

func _ready():
	add_to_group("relics")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 5
	sprite.texture = Relic.icon(id)
	add_child(sprite)
	aura = Art.glow(self,Vector2.ZERO,Color(Relic.color(id),0.9),52 if id>=8 else 38)
	aura.show_behind_parent = true
	if id>=8:
		var sparks := Art.sparks(self,Relic.color(id).lightened(0.45),12)
		sparks.gravity = Vector2(0,-16)
		sparks.initial_velocity_max = 20
		sparks.initial_velocity_min = 6

func _physics_process(delta):
	if taken or game.ended:
		return
	age += delta
	var rise := clampf(age/0.65,0,1)
	sprite.position.y = -7-roundf(20*sin(PI*rise)+2*sin(age*4))
	sprite.scale = Vector2.ONE*(1.25+0.35*sin(PI*rise))
	aura.position = sprite.position
	aura.modulate.a = 0.75+0.23*cos(age*6)
	queue_redraw()
	if game.player.hp<=0 or age<0.95 or game.locked or game.in_arena:
		return
	var goal: Vector2 = game.player.global_position
	if global_position.distance_to(goal)<48:
		global_position = global_position.move_toward(goal,delta*168)
		if global_position.distance_to(goal)<12:
			taken = true
			if id<8:
				game.quests.books[id] = true
			else:
				game.quests.gems[id-8] += 1
			game.popup(goal-Vector2(18,12),Relic.BOOKS[id] if id<8 else Relic.GEMS[id-8],Relic.color(id).lightened(0.45))
			game.burst(goal,Relic.color(id),16)
			game.sound.play("quest" if id<8 else "trade")
			queue_free()

func _draw():
	for i in 4:
		var p := sprite.position+Vector2.from_angle(age*1.4+i*PI/2)*(13+sin(age*3+i)*3)
		var a := maxf(0,sin(age*5+i))
		draw_line(p-Vector2(0,2),p+Vector2(0,2),Color(1,1,1,a))
		draw_line(p-Vector2(1,0),p+Vector2(1,0),Color(1,1,1,a))
