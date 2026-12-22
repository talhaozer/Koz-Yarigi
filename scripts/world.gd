extends Node2D

const Arrow = preload("res://scripts/arrow.gd")
const Turret = preload("res://scripts/turret.gd")
const Ultimate = preload("res://scripts/ultimate.gd")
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
var kills := 0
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
var home_actors: Node2D
var home_effects: Node2D

func _ready():
	inventory.restored.connect(quests.refresh_health.bind(player))
	coop.name = "Coop"
	add_child(coop)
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
	sight = Night.light(player,Vector2(0,-6),182,Color("fff2da"),1.03)
	player.cast.connect(shoot)
	player.launch_orb.connect(launch_orb)
	player.hurt.connect(on_hurt)
	player.died.connect(game_over)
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
	if get_tree().has_meta("retry_role"):
		var previous: int = get_tree().get_meta("retry_role")
		get_tree().remove_meta("retry_role")
		begin(previous)
	else:
		hud.set_menu(Hud.Menu.SELECT)
		print("Köz Yarığı v14 • Karanlık Mahzen • karakter seçimi hazır")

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
		# Frame the star as a whole instead of following each 100 ms cut.
		if player.casting and is_instance_valid(ultimate) and ultimate.kind==Ultimate.SWORD:
			target = ultimate.center
		if focus_point.distance_to(target)>175:
			focus_point = target
		focus_point = focus_point.lerp(target,1.0-exp(-17.0*delta))
		camera.position = focus_point.round()
	if not locked and not won:
		if depths:
			crypt.explore(player.position)
		stats.tick(delta)
		xp_elapsed += delta
	hud.queue_redraw()

func next_loot() -> int:
	if loot.is_empty():
		loot = [0,1,2,3]
		loot.shuffle()
	return loot.pop_back()

func near_npc():
	if player.hp<=0 or not started or depths or in_arena or ended or locked or player.casting or player.charging:
		return null
	for npc in villagers:
		if player.position.distance_to(npc.position)<47:
			return npc
	return null

func drop_relic(id: int,at: Vector2):
	if id<0:
		return
	var item := RelicDrop.new()
	item.id = id
	item.game = self
	item.position = at
	if in_arena:
		item.process_mode = Node.PROCESS_MODE_PAUSABLE
	effects.add_child(item)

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

func spawn_xp(amount: int,at: Vector2,seed_value: int=-1):
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var count := clampi(ceili(amount/18.0),3,9)
	var phase := (rng.randf() if coop.active else randf())*TAU
	for i in count:
		var orb = Orb.instantiate()
		orb.game = self
		orb.delay = i*0.033
		if in_arena:
			orb.process_mode = Node.PROCESS_MODE_PAUSABLE
		orb.value = floori(float(amount)/count)+int(i<amount%count)
		orb.position = at
		orb.impulse = Vector2.from_angle(phase+TAU*i/count)*(rng.randf_range(92,190) if coop.active else randf_range(92,190))
		effects.add_child(orb)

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
	stats.gain(amount)
	if not is_instance_valid(xp_label) or xp_elapsed>0.27:
		xp_total = 0
		xp_elapsed = 0
		xp_label = popup(at-Vector2(12,15),"",Color("c8ff75"))
	xp_total += amount
	xp_label.text = "+%d XP" % xp_total
	if stats.pending>0:
		show_upgrade.call_deferred()

func show_upgrade():
	if player.hp<=0 or stats.pending<=0 or ended or locked or won or hud.menu==Hud.Menu.LEVEL:
		return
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
	coop.cue("ultimate",player.position,player.mouse_heading(),player.position.distance_to(player.get_global_mouse_position()))
	ultimate = Ultimate.new()
	ultimate.game = self
	ultimate.hero = player
	ultimate.kind = kind
	effects.add_child(ultimate)

func cancel_ultimate():
	if is_instance_valid(ultimate):
		ultimate.done = true
		ultimate.queue_free()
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

func drop_heart(at: Vector2):
	var heart = Heart.instantiate()
	heart.position = effects.to_local(at)
	heart.collected.connect(on_healed)
	effects.add_child(heart)

