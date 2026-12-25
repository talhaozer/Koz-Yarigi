extends Node

# One stable RPC path for both peers, independent of the active map.
var game
var active := false
var partner
var other_id := 0
var zone := 0
var goal := Vector2.ZERO
var save_goal := Vector2.ZERO
var direction := Vector2.DOWN
var send_time := 0.0
var world_time := 0.0
const SHARE_DISTANCE := 480.0
var remote_region := 0
var hit_region := 0
var resolving := false
var orbs := {}
var next_orb := 1
var split_remainder := {}
var solo_trip := false
var traveling := {}
var zones := {}
var kill_owner := 0
var remote_down := false
var local_credit := true
var dot_kind := 0
var remote_ult
var remote_wave
var remote_turret
var foes := {}
var families := {}
var last_hit := {}
var injury_lock := 0.0
var sequence := 0
var last_frame := -1
var last_world := -1
var revision := 0
var hit_revision := 0
var serial := 0
var down_tick := -1

func _ready():
	game = get_parent()
	set_process(false)
	NetworkManager.party_ready.connect(start)
	NetworkManager.session_ended.connect(disconnected)
	NetworkManager.guest_left.connect(detach_guest)

func start():
	var me := multiplayer.get_unique_id()
	for id in NetworkManager.players:
		if id!=me:
			other_id = id
	if not other_id:
		return
	var rejoining: bool = game.started and multiplayer.is_server()
	active = true
	for id in NetworkManager.players:
		zones[id] = "jungle"
	game.drops.begin()
	rescale_party()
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
	if rejoining:
		restore_partner()
	else:
		game.begin(role)
		position_pair()
		SaveManager.resume_world()
	game.camera.make_current()
	set_process(true)
	print("Co-op ready ",me," ",NetworkManager.players)

func rescale_party():
	# Changing the number of players must not heal a damaged target.
	for foe in foes.values():
		var fraction: float = foe.health/foe.max_health
		foe.scale_health()
		foe.health = foe.max_health*fraction
	if is_instance_valid(game.boss) and game.boss.health>0:
		var dragon = game.boss
		var fraction: float = dragon.health/dragon.max_health
		dragon.max_health = 1800 if active else 1000
		dragon.health = dragon.max_health*fraction
		dragon.bar.max_value = dragon.max_health
		dragon.update_health()

# -1 represents the absent guest. The saved owner is always the profile,
# never the transient ENet peer number.
func rebind_loot(previous: int,current: int):
	for entry in game.drops.live.values():
		var item = entry.node
		if item.owner_peer==previous:
			item.owner_peer = current
		if entry.giver==previous:
			entry.giver = current
			item.giver = current
	for orb in orbs.values():
		if is_instance_valid(orb) and orb.owner_peer==previous:
			orb.owner_peer = current
	if split_remainder.has(previous):
		split_remainder[current] = split_remainder[previous]
		split_remainder.erase(previous)

func detach_guest(id: int):
	if not active or id!=other_id:
		return
	cancel_remote()
	for effect in [remote_wave,remote_turret]:
		if is_instance_valid(effect):
			effect.queue_free()
	remote_wave = null
	remote_turret = null
	remote_ult = null
	for foe in foes.values():
		if foe.player==partner:
			foe.player = game.player
			foe.windup = 0
			foe.memory = 0
	if is_instance_valid(game.boss):
		game.boss.player = game.player
	rebind_loot(id,-1)
	partner.hide()
	partner.queue_free()
	partner = null
	active = false
	set_process(false)
	traveling.erase(id)
	zones.erase(id)
	remote_region = -1
	other_id = 0
	remote_down = false
	last_frame = -1
	down_tick = -1
	injury_lock = 0
	last_hit.clear()
	revision = 0
	hit_revision = 0
	rescale_party()
	game.sync_simulation()
	game.hud.queue_redraw()

func prepare_rejoin():
	# Defeating the dragon while the guest is away ends that encounter.
	var row := SaveManager.cached_client
	if row.get("current_zone")=="boss" and (not is_instance_valid(game.boss) or game.boss.health<=0):
		row.current_zone = "jungle"
		row.position = SaveManager.Codec.point(game.RECOVERY)

