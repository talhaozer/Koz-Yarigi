extends Area2D

const Art = preload("res://scripts/art.gd")
const DAMAGE = 45
const RANGE_PX = 180.0
const SPEED = 295.0
const ORB_SPEED = 128.0
const BLAST_DAMAGE = 70
const BLAST_RADIUS = 62.0
var power := float(DAMAGE)
var width_factor := 1.0
var blast_damage := float(BLAST_DAMAGE)
var blast_radius := float(BLAST_RADIUS)
var direction := Vector2.RIGHT
var distance := 0.0
var visual_only := false
var charged := false
var triggered := false
var exploded := false
var clock := 0.0
var wave_shape: ConvexPolygonShape2D
var aura: Sprite2D
var dust: CPUParticles2D
var growth := 0.0
var size_factor := 0.5
signal impact(at: Vector2)
signal detonated(at: Vector2,radius: float)

func _ready():
	rotation = direction.angle()
	$Sprite2D.texture = Art.sphere(charged)
	if charged:
		wave_shape = ConvexPolygonShape2D.new()
		$CollisionShape2D.shape = wave_shape
		collision_mask = 1
	var tint := Color("ce7aff") if charged else Color("4cefff")
	preload("res://scripts/night.gd").light(self,Vector2.ZERO,95 if charged else 66,tint,1.32)
	aura = Art.glow(self,Vector2.ZERO,Color(tint,0.78),43 if charged else 34)
	dust = Art.sparks(self,tint,36)
	dust.show_behind_parent = true
	if charged:
		dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		dust.lifetime = 0.32
		update_wave(0.0)
	else:
		var circle := CircleShape2D.new()
		circle.radius = 9*width_factor
		$CollisionShape2D.shape = circle
		$Sprite2D.scale *= width_factor
		aura.scale *= width_factor
	z_index = 2

func update_wave(traveled: float):
	growth = smoothstep(0.0,RANGE_PX,traveled)
	size_factor = lerpf(0.5,2.2,growth)
	var half_span := 12.0*size_factor
	var depth := half_span*(1.0-0.48*growth)
	var points := PackedVector2Array()
	# Both the luminous front and the collision query use this same outline.
	for i in 40:
		var v := Vector2.from_angle(TAU*i/40.0)
		points.append(Vector2(v.x*depth-growth*depth*0.44*v.y*v.y,v.y*half_span))
	wave_shape.points = points
	$Sprite2D.scale = Vector2(depth,half_span)/12.0
	$Sprite2D.modulate.a = 1.0-0.76*growth
	aura.scale = Vector2(depth*2.6,half_span*2.2)/48.0
	dust.position.x = -depth*0.55
	dust.emission_rect_extents = Vector2(2,half_span*0.82)
	dust.scale_amount_max = 2.0+size_factor
	queue_redraw()

func _physics_process(delta):
	if exploded:
		return
	if triggered and charged:
		explode()
		return
	clock += delta
	queue_redraw()
	var speed := ORB_SPEED if charged else SPEED
	var lead := 32.0 if distance==0 and not charged else 0.0
	var travel := minf(RANGE_PX-distance,speed*delta+lead)
	var count := maxi(1,ceili(travel/3.0))
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = $CollisionShape2D.shape
	query.collision_mask = collision_mask
	var start := position
	for i in count+1:
		position = start+direction*(travel*i/count)
		if charged:
			update_wave(distance+travel*i/count)
		query.transform = global_transform
		var hits := get_world_2d().direct_space_state.intersect_shape(query,8)
		for hit in hits:
			var target = hit.collider
			if target.has_method("take_damage"):
				if not visual_only:
					target.take_damage(power,direction)
			elif target.get_child_count()>0 and target.get_child(0) is CollisionShape2D and leaving_wall(target):
				continue
			expire()
			return
	distance += travel
	if distance>=RANGE_PX:
		expire()

func leaving_wall(wall: Node2D) -> bool:
	var center := wall.global_position
	if is_equal_approx(center.x,240.0):
		return direction.y*(global_position.y-center.y)>=0
	return direction.x*(global_position.x-center.x)>=0

func expire():
	if charged:
		explode()
	else:
		impact.emit(global_position)
		queue_free()

func explode():
	if visual_only:
		queue_free()
		return
	exploded = true
	var area := CircleShape2D.new()
	area.radius = blast_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = area
	query.transform = Transform2D(0,global_position)
	query.collision_mask = 4
	for hit in get_world_2d().direct_space_state.intersect_shape(query,128):
		var target = hit.collider
		var push := global_position.direction_to(target.global_position)
		target.take_damage(blast_damage,push if push!=Vector2.ZERO else direction)
	detonated.emit(global_position,blast_radius)
	queue_free()

func _draw():
	if charged:
		var rim := wave_shape.points
		draw_colored_polygon(rim,Color(0.58,0.17,1,0.3+0.3*growth))
		var front := PackedVector2Array()
		for i in range(-10,11):
			front.append(rim[(i+40)%40])
		for i in range(3,0,-1):
			var shift := Vector2(-i*(2.0+growth*3.0),0)
			draw_polyline(Transform2D(0,shift)*front,Color(0.75,0.38,1,0.44*growth/i),size_factor*2)
		draw_polyline(front,Color("bb65ff"),size_factor*3.0)
		draw_polyline(front,Color("fff1ff"),size_factor+0.8)
		for i in [-1,1]:
			var tip := front[0 if i<0 else 20]
			draw_circle(tip,size_factor,Color("ffcaff"))
	else:
		for i in 9:
			var k := 1.0-i/9.0
			var h := roundf(7*k)
			draw_rect(Rect2(-9-i*3,-h,4,h*2),Color(0.1,0.85,1,k*0.54))
			draw_rect(Rect2(-9-i*3,-h*0.35,4,h*0.7),Color(0.7,1,1,k*0.88))
