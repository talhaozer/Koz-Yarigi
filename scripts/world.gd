extends Node2D

const Arrow = preload("res://scripts/arrow.gd")
const Turret = preload("res://scripts/turret.gd")
const Ultimate = preload("res://scripts/ultimate.gd")
const ZONES = ["jungle","dungeon","boss"]
var current_zone: String:
	get: return ZONES[region()]
var ailments = preload("res://scripts/afflictions.gd").new()
var drops = preload("res://scripts/loot_manager.gd").new()
var coop = preload("res://scripts/coop.gd").new()
var turret
var ultimate
var dealing_ultimate := false
const Crypt = preload("res://scripts/crypt.gd")
const Arch = preload("res://scripts/arch.gd")
const Night = preload("res://scripts/night.gd")
var night := CanvasModulate.new()
var sight: PointLight2D
var crypt: Crypt
var crypt_gate := Arch.new()
var depths := false
var crypt_actors: Node2D
var crypt_effects: Node2D
var crypt_chests := []
const Jungle = preload("res://scripts/jungle.gd")
const Camp = preload("res://scripts/camp.gd")
const Chest = preload("res://scripts/chest.gd")
const Orb = preload("res://scenes/xp_orb.tscn")
const NPC = preload("res://scripts/villager.gd")
const RelicDrop = preload("res://scripts/relic_drop.gd")
const Quests = preload("res://scripts/quests.gd")
var inventory := preload("res://scripts/inventory.gd").new()
var quests := Quests.new(inventory)
var villagers := []
var smith := preload("res://scripts/blacksmith.gd").new()
const Stats = preload("res://scripts/progression.gd")
const SoundManager = preload("res://scripts/sound_manager.gd")
var stats := Stats.new(inventory)
var sound := SoundManager.new()
var camps := []
var chests := []
var loot := []
var started := false
const Player = preload("res://scenes/player.tscn")
const Hud = preload("res://scripts/hud.gd")
const Heart = preload("res://scenes/health_pickup.tscn")
const Spell = preload("res://scenes/magic_projectile.tscn")
const DROP_CHANCE = 0.075
const Flash = preload("res://scripts/blast.gd")
var effects := Node2D.new()
var actors := Node2D.new()
var player = Player.instantiate()
var camera := Camera2D.new()
var focus_point := Jungle.HOME
var hud = Hud.new()
var shared_kills := 0
var kills: int:
	get: return quests.kills
var shake := 0.0
var ended := false
const Gate = preload("res://scenes/boss_gate.tscn")
const Dragon = preload("res://scenes/dragon_boss.tscn")
const Arena = preload("res://scripts/arena.gd")
var jungle := Jungle.new()
var gate = Gate.instantiate()
var dungeon: Node2D
var boss
var in_arena := false
var locked := false
var won := false
var curtain := ColorRect.new()
const DeathBag = preload("res://scenes/death_loot_bag.tscn")
const DeathBagArt = preload("res://scripts/death_loot_bag.gd")
const BASE = Jungle.HOME+Vector2(0,33)
const RECOVERY = Jungle.GATE+Vector2(0,64)
var reviving := false
var arena_actors: Node2D
var arena_effects: Node2D
var home_actors: Node2D
var home_effects: Node2D