func on_healed(at: Vector2,amount: float):
	burst(at,Color("58ffa3"),15)
	if amount>0:
		popup(at,"+"+str(amount),Color("85ffac"))

func on_hit(at: Vector2,amount: float,dead: bool,tint: Color):
	# Scale ultimate refunds by damage so a sustained beam cannot immediately recast.
	var gain := amount*0.02 if dealing_ultimate else 10.0
	if coop.local_credit:
		player.energy = minf(100.0,player.energy+gain)
	sound.play("death" if dead else "hit")
	if dead:
		kills += 1
		if coop.active:
			var attacker = player if coop.local_credit else coop.partner
			if multiplayer.is_server() and not attacker.reaper and randf()<DROP_CHANCE:
				coop.share_drop(2,0,at)
		elif not player.reaper and randf()<DROP_CHANCE:
			drop_heart(at)
	shake = maxf(shake,3.6 if dead else (1.15 if amount==8 else 2.2))
	burst(at,tint,18 if dead else 9)
	popup(at,String.num(amount,2),Color("8feaff") if amount==8 else Color("73fff2") if amount==45 else (Color("ffcf68") if amount==30 else Color.WHITE))

func on_hurt():
	shake = 4.0
	burst(player.position,Color("ff574f"),12)
	hud.queue_redraw()

func burst(at: Vector2,tint: Color,count: int):
	var dust := CPUParticles2D.new()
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
	if coop.active:
		coop.down()
	else:
		finish_game()

func finish_game():
	sound.stop_loops()
	ended = true
	camera.offset = Vector2.ZERO
	actors.process_mode = Node.PROCESS_MODE_DISABLED
	effects.process_mode = Node.PROCESS_MODE_DISABLED
	hud.retry.show()
	hud.queue_redraw()

func _unhandled_input(event):
	if event.is_action_pressed("interact"):
		interact()
	if not locked and (ended or won) and event.is_action_pressed("restart"):
		restart()

func restart():
	if coop.active:
		NetworkManager.leave()
		return
	if not locked and (ended or won or get_tree().paused):
		get_tree().set_meta("retry_role",player.role)
		reset_world()

func reset_world():
	if coop.active:
		NetworkManager.leave()
		return
	locked = true
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()

func can_enter() -> bool:
	return player.hp>0 and started and stats.pending==0 and not (locked or ended or in_arena or player.casting or get_tree().paused) and ((not depths and gate.overlaps_body(player)) or portal().overlaps_body(player))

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

func switch_crypt():
	for obj in effects.get_children():
		if obj.get_script() in [Arrow,Turret,Ultimate,preload("res://scripts/magic_projectile.gd")]:
			obj.queue_free()
	actors.hide()
	effects.hide()
	depths = not depths
	if depths:
		home_actors = actors
		home_effects = effects
		for node in [jungle,gate]:
			node.hide()
			node.process_mode = Node.PROCESS_MODE_DISABLED
		if not crypt:
			crypt = Crypt.new()
			crypt.z_index = -3
			add_child(crypt)
			crypt_actors = Node2D.new()
			crypt_actors.y_sort_enabled = true
			crypt_effects = Node2D.new()
			for node in [crypt_effects,crypt_actors]:
				node.process_mode = Node.PROCESS_MODE_DISABLED
				add_child(node)
			actors = crypt_actors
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
				chest.hidden_cache = true
				actors.add_child(chest)
				crypt_chests.append(chest)
		actors = crypt_actors
		effects = crypt_effects
		crypt.show()
		crypt.process_mode = Node.PROCESS_MODE_INHERIT
	else:
		crypt.vision.leave()
		crypt.hide()
		crypt.process_mode = Node.PROCESS_MODE_DISABLED
		actors = home_actors
		effects = home_effects
		for node in [jungle,gate]:
			node.show()
			node.process_mode = Node.PROCESS_MODE_INHERIT
	actors.show()
	effects.show()
	player.reparent(actors)
	if coop.active:
		coop.partner.reparent(actors)
	player.position = Crypt.SPAWN if depths else Jungle.CRYPT+Vector2(0,59)
	player.refresh_pose()
	focus_point = player.position
	camera.position = focus_point
	camera.offset = Vector2.ZERO
	shake = 0
	atmosphere()
	if depths:
		crypt.vision.enter(player,sight,actors,effects)
	hud.queue_redraw()

