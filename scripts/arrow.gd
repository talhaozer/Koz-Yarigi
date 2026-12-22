extends Node2D
const Art = preload("res://scripts/art.gd")
const SkinArt = preload("res://scripts/ranger_art.gd")
var visual_only := false
var game
var direction := Vector2.RIGHT
var power := 22.0
var heat := 0.0
var nova := false
var touched := {}
var run := 0.0
var radius := 1.5
var speed := 458.0
var limit := 246.0
var tip := Sprite2D.new()
var path := CapsuleShape2D.new()
var embers: CPUParticles2D
var retired := false

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = 3
	rotation = direction.angle()
	tip.texture = SkinArt.arrow(heat>0)
	tip.offset.x = -tip.texture.get_width()*0.5
	add_child(tip)
	if heat>0:
		radius = 2.5+3.5*heat
		speed = 418+95*heat
		limit = 320
		tip.scale = Vector2.ONE*(1+0.68*heat)
		Art.glow(tip,Vector2(-8,0),Color("ff7110d0"),26)
		embers = Art.sparks(self,Color("ff4e0c"),roundi(24+46*heat))
		embers.position.x = -10
		embers.lifetime = 0.18
		embers.initial_velocity_max = 58
		embers.gravity = Vector2(0,-120)

func _physics_process(delta):
	if retired:
		return
	# Sweep the muzzle segment too, so point-blank targets cannot slip behind the tip.
	var lead := (20.0 if heat>0 else 14.0) if run==0 else 0.0
	var length_px := minf(limit-run,delta*speed+lead)
	var start := global_position
	var end := start+direction*length_px
	var wall := PhysicsRayQueryParameters2D.create(start,end,1)
	var barrier := get_world_2d().direct_space_state.intersect_ray(wall)
	if not barrier.is_empty():
		end = barrier.position
	var query := PhysicsShapeQueryParameters2D.new()
	path.radius = radius
	path.height = start.distance_to(end)+2*radius
	query.shape = path
	query.transform = Transform2D(rotation-PI/2,(start+end)/2)
	query.collision_mask = 4
	var hits := get_world_2d().direct_space_state.intersect_shape(query,128)
	hits.sort_custom(func(a,b): return start.distance_squared_to(a.collider.global_position)<start.distance_squared_to(b.collider.global_position))
	global_position = end
	run += length_px
	if run<90:
		queue_redraw()
	for row in hits:
		var foe = row.collider
		var id: int = foe.get_instance_id()
		if touched.has(id) or foe.health<=0:
			continue
		touched[id] = true
		if visual_only:
			if not nova:
				retire()
				return
			continue
		if nova:
			game.ultimate_hit(foe,power,direction)
		else:
			foe.take_damage(power,direction)
		if heat>0:
			game.sound.play("burn")
			game.burst(end,Color("ff8c19"),14)
			game.shake = maxf(game.shake,3.0+heat)
		if not nova:
			retire()
			return
	if run>=limit or not barrier.is_empty():
		if heat>0 and not nova:
			game.sound.play("burn")
			game.burst(end,Color("ff8c19"),12)
		retire()

func retire():
	retired = true
	tip.hide()
	queue_redraw()
	if embers:
		embers.emitting = false
		create_tween().tween_interval(0.22).finished.connect(queue_free)
	else:
		queue_free()

func _draw():
	if retired:
		return
	if heat>0:
		for i in 12:
			if 8+i*5>=run:
				break
			var k := 1-i/12.0
			var x := -8-i*5
			draw_line(Vector2(x,0),Vector2(x-6,0),Color(1,0.19,0.02,k*0.65),radius*2.1*k+1)
			draw_line(Vector2(x,0),Vector2(x-6,0),Color(1,0.8,0.16,k),radius*k)
	else:
		draw_line(Vector2(-minf(run,35),0),Vector2(-10,0),Color("9dffca85"),1)