func _ready():
	SaveManager.attach(self)
	home_actors = actors
	home_effects = effects
	inventory.restored.connect(quests.refresh_health.bind(player))
	coop.name = "Coop"
	add_child(coop)
	drops.name = "Loot"
	add_child(drops)
	add_child(ailments)
	sound.name = "SoundManager"
	add_child(sound)
	night.color = Night.FOREST
	add_child(night)
	jungle.z_index = -3
	add_child(jungle)
	crypt_gate.position = Jungle.CRYPT
	jungle.add_child(crypt_gate)
	gate.position = Jungle.GATE
	add_child(gate)
	actors.y_sort_enabled = true
	add_child(effects)
	add_child(actors)
	player.game = self
	player.position = Jungle.HOME+Vector2(0,33)
	actors.add_child(player)
	jungle.bind_forest(actors,player)
	sight = Night.light(player,Vector2(0,-6),182,Color("fff2da"),1.03)
	player.cast.connect(shoot)
	player.launch_orb.connect(launch_orb)
	player.hurt.connect(on_hurt)
	player.died.connect(game_over)
	smith.position = Jungle.HOME+Vector2(-56,43)
	actors.add_child(smith)
	for i in Jungle.PEOPLE.size():
		var npc := NPC.new()
		npc.id = i
		npc.game = self
		npc.position = Jungle.PEOPLE[i]
		actors.add_child(npc)
		villagers.append(npc)
	for i in Jungle.SITES.size():
		var camp := Camp.new()
		camp.kind = i
		camp.game = self
		camp.position = Jungle.SITES[i]
		jungle.add_child(camp)
		camps.append(camp)
	for at in Jungle.TROVES:
		var chest := Chest.new()
		chest.position = at
		chest.game = self
		chest.chest_id = chests.size()
		chest.book = quests.book_order[chests.size()]
		actors.add_child(chest)
		chests.append(chest)
	camera.position = player.position
	focus_point = player.position
	add_child(camera)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(hud)
	hud.retry.pressed.connect(restart)
	curtain.color = Color.BLACK
	curtain.size = Vector2(480,270)
	curtain.modulate.a = 0
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(curtain)
	player.refresh_pose()
	hud.set_menu(Hud.Menu.SELECT)
	print("Köz Yarığı v26 • kayıt menüsü hazır")

func begin(index: int):
	if started:
		return
	player.choose(index)
	started = true
	hud.set_menu(Hud.Menu.CLOSED)
	player.wait_release = true
	player.immunity = 0.6

func _process(delta):
	if ended:
		return
	shake = move_toward(shake,0,delta*26)
	camera.offset = Vector2(randf_range(-shake,shake),randf_range(-shake,shake)).round()
	if not in_arena and not locked:
		var target: Vector2 = player.position
		# A distant cursor can cross the normal teleport threshold. Ease the
		# camera both toward the star and back while its last trails fade.
		if is_instance_valid(ultimate) and ultimate.kind==Ultimate.SWORD:
			if player.casting:
				target = ultimate.center
		elif focus_point.distance_to(target)>175:
			focus_point = target
		focus_point = focus_point.lerp(target,1.0-exp(-17.0*delta))
		camera.position = focus_point.round()
	if not locked and not won:
		if depths:
			crypt.explore(player.save_position())
		stats.tick(delta)
		xp_elapsed += delta
	hud.queue_redraw()

func next_loot() -> int:
	if loot.is_empty():
		loot = [0,1,2,3]
		loot.shuffle()
	return loot.pop_back()

func near_smith() -> bool:
	if not started or region()!=0 or locked or won or ended or reviving or player.hp<=0:
		return false
	if player.casting or player.charging or player.dash_time>0:
		return false
	var distance: float = player.position.distance_to(smith.position)
	if distance>smith.REACH:
		return false
	var npc = near_npc()
	return npc==null or distance<=player.position.distance_to(npc.position)

func near_npc():
	if player.hp<=0 or not started or depths or in_arena or ended or locked or player.casting or player.charging:
		return null
	for npc in villagers:
		if player.position.distance_to(npc.position)<47:
			return npc
	return null

func drop_relic(id: int,at: Vector2,area: int=region()):
	if id<0:
		return
	if NetworkManager.hosting:
		drops.relic(id,RECOVERY if area==2 else at,0 if area==2 else area,0)
		return
	var item := RelicDrop.new()
	item.id = id
	item.game = self
	item.position = at
	if area==2:
		item.process_mode = Node.PROCESS_MODE_PAUSABLE
	effects_for(area).add_child(item)

func reward_relic(id: int,at: Vector2):
	if coop.active:
		if id>=0:
			coop.share_drop(1,id,at)
	else:
		drop_relic(id,at)

