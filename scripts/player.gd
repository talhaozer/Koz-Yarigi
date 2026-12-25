extends CharacterBody2D
var current_zone := "jungle"

const Art = preload("res://scripts/art.gd")
const DAMAGE = [15,30]
const REACH = [32.0,46.0]
const ARC = [120.0,220.0]
const DURATION = [0.155,0.33]
const Bolt = preload("res://scripts/magic_projectile.gd")
const DASH_TIME = 0.16
signal launch_orb(at: Vector2,direction: Vector2)
var active_orb
var dash_cd := 0.0
var flame_cd := 0.0
var orb_cd := 0.0
var flame_time := 0.0
var dash_time := 0.0
var dash_dir := Vector2.ZERO
var hit_enemies := {}
var dash_mask := 0
var dash_hitbox := CapsuleShape2D.new()
var ghost_time := 0.0
var fire: CPUParticles2D
var ember: Sprite2D
var fade := 0.0
var hand := Sprite2D.new()
const DELAY = [0.32,0.72,0.52,0.34]
const Ranger = preload("res://scripts/ranger_art.gd")
const DRAW_TIME = 1.2
var game
var remote_aim := Vector2.DOWN
const Reaper = preload("res://scripts/reaper_art.gd")
const SHADOW_TIME = 3.5
const SHADOW_COOLDOWN = 11.0
const LIFESTEAL = 5
enum Role { WARRIOR, MAGE, ARCHER, REAPER }
const WEAPONS = [0,2,3,1]
var role := Role.WARRIOR
var archer: bool:
	get: return role==Role.ARCHER
var mage: bool:
	get: return role==Role.MAGE
var reaper: bool:
	get: return role==Role.REAPER
var shadow_time := 0.0
var shadow_cd := 0.0
var smoke: CPUParticles2D
var energy := 0.0
var casting := false
var ult_start_position := Vector2.ZERO
var star_mask := -1
var star_z := 0
var charging := false
var tension := 0.0
var charge_cd := 0.0
var turret_cd := 0.0
var bowstring := Line2D.new()
var nocked := Sprite2D.new()
var sparks: CPUParticles2D
var point_light: Sprite2D
signal cast(at: Vector2,direction: Vector2)
var staff_light: Sprite2D
var motion: Tween
var max_health := 100
var wait_release := false
signal hurt
signal died
var hp := 100.0
var immunity := 0.0
var facing := Vector2.DOWN
var slot := 0
var cooldown := 0.0
var walking := 0.0
const STRIDE := 27.0
var step_voice := AudioStreamPlayer.new()
var step_distance := 0.0
var first_step := true
var step_zone := ""
var swing := false
var aim := 0.0
var previous := 0.0
var pivot := Node2D.new()
var blade := Sprite2D.new()
var hitbox := Area2D.new()
var collider := CollisionShape2D.new()
var sector := ConvexPolygonShape2D.new()
var trail := PackedVector2Array()
var struck := {}
var buffered := 0.0
var spinning := false
var spin_cd := 0.0
var recoil := Vector2.ZERO
@onready var body: Sprite2D = $Sprite2D

