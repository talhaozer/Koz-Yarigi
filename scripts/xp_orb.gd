extends Node2D
const Art = preload("res://scripts/art.gd")
var game
var value := 0
var impulse := Vector2.ZERO
var age := 0.0
var delay := 0.0
var phase := 0.0
var speed := 0.0
var collected := false
var spark := Sprite2D.new()

func _ready():
	phase = randf()*TAU
	spark.material = preload("res://scripts/night.gd").unlit()
	spark.texture = Art.icon(["..LL..",".LggLL","LgWgyL","LggyyL",".LyyL.","..LL.."],"green_xp")
	add_child(spark)
	Art.glow(spark,Vector2.ZERO,Color("b7ff37bd"),17).show_behind_parent = true

func _physics_process(delta):
	if collected or game.ended or (game.locked and not game.in_arena):
		return
	age += delta
	var pulse := sin(age*5+phase)
	spark.position.y = -3+2*pulse
	spark.scale = Vector2.ONE*(1+0.13*pulse)
	var goal: Vector2 = game.player.global_position
	var dist := global_position.distance_to(goal)
	if age<0.34:
		var next: Vector2 = global_position+impulse*delta
		if game.in_arena or Geometry2D.is_point_in_polygon(next,game.crypt.rim if game.depths else game.jungle.rim):
			global_position = next
		else:
			impulse *= -0.6
		impulse *= exp(-5*delta)
	elif game.player.hp>0 and not game.in_arena and age>=0.34+delay and (dist<85 or speed>0):
		speed = minf(365,speed+delta*740)
		global_position = global_position.move_toward(goal,delta*speed)
		if global_position.distance_to(goal)<9:
			collect_orb()

func collect_orb():
	if not collected:
		var goal: Vector2 = game.player.global_position
		collected = true
		game.sound.play("xp")
		game.burst(goal,Color("baff66"),4)
		game.gain_xp(value,goal+Vector2(randf_range(-14,14),-4))
		queue_free()
