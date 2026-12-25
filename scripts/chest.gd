extends Node2D
const Art = preload("res://scripts/art.gd")
const LID = ["..##########..",".#oyyyyyyyyo#.","#yoBByyyyBBoy#","#yBbbbyybbbBy#","##############"]
const BOX = ["#yyyywwwwyyyy#","#obBB#yy#BBbo#","#ybBB####BByy#","#obbbbbbbbbbo#","#yooBBBBBBooy#","##############"]
var chest_id := -1
var game
var book: int
var hidden_cache := false
var opened := false
var lid := Sprite2D.new()
var glow: Sprite2D

func _ready():
	var box := Sprite2D.new()
	box.texture = Art.icon(BOX,"coffer")
	lid.texture = Art.icon(LID,"coffer_lid")
	lid.position.y = -5
	for part in [box,lid]:
		part.scale = Vector2.ONE*1.6
		add_child(part)
	glow = Art.glow(self,Vector2(0,-4),Color("ffbc36aa"),39)
	glow.show_behind_parent = true
	if hidden_cache:
		glow.modulate.a = 0.12

func open():
	if opened:
		return
	if game.coop.active:
		game.drops.open_chest(chest_id)
		return
	if hidden_cache:
		game.drops.roll_dungeon(position)
		var missing: int = game.quests.missing_book()
		game.drop_relic(missing if missing>=0 else game.quests.rng.randi_range(8,11),position+Vector2(17,6))
	elif not game.quests.books[book]:
		game.drop_relic(book,position+Vector2(17,6))
	else:
		game.stats.bag[3] += 1
		game.popup(position-Vector2(24,35),"+1 XP Kristali",Color("89ffce"))
	var id: int = game.next_loot()
	game.stats.bag[id] += 1
	reveal(id,true)

func reveal(id: int,mine: bool):
	opened = true
	if not is_visible_in_tree():
		lid.position.y = -12
		lid.scale.y = 0.6
		glow.hide()
		return
	game.sound.play("chest")
	game.burst(position,Color("ffe494"),24)
	var icon := Sprite2D.new()
	icon.texture = game.stats.icon(id)
	icon.z_index = 4
	icon.scale = Vector2.ONE*1.6
	add_child(icon)
	if mine:
		game.popup(position-Vector2(24,16),game.stats.ITEMS[id],Color("ffde86"))
	var tw := create_tween()
	tw.tween_property(lid,"position:y",-12.0,0.21).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lid,"scale:y",0.6,0.21)
	tw.parallel().tween_property(icon,"position:y",-23.0,0.42)
	tw.tween_interval(0.45)
	tw.tween_property(icon,"modulate:a",0.0,0.28)
	tw.parallel().tween_property(glow,"modulate:a",0.0,0.28)
	tw.tween_callback(icon.queue_free)
