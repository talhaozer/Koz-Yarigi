extends Node2D
const Art = preload("res://scripts/art.gd")
const Relic = preload("res://scripts/relic_art.gd")
const Night = preload("res://scripts/night.gd")
var game
var loot_id := 0
var region := 0
var owner_peer := 0
var giver := 0
var kind := ""
var item_id := 0
var id := 0
var age := 0.0
var taken := false
var sprite := Sprite2D.new()
var halo: Sprite2D
var tint := Color("ffcc65")

func _ready():
	add_to_group("world_drops")
	match kind:
		"books","gems":
			id = item_id+(8 if kind=="gems" else 0)
			tint = Relic.color(id)
			sprite.texture = Relic.icon(id)
			add_to_group("relics")
		"bag":
			sprite.texture = game.stats.icon(item_id)
			tint = [Color("ff6553"),Color("ffb34a"),Color("79ff95"),Color("6bdbff")][item_id]
		"owned":
			sprite.texture = game.quests.icon(item_id)
			if game.inventory.catalog_ring(item_id) or game.inventory.level(item_id)>0:
				tint = game.hud.inventory_view.TINT[game.inventory.MAT[item_id]]
		"heart":
			sprite.texture = Art.icon(Art.HEART,"heart")
			tint = Color("ff315a")
	halo = Art.glow(self,Vector2.ZERO,Color(tint,0.74),42 if kind=="gems" else 29)
	halo.material = Night.unlit()
	halo.show_behind_parent = true
	sprite.material = Night.unlit()
	add_child(sprite)
	if kind=="owned" and game.inventory.level(item_id)>0:
		var badge := Label.new()
		badge.text = "+%d" % game.inventory.level(item_id)
		badge.add_theme_font_size_override("font_size",8)
		badge.add_theme_color_override("font_color",Color("ffcf73"))
		badge.add_theme_constant_override("outline_size",3)
		badge.position = Vector2(4,-11)
		badge.material = Night.unlit()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sprite.add_child(badge)
	if kind=="gems" or (kind=="owned" and (game.inventory.catalog_ring(item_id) or game.inventory.level(item_id)>0)):
		var sparks := Art.sparks(self,tint.lightened(0.4),10)
		sparks.gravity = Vector2(0,-16)
		sparks.initial_velocity_max = 20
		sparks.initial_velocity_min = 6
	visible = owner_peer==0 or owner_peer==multiplayer.get_unique_id()

func _physics_process(delta):
	if taken:
		return
	age += delta
	var rise := clampf(age/(0.23 if giver!=0 else 0.54),0,1)
	sprite.position.y = -7-roundf(11*sin(PI*rise)+1.5*sin(age*4.2))
	sprite.scale = Vector2.ONE*(1.2+0.24*sin(PI*rise))
	halo.position = sprite.position
	halo.modulate.a = 0.76+0.2*cos(age*4)
	if kind=="heart" and age>=7:
		modulate.a = 0.32 if int(age*9)%2==0 else 1.0
	if visible:
		game.drops.nearby(loot_id)