func _ready():
	step_voice.name = "Footsteps"
	step_voice.bus = "SFX"
	add_child(step_voice)
	Art.glow(self,Vector2(0,-5),Color("ffb14c58"),82).z_index = -1
	smoke = Art.sparks(self,Color("64319e"),48)
	smoke.emitting = false
	smoke.position.y = 3
	smoke.lifetime = 0.48
	smoke.gravity = Vector2(0,-125)
	smoke.scale_amount_min = 2
	smoke.scale_amount_max = 5
	smoke.color_ramp.colors = PackedColorArray([Color("241634"),Color("9951ec"),Color("140c2500")])
	smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	smoke.emission_rect_extents = Vector2(7,4)
	body.texture = Art.hero(0,0)
	body.position.y = -4
	add_child(pivot)
	pivot.add_child(blade)
	hand.texture = Art.icon(["####","#ws#","#sd#","####"],"hand")
	hand.position = Vector2(4,0)
	pivot.add_child(hand)
	bowstring.width = 1
	bowstring.default_color = Color("fff5ce")
	pivot.add_child(bowstring)
	pivot.add_child(nocked)
	sparks = Art.sparks(pivot,Color("ff4f12"),32)
	sparks.emitting = false
	sparks.gravity = Vector2(0,-180)
	sparks.lifetime = 0.16
	point_light = Art.glow(pivot,Vector2.ZERO,Color("ff760fd9"),22)
	fire = Art.sparks(pivot,Color("ff5720"),42)
	fire.position = Vector2(20,0)
	fire.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fire.emission_rect_extents = Vector2(10,1)
	fire.gravity = Vector2(0,-360)
	fire.emitting = false
	ember = Art.glow(pivot,Vector2(21,0),Color("ff731bd4"),28)
	staff_light = Art.glow(pivot,Vector2(32,0),Color("51edffbd"),19)
	hitbox.collision_layer = 8
	hitbox.collision_mask = 4
	hitbox.monitoring = false
	hitbox.monitorable = false
	collider.shape = sector
	collider.disabled = true
	hitbox.add_child(collider)
	pivot.add_child(hitbox)
	equip()

func rank(key: String) -> int:
	return game.stats.rank(key)

func scaled_damage(amount: float) -> float:
	var gear: float = 1.0+game.inventory.total("damage")/100.0
	return snappedf((amount+game.inventory.total("flat"))*gear*(1.3 if game.stats.strength>0 else 1.0)*(1.15 if game.quests.finished else 1.0),0.001)

func basic_damage() -> float:
	if archer:
		return 22+0.5*rank("shaft")
	if mage:
		return Bolt.DAMAGE+0.8*rank("staff")
	if reaper:
		return DAMAGE[1]+0.6*rank("reach")
	return Bolt.DAMAGE+0.5*rank("fire")+0.5*rank("edge") if burning() else DAMAGE[0]+0.5*rank("edge")

func melee_range() -> float:
	return REACH[slot]+(1.0*rank("reach") if reaper else 0)

func life_per_hit() -> float:
	return game.inventory.total("drain")+(LIFESTEAL+0.5*rank("drain") if reaper else 0.0)

func cooldown_factor() -> float:
	return 1.0-game.inventory.total("cdr")/100.0

func attack_multiplier() -> float:
	return 1.0+game.inventory.total("attack_pct")/100.0

func wave_delay() -> float:
	return maxf(0.8,5.0*pow(0.98,rank("haste"))*cooldown_factor())

func action_delay() -> float:
	return base_delay()/attack_multiplier()

func base_delay() -> float:
	if archer:
		return maxf(0.21,DELAY[slot]/(1+rank("draw")*0.02))
	if mage:
		return maxf(0.30,DELAY[slot]*pow(0.98,rank("haste")))
	return DELAY[slot]

func speed_factor() -> float:
	var factor := 1.3 if game.stats.haste>0 else 1.0
	if hidden_from_enemies():
		factor *= 1.35+0.01*rank("veil")
	return factor*(1.0+game.inventory.total("move_pct")/100.0)*(93.0+3*rank("stride")+game.quests.speed())/93.0

func equip():
	slot = WEAPONS[role]
	staff_light.visible = mage
	blade.centered = archer
	bowstring.visible = archer
	nocked.hide()
	sparks.emitting = false
	point_light.hide()
	hand.position.x = 10 if archer else 4
	if archer:
		update_fire()
		blade.texture = Ranger.bow()
		blade.rotation = 0
		blade.position = Vector2(10,0)
		draw_bow(0,false)
		return
	blade.texture = Art.weapon(slot)
	blade.centered = false
	blade.position = Vector2(1,-floorf(blade.texture.get_height()*0.5))
	blade.scale = Vector2(1.12,1)
	blade.rotation = 0
	if not mage:
		blade.position.x = -1
		blade.scale.x = (melee_range()+1.0)/blade.texture.get_width()
		if slot==1:
			# Align the middle of the curved blade with the damage sector.
			blade.rotation = -atan2(8.0,40.0)
			blade.position = hand.position+Vector2(-5,-20).rotated(blade.rotation)
	update_fire()