func scatter(amount: int,at: Vector2):
	if coop.active:
		coop.share_drop(0,amount,at)
	else:
		spawn_xp(amount,at)

func orb_count(amount: int) -> int:
	return clampi(ceili(amount/18.0),3,9)

func spawn_xp(amount: int,at: Vector2,seed_value: int=-1,area: int=region(),first_id: int=0,owner_id: int=0):
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var count := orb_count(amount)
	var phase := (rng.randf() if coop.active else randf())*TAU
	for i in count:
		var orb = Orb.instantiate()
		orb.game = self
		orb.delay = i*0.033
		orb.region = area
		orb.owner_peer = owner_id
		orb.visible = owner_id==0 or owner_id==multiplayer.get_unique_id()
		if coop.active or NetworkManager.hosting:
			orb.net_id = first_id+i if coop.active else coop.next_orb
			if not coop.active:
				coop.next_orb += 1
			coop.orbs[orb.net_id] = orb
		if area==2 or coop.active:
			orb.process_mode = Node.PROCESS_MODE_PAUSABLE
		orb.value = floori(float(amount)/count)+int(i<amount%count)
		orb.position = at
		orb.impulse = Vector2.from_angle(phase+TAU*i/count)*(rng.randf_range(92,190) if coop.active else randf_range(92,190))
		effects_for(area).add_child(orb)

func nearest_chest():
	if player.hp<=0 or in_arena or locked or ended or not started:
		return null
	for chest in (crypt_chests if depths else chests):
		if not chest.opened and player.position.distance_to(chest.position)<38:
			return chest
	return null

func interact():
	if player.hp<=0 or hud.menu!=Hud.Menu.CLOSED:
		return
	var chest = nearest_chest()
	if chest:
		chest.open()
	elif can_enter():
		enter_arena()

var xp_total := 0
var xp_label: Label
var xp_elapsed := 0.0

func gain_xp(amount: int,at: Vector2):
	var previous := stats.level
	stats.gain(amount)
	if stats.level>previous:
		SaveManager.autosave()
	if not is_instance_valid(xp_label) or xp_elapsed>0.27:
		xp_total = 0
		xp_elapsed = 0
		xp_label = popup(at-Vector2(12,15),"",Color("c8ff75"))
	xp_total += amount
	xp_label.text = "+%d XP" % xp_total
	if stats.pending>0:
		show_upgrade.call_deferred()

func show_upgrade():
	if player.hp<=0 or stats.pending<=0 or ended or locked or won or hud.menu in [Hud.Menu.LEVEL,Hud.Menu.PAUSE]:
		return
	if stats.options.is_empty():
		stats.offer(player.role)
	sound.play("level")
	hud.set_menu(Hud.Menu.LEVEL)

func consume(i: int):
	if hud.menu!=Hud.Menu.BAG or stats.bag[i]<=0:
		return
	match i:
		0:
			var restored: float = player.heal(40)
			if restored==0:
				return
			on_healed(player.position,restored)
		1: stats.strength = 10
		2: stats.haste = 10
		3: gain_xp(65,player.position)
	stats.bag[i] -= 1
	drops.record("use",i)
	sound.play("drink")
	hud.queue_redraw()

func arrow(at: Vector2,dir: Vector2,amount: float,heat: float=0.0,nova: bool=false,touched: Dictionary={}):
	coop.cue("nova" if nova else "arrow",at,dir,heat)
	var shot := Arrow.new()
	shot.game = self
	shot.position = effects.to_local(at)
	shot.direction = dir
	shot.power = amount
	shot.heat = heat
	shot.nova = nova
	shot.touched = touched
	effects.add_child(shot)

func place_turret():
	coop.cue("turret",player.position,Vector2.ZERO)
	if is_instance_valid(turret):
		turret.queue_free()
	turret = Turret.new()
	turret.position = effects.to_local(player.global_position)
	turret.game = self
	effects.add_child(turret)