func change_room(to_boss: bool):
	camera.offset = Vector2.ZERO
	shake = 0
	in_arena = to_boss
	atmosphere()
	won = false
	if to_boss:
		home_actors = actors
		home_effects = effects
		for obj in effects.get_children():
			if obj.get_script() in [Arrow,Turret,Ultimate,preload("res://scripts/magic_projectile.gd")]:
				obj.queue_free()
		for node in [home_actors,home_effects,jungle,gate]:
			node.hide()
			node.process_mode = Node.PROCESS_MODE_DISABLED
		dungeon = Arena.new()
		dungeon.z_index = -3
		add_child(dungeon)
		camera.position = Vector2(240,135)
		camera.zoom = Vector2(0.75,0.75)
		actors = Node2D.new()
		effects = Node2D.new()
		actors.y_sort_enabled = true
		for node in [effects,actors]:
			node.process_mode = Node.PROCESS_MODE_DISABLED
			add_child(node)
		player.reparent(actors)
		if coop.active:
			coop.partner.reparent(actors)
		player.position = Vector2(240,218)
		boss = Dragon.instantiate()
		boss.position = Vector2(240,77)
		boss.player = player
		boss.struck.connect(dragon_hit)
		boss.defeated.connect(dragon_down)
		boss.shock.connect(dragon_shock)
		actors.add_child(boss)
	else:
		player.reparent(home_actors)
		if coop.active:
			coop.partner.reparent(home_actors)
		# Uncollected dragon XP follows the exit, without granting XP in the victory menu.
		for item in effects.get_children():
			if item is RelicDrop:
				item.reparent(home_effects)
				item.position = Jungle.GATE+Vector2(22,41)
				item.age = 0
				item.process_mode = Node.PROCESS_MODE_INHERIT
			elif item.has_method("collect_orb"):
				item.reparent(home_effects)
				item.position = Jungle.GATE+Vector2(0,32)
				item.process_mode = Node.PROCESS_MODE_INHERIT
				item.age = 0
				item.impulse = Vector2.from_angle(item.phase)*125
		actors.queue_free()
		effects.queue_free()
		dungeon.queue_free()
		actors = home_actors
		effects = home_effects
		for node in [actors,effects,jungle,gate]:
			node.show()
		jungle.process_mode = Node.PROCESS_MODE_INHERIT
		gate.process_mode = Node.PROCESS_MODE_INHERIT
		camera.zoom = Vector2.ONE
		player.position = Jungle.GATE+Vector2(0,57)
		focus_point = player.position
		camera.position = focus_point
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.refresh_pose()
	hud.queue_redraw()

func unlock():
	actors.process_mode = Node.PROCESS_MODE_INHERIT
	effects.process_mode = Node.PROCESS_MODE_INHERIT
	player.wait_release = Input.is_action_pressed("attack")
	player.immunity = maxf(player.immunity,0.85)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	locked = false

func dragon_shock(at: Vector2,force: float):
	if coop.active and multiplayer.is_server():
		coop.boss_fx.rpc(coop.zone,at,force)
	shake = maxf(shake,force)
	burst(at,Color("ff7632"),24)

func dragon_hit(at: Vector2,amount: float):
	on_hit(at,amount,false,Color("ff9046"))

func dragon_down(at: Vector2):
	if coop.active:
		hud.close_menu()
		coop.cancel_remote()
	quests.dragons += 1
	if not coop.active or multiplayer.is_server():
		reward_relic(quests.roll_gem(),at)
	scatter(200,at)
	sound.stop_loops()
	sound.play("death")
	locked = true
	kills += 1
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
	hud.queue_redraw()
