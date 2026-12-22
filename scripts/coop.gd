extends Node

# One stable RPC path for both peers, independent of the active map.
var game
var active := false
var partner
var other_id := 0
var zone := 0
var goal := Vector2.ZERO
var direction := Vector2.DOWN
var send_time := 0.0
var world_time := 0.0
var respawn := 0.0
var remote_down := false
var local_credit := true
var remote_ult
var remote_wave
var remote_turret
var foes := {}
var families := {}
var last_hit := {}
var injury_lock := 0.0
var awaiting := false
var remote_ready := false
var self_ready := false
var sequence := 0
var last_frame := -1
var last_world := -1
var revision := 0
var hit_revision := 0
var serial := 0
var health_tick := -1
var down_tick := -1

func _ready():
	game = get_parent()
	set_process(false)
	NetworkManager.party_ready.connect(start)
	NetworkManager.session_ended.connect(disconnected)

func start():
	var me := multiplayer.get_unique_id()
	for id in NetworkManager.players:
		if id!=me:
			other_id = id
	if not other_id:
		return
	active = true
	var local = game.player
	local.name = str(me)
	local.set_multiplayer_authority(me)
	partner = game.Player.instantiate()
	partner.name = str(other_id)
	partner.game = game
	partner.set_multiplayer_authority(other_id)
	partner.collision_layer = 0
	partner.collision_mask = 0
	game.actors.add_child(partner)
	partner.choose(NetworkManager.players[other_id])
	partner.refresh_pose()
	partner.set_physics_process(false)
	partner.set_process_unhandled_input(false)
	partner.body.material = game.Night.unlit()
	var badge := preload("res://scripts/partner_badge.gd").new()
	partner.add_child(badge)
	var role: int = NetworkManager.players[me]
	game.hud.selected = role
	game.hud.portrait.texture = game.hud.faces[role]
	game.begin(role)
	position_pair()
	game.camera.make_current()
	set_process(true)
	print("Co-op ready ",me," ",NetworkManager.players)

func disconnected():
	active = false
	set_process(false)
	game.locked = true
	game.get_tree().paused = false
	game.get_tree().reload_current_scene.call_deferred()

func position_pair():
	var offset := Vector2(17,0) if multiplayer.is_server() else Vector2(-17,0)
	var center: Vector2 = game.player.position
	game.player.position = center-offset
	goal = center+offset
	partner.position = goal
	game.focus_point = game.player.position
	if not game.in_arena:
		game.camera.position = game.focus_point

func nearest(at: Vector2):
	var best = null
	var distance := INF
	for p in [game.player,partner]:
		if p!=null and p.hp>0 and not p.hidden_from_enemies():
			var d := at.distance_squared_to(p.position)
			if d<distance:
				best = p
				distance = d
	return best

func register_camp(camp):
	var index: int = (10+game.Crypt.CENTERS.find(camp.position)) if camp.dark else game.Jungle.SITES.find(camp.position)
	families[index] = camp
	return index

func _process(delta):
	if not active or not NetworkManager.running or game.locked or game.ended or game.won:
		return
	var p = game.player
	injury_lock = maxf(0.0,injury_lock-delta)
	if p.hp<=0 and partner.hp>0:
		respawn -= delta
		if respawn<=0:
			respawn = 0.0
			p.position = partner.position
			p.hp = ceilf(p.max_health*0.5)
			p.immunity = 2.0
			p.show()
			p.wait_release = true
			announce_life()
			if game.stats.pending>0:
				game.show_upgrade()
	if not (partner.casting and partner.slot==0):
		partner.position = partner.position.lerp(goal,1.0-exp(-delta*32))
		if not partner.casting and not partner.swing:
			partner.pivot.rotation = lerp_angle(partner.pivot.rotation,direction.angle(),1-exp(-delta*24))
	partner.queue_redraw()
	send_time -= delta
	if send_time<=0:
		send_time = maxf(0,send_time+1.0/30)
		sequence += 1
		pose.rpc(zone,sequence,p.position,p.facing,p.walking,p.mouse_heading(),p.pivot.rotation,p.hp,p.max_health,
			p.shadow_time,p.flame_time,p.charging,p.tension,p.dash_time,p.body.modulate.a)
	if multiplayer.is_server():
		world_time -= delta
		if world_time<=0:
			world_time = maxf(0,world_time+0.05)
			broadcast_world()

func accepts(epoch: int) -> bool:
	return active and NetworkManager.running and zone==epoch and not game.ended and not game.locked and not game.won

