extends CharacterBody2D
const Art = preload("res://scripts/art.gd")
const Beasts = preload("res://scripts/beasts.gd")
const Land = preload("res://scripts/jungle.gd")
signal hit(at: Vector2,amount: float,dead: bool,tint: Color)
var net_id := 0
var goal := Vector2.ZERO
var memory := 0.0
var last_seen := Vector2.ZERO
var waypoints := PackedVector2Array()
var route_time := 0.0
var player
var camp
var home: Vector2
var small := false
var kind: int
var health: float
var base_health: int
var max_health: float
var reward: int
var speed: float
var damage: int
var size_factor: float
var radius: float
var knock := Vector2.ZERO
var flash := 0.0
var age := 0.0
var recovery := 0.0
var windup := 0.0
var tint: Color
@onready var body: Sprite2D = $Sprite2D

func _ready():
	goal = position
	kind = camp.kind
	tint = Land.HUES[kind]
	max_health = ([32,0,0,48] if small else [105,295,325,144,510])[kind]
	reward = ([16,0,0,24] if small else [42,102,115,58,145])[kind]
	speed = ([81,0,0,85] if small else [60,33,39,67,55])[kind]
	damage = ([7,0,0,9] if small else [13,24,27,17,31])[kind]
	size_factor = 0.86 if small else [1.45,2.05,2.1,1.6,2.35][kind]
	if camp.dark:
		tint = Color("b687ff") if kind%2 else Color("ff6288")
		max_health = roundi(max_health*1.55)
		damage += 6
		reward = roundi(reward*1.5)
		speed *= 1.09
	radius = size_factor*7.2
	var shape := CircleShape2D.new()
	shape.radius = radius
	$CollisionShape2D.shape = shape
	base_health = int(max_health)
	scale_health()
	body.texture = Beasts.sprite(kind)
	if camp.dark:
		var rows: Array = [Beasts.BIRD,Beasts.STONE,Beasts.THORN,Beasts.WOLF][kind].duplicate()
		for i in rows.size():
			for key in ["o","b","t","A"]:
				rows[i] = rows[i].replace(key,"v")
			for key in ["B","a","T"]:
				rows[i] = rows[i].replace(key,"V")
			rows[i] = rows[i].replace("w","p").replace("y","p")
		body.texture = Art.icon(rows,"crypt_enemy"+str(kind))
		preload("res://scripts/night.gd").light(self,Vector2(0,-7),41,tint,0.78)
	body.scale = Vector2.ONE*size_factor
	age = randf()*4
	if not small:
		Art.glow(self,Vector2(0,-7),Color(tint,0.48),radius*3.1).show_behind_parent = true
	var shader := Shader.new()
	shader.code = "shader_type canvas_item; uniform float flash = 0.0; void fragment(){COLOR.rgb = mix(COLOR.rgb,vec3(1.0),flash);}"
	var mat := ShaderMaterial.new()
	mat.shader = shader
	body.material = mat

func scale_health():
	max_health = snappedf(base_health*(1.6 if camp.game.coop.active else 1.0),0.001)
	health = max_health

func _physics_process(delta):
	if health<=0 or camp.game.frozen(camp.region()) or (not camp.game.coop.active and player.hp<=0):
		return
	age += delta
	flash = maxf(0,flash-delta)
	recovery = maxf(0,recovery-delta)
	body.material.set_shader_parameter("flash",float(flash>0))
	if not multiplayer.is_server():
		velocity = (goal-position)*22
		position = position.lerp(goal,1-exp(-22*delta))
		animate_body()
		return
	if camp.dark:
		guard(delta)
		return
	var focus = camp.game.coop.nearest(position,camp.region()) if camp.game.coop.active else player
	if focus!=null:
		player = focus
	var hidden: bool = focus==null or player.hidden_from_enemies()
	var chase: bool = camp.engaged and not hidden
	var destination: Vector2 = player.position if chase else home
	var dir := position.direction_to(destination)
	var dist := position.distance_to(destination)
	var reach := radius+(18 if kind==4 else 0)+(9 if small else 15)
	velocity = Vector2.ZERO
	if not chase:
		windup = 0
	if not hidden:
		if dist>(reach-4 if chase else 2):
			velocity = dir*speed*(1.38 if not chase else 1.0)
			body.flip_h = dir.x<0
		elif not chase and not camp.engaged:
			health = max_health
		if chase:
			for ally in camp.fighters:
				if ally!=self:
					var gap: Vector2 = position-ally.position
					velocity += gap.normalized()*maxf(0,radius+ally.radius+3-gap.length())*5
			if windup>0:
				velocity *= 0.1
				windup = maxf(0,windup-delta)
				if windup<=0:
					if kind==4 and camp.game.region()==camp.region():
						camp.game.burst(position,tint,22)
						camp.game.shake = 3
					if dist<=reach+5:
						player.damage(damage,dir)
					recovery = 0.85 if small else 1.15
			elif dist<=reach and recovery<=0:
				windup = 0.19 if small else (0.55 if kind in [1,2,4] else 0.31)
	if knock.length()>10:
		velocity = knock
	knock = knock.move_toward(Vector2.ZERO,delta*800)
	move_and_slide()
	animate_body()