func start_ultimate(kind: int):
	# Snapshot the cursor once, before the first blink or camera movement.
	var origin: Vector2 = player.global_position
	var offset: Vector2 = player.get_global_mouse_position()-origin
	var aim: Vector2 = offset.normalized() if offset!=Vector2.ZERO else player.facing
	var reach := offset.length()
	coop.cue("ultimate",origin,aim,reach)
	ultimate = Ultimate.new()
	if kind==Ultimate.SWORD:
		ultimate.aim_star(aim,reach)
	ultimate.game = self
	ultimate.hero = player
	ultimate.kind = kind
	effects.add_child(ultimate)

func cancel_ultimate():
	if is_instance_valid(ultimate):
		ultimate.cancel()
	player.end_ultimate()

func ultimate_hit(foe,amount: float,dir: Vector2):
	dealing_ultimate = true
	foe.take_damage(amount,dir)
	dealing_ultimate = false

func launch_orb(at: Vector2,direction: Vector2):
	coop.cue("orb",at,direction)
	var orb = Spell.instantiate()
	orb.charged = true
	orb.blast_radius += 2*stats.rank("wave")
	orb.blast_damage += 0.8*stats.rank("wave")
	orb.position = effects.to_local(at)
	orb.direction = direction
	orb.detonated.connect(blast)
	player.active_orb = orb
	effects.add_child(orb)

func blast(at: Vector2,radius: float):
	player.active_orb = null
	coop.cue("blast",at,Vector2.ZERO,radius)
	blast_effect(at,radius)

func blast_effect(at: Vector2,radius: float):
	sound.play("blast")
	shake = 6.0
	var ring := Flash.new()
	ring.radius = radius
	ring.position = effects.to_local(at)
	effects.add_child(ring)
	burst(at,Color("e399ff"),42)
	burst(at,Color("fff1cb"),18)

func shoot(at: Vector2,direction: Vector2):
	coop.cue("staff",at,direction)
	sound.play("staff")
	var bolt = Spell.instantiate()
	bolt.power = player.basic_damage()
	bolt.width_factor = 1.0+0.2*stats.rank("staff")/9.0
	bolt.position = effects.to_local(at)
	bolt.direction = direction
	bolt.impact.connect(spell_impact)
	effects.add_child(bolt)

func spell_impact(at: Vector2):
	burst(at,Color("6bffef"),16)

func drop_heart(at: Vector2,area: int=region()):
	var heart = Heart.instantiate()
	heart.position = effects.to_local(at)
	heart.collected.connect(on_healed)
	effects_for(area).add_child(heart)

func on_healed(at: Vector2,amount: float):
	burst(at,Color("58ffa3"),15)
	if amount>0:
		popup(at,"+"+str(amount),Color("85ffac"))

# Shared objectives count every death. Only the confirmed finisher can
# spend it, including when both peers are eligible for the same XP orb.
func credit_hunt():
	shared_kills += 1
	if coop.local_credit:
		quests.kills += 1
	elif not coop.active:
		drops.guest_quests.kills += 1
		if not SaveManager.cached_client.is_empty():
			SaveManager.cached_client.kills = drops.guest_quests.kills
			SaveManager.autosave()
	elif multiplayer.is_server():
		drops.guest_quests.kills += 1
	hud.queue_redraw()

func on_hit(at: Vector2,amount: float,dead: bool,tint: Color):
	# Scale ultimate refunds by damage so a sustained beam cannot immediately recast.
	var gain := amount*0.02 if dealing_ultimate else 10.0
	if coop.local_credit and coop.dot_kind==0:
		player.energy = minf(100.0,player.energy+gain)
		if player.life_per_hit()>0:
			player.drain_hit()
	var here: bool = not coop.active or coop.hit_region==region()
	if dead:
		credit_hunt()
		if coop.active:
			var attacker = player if coop.local_credit else coop.partner
			if multiplayer.is_server() and not attacker.reaper and randf()<DROP_CHANCE:
				coop.share_drop(2,0,at)
		elif not player.reaper and randf()<DROP_CHANCE:
			drop_heart(at)
	if not here:
		return
	if coop.dot_kind!=0:
		var color: Color = ailments.Rings.COLORS[coop.dot_kind]
		var offset := Vector2(-6 if coop.dot_kind==1 else 6,-3)
		burst(at+offset,color,12 if dead else 4)
		var tick = popup(at+offset,str(int(amount)),color)
		tick.add_theme_font_size_override("font_size",10)
		if dead:
			sound.play("death")
		return
	sound.play("death" if dead else "hit")
	shake = maxf(shake,3.6 if dead else (1.15 if amount==8 else 2.2))
	burst(at,tint,18 if dead else 9)
	popup(at,String.num(amount,2),Color("8feaff") if amount==8 else Color("73fff2") if amount==45 else (Color("ffcf68") if amount==30 else Color.WHITE))

