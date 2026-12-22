extends Node2D
const Art = preload("res://scripts/art.gd")
const Ranger = preload("res://scripts/ranger_art.gd")
const LIFE = 11.0
const REACH = 176.0
var visual_only := false
var game
var life := LIFE
var cooldown := 0.34
var arm := Node2D.new()
var bow := Sprite2D.new()
var shaft := Sprite2D.new()
var string := Line2D.new()

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var base := Sprite2D.new()
	base.texture = Art.icon(Ranger.STAND,"watch_post")
	base.scale = Vector2(1.4,1.4)
	add_child(base)
	Art.glow(self,Vector2.ZERO,Color("3ddfb56a"),24)
	add_child(arm)
	arm.position.y = -4
	bow.texture = Ranger.bow()
	bow.position.x = 6
	arm.add_child(bow)
	string.width = 1
	string.default_color = Color("fff5ce")
	arm.add_child(string)
	shaft.texture = Ranger.arrow(false)
	arm.add_child(shaft)
	scale = Vector2(0.4,0.4)
	create_tween().tween_property(self,"scale",Vector2.ONE,0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _physics_process(delta):
	life -= delta
	if life<=0:
		game.burst(global_position,Color("75ebc8"),10)
		queue_free()
		return
	cooldown = maxf(0,cooldown-delta)
	var best := REACH*REACH
	var target = null
	for candidate in game.actors.get_children():
		if candidate.has_method("take_damage") and candidate.health>0:
			var ds := arm.global_position.distance_squared_to(candidate.global_position)
			if ds<=best:
				best = ds
				target = candidate
	if target!=null:
		var a := arm.global_position.angle_to_point(target.global_position)
		arm.rotation = rotate_toward(arm.rotation,a,delta*8.0)
		if cooldown<=0 and absf(angle_difference(arm.rotation,a))<0.04:
			game.sound.play("turret")
			if not visual_only:
				game.arrow(arm.global_position,Vector2.from_angle(a),game.player.DAMAGE[0]+0.5*game.stats.rank("bolt"))
			cooldown = 0.74/(1+0.03*game.stats.rank("gears"))
			game.burst(arm.global_position,Color("97ffe1"),4)
	var tension := 1.0-clampf(cooldown/0.5,0,1)
	string.points = PackedVector2Array([Vector2(2,-10),Vector2(2-tension*8,0),Vector2(2,10)])
	shaft.position.x = 11-tension*8
	shaft.visible = cooldown<0.51
	bow.scale.y = 1.0-tension*0.13
	queue_redraw()

func _draw():
	draw_circle(Vector2.ZERO,13,Color("110e2077"))
	draw_arc(Vector2.ZERO,13,-PI/2,-PI/2+TAU*life/LIFE,48,Color("6de1ac"),1.5)