func restore_partner():
	var row := SaveManager.cached_client
	remote_region = maxi(0,game.ZONES.find(row.get("current_zone","jungle")))
	if remote_region==1:
		game.load_crypt()
	elif remote_region==2:
		game.load_arena()
	rebind_loot(-1,other_id)
	partner.current_zone = game.ZONES[remote_region]
	zones[other_id] = partner.current_zone
	zones[1] = game.current_zone
	partner.max_health = maxi(1,int(row.get("max_health",100)))
	partner.hp = clampf(row.get("hp",partner.max_health),0.001,partner.max_health)
	goal = SaveManager.safe_position(row,remote_region,game.BASE)
	partner.position = goal
	save_goal = goal
	game.get_tree().paused = false
	game.sync_simulation()
	game.hud.queue_redraw()
	SaveManager.notify("İkinci oyuncu yeniden katıldı.")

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
	save_goal = goal
	game.focus_point = game.player.position
	if not game.in_arena:
		game.camera.position = game.focus_point

func living(area: int) -> Array:
	var result := []
	if game.region()==area and game.player.hp>0 and not game.reviving and not solo_trip:
		result.append(game.player)
	if active and remote_region==area and not traveling.has(other_id) and not remote_down and partner.hp>0:
		result.append(partner)
	return result

func nearest(at: Vector2,area: int):
	var best = null
	var distance := INF
	for p in living(area):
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
	if not active or not NetworkManager.running or game.ended:
		return
	var p = game.player
	injury_lock = maxf(0.0,injury_lock-delta)
	if not (partner.casting and partner.slot==0):
		partner.position = partner.position.lerp(goal,1.0-exp(-delta*32))
		if not partner.casting and not partner.swing:
			partner.pivot.rotation = lerp_angle(partner.pivot.rotation,direction.angle(),1-exp(-delta*24))
	partner.queue_redraw()
	send_time -= delta
	if send_time<=0:
		send_time = maxf(0,send_time+1.0/30)
		sequence += 1
		var gait: float = 0.0 if p.casting or p.dash_time>0 else p.walking
		# The reliable cast replays every cut. A late pose must never pull the
		# returning replica back to a vertex, even if the channels arrive out of order.
		var at: Vector2 = p.save_position() if game.region()==remote_region else p.position
		pose.rpc(zone,sequence,game.region(),at,p.facing,gait,p.mouse_heading(),p.pivot.rotation,p.hp,p.max_health,
			p.shadow_time,p.flame_time,p.charging,p.tension,p.dash_time,p.body.modulate.a,p.save_position())
	if multiplayer.is_server():
		world_time -= delta
		if world_time<=0:
			world_time = maxf(0,world_time+0.05)
			broadcast_world()

func accepts(epoch: int) -> bool:
	return active and NetworkManager.running and zone==epoch and not game.ended

@rpc("any_peer","call_remote","unreliable_ordered",1)
func pose(epoch: int,tick: int,area: int,at: Vector2,facing: Vector2,walking: float,aim: Vector2,rotation: float,hp: float,maximum: int,veil: float,fire: float,charging: bool,tension: float,dash: float,opacity: float,stable: Vector2):
	if not accepts(epoch) or multiplayer.get_remote_sender_id()!=other_id or tick<=maxi(last_frame,down_tick) or area!=remote_region:
		return
	if not at.is_finite() or not facing.is_finite() or not aim.is_finite() or not is_finite(hp) or not is_finite(rotation) or not is_finite(walking):
		return
	if not is_finite(veil) or not is_finite(fire) or not is_finite(tension) or not is_finite(dash) or not is_finite(opacity):
		return
	if not stable.is_finite():
		return
	save_goal = stable
	last_frame = tick
	# Read movement from accepted poses, never from the interpolation tail.
	# Walking time is zero during a dash or ultimate. No audio RPC is needed.
	var travel := goal.distance_to(at)
	var moving := walking>0 and dash<=0 and hp>0 and not remote_down and traveling.is_empty()
	partner.track_steps(at,travel,moving)
	goal = at
	direction = Vector2.from_angle(rotation)
	partner.remote_aim = aim
	partner.max_health = clampi(maximum,1,10000)
	if not remote_down and hp>0 and tick>down_tick:
		partner.hp = clampf(hp,0.01,partner.max_health)
	if not (partner.casting and partner.slot==0) and partner.position.distance_to(at)>110:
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
	if dash>0 and partner.slot==0 and partner.visible:
		partner.afterimage()

func announce_life():
	var me := multiplayer.get_unique_id()
	traveling.erase(me)
	zones[me] = game.current_zone
	game.player.current_zone = game.current_zone
	sequence += 1
	life.rpc(zone,sequence,game.region(),game.player.hp,game.player.position)
	game.sync_simulation()