@rpc("any_peer","call_remote","unreliable_ordered",1)
func pose(epoch: int,tick: int,at: Vector2,facing: Vector2,walking: float,aim: Vector2,rotation: float,hp: float,maximum: int,veil: float,fire: float,charging: bool,tension: float,dash: float,opacity: float):
	if not accepts(epoch) or multiplayer.get_remote_sender_id()!=other_id or tick<=last_frame:
		return
	if not at.is_finite() or not facing.is_finite() or not aim.is_finite() or not is_finite(hp) or not is_finite(rotation) or not is_finite(walking):
		return
	if not is_finite(veil) or not is_finite(fire) or not is_finite(tension) or not is_finite(dash) or not is_finite(opacity):
		return
	last_frame = tick
	goal = at
	direction = Vector2.from_angle(rotation)
	partner.remote_aim = aim
	partner.max_health = clampi(maximum,1,10000)
	if not remote_down and hp>0 and tick>down_tick:
		partner.hp = clampf(hp,0.01,partner.max_health)
	if partner.position.distance_to(at)>110:
		partner.position = at
	partner.body.modulate.a = clampf(opacity,0.0,1.0)
	partner.shadow_time = clampf(veil,0,20)
	partner.modulate.a = 0.35 if partner.hidden_from_enemies() else 1.0
	partner.smoke.visible = partner.hidden_from_enemies()
	partner.smoke.emitting = partner.hidden_from_enemies()
	partner.flame_time = clampf(fire,0,30)
	if not partner.casting:
		partner.update_fire()
		if not partner.swing:
			partner.facing = facing
			partner.walking = walking
			partner.refresh_pose()
			if partner.archer:
				partner.charging = charging
				partner.draw_bow(clampf(tension,0,1),charging)
	if dash>0 and partner.slot==0:
		partner.afterimage()

func announce_life():
	sequence += 1
	life.rpc(zone,sequence,game.player.hp,game.player.position)

@rpc("any_peer","call_remote","reliable")
func life(epoch: int,tick: int,hp: float,at: Vector2):
	if not active or epoch!=zone or multiplayer.get_remote_sender_id()!=other_id or tick<=down_tick:
		return
	if not at.is_finite() or not is_finite(hp):
		return
	down_tick = tick
	remote_down = hp<=0
	partner.hp = clampf(hp,0,partner.max_health)
	partner.position = at
	goal = at
	partner.visible = not remote_down
	if remote_down:
		cancel_remote()
	check_party()

func down():
	game.player.stop_actions()
	game.player.hide()
	game.hud.close_menu()
	respawn = 8.0
	announce_life()
	check_party()

func check_party():
	if multiplayer.is_server() and remote_down and game.player.hp<=0 and not game.ended:
		wipe.rpc()

@rpc("authority","call_local","reliable")
func wipe():
	if active:
		game.hud.close_menu()
		game.finish_game()

func hurt_partner(amount: int,dir: Vector2):
	if multiplayer.is_server() and injury_lock<=0 and partner.hp>0:
		injury_lock = 0.12
		hurt.rpc_id(other_id,zone,amount,dir)

@rpc("authority","call_remote","reliable")
func hurt(epoch: int,amount: int,dir: Vector2):
	if accepts(epoch):
		game.player.damage(amount,dir)

# Reliable animation starts, continuous heading in pose(). Remote replay
# never runs the input, hit queries or projectile damage of its owner.
func cue(key: String,at: Vector2,dir: Vector2,value: float=0.0):
	if active and not game.locked:
		action.rpc(zone,key,at,dir,value)

func cancel_remote():
	if is_instance_valid(remote_ult):
		remote_ult.done = true
		remote_ult.queue_free()
	partner.casting = false
	partner.interrupt_attack()
	partner.end_shadow()