func animate_body():
	var bounce := sin(age*(12 if velocity.length()>1 else 4))
	body.position.y = -radius*0.53+bounce*(3 if kind==0 else 1.3)
	body.scale = Vector2(1.08,0.91)*size_factor if windup>0 else Vector2(1,1+bounce*0.035)*size_factor
	queue_redraw()

func take_damage(amount: float,dir: Vector2,push: float=-1):
	if health<=0 or camp.game.player.hp<=0:
		return
	if camp.game.coop.active:
		camp.game.coop.hit(self,amount,dir,push)
		return
	camp.game.coop.commit(self,net_id,player.scaled_damage(amount),dir,push,1,camp.game.dealing_ultimate)

func apply_hit(amount: float,hp: float,dir: Vector2,push: float):
	if camp.game.coop.dot_kind==0:
		camp.alert()
	health = hp
	flash = 0.1
	body.material.set_shader_parameter("flash",1.0)
	if camp.game.coop.dot_kind==0:
		knock = dir*(push if push>=0 else (226 if amount>=30 else 119))/size_factor
	hit.emit(position,amount,health==0,tint)
	if health==0:
		collision_layer = 0
		camp.lost(self)
		var tw := create_tween()
		tw.tween_property(self,"scale",Vector2.ONE*0.01,0.16)
		tw.tween_callback(queue_free)

func _draw():
	var reach := radius+(18 if kind==4 else 0)+(9 if small else 15)
	if health<=0:
		return
	draw_set_transform(Vector2(0,4),0,Vector2(1,0.36))
	draw_circle(Vector2.ZERO,radius+3,Color("080a16ae"))
	draw_set_transform(Vector2.ZERO)
	if windup>0:
		draw_circle(Vector2.ZERO,reach+5,Color("ff452232"))
		draw_arc(Vector2.ZERO,reach+5,0,TAU,36,Color("ff9767"),1.2)
	if health<max_health or camp.engaged:
		var y := -radius*2-6
		var w := radius+5
		draw_rect(Rect2(-w,y,w*2,4),Color("100e20"))
		draw_rect(Rect2(-w+1,y+1,(2*w-2)*health/max_health,2),tint)

# The hidden dungeon uses the host's separate world-wall bit. Queries
# ignore the other map's physics, characters, hit boxes and trigger areas.
func clear_ray(a: Vector2,b: Vector2) -> bool:
	if a.is_equal_approx(b):
		return true
	var ray := PhysicsRayQueryParameters2D.create(a,b,collision_mask)
	ray.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func visible_target():
	var best = null
	var nearest := INF
	var range_limit: float = camp.LEASH if memory>0 or camp.engaged or camp.strike_grace>0 else 128.0
	for hero in camp.game.coop.living(1):
		if hero.hidden_from_enemies() or hero.position.distance_to(camp.position)>range_limit:
			continue
		var gap := position.distance_squared_to(hero.position)
		if gap<nearest and clear_ray(position,hero.position):
			nearest = gap
			best = hero
	return best

func steering(target: Vector2,delta: float) -> Vector2:
	var forward := position.direction_to(target)
	var pad := forward.orthogonal()*(radius+0.6)
	if clear_ray(position,target) and clear_ray(position+pad,target+pad) and clear_ray(position-pad,target-pad):
		waypoints.clear()
		return forward
	route_time -= delta
	if route_time<=0 or waypoints.is_empty():
		route_time = 0.28
		waypoints = camp.game.crypt.route(position,target)
	# Skip already reached cells and shortcut only along wide, clear paths.
	while waypoints.size()>0 and position.distance_to(waypoints[0])<4:
		waypoints.remove_at(0)
	for i in range(waypoints.size()-1,0,-1):
		var point := waypoints[i]
		var side := position.direction_to(point).orthogonal()*(radius+0.3)
		if clear_ray(position+side,point+side) and clear_ray(position-side,point-side) and clear_ray(position,point):
			return position.direction_to(point)
	return forward if waypoints.is_empty() else position.direction_to(waypoints[0])

func guard(delta: float):
	var target = visible_target()
	if target!=null:
		if player!=target:
			windup = 0
		player = target
		last_seen = target.position
		memory = 2.1
	else:
		memory = maxf(0,memory-delta)
		windup = 0
	var destination := last_seen if memory>0 else home
	var dist := position.distance_to(destination)
	var reach := radius+(9 if small else 15)
	velocity = Vector2.ZERO
	if dist>(reach-4 if target!=null else 2.0):
		var dir := steering(destination,delta)
		velocity = dir*speed*(1.0 if memory>0 else 1.38)
		body.flip_h = dir.x<0
	elif memory<=0 and not camp.engaged:
		health = max_health
	if target!=null:
		for ally in camp.fighters:
			if ally!=self:
				var gap: Vector2 = position-ally.position
				velocity += gap.normalized()*maxf(0,radius+ally.radius+3-gap.length())*5
		if windup>0:
			velocity *= 0.1
			windup = maxf(0,windup-delta)
			if windup<=0:
				if dist<=reach+5 and clear_ray(position,target.position):
					target.damage(damage,position.direction_to(destination))
				recovery = 0.85 if small else 1.15
		elif dist<=reach and recovery<=0:
			windup = 0.19 if small else (0.55 if kind in [1,2] else 0.31)
	if knock.length()>10:
		velocity = knock
	knock = knock.move_toward(Vector2.ZERO,delta*800)
	move_and_slide()
	animate_body()