func on_hurt():
	shake = 4.0
	burst(player.position,Color("ff574f"),12)
	hud.queue_redraw()

func burst(at: Vector2,tint: Color,count: int,depth: int=0):
	var dust := CPUParticles2D.new()
	dust.z_index = depth
	dust.position = at
	dust.amount = count
	dust.one_shot = true
	dust.lifetime = 0.36
	dust.explosiveness = 1
	dust.spread = 180
	dust.gravity = Vector2(0,132)
	dust.initial_velocity_min = 32
	dust.initial_velocity_max = 84
	dust.scale_amount_min = 1
	dust.scale_amount_max = 3
	dust.color = tint
	dust.finished.connect(dust.queue_free)
	add_child(dust)
	dust.restart()

func popup(at: Vector2,value: String,tint: Color):
	var label := Label.new()
	label.material = Night.unlit()
	label.text = value
	label.position = at-Vector2(7,23)
	label.add_theme_font_size_override("font_size",12)
	label.add_theme_color_override("font_color",tint)
	label.add_theme_constant_override("outline_size",4)
	label.add_theme_color_override("font_outline_color",Color("251329"))
	add_child(label)
	var tw := create_tween().set_parallel()
	tw.tween_property(label,"position:y",label.position.y-19,0.46)
	tw.tween_property(label,"modulate:a",0.0,0.19).set_delay(0.27)
	tw.chain().tween_callback(label.queue_free)
	return label