@rpc("any_peer","call_remote","reliable")
func life(epoch: int,tick: int,area: int,hp: float,at: Vector2):
	if not active or epoch!=zone or multiplayer.get_remote_sender_id()!=other_id or tick<=down_tick:
		return
	if area not in [0,1,2] or not at.is_finite() or not is_finite(hp):
		return
	if area!=remote_region and traveling.get(other_id,-1)!=area and not (area==0 and remote_down):
		return
	down_tick = tick
	traveling.erase(other_id)
	zones[other_id] = game.ZONES[area]
	partner.current_zone = zones[other_id]
	var was_fighting := remote_region==2 and not remote_down
	if hp<=0 and not remote_down and multiplayer.is_server():
		game.drops.death(other_id,remote_region,at)
	if area!=remote_region:
		cancel_remote()
	remote_region = area
	remote_down = hp<=0
	partner.hp = clampf(hp,0,partner.max_health)
	partner.position = at
	goal = at
	save_goal = at
	game.sync_simulation()
	if remote_down:
		cancel_remote()
	if was_fighting and remote_down:
		check_party()

# A retreat ends only the current dragon encounter, never the session.
func check_party():
	if not active or not multiplayer.is_server() or not is_instance_valid(game.boss):
		return
	if game.boss.health>0 and living(2).is_empty():
		reset_fight.rpc(zone)

@rpc("authority","call_local","reliable")
func reset_fight(epoch: int):
	if active and epoch==zone:
		game.reset_dragon()

func hurt_partner(amount: int,dir: Vector2):
	if multiplayer.is_server() and injury_lock<=0 and partner.hp>0 and not traveling.has(other_id):
		injury_lock = 0.12
		hurt.rpc_id(other_id,zone,remote_region,amount,dir)

@rpc("authority","call_remote","reliable")
func hurt(epoch: int,area: int,amount: int,dir: Vector2):
	if accepts(epoch) and area==game.region() and not game.locked and not game.won:
		game.player.damage(amount,dir)

# Reliable animation starts, continuous heading in pose(). Remote replay
# never runs the input, hit queries or projectile damage of its owner.
func cue(key: String,at: Vector2,dir: Vector2,value: float=0.0):
	if active and not game.locked and game.region()==remote_region:
		action.rpc(zone,game.region(),key,at,dir,value)

func cancel_remote():
	partner.reset_steps()
	if is_instance_valid(remote_ult):
		remote_ult.cancel()
	if partner.star_mask!=-1:
		partner.end_ultimate()
	else:
		partner.casting = false
	partner.interrupt_attack()
	partner.end_shadow()

@rpc("any_peer","call_remote","reliable")
func action(epoch: int,area: int,key: String,at: Vector2,dir: Vector2,value: float):
	if not accepts(epoch) or multiplayer.get_remote_sender_id()!=other_id or not at.is_finite() or not dir.is_finite() or not is_finite(value):
		return
	var p = partner
	if remote_down or game.locked or area!=remote_region or area!=game.region():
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
				p.attack(clampf(value,1.0,1.32))
		"spin":
			if p.reaper and not p.casting:
				p.spin_cd = 0
				p.remote_aim = dir
				p.skill_e()
		"ultimate":
			cancel_remote()
			p.global_position = at
			p.remote_aim = dir
			p.casting = true
			remote_ult = game.Ultimate.new()
			if p.slot==game.Ultimate.SWORD:
				goal = p.position
				save_goal = goal
				remote_ult.aim_star(dir,value)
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
			if key=="dash":
				p.reset_steps()
			game.sound.play(key)
			game.burst(at,Color("a975ff") if key=="veil" else Color("ffb352") if key=="ignite" else Color("79daff"),12)

# Only the host decides whether a request damages a living enemy.
func hit(target,amount: float,dir: Vector2,push: float):
	if not accepts(zone):
		return
	if game.locked or game.won or target.get_parent()!=game.actors:
		return
	var id: int = -1 if target==game.boss else target.net_id
	var power: float = game.player.scaled_damage(amount)
	if multiplayer.is_server():
		commit(target,id,power,dir,push,1,game.dealing_ultimate)
	else:
		request_hit.rpc_id(1,zone,id,power,dir,push,game.dealing_ultimate)

func lookup(id: int):
	if id==-1:
		return game.boss if is_instance_valid(game.boss) else null
	var foe = foes.get(id)
	if is_instance_valid(foe):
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
	if target.get_parent()!=game.actors_for(remote_region) or remote_down or traveling.has(other_id):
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

