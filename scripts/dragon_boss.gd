extends CharacterBody2D
const Art = preload("res://scripts/art.gd")
const DrakeArt = preload("res://scripts/dragon_art.gd")
const PREP = [0.70,0.68,1.35]
const ACTIVE = [0.36,0.44,0.42]
signal struck(at: Vector2,amount: float)
signal defeated(at: Vector2)
signal shock(at: Vector2,intensity: float)
signal announced(index: int)
var game
var goal := Vector2.ZERO
var player
var max_health := 1000
var health := 1000.0
var phase := 0
var step := 0
var elapsed := 0.0
var clock := 0.0
var flash := 0.0
var heading := Vector2.DOWN
var origin := Vector2.ZERO
var landing := Vector2.ZERO
var targets: Array[Vector2] = []
var wings: Array[Sprite2D] = []
var paws: Array[Sprite2D] = []
var head: Sprite2D
var fireball: Sprite2D
var fire_dir := Vector2.DOWN
var breath: Sprite2D
var hit_claw := false
@onready var rig: Node2D = $Body
@onready var bar: ProgressBar = $Health

func _ready():
	game = player.game
	max_health = 1800 if game.coop.active else 1000
	health = max_health
	bar.max_value = max_health
	goal = position
	for sign_x in [-1,1]:
		var wing := DrakeArt.part(rig,DrakeArt.WING,"drake_wing",Vector2(0,-9),sign_x<0)
		wing.offset = Vector2(12*sign_x,-6)
		wings.append(wing)
	DrakeArt.part(rig,DrakeArt.CHEST,"drake_body",Vector2(0,0))
	for sign_x in [-1,1]:
		paws.append(DrakeArt.part(rig,DrakeArt.CLAW,"drake_paw",Vector2(21*sign_x,8)))
	head = DrakeArt.part(rig,DrakeArt.HEAD,"drake_head",Vector2(0,-12))
	breath = Art.glow(head,Vector2(0,6),Color("ff7221"),17)
	fireball = DrakeArt.part(self,DrakeArt.FLAME,"drake_flame",Vector2.ZERO)
	fireball.top_level = true
	fireball.hide()
	fireball.z_index = 4
	Art.glow(fireball,Vector2.ZERO,Color("ff641acd"),20)
	Art.sparks(fireball,Color("ff8136"),24)
	for key in ["background","fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("190f22") if key=="background" else Color("ed4245")
		style.border_color = Color("ffbd6c") if key=="background" else Color("742037")
		style.set_border_width_all(1)
		bar.add_theme_stylebox_override(key,style)
	var label := Label.new()
	label.name = "Count"
	label.position = Vector2(0,-15)
	label.size = Vector2(104,14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",10)
	label.add_theme_constant_override("outline_size",4)
	label.add_theme_color_override("font_outline_color",Color("160f20"))
	bar.add_child(label)
	update_health()

func update_health():
	bar.value = health
	$Health/Count.text = "KÖZ KANAT  %d" % ceili(health)

func take_damage(amount: float,_dir: Vector2,_push: float=-1.0):
	if health<=0 or game.player.hp<=0:
		return
	if game.coop.active:
		game.coop.hit(self,amount,_dir,_push)
		return
	amount = player.scaled_damage(amount)
	apply_hit(amount,maxf(0,snappedf(health-amount,0.001)),_dir,_push)

func apply_hit(amount: float,hp: float,_dir: Vector2,_push: float):
	health = hp
	update_health()
	flash = 0.10
	rig.modulate = Color(4,4,4)
	struck.emit(global_position,amount)
	if health==0:
		collision_layer = 0
		set_physics_process(false)
		bar.hide()
		fireball.hide()
		targets.clear()
		queue_redraw()
		defeated.emit(global_position)
		if not game.in_arena:
			queue_free()
			return
		var tw := create_tween()
		tw.tween_property(rig,"modulate",Color("ff672b"),0.21)
		tw.tween_property(rig,"scale",Vector2(1.18,0.15),0.38)
		tw.parallel().tween_property(rig,"modulate:a",0.0,0.38)
		tw.tween_callback(queue_free)

func snapshot() -> Array:
	return [position,health,phase,step,elapsed,clock,heading,landing,targets,fireball.visible,
		fireball.global_position,fire_dir,player.get_multiplayer_authority()]

func mirror(row: Array,include_health: bool):
	goal = row[0]
	if include_health:
		health = row[1]
		update_health()
	phase = row[2]
	step = row[3]
	elapsed = row[4]
	clock = row[5]
	heading = row[6]
	landing = row[7]
	targets.assign(row[8])
	fireball.visible = row[9]
	fireball.global_position = row[10]
	fire_dir = row[11]
	player = game.player if row[12]==multiplayer.get_unique_id() else game.coop.partner

func _physics_process(delta):
	if game.frozen(2):
		return
	if not multiplayer.is_server():
		position = position.lerp(goal,1-exp(-delta*27))
		clock += delta
		elapsed = minf(elapsed+delta,PREP[step] if phase==1 else ACTIVE[step])
		if fireball.visible:
			fireball.global_position += fire_dir*174*delta
		flash = maxf(0,flash-delta)
		if flash<=0:
			rig.modulate = Color.WHITE
		animate_parts()
		queue_redraw()
		return
	var focus = game.coop.nearest(position,2) if game.coop.active else player
	if focus!=null:
		player = focus
	if not game.coop.active and player.hp<=0:
		return
	clock += delta
	elapsed += delta
	flash = maxf(0,flash-delta)
	if flash<=0:
		rig.modulate = Color.WHITE
	var hidden: bool = focus==null or player.hidden_from_enemies()
	if hidden and phase!=2:
		# Abandon any telegraph and reacquire after the player becomes visible.
		phase = 0
		elapsed = 0
		targets.clear()
	elif phase==0:
		var gap: Vector2 = player.global_position-global_position
		if gap.length()>84:
			position += gap.normalized()*delta*48
		position = bounds(position)
		if elapsed>=1.1:
			prepare()
	elif phase==1:
		if elapsed>=PREP[step]:
			execute()
	else:
		if step==1:
			position = origin.lerp(landing,1.0-pow(1.0-minf(elapsed/0.21,1),3))
			var gap: Vector2 = player.global_position-global_position
			if not hidden and not hit_claw and gap.length()<78 and (gap.length()<23 or heading.dot(gap.normalized())>=-0.17):
				hit_claw = true
				player.damage(25,heading)
		if elapsed>=ACTIVE[step]:
			step = (step+1)%3
			elapsed = 0
			phase = 0
			targets.clear()
	animate_parts()
	if fireball.visible:
		var start := fireball.global_position
		fireball.global_position += fire_dir*174*delta
		for victim in (game.coop.living(2) if game.coop.active else [player]):
			var closest := Geometry2D.get_closest_point_to_segment(victim.global_position,start,fireball.global_position)
			if victim.hp>0 and not victim.hidden_from_enemies() and closest.distance_to(victim.global_position)<15:
				victim.damage(20,fire_dir)
				fireball.hide()
				break
		if not Rect2(-52,-16,584,302).has_point(fireball.global_position):
			fireball.hide()
	queue_redraw()

func bounds(at: Vector2) -> Vector2:
	return at.clamp(Vector2(9,56),Vector2(471,245))

func prepare():
	elapsed = 0.0
	phase = 1
	heading = global_position.direction_to(player.global_position)
	if heading==Vector2.ZERO:
		heading = Vector2.DOWN
	origin = position
	landing = bounds(position+heading*minf(96,position.distance_to(player.position)))
	if step==2:
		targets.assign([player.global_position])
		for i in 7:
			for attempt in 32:
				var p := Vector2(randf_range(-30,510),randf_range(9,263))
				var clear := true
				for old in targets:
					if old.distance_to(p)<58:
						clear = false
				if clear:
					targets.append(p)
					break
		shock.emit(global_position,2.0)
	announced.emit(step+1)

func execute():
	phase = 2
	elapsed = 0
	match step:
		0:
			fireball.global_position = head.global_position+Vector2(0,11)
			fire_dir = fireball.global_position.direction_to(player.global_position)
			if fire_dir==Vector2.ZERO:
				fire_dir = heading
			fireball.show()
		1:
			hit_claw = false
		2:
			var damaged := {}
			for p in targets:
				shock.emit(p,5.0)
				for victim in (game.coop.living(2) if game.coop.active else [player]):
					if victim.hp>0 and not victim.hidden_from_enemies() and not damaged.has(victim) and p.distance_to(victim.global_position)<=33:
						victim.damage(30,p.direction_to(victim.global_position))
						damaged[victim] = true

func animate_parts():
	var roar := phase==1 and step==2
	var swiping := phase==2 and step==1
	var beat := sin(clock*(19 if roar else 4))
	rig.position.y = -4+beat*2
	head.position = Vector2(0,-11)
	if not player.hidden_from_enemies():
		head.position += global_position.direction_to(player.global_position)*6
	if roar:
		head.position.y -= 8
	breath.visible = phase==1 and step==0
	for i in 2:
		var side := -1 if i==0 else 1
		wings[i].rotation = side*beat*(0.39 if roar else 0.14)
		paws[i].position = Vector2(21*side,8)
		if swiping:
			paws[i].position = heading.rotated(side*lerpf(1.5,-0.35,elapsed/0.44))*36

func _draw():
	if health<=0:
		return
	draw_set_transform(Vector2(0,12),0,Vector2(1,0.32))
	draw_circle(Vector2.ZERO,30,Color("100c1fa1"))
	draw_set_transform(Vector2.ZERO)
	if step==1 and phase>0:
		var a := heading.angle()
		if phase==1:
			draw_dashed_line(Vector2.ZERO,landing-position,Color("ff975f"),2,5)
			draw_arc(landing-position,76,a-1.74,a+1.74,42,Color("ff7348bb"),2)
		else:
			var u := elapsed/0.44
			for j in 3:
				draw_arc(Vector2.ZERO,55+9*j,a-1.74,a-1.74+3.48*minf(u*2,1),42,Color(1,0.92-j*0.19,0.5,1-u),4)
	if step==2:
		for world_point in targets:
			var p := world_point-global_position
			if phase==1:
				var t := elapsed/1.35
				draw_circle(p,33,Color(1,0.08,0.07,0.17+t*0.18))
				draw_arc(p,33,0,TAU,44,Color("ff4249"),2)
				draw_arc(p,33*(1-t),0,TAU,44,Color("ffb16b"),1.5)
				if t>0.65:
					var rock := p+Vector2(0,-350*(1-pow((t-0.65)/0.35,2)))
					draw_line(rock,rock+Vector2(0,-49),Color("ff472c99"),13)
					draw_circle(rock,13,Color("ff7825"))
					draw_circle(rock,8,Color("fff295"))
			elif phase==2:
				var u := elapsed/0.42
				draw_circle(p,33,Color(1,0.35,0.08,0.6*(1-u)))
				draw_arc(p,12+28*u,0,TAU,40,Color(1,0.87,0.25,1-u),4)