@rpc("any_peer","call_remote","reliable")
func action(epoch: int,key: String,at: Vector2,dir: Vector2,value: float):
	if not accepts(epoch) or multiplayer.get_remote_sender_id()!=other_id or not at.is_finite() or not dir.is_finite() or not is_finite(value):
		return
	var p = partner
	if remote_down:
		return
	if key not in ["basic","ultimate"] and not (key in [
		["dash","ignite"],["staff","orb","blast"],["arrow","nova","turret"],["spin","veil"]
	][p.role]):
		return
	match key:
		"basic":
			if not p.casting:
				p.interrupt_attack()
				p.remote_aim = dir
				p.attack()
		"spin":
			if p.reaper and not p.casting:
				p.spin_cd = 0
				p.remote_aim = dir
				p.skill_e()
		"ultimate":
			cancel_remote()
			p.position = at
			p.remote_aim = dir
			p.remote_range = clampf(value,0,112)
			p.casting = true
			remote_ult = game.Ultimate.new()
			remote_ult.game = game
			remote_ult.hero = p
			remote_ult.kind = p.slot
			game.effects.add_child(remote_ult)
		"arrow","nova":
			var shot = game.Arrow.new()
			shot.game = game
			shot.visual_only = true
			shot.position = at
			shot.direction = dir.normalized()
			shot.heat = clampf(value,0,1)
			shot.nova = key=="nova"
			game.effects.add_child(shot)
			if not shot.nova:
				game.sound.play("bow")
		"staff","orb":
			var shot = game.Spell.instantiate()
			shot.position = at
			shot.direction = dir.normalized()
			shot.charged = key=="orb"
			shot.visual_only = true
			if shot.charged:
				remote_wave = shot
			else:
				shot.impact.connect(game.spell_impact)
				game.sound.play("staff")
			game.effects.add_child(shot)
		"blast":
			if is_instance_valid(remote_wave):
				remote_wave.queue_free()
			game.blast_effect(at,clampf(value,0,160))
		"turret":
			if is_instance_valid(remote_turret):
				remote_turret.queue_free()
			remote_turret = game.Turret.new()
			remote_turret.game = game
			remote_turret.visual_only = true
			remote_turret.position = at
			game.effects.add_child(remote_turret)
		"dash","ignite","veil":
			game.sound.play(key)
			game.burst(at,Color("a975ff") if key=="veil" else Color("ffb352") if key=="ignite" else Color("79daff"),12)

# Only the host decides whether a request damages a living enemy.
func hit(target,amount: float,dir: Vector2,push: float):
	if not accepts(zone):
		return
	var id: int = -1 if target==game.boss else target.net_id
	var power: float = game.player.scaled_damage(amount)
	if multiplayer.is_server():
		commit(target,id,power,dir,push,1,game.dealing_ultimate)
	else:
		request_hit.rpc_id(1,zone,id,power,dir,push,game.dealing_ultimate)

func lookup(id: int):
	if id==-1:
		return game.boss if game.in_arena else null
	var foe = foes.get(id)
	if is_instance_valid(foe) and foe.get_parent()==game.actors:
		return foe
	return null

@rpc("any_peer","call_remote","reliable")
func request_hit(epoch: int,id: int,amount: float,dir: Vector2,push: float,ultimate: bool):
	if not multiplayer.is_server() or not accepts(epoch) or multiplayer.get_remote_sender_id()!=other_id:
		return
	var target = lookup(id)
	if not is_instance_valid(target) or partner.hp<=0 or target.health<=0:
		return
	if not is_finite(amount) or not dir.is_finite() or not is_finite(push) or amount<=0 or amount>320:
		return
	var reach: float = [220,520,600,160][partner.role]
	if partner.position.distance_to(target.position)>reach:
		if not partner.archer or not is_instance_valid(remote_turret) or remote_turret.position.distance_to(target.position)>280:
			return
	var now := Time.get_ticks_msec()
	var samples: Array = last_hit.get(id,[])
	while not samples.is_empty() and now-samples[0]>500:
		samples.pop_front()
	if samples.size()>=12:
		return
	samples.append(now)
	last_hit[id] = samples
	commit(target,id,amount,dir.limit_length(),clampf(push,-1,240),other_id,ultimate)

func commit(target,id: int,amount: float,dir: Vector2,push: float,author: int,ultimate: bool):
	if target.health<=0:
		return
	revision += 1
	var remaining := maxf(0,snappedf(target.health-amount,0.001))
	resolve_hit.rpc(zone,revision,id,target.position,remaining,amount,dir,push,author,ultimate)

@rpc("authority","call_local","reliable")
func resolve_hit(epoch: int,rev: int,id: int,at: Vector2,hp: float,amount: float,dir: Vector2,push: float,author: int,ultimate: bool):
	if not active or epoch!=zone or rev<=hit_revision:
		return
	hit_revision = rev
	var target = lookup(id)
	if not is_instance_valid(target) or target.health<=0:
		return
	local_credit = author==multiplayer.get_unique_id()
	var previous: bool = game.dealing_ultimate
	game.dealing_ultimate = ultimate
	if hp<=0:
		target.position = at
	target.apply_hit(amount,hp,dir,push)
	if local_credit and game.player.reaper:
		game.player.drain_hit()
	game.dealing_ultimate = previous
	local_credit = true

func share_drop(kind: int,n: int,at: Vector2):
	if multiplayer.is_server():
		drop.rpc(zone,kind,n,at,randi())