func commit(target,id: int,amount: float,dir: Vector2,push: float,author: int,ultimate: bool,dot: int=0):
	if not multiplayer.is_server() or target.health<=0:
		return
	var remaining := maxf(0,snappedf(target.health-amount,0.001))
	if dot==0 and remaining>0:
		game.ailments.apply(target,author)
	if active:
		revision += 1
		resolve_hit.rpc(zone,revision,id,target.position,remaining,amount,dir,push,author,ultimate,dot)
	else:
		resolve_hit(zone,0,id,target.position,remaining,amount,dir,push,author,ultimate,dot)

@rpc("authority","call_local","reliable")
func resolve_hit(epoch: int,rev: int,id: int,at: Vector2,hp: float,amount: float,dir: Vector2,push: float,author: int,ultimate: bool,dot: int=0):
	if (active and (epoch!=zone or rev<=hit_revision)) or (not active and not multiplayer.is_server()):
		return
	hit_revision = rev
	var target = lookup(id)
	if not is_instance_valid(target) or target.health<=0:
		return
	hit_region = 2 if id==-1 else target.camp.region()
	local_credit = author==multiplayer.get_unique_id()
	var previous: bool = game.dealing_ultimate
	game.dealing_ultimate = ultimate
	if hp<=0:
		target.position = at
	resolving = true
	kill_owner = 0
	if hp<=0 and active and multiplayer.is_server():
		var pair := living(hit_region)
		if pair.size()<2 or not close_enough(hit_region,pair[0].position,pair[1].position):
			kill_owner = author
	dot_kind = dot
	target.apply_hit(amount,hp,dir,push)
	dot_kind = 0
	resolving = false
	kill_owner = 0
	game.dealing_ultimate = previous
	local_credit = true

func share_drop(kind: int,n: int,at: Vector2,area: int=-1):
	if not multiplayer.is_server():
		return
	if area<0:
		area = hit_region if resolving else game.region()
	var owner_id := kill_owner if resolving else 0
	if kind==0:
		var first := next_orb
		next_orb += game.orb_count(n)
		drop_xp.rpc(n,at,randi(),area,first,owner_id,resolving and hit_region==2 and owner_id==0)
	elif kind==1:
		game.drops.relic(n,at,area,owner_id)
	elif kind==2:
		game.drops.spawn("heart",0,at,area,owner_id)

@rpc("authority","call_local","reliable")
func drop_xp(n: int,at: Vector2,seed_value: int,area: int,first: int,owner_id: int,party_boss: bool):
	if active:
		game.spawn_xp(n,at,seed_value,area,first,owner_id)
		# Both fought the dragon together. The victory UI lets each leave
		# separately, so the first exit must not take the entire reward.
		if party_boss:
			for uid in range(first,first+game.orb_count(n)):
				orbs[uid].shared_victory = true

func close_enough(area: int,a: Vector2,b: Vector2) -> bool:
	if a.distance_squared_to(b)>SHARE_DISTANCE*SHARE_DISTANCE:
		return false
	if area==1:
		var rim: PackedVector2Array = game.crypt.rim
		for i in rim.size():
			if Geometry2D.segment_intersects_segment(a,b,rim[i-1],rim[i])!=null:
				return false
	return true

# Only the server chooses a collector. Fractions are carried per collector
# across small orbs so that each group of five XP splits exactly 3 + 2.
func collect(orb,collector):
	if not multiplayer.is_server() or not orbs.has(orb.net_id):
		return
	var party := living(orb.region)
	if not party.has(collector) or collector.position.distance_to(orb.position)>9:
		return
	var id: int = collector.get_multiplayer_authority()
	var share := 0
	if orb.owner_peer!=0 and orb.owner_peer!=id:
		return
	if orb.shared_victory or (orb.owner_peer==0 and party.size()==2 and close_enough(orb.region,party[0].position,party[1].position)):
		var units: int = 2*orb.value+split_remainder.get(id,2)
		share = floori(float(units)/5)
		split_remainder[id] = units%5
	award.rpc(orb.net_id,id,share)

@rpc("authority","call_local","reliable")
func award(id: int,collector: int,share: int):
	var orb = orbs.get(id)
	if not active or not is_instance_valid(orb):
		return
	orbs.erase(id)
	var amount: int = orb.value-share if collector==multiplayer.get_unique_id() else share
	orb.grant(amount)

