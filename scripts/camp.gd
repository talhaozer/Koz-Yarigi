extends Area2D
const Enemy = preload("res://scenes/enemy.tscn")
const RESPAWN = 35.0
const LEASH = 242.0
var game
var kind := 0
var dark := false
var fighters := []
var family := 0
var generation := 0
var engaged := false
var cooldown := 0.0
var strike_grace := 0.0

func _ready():
	collision_layer = 0
	collision_mask = 2
	var collider := CollisionShape2D.new()
	var zone := CircleShape2D.new()
	zone.radius = 128
	collider.shape = zone
	add_child(collider)
	family = game.coop.register_camp(self)
	body_entered.connect(entered)
	populate()

func region() -> int:
	return 1 if dark else 0

func populate():
	generation += 1
	engaged = false
	var count: int = [4,1,1,3,1][kind]
	for i in count:
		var foe = Enemy.instantiate()
		foe.camp = self
		foe.net_id = generation*1000+family*10+i
		game.coop.foes[foe.net_id] = foe
		foe.player = game.player
		foe.small = i>0
		foe.home = global_position
		if i>0:
			foe.home += Vector2.from_angle((i-1)*TAU/(count-1)+0.48)*37
		foe.position = foe.home
		foe.hit.connect(game.on_hit)
		fighters.append(foe)
		game.actors_for(region()).add_child(foe)
		game.configure_foe(foe)

func entered(body):
	if not dark and not game.coop.active and body==game.player and not body.hidden_from_enemies() and cooldown<=0:
		engaged = true

func alert():
	engaged = true
	strike_grace = 1.7

func lost(foe):
	fighters.erase(foe)
	game.coop.foes.erase(foe.net_id)
	if multiplayer.is_server():
		if dark:
			if game.quests.rng.randf()<0.18:
				game.reward_relic(game.quests.rng.randi_range(8,11),foe.position)
			if game.quests.rng.randf()<0.3:
				var q = game.drops.guest_quests if game.coop.active and game.coop.kill_owner==game.coop.other_id else game.quests
				game.reward_relic(q.missing_book(),foe.position+Vector2(8,0))
		else:
			game.reward_relic(game.quests.roll_gem(),foe.position)
	if fighters.is_empty():
		engaged = false
		cooldown = RESPAWN if kind!=4 and not dark else 0.0
		if kind==4:
			game.quests.slain = true
		elif not dark:
			game.quests.clears += 1
		strike_grace = 0
	game.scatter(foe.reward,foe.position)

func _physics_process(delta):
	if fighters.is_empty() and dark:
		return
	if game.ended or game.frozen(region()) or (kind==4 and game.quests.slain):
		return
	if not multiplayer.is_server():
		if cooldown>0:
			cooldown = maxf(0,cooldown-delta)
			queue_redraw()
		return
	if cooldown>0:
		cooldown = maxf(0,cooldown-delta)
		if cooldown<=0:
			populate()
			if game.coop.active:
				game.coop.repopulate.rpc(game.coop.zone,family)
		queue_redraw()
		return
	strike_grace = maxf(0,strike_grace-delta)
	if dark:
		engaged = fighters.any(func(f): return f.memory>0)
		return
	if game.coop.active:
		var focus = game.coop.nearest(global_position,region())
		if focus!=null:
			var gap := global_position.distance_to(focus.position)
			if gap<=128:
				engaged = true
			elif gap>LEASH and strike_grace<=0:
				engaged = false
		return
	if game.player.hidden_from_enemies():
		return
	if overlaps_body(game.player):
		engaged = true
	elif global_position.distance_to(game.player.global_position)>LEASH and strike_grace<=0:
		engaged = false

func _draw():
	if cooldown>0:
		draw_arc(Vector2.ZERO,19,-PI/2,-PI/2+TAU*cooldown/RESPAWN,40,Color("ffd393"),2)
		draw_string(ThemeDB.fallback_font,Vector2(-16,4),str(ceili(cooldown)),HORIZONTAL_ALIGNMENT_CENTER,32,11,Color.WHITE)
