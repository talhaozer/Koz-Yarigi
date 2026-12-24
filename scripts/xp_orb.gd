extends Node2D
const Art = preload("res://scripts/art.gd")
var game
var owner_peer := 0
var shared_victory := false
var region := 0
var net_id := 0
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
	if collected or game.ended or game.frozen(region):
		return
	age += delta
	var pulse := sin(age*5+phase)
	spark.position.y = -3+2*pulse
	spark.scale = Vector2.ONE*(1+0.13*pulse)
	if age<0.34:
		var next: Vector2 = global_position+impulse*delta
		if region==2 or Geometry2D.is_point_in_polygon(next,game.crypt.rim if region==1 else game.jungle.rim):
			global_position = next
		else:
			impulse *= -0.6
		impulse *= exp(-5*delta)
		return
	if region==2 or age<0.34+delay:
		return
	var target = null
	var best := 85.0 if speed<=0 else 160.0
	for p in game.coop.living(region):
		if owner_peer!=0 and owner_peer!=p.get_multiplayer_authority():
			continue
		var distance := position.distance_to(p.position)
		if distance<best and (region!=1 or game.coop.close_enough(1,position,p.position)):
			target = p
			best = distance
	if target==null:
		speed = 0
		return
	speed = minf(365,speed+delta*740)
	position = position.move_toward(target.position,delta*speed)
	if position.distance_to(target.position)<9:
		if game.coop.active:
			game.coop.collect(self,target)
		else:
			collect_orb()

func collect_orb():
	if not game.coop.active:
		game.coop.orbs.erase(net_id)
		grant(value)

func grant(amount: int):
	if collected:
		return
	collected = true
	if amount>0:
		var goal: Vector2 = game.player.global_position
		game.sound.play("xp")
		game.burst(goal,Color("baff66"),4)
		game.gain_xp(amount,goal+Vector2(randf_range(-14,14),-4))
	queue_free()