func broadcast_world():
	serial += 1
	var rows := PackedFloat32Array()
	for id in foes:
		var f = foes[id]
		if is_instance_valid(f) and f.camp.region()==remote_region and f.health>0:
			rows.append_array(PackedFloat32Array([id,f.position.x,f.position.y,f.health,f.windup,float(f.body.flip_h),float(f.camp.engaged),float(f.player==game.player),game.ailments.flags(f)]))
	var boss_data := []
	if remote_region==2 and is_instance_valid(game.boss) and game.boss.health>0:
		boss_data = game.boss.snapshot()
		boss_data.append(game.ailments.flags(game.boss))
	state.rpc(zone,serial,revision,rows,boss_data)

@rpc("authority","call_remote","unreliable_ordered",2)
func state(epoch: int,tick: int,rev: int,rows: PackedFloat32Array,boss_data: Array):
	if not accepts(epoch) or tick<=last_world:
		return
	last_world = tick
	for i in range(0,rows.size(),9):
		var f = lookup(int(rows[i]))
		if not is_instance_valid(f) or f.health<=0:
			continue
		game.ailments.paint(f,int(rows[i+8]))
		f.goal = Vector2(rows[i+1],rows[i+2])
		if rev==hit_revision:
			f.health = rows[i+3]
		f.windup = rows[i+4]
		f.body.flip_h = rows[i+5]>0
		f.camp.engaged = rows[i+6]>0
		f.player = partner if rows[i+7]>0 else game.player
	if not boss_data.is_empty() and game.in_arena and is_instance_valid(game.boss) and game.boss.health>0:
		game.boss.mirror(boss_data,rev==hit_revision)
		game.ailments.paint(game.boss,boss_data.back())

@rpc("authority","call_remote","reliable")
func repopulate(epoch: int,id: int):
	if epoch==zone and families.has(id):
		var camp = families[id]
		if camp.fighters.is_empty():
			camp.cooldown = 0
			camp.populate()
			camp.queue_redraw()

# Entering a portal never changes the other peer's room or network epoch.
func travel(dest: int):
	if game.locked or game.reviving or solo_trip:
		return
	if multiplayer.is_server():
		authorize(dest,game.player.position,1)
	else:
		request_travel.rpc_id(1,zone,dest,game.player.position)

@rpc("any_peer","call_remote","reliable")
func request_travel(epoch: int,dest: int,at: Vector2):
	if accepts(epoch) and multiplayer.is_server() and multiplayer.get_remote_sender_id()==other_id and at.is_finite() and not remote_down:
		if at.distance_to(goal)<96 or remote_region==2:
			authorize(dest,at,other_id)

func authorize(dest: int,at: Vector2,peer_id: int):
	if game.ended or traveling.has(peer_id):
		return
	var origin: int = game.region() if peer_id==1 else remote_region
	if origin==2:
		if dest!=0 or (is_instance_valid(game.boss) and game.boss.health>0):
			return
	elif origin==1:
		if dest!=0 or at.distance_to(game.Crypt.EXIT)>52:
			return
	elif dest==1:
		if at.distance_to(game.Jungle.CRYPT)>52:
			return
	elif dest!=2 or at.distance_to(game.Jungle.GATE)>78:
		return
	if dest==2 and (game.region()==2 or remote_region==2) and (not is_instance_valid(game.boss) or game.boss.health<=0):
		return
	begin_trip.rpc(peer_id,dest)

@rpc("authority","call_local","reliable")
func begin_trip(peer_id: int,dest: int):
	if not active or traveling.has(peer_id):
		return
	# Both sides keep the same network IDs, even for hidden rooms.
	if dest==1:
		game.load_crypt()
	elif dest==2:
		game.load_arena()
	traveling[peer_id] = dest
	cancel_remote()
	game.sync_simulation()
	if peer_id!=multiplayer.get_unique_id():
		return
	if game.locked or game.player.hp<=0:
		announce_life()
		return
	solo_trip = true
	game.hud.close_menu()
	game.transition(dest==2,dest==1 or game.depths)

func room_ready():
	if game.in_arena and (not is_instance_valid(game.boss) or game.boss.health<=0):
		game.change_room(false)
	solo_trip = false
	game.unlock()
	if active:
		announce_life()
	else:
		traveling.clear()
	if game.stats.pending>0:
		game.show_upgrade()

@rpc("authority","call_remote","reliable")
func boss_fx(epoch: int,at: Vector2,force: float):
	if accepts(epoch):
		game.dragon_shock(at,force)