func game_over():
	if reviving:
		return
	reviving = true
	locked = true
	hud.close_menu()
	player.stop_actions()
	player.hide()
	var echo := Sprite2D.new()
	echo.texture = player.body.texture
	echo.flip_h = player.body.flip_h
	echo.position = player.position+player.body.position
	echo.scale = player.body.scale
	echo.modulate = Color(1,0.55,0.45)
	effects.add_child(echo)
	var fall := echo.create_tween().set_parallel()
	fall.tween_property(echo,"rotation",PI*0.48,0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(echo,"position:y",echo.position.y+6,0.38)
	fall.tween_property(echo,"modulate:a",0.0,0.58)
	fall.chain().tween_callback(echo.queue_free)
	sound.stop_loops()
	sound.play("death")
	burst(player.position,Color("ffba64"),30)
	if multiplayer.is_server():
		drops.death(multiplayer.get_unique_id(),region(),player.position)
	if coop.active:
		coop.announce_life()
		if in_arena:
			coop.check_party()
	elif in_arena:
		reset_dragon()
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	var fade := create_tween()
	fade.tween_interval(0.53)
	fade.tween_property(curtain,"modulate:a",1.0,0.67).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(return_to_base)
	fade.tween_interval(0.03)
	fade.tween_property(curtain,"modulate:a",0.0,0.27).set_trans(Tween.TRANS_SINE)
	fade.tween_callback(revive)

func return_to_base():
	if depths:
		switch_crypt()
	elif in_arena:
		change_room(false)
	else:
		clear_attacks()
	player.position = BASE
	focus_point = BASE
	camera.position = BASE
	camera.offset = Vector2.ZERO
	shake = 0
	player.show()
	player.body.modulate.a = 1.0
	player.refresh_pose()
	if coop.active:
		coop.announce_life()

func revive():
	player.hp = player.max_health
	player.immunity = 2.0
	player.velocity = Vector2.ZERO
	reviving = false
	unlock()
	if coop.active:
		coop.announce_life()
	if stats.pending>0:
		show_upgrade()

func move_bags_to_gate():
	for bag in get_tree().get_nodes_in_group("death_bags"):
		if bag.game==self and bag.region==2 and not bag.taken:
			bag.reparent(home_effects)
			bag.region = 0
			bag.position = RECOVERY
	drops.move_arena_items()

func reset_dragon():
	move_bags_to_gate()
	if is_instance_valid(boss):
		boss.set_physics_process(false)
		boss.collision_layer = 0
		boss.queue_free()
	boss = null

func _unhandled_input(event):
	if event.is_action_pressed("interact"):
		interact()
	if not locked and (ended or won) and event.is_action_pressed("restart"):
		restart()

func restart():
	if not locked and (ended or won):
		SaveManager.return_to_menu()

func reset_world():
	if NetworkManager.running:
		NetworkManager.leave()
		return
	locked = true
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()

func can_enter() -> bool:
	if player.hp<=0 or not started or stats.pending>0 or locked or ended or in_arena or player.casting or get_tree().paused:
		return false
	var passage := portal().overlaps_body(player)
	if not passage and (depths or not gate.overlaps_body(player)):
		return false
	if coop.active and not passage and coop.remote_region==2 and (not is_instance_valid(boss) or boss.health<=0):
		return false
	return true

func enter_arena():
	if can_enter():
		if coop.active:
			coop.travel(0 if depths else (1 if portal().overlaps_body(player) else 2))
		elif portal().overlaps_body(player):
			transition(false,true)
		else:
			transition(true)

func portal() -> Area2D:
	return crypt.door if depths else crypt_gate

func entry() -> Area2D:
	return portal() if portal().overlaps_body(player) else gate

func leave_arena():
	if won and not locked:
		if coop.active:
			coop.travel(0)
		else:
			transition(false)

func transition(to_boss: bool,passage: bool=false):
	locked = true
	hud.enter_button.hide()
	hud.return_button.hide()
	hud.victory_restart.hide()
	curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	player.stop_actions()
	actors.process_mode = Node.PROCESS_MODE_DISABLED
	effects.process_mode = Node.PROCESS_MODE_DISABLED
	if coop.active:
		sync_simulation()
	var tw := create_tween()
	tw.tween_property(curtain,"modulate:a",1.0,0.36).set_trans(Tween.TRANS_SINE)
	if passage:
		tw.tween_callback(switch_crypt)
	else:
		tw.tween_callback(change_room.bind(to_boss))
	tw.tween_interval(0.06)
	tw.tween_property(curtain,"modulate:a",0.0,0.4).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(coop.room_ready if coop.active else unlock)

func atmosphere():
	night.color = Color.WHITE if in_arena else (Night.DEPTHS if depths else Night.FOREST)
	sight.enabled = not in_arena
	sight.texture_scale = (116.0 if depths else 182.0)/96
	sight.energy = 1.25 if depths else 1.03

func region() -> int:
	return 2 if in_arena else (1 if depths else 0)

func actors_for(area: int) -> Node2D:
	return [home_actors,crypt_actors,arena_actors][area]

func effects_for(area: int) -> Node2D:
	return [home_effects,crypt_effects,arena_effects][area]

func frozen(area: int) -> bool:
	if not coop.active:
		return locked or area!=region()
	return area!=region() and area!=coop.remote_region

func clear_attacks():
	for obj in effects.get_children():
		if obj.get_script() in [Arrow,Turret,Ultimate,preload("res://scripts/magic_projectile.gd")]:
			obj.queue_free()

# Hidden maps use a separate wall layer while the host simulates a teammate.
# Local projectiles and movement only query the visible map's collision layers.
func configure_foe(foe):
	if not coop.active and not NetworkManager.hosting:
		return
	var area: int = foe.camp.region()
	var here := area==region()
	var background: bool = (not here or coop.solo_trip or reviving) and multiplayer.is_server() and coop.remote_region==area
	foe.process_mode = Node.PROCESS_MODE_PAUSABLE if background else Node.PROCESS_MODE_INHERIT
	foe.collision_layer = 4 if here and foe.health>0 else 0
	foe.collision_mask = 1 if here else 16

func sync_simulation():
	if not coop.active and not NetworkManager.hosting:
		return
	if coop.active:
		coop.partner.visible = coop.remote_region==region() and not coop.remote_down and coop.traveling.is_empty()
	for i in 3:
		var floor_node = [jungle,crypt,dungeon][i]
		if not is_instance_valid(floor_node):
			continue
		var here := i==region()
		var background: bool = (not here or coop.solo_trip or reviving) and multiplayer.is_server() and coop.remote_region==i
		for wall in floor_node.get_children():
			if wall is StaticBody2D:
				wall.process_mode = Node.PROCESS_MODE_PAUSABLE if background else Node.PROCESS_MODE_INHERIT
				wall.collision_layer = 1 if here else 16
				wall.collision_mask = (6 if i==2 else 1) if here else 0
			elif wall is Camp:
				wall.process_mode = Node.PROCESS_MODE_PAUSABLE if background else Node.PROCESS_MODE_INHERIT
		if i==2 and is_instance_valid(boss):
			boss.process_mode = Node.PROCESS_MODE_PAUSABLE if background else Node.PROCESS_MODE_INHERIT
			boss.collision_layer = 4 if here and boss.health>0 else 0
	for foe in coop.foes.values():
		configure_foe(foe)

func make_room_root(sorted_actors: bool) -> Node2D:
	var node := Node2D.new()
	node.y_sort_enabled = sorted_actors
	node.process_mode = Node.PROCESS_MODE_DISABLED
	node.hide()
	add_child(node)
	return node

func load_crypt():
	if crypt:
		return
	crypt = Crypt.new()
	crypt.z_index = -3
	crypt.hide()
	crypt.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(crypt)
	crypt_effects = make_room_root(false)
	crypt_actors = make_room_root(true)
	for i in range(1,Crypt.CENTERS.size()):
		var group := Camp.new()
		group.game = self
		group.dark = true
		group.kind = [0,3,0,2,1,2,3,0,1][i]
		group.position = Crypt.CENTERS[i]
		crypt.add_child(group)
	for p in Crypt.CHESTS:
		var chest := Chest.new()
		chest.game = self
		chest.position = p
		chest.chest_id = 100+crypt_chests.size()
		chest.hidden_cache = true
		crypt_actors.add_child(chest)
		crypt_chests.append(chest)

func load_arena():
	if not dungeon:
		dungeon = Arena.new()
		dungeon.z_index = -3
		dungeon.hide()
		dungeon.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(dungeon)
		arena_effects = make_room_root(false)
		arena_actors = make_room_root(true)
	if is_instance_valid(boss):
		if boss.health>0:
			return
		boss.queue_free()
	boss = Dragon.instantiate()
	boss.position = Vector2(240,77)
	boss.player = player
	boss.struck.connect(dragon_hit)
	boss.defeated.connect(dragon_down)
	boss.shock.connect(dragon_shock)
	arena_actors.add_child(boss)

func switch_crypt():
	if not depths:
		load_crypt()
	select_room(0 if depths else 1,Jungle.CRYPT+Vector2(0,59) if depths else Crypt.SPAWN)

func change_room(to_boss: bool):
	if to_boss and coop.solo_trip and (not is_instance_valid(boss) or boss.health<=0):
		return
	if to_boss:
		load_arena()
	elif won:
		# Solo dragon rewards follow the exit. Co-op rewards already belong to the gate.
		for item in effects.get_children():
			if item is RelicDrop:
				item.reparent(home_effects)
				item.position = Jungle.GATE+Vector2(22,41)
				item.age = 0
				item.process_mode = Node.PROCESS_MODE_INHERIT
			elif item.has_method("collect_orb"):
				item.reparent(home_effects)
				item.region = 0
				item.position = Jungle.GATE+Vector2(0,32)
				item.process_mode = Node.PROCESS_MODE_INHERIT
				item.age = 0
				item.impulse = Vector2.from_angle(item.phase)*125
	select_room(2 if to_boss else 0,Vector2(240,218) if to_boss else Jungle.GATE+Vector2(0,57))

func select_room(area: int,spawn: Vector2):
	if depths:
		crypt.vision.leave()
	clear_attacks()
	won = false
	depths = area==1
	in_arena = area==2
	player.current_zone = current_zone
	for i in 3:
		var floor_node = [jungle,crypt,dungeon][i]
		if not is_instance_valid(floor_node):
			continue
		floor_node.visible = i==area
		floor_node.process_mode = Node.PROCESS_MODE_INHERIT if i==area else Node.PROCESS_MODE_DISABLED
		for root in [actors_for(i),effects_for(i)]:
			root.visible = i==area
			root.process_mode = Node.PROCESS_MODE_DISABLED
	gate.visible = area==0
	gate.process_mode = Node.PROCESS_MODE_INHERIT if area==0 else Node.PROCESS_MODE_DISABLED
	actors = actors_for(area)
	effects = effects_for(area)
	player.reparent(actors)
	if coop.active:
		coop.partner.reparent(actors)
	sync_simulation()
	player.position = spawn
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.refresh_pose()
	focus_point = spawn
	camera.position = Vector2(240,135) if in_arena else spawn
	camera.zoom = Vector2.ONE*0.75 if in_arena else Vector2.ONE
	camera.offset = Vector2.ZERO
	shake = 0
	atmosphere()
	if depths:
		crypt.vision.enter(player,sight,actors,effects)
	hud.queue_redraw()

func unlock():
	actors.process_mode = Node.PROCESS_MODE_INHERIT
	effects.process_mode = Node.PROCESS_MODE_INHERIT
	player.wait_release = Input.is_action_pressed("attack")
	player.immunity = maxf(player.immunity,0.85)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	locked = false
	SaveManager.autosave()

func dragon_shock(at: Vector2,force: float):
	if coop.active and multiplayer.is_server():
		coop.boss_fx.rpc(coop.zone,at,force)
	if not in_arena:
		return
	shake = maxf(shake,force)
	burst(at,Color("ff7632"),24)

func dragon_hit(at: Vector2,amount: float):
	on_hit(at,amount,false,Color("ff9046"))

func dragon_down(at: Vector2):
	quests.dragons += 1
	credit_hunt()
	move_bags_to_gate()
	drops.dragon_reward(at)
	if coop.active:
		if multiplayer.is_server():
			var gem: int = quests.roll_gem()
			if gem>=0:
				coop.share_drop(1,gem,Jungle.GATE+Vector2(22,41),0)
			coop.share_drop(0,200,Jungle.GATE+Vector2(0,32),0)
		if not in_arena or reviving or coop.solo_trip:
			return
		hud.close_menu()
		coop.cancel_remote()
	else:
		reward_relic(quests.roll_gem(),at)
		scatter(200,at)
	# The victory transition disables the effects tree, including star tweens.
	if player.casting and player.slot==Ultimate.SWORD:
		cancel_ultimate()
	sound.stop_loops()
	sound.play("death")
	locked = true
	player.process_mode = Node.PROCESS_MODE_DISABLED
	effects.process_mode = Node.PROCESS_MODE_DISABLED
	shake = 8
	var tw := create_tween()
	for i in 7:
		var p := at+Vector2.from_angle(i*TAU/7)*23
		tw.tween_callback(burst.bind(p,Color("ffd457") if i%2==0 else Color("ff4220"),36))
		tw.tween_interval(0.09)
	tw.tween_callback(victory)

func victory():
	locked = false
	won = true
	SaveManager.autosave()
	hud.queue_redraw()