func burning() -> bool:
	return slot==0 and not mage and flame_time>0

func update_fire():
	var on := burning()
	fire.visible = on
	if fire.emitting!=on:
		fire.emitting = on
	ember.visible = on
	blade.modulate = Color("ffb05a") if on else Color.WHITE

func mouse_heading() -> Vector2:
	if not is_multiplayer_authority():
		return remote_aim
	var heading := global_position.direction_to(get_global_mouse_position())
	return facing if heading==Vector2.ZERO else heading

func draw_bow(progress: float,loaded: bool=true):
	var hot := loaded and (charging or casting)
	var pull := 6.0-progress*10
	var span := 10.0-progress*1.6
	blade.scale = Vector2(1+progress*0.18,span/10)
	bowstring.points = PackedVector2Array([Vector2(5,-span),Vector2(pull,0),Vector2(5,span)])
	nocked.visible = loaded
	nocked.texture = Ranger.arrow(hot)
	nocked.position.x = pull+nocked.texture.get_width()*0.5
	point_light.visible = hot
	point_light.position.x = pull+24
	point_light.modulate.a = 0.35+0.65*progress
	sparks.position = point_light.position
	if sparks.emitting!=hot:
		sparks.emitting = hot

func loose_arrow():
	if not is_multiplayer_authority():
		return
	facing = mouse_heading()
	pivot.rotation = facing.angle()
	var power := 25+80*tension+0.5*rank("shaft") if charging else basic_damage()
	var heat := maxf(tension,0.05) if charging else 0.0
	game.sound.play("bow")
	if not charging and rank("twin")>0:
		for side in [-1,1]:
			game.arrow(global_position+facing.orthogonal()*side*2.6,facing.rotated(side*0.011),power*0.52)
	else:
		game.arrow(global_position,facing,power,heat)
	if charging:
		game.shake = maxf(game.shake,1.0+2.8*tension)
		game.burst(global_position+facing*16,Color("ff9936"),12)
		charge_cd = 10.0*cooldown_factor()
		charging = false
		cooldown = 0.24
		swing = true
		motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		motion.tween_method(draw_bow.bind(false),tension,0.0,0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		motion.tween_callback(finish)
		tension = 0.0

func interrupt_attack():
	if motion and motion.is_valid():
		motion.kill()
	if dash_time>0:
		end_dash()
	charging = false
	tension = 0
	buffered = 0
	finish()

func skill_r():
	if casting or energy<100:
		return
	interrupt_attack()
	reset_steps()
	energy = 0
	casting = true
	walking = 0
	recoil = Vector2.ZERO
	velocity = Vector2.ZERO
	game.start_ultimate(slot)

func begin_star():
	# The dash, if any, has already restored its own mask in interrupt_attack().
	ult_start_position = position
	star_mask = collision_mask
	star_z = z_index
	set_collision_mask_value(1,false)

func save_position() -> Vector2:
	return ult_start_position if star_mask!=-1 else position

func end_ultimate():
	if star_mask!=-1:
		# Restore physics only at the safe origin, also on an interrupted cast.
		position = ult_start_position
		velocity = Vector2.ZERO
		z_index = star_z
		collision_mask = star_mask
		star_mask = -1
	casting = false
	pivot.z_index = 0
	recoil = Vector2.ZERO
	wait_release = is_multiplayer_authority() and Input.is_action_pressed("attack")
	finish()
	refresh_pose()

func skill_e():
	if archer:
		if turret_cd<=0:
			game.place_turret()
			turret_cd = 12*cooldown_factor()
	elif mage:
		if is_instance_valid(active_orb):
			active_orb.triggered = true
		elif orb_cd<=0:
			orb_cd = wave_delay()
			launch_orb.emit(global_position,mouse_heading())
	elif slot==1 and spin_cd<=0:
		if motion and motion.is_valid():
			motion.kill()
		end_cut()
		struck.clear()
		trail.clear()
		if is_multiplayer_authority():
			game.coop.cue("spin",position,mouse_heading())
		game.sound.play("spin")
		spin_cd = 5.0*cooldown_factor()
		spinning = true
		swing = true
		buffered = 0
		cooldown = 0.65
		pivot.scale = Vector2.ONE
		pivot.z_index = 1
		aim = mouse_heading().angle()
		previous = aim-PI
		pivot.rotation = previous
		blade.scale.x *= 1.35
		motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		motion.tween_method(sweep,0.0,1.0,0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		motion.tween_callback(end_cut)
		motion.tween_method(relax,0.0,1.0,0.12)
		motion.tween_callback(finish)
	elif slot==0 and flame_cd<=0:
		flame_cd = 5.0*cooldown_factor()
		game.coop.cue("ignite",position,facing)
		game.sound.play("ignite")
		flame_time = 3.0+0.1*rank("fire")
		update_fire()

func hidden_from_enemies() -> bool:
	return reaper and shadow_time>0

func end_shadow():
	shadow_time = 0
	modulate.a = 1.0
	smoke.emitting = false
	smoke.hide()

func skill_q():
	if reaper:
		if shadow_cd<=0:
			shadow_cd = SHADOW_COOLDOWN*cooldown_factor()
			game.coop.cue("veil",position,facing)
			game.sound.play("veil")
			shadow_time = SHADOW_TIME+0.1*rank("veil")
			modulate.a = 0.35
			smoke.show()
			smoke.restart()
			smoke.emitting = true
			game.burst(global_position,Color("864fbd"),14)
	elif archer:
		if charge_cd<=0 and not charging:
			interrupt_attack()
			charging = true
			pivot.z_index = 1
			draw_bow(0)
	elif not mage and slot==0 and dash_cd<=0:
		reset_steps()
		game.sound.play("dash")
		dash_dir = mouse_heading()
		game.coop.cue("dash",position,dash_dir)
		dash_cd = 2.5*cooldown_factor()
		dash_mask = collision_mask
		set_collision_mask_value(3,false)
		hit_enemies.clear()
		dash_time = DASH_TIME
		ghost_time = 0
		immunity = maxf(immunity,DASH_TIME)

func damage_path(start: Vector2,finish_at: Vector2):
	# A separate capsule covers the actual path, including both endpoints.
	var path := finish_at-start
	dash_hitbox.radius = 7.0
	dash_hitbox.height = path.length()+2.0*dash_hitbox.radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = dash_hitbox
	query.transform = Transform2D(path.angle()-PI/2.0,(start+finish_at)*0.5)
	query.collision_mask = 4
	for result in get_world_2d().direct_space_state.intersect_shape(query,128):
		var enemy = result.collider
		var id: int = enemy.get_instance_id()
		if not hit_enemies.has(id) and enemy.has_method("take_damage"):
			hit_enemies[id] = true
			enemy.take_damage(30+0.5*rank("dash"),dash_dir,92.0)

func end_dash():
	collision_mask = dash_mask
	dash_time = 0.0
	hit_enemies.clear()

func afterimage(hot: bool=false):
	var ghost := Sprite2D.new()
	ghost.texture = body.texture
	ghost.flip_h = body.flip_h
	ghost.z_index = z_index-1 if hot else -1
	ghost.modulate = Color(1,0.26,0.06,0.9) if hot else Color(0.46,0.91,1,0.68)
	get_parent().add_child(ghost)
	ghost.global_position = body.global_position
	var tw := ghost.create_tween()
	tw.tween_property(ghost,"modulate:a",0.0,0.18)
	tw.tween_callback(ghost.queue_free)

func _unhandled_input(event):
	if not is_multiplayer_authority() or game.hud.menu!=game.Hud.Menu.CLOSED:
		return
	if casting or hp<=0 or game.locked or game.won or game.ended:
		return
	if event.is_action_pressed("skill_r"):
		skill_r()
		return
	if charging and event.is_action_released("skill_q"):
		loose_arrow()
		return
	if event.is_action_pressed("skill_q"):
		skill_q()
	elif event.is_action_pressed("skill_e"):
		skill_e()
	if event.is_action_pressed("attack"):
		buffered = 0.13

func reset_steps():
	step_distance = 0.0
	first_step = true
	if step_voice.playing:
		step_voice.stop()

func track_steps(at: Vector2,travel: float,moving: bool):
	if step_zone!=current_zone:
		reset_steps()
		step_zone = current_zone
	if not moving or travel<=0.001 or travel>STRIDE or casting or hp<=0 or game.locked or game.won:
		step_distance = 0.0
		first_step = true
		return
	var distance := -1.0
	if self!=game.player:
		if current_zone!=game.current_zone or not visible or game.player.hp<=0:
			reset_steps()
			return
		distance = at.distance_to(game.player.position)
	step_distance += travel
	var threshold := STRIDE*0.44 if first_step else STRIDE
	if step_distance<threshold:
		return
	step_distance -= threshold
	first_step = false
	var surface := "cave"
	if current_zone=="jungle":
		surface = "stone" if game.jungle.on_stone(at) else "grass"
	game.sound.footstep(step_voice,surface,distance)

func _physics_process(delta):
	if not is_multiplayer_authority() or hp<=0:
		return
	var can_input: bool = game.hud.menu==game.Hud.Menu.CLOSED and not game.locked
	shadow_cd = maxf(0,shadow_cd-delta)
	if shadow_time>0:
		shadow_time -= delta
		if shadow_time<=0.00001:
			end_shadow()
	var speed_multiplier := speed_factor()
	charge_cd = maxf(0,charge_cd-delta)
	turret_cd = maxf(0,turret_cd-delta)
	spin_cd = maxf(0,spin_cd-delta)
	dash_cd = maxf(0,dash_cd-delta)
	flame_cd = maxf(0,flame_cd-delta)
	orb_cd = maxf(0,orb_cd-delta)
	if flame_time>0:
		flame_time = maxf(0,flame_time-delta)
		if not casting:
			update_fire()
	immunity = maxf(0,immunity-delta)
	buffered = maxf(0,buffered-delta)
	cooldown = maxf(0,cooldown-delta)
	body.modulate.a = 0.32 if immunity>0 and int(immunity*16)%2==1 else 1.0
	var axis := Input.get_vector("move_left","move_right","move_up","move_down") if can_input else Vector2.ZERO
	if casting:
		if slot==1:
			velocity = axis*93.0*speed_multiplier+recoil
			recoil = recoil.move_toward(Vector2.ZERO,delta*720)
			move_and_slide()
			walking = walking+delta*15 if axis.length()>0 else 0.0
		return
	if not Input.is_action_pressed("attack"):
		wait_release = false
	if charging:
		facing = mouse_heading()
		pivot.rotation = facing.angle()
		tension = minf(1,tension+delta*(1+rank("draw")*0.02)/DRAW_TIME)
		if is_equal_approx(tension,1.0):
			tension = 1.0
		draw_bow(tension)
		if tension>=1.0 or not Input.is_action_pressed("skill_q"):
			loose_arrow()
	elif not swing:
		if axis != Vector2.ZERO:
			facing = axis
		if get_viewport().gui_get_hovered_control() is Button and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			wait_release = true
		if can_input and not wait_release and cooldown <= 0 and (buffered>0 or Input.is_action_pressed("attack")):
			attack()
		else:
			pivot.rotation = mouse_heading().angle() if archer else facing.angle()-0.55
			pivot.z_index = -1 if facing.y < -0.5 else 0
	elif archer:
		facing = mouse_heading()
		pivot.rotation = facing.angle()
	velocity = axis*(43.0 if charging else (65.0 if swing else 93.0))*speed_multiplier+recoil
	var sliding := dash_time>0
	var start := global_position
	if sliding:
		var before := dash_time/DASH_TIME
		dash_time = maxf(0,dash_time-delta)
		var after := dash_time/DASH_TIME
		velocity = dash_dir*(68.0+2*rank("dash"))*(before*before-after*after)/delta
		ghost_time -= delta
		if ghost_time<=0:
			afterimage()
			ghost_time = 0.026
	recoil = recoil.move_toward(Vector2.ZERO,delta*720)
	move_and_slide()
	# Actual displacement projected onto input ignores idle knockback and walls.
	var travel := (global_position-start).dot(axis.normalized())
	track_steps(position,travel,not sliding and axis!=Vector2.ZERO)
	if sliding:
		damage_path(start,global_position)
		if dash_time<=0:
			end_dash()
	walking = walking+delta*15 if axis.length()>0 else 0.0
	refresh_pose()

func refresh_pose():
	var side := absf(facing.x)>absf(facing.y)
	var direction := 1 if side else (2 if facing.y<0 else 0)
	body.flip_h = side and facing.x<0
	var step := roundi(sin(walking))
	match role:
		Role.WARRIOR: body.texture = Art.hero(direction,step)
		Role.MAGE: body.texture = Art.mage(direction,step)
		Role.ARCHER: body.texture = Ranger.hero(direction,step)
		Role.REAPER: body.texture = Reaper.hero(direction,step)
	body.position.y = (-6 if mage or reaper else -4)-roundf(absf(sin(walking))*2)
	pivot.position = Vector2(0,body.position.y+(5 if mage or reaper else 3))
	queue_redraw()

func heal(amount: float) -> float:
	if hp<=0 or hp>=max_health:
		return 0
	var gained := minf(max_health-hp,amount)
	hp += gained
	return gained

func choose(index: int):
	if (game.started and is_multiplayer_authority()) or index==role or index<0 or index>=WEAPONS.size():
		return
	if casting:
		game.cancel_ultimate()
	end_shadow()
	role = index
	interrupt_attack()
	pivot.rotation = facing.angle()-0.55
	pivot.z_index = -1 if facing.y < -0.5 else 0
	refresh_pose()

func release_spell():
	cast.emit(pivot.global_position,Vector2.from_angle(aim))

func attack(rate: float=1.0):
	facing = mouse_heading()
	if is_multiplayer_authority():
		rate = attack_multiplier()
		game.coop.cue("basic",position,facing,rate)
	buffered = 0
	swing = true
	pivot.z_index = 1
	cooldown = action_delay()
	aim = facing.angle()
	motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var tw := motion
	tw.set_speed_scale(rate)
	if archer:
		pivot.rotation = aim
		tw.tween_method(draw_bow.bind(true),0.0,1.0,0.115).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(loose_arrow)
		tw.tween_method(draw_bow.bind(false),1.0,0.0,0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_callback(finish)
		return
	if mage:
		tw.tween_property(pivot,"rotation",aim-0.93,0.08).from(aim-0.55)
		tw.tween_property(pivot,"rotation",aim,0.08)
		tw.parallel().tween_property(blade,"position:x",5.0,0.08)
		tw.parallel().tween_property(staff_light,"position:x",36.0,0.08)
		tw.tween_callback(release_spell)
		tw.tween_property(blade,"position:x",1.0,0.12)
		tw.parallel().tween_property(staff_light,"position:x",32.0,0.12)
		tw.parallel().tween_property(pivot,"rotation",aim-0.55,0.12)
		tw.tween_callback(finish)
		return
	game.sound.play("scythe" if reaper else "sword")
	previous = aim-deg_to_rad(ARC[slot])*0.5
	struck.clear()
	var fast := slot==0
	var ready_angle := previous+wrapf(pivot.rotation-previous,-PI,PI)
	tw.tween_property(pivot,"rotation",previous,0.05 if fast else 0.135).from(ready_angle).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var cut := tw.tween_method(sweep,0.0,1.0,DURATION[slot])
	cut.set_trans(Tween.TRANS_EXPO if fast else Tween.TRANS_CUBIC)
	cut.set_ease(Tween.EASE_OUT if fast else Tween.EASE_IN_OUT)
	tw.tween_callback(end_cut)
	var recovery := 0.08 if fast else 0.16
	tw.tween_method(relax,0.0,1.0,recovery)
	tw.parallel().tween_property(pivot,"scale",Vector2(0.78,0.78),recovery*0.5).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(pivot,"scale",Vector2.ONE,recovery*0.5).set_delay(recovery*0.5).from(Vector2(0.78,0.78)).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(pivot,"rotation",aim-0.55,recovery).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(finish)

func scythe_hit(target,amount: float,dir: Vector2,ultimate: bool=false):
	if not reaper or target.health<=0 or hp<=0:
		return
	if ultimate:
		game.ultimate_hit(target,amount,dir)
	else:
		target.take_damage(amount,dir)

func drain_hit():
	var gained := heal(life_per_hit())
	if gained>0:
		game.burst(global_position,Color("65ffa1"),6)

func sweep(progress: float):
	var span := TAU if spinning else deg_to_rad(ARC[slot])
	var angle := aim+span*(progress-0.5)
	if spinning:
		facing = Vector2.from_angle(angle)
		refresh_pose()
	pivot.rotation = angle
	hitbox.monitoring = is_multiplayer_authority()
	collider.disabled = not is_multiplayer_authority()
	var radius: float = 62.0+1.0*rank("reach") if spinning else melee_range()
	# Split large physics steps so each swept slice remains convex.
	var parts := maxi(1,ceili(absf(angle-previous)/0.3))
	var start := previous
	for j in (parts if is_multiplayer_authority() else 0):
		var end := lerpf(start,angle,float(j+1)/parts)
		var points := PackedVector2Array([Vector2.ZERO])
		for k in 6:
			points.append(Vector2.from_angle(lerpf(previous-angle-0.015,end-angle+0.015,k/5.0))*radius)
		sector.points = points
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = collider.shape
		query.transform = collider.global_transform
		query.collision_mask = hitbox.collision_mask
		for result in get_world_2d().direct_space_state.intersect_shape(query,128):
			var target = result.collider
			if not struck.has(target) and target.has_method("take_damage"):
				struck[target] = true
				var dir := global_position.direction_to(target.global_position)
				if reaper:
					scythe_hit(target,50 if spinning else basic_damage(),dir)
				else:
					target.take_damage(basic_damage(),dir)
		previous = end
	trail.clear()
	fade = 1
	var length_rad := span*minf(progress,1.0 if spinning else 0.72)
	for k in 33:
		trail.append(Vector2.from_angle(angle-length_rad*(1-k/32.0))*radius)
	queue_redraw()

func relax(value: float):
	fade = 1-value
	queue_redraw()

func end_cut():
	hitbox.monitoring = false
	collider.disabled = true

func stop_actions():
	reset_steps()
	end_shadow()
	if casting:
		game.cancel_ultimate()
	recoil = Vector2.ZERO
	wait_release = true
	active_orb = null
	interrupt_attack()

func finish():
	spinning = false
	pivot.scale = Vector2.ONE
	staff_light.position.x = 32
	hitbox.monitoring = false
	collider.disabled = true
	trail.clear()
	struck.clear()
	swing = false
	equip()
	queue_redraw()

func damage(amount: int,dir: Vector2):
	if not is_multiplayer_authority():
		game.coop.hurt_partner(amount,dir)
		return
	if immunity>0 or hp<=0 or (casting and slot==0):
		return
	hp = maxf(0,hp-maxi(1,amount-game.quests.defense()))
	immunity = 0.85
	recoil = dir*110
	hurt.emit()
	if hp==0:
		died.emit()

func _draw():
	draw_set_transform(Vector2(0,3),0,Vector2(1,0.38))
	draw_circle(Vector2.ZERO,9,Color("180e2099"))
	draw_set_transform(Vector2.ZERO)
	var tint := Color("62d7ff") if slot==0 else Color("ae69ff")
	if burning():
		tint = Color("ff5614")
	var edge := Color("fff6c3") if burning() else Color("faffff")
	for i in range(1,trail.size()):
		var t := i/32.0
		var thickness := (6.0 if slot==0 else 10.0)*sin(PI*t*0.86)
		var a := trail[i-1]
		var b := trail[i]
		var alpha := fade*t
		for j in 3:
			var depth := thickness*(0.3+j*0.45)
			var offset := a.normalized()*depth
			draw_line(pivot.position+a-offset,pivot.position+b-b.normalized()*depth,Color(tint,alpha*(0.85-j*0.26)),thickness*0.75+1)
		draw_line(pivot.position+a,pivot.position+b,Color(edge,alpha),1+2*t)