@rpc("authority","call_local","reliable")
func drop(epoch: int,kind: int,n: int,at: Vector2,seed_value: int):
	if not active or epoch!=zone:
		return
	match kind:
		0: game.spawn_xp(n,at,seed_value)
		1: game.drop_relic(n,at)
		2:
			if not game.player.reaper:
				game.drop_heart(at)

func broadcast_world():
	serial += 1
	var rows := PackedFloat32Array()
	for id in foes:
		var f = foes[id]
		if is_instance_valid(f) and f.get_parent()==game.actors and f.health>0:
			rows.append_array(PackedFloat32Array([id,f.position.x,f.position.y,f.health,f.windup,float(f.body.flip_h),float(f.camp.engaged),float(f.player==game.player)]))
	var boss_data := []
	if game.in_arena and is_instance_valid(game.boss):
		boss_data = game.boss.snapshot()
	state.rpc(zone,serial,revision,rows,boss_data)

@rpc("authority","call_remote","unreliable_ordered",2)
func state(epoch: int,tick: int,rev: int,rows: PackedFloat32Array,boss_data: Array):
	if not accepts(epoch) or tick<=last_world:
		return
	last_world = tick
	for i in range(0,rows.size(),8):
		var f = lookup(int(rows[i]))
		if not is_instance_valid(f) or f.health<=0:
			continue
		f.goal = Vector2(rows[i+1],rows[i+2])
		if rev==hit_revision:
			f.health = rows[i+3]
		f.windup = rows[i+4]
		f.body.flip_h = rows[i+5]>0
		f.camp.engaged = rows[i+6]>0
		f.player = partner if rows[i+7]>0 else game.player
	if not boss_data.is_empty() and is_instance_valid(game.boss):
		game.boss.mirror(boss_data,rev==hit_revision)

@rpc("authority","call_remote","reliable")
func repopulate(epoch: int,id: int):
	if epoch==zone and families.has(id):
		var camp = families[id]
		if camp.fighters.is_empty():
			camp.cooldown = 0
			camp.populate()
			camp.queue_redraw()

# Reliable, epoch-tagged changes prevent stale poses or hits crossing a portal.
func travel(dest: int):
	if multiplayer.is_server():
		authorize(dest,game.player.position)
	else:
		request_travel.rpc_id(1,zone,dest,game.player.position)

@rpc("any_peer","call_remote","reliable")
func request_travel(epoch: int,dest: int,at: Vector2):
	if active and multiplayer.is_server() and epoch==zone and multiplayer.get_remote_sender_id()==other_id and at.is_finite() and (partner.hp>0 or game.won):
		if at.distance_to(goal)<96 or game.won:
			authorize(dest,at)

func authorize(dest: int,at: Vector2):
	if game.locked or game.ended:
		return
	if game.in_arena:
		if not game.won or dest!=0:
			return
	elif game.depths:
		if dest!=0 or at.distance_to(game.Crypt.EXIT)>52:
			return
	elif dest==1:
		if at.distance_to(game.Jungle.CRYPT)>52:
			return
	elif dest!=2 or at.distance_to(game.Jungle.GATE)>78:
		return
	move_party.rpc(zone+1,dest)

@rpc("authority","call_local","reliable")
func move_party(epoch: int,dest: int):
	if not active or epoch!=zone+1:
		return
	zone = epoch
	remote_ready = false
	self_ready = false
	awaiting = true
	last_hit.clear()
	game.hud.close_menu()
	cancel_remote()
	game.transition(dest==2,dest==1 or game.depths)

func room_ready():
	position_pair()
	self_ready = true
	if multiplayer.is_server():
		if remote_ready:
			resume_party.rpc(zone)
	else:
		ack.rpc_id(1,zone)

@rpc("any_peer","call_remote","reliable")
func ack(epoch: int):
	if multiplayer.is_server() and awaiting and epoch==zone and multiplayer.get_remote_sender_id()==other_id:
		remote_ready = true
		if self_ready:
			resume_party.rpc(zone)

@rpc("authority","call_local","reliable")
func resume_party(epoch: int):
	if not active or not awaiting or epoch!=zone:
		return
	awaiting = false
	game.unlock()
	# Recover life changes racing the fade on the previous map.
	announce_life()
	if game.stats.pending>0 and game.player.hp>0:
		game.show_upgrade()

@rpc("authority","call_remote","reliable")
func boss_fx(epoch: int,at: Vector2,force: float):
	if accepts(epoch):
		game.dragon_shock(at,force)
