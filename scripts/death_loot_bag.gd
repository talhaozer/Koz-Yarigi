extends Node2D
const Art = preload("res://scripts/art.gd")
const Night = preload("res://scripts/night.gd")
const ICON = [
	"....##...##....",
	"...#yy###yo#...",
	"....#oBBBo#....",
	"....#yyyyy#....",
	"...#booBoBb#...",
	"..#owyyoooBb#..",
	".#owyoBBooBBb#.",
	".#yoBBByBBBbb#.",
	"#ooBBBywyBBBbb#",
	"#oBBBBByBBBbbb#",
	"#BBBBBbbbBbbbb#",
	".#Bbbbbbbbbbb#.",
	"..###########.."]
const MARK = ["..y.y..","...o...","..yyy..",".ByyyB.","ByyWyyB","ByyyyyB",".BBBBB."]
var game
var region := 0
var loot_id := 0
var owner_peer := 1
var contents := []
var age := 0.0
var taken := false
var wait_for_exit := false
var sprite := Sprite2D.new()
var halo: Sprite2D

static func marker() -> Texture2D:
	return Art.icon(MARK,"death_mark")

func _ready():
	add_to_group("death_bags")
	wait_for_exit = region==0 and position.distance_to(game.BASE)<=17
	halo = Art.glow(self,Vector2(0,-6),Color("ffb03bba"),28)
	halo.material = Night.unlit()
	sprite.texture = Art.icon(ICON,"death_satchel")
	sprite.material = Night.unlit()
	add_child(sprite)
	queue_redraw()

func _draw():
	draw_rect(Rect2(-7,-1,14,3),Color("0c0a16ad"))
	draw_rect(Rect2(-4,1,8,2),Color("0c0a1690"))

func _physics_process(delta):
	age += delta
	sprite.position.y = -8+roundf(1.5*sin(3*age))
	halo.modulate.a = 0.72+0.23*sin(age*4)
	if wait_for_exit:
		if game.reviving or game.player.position.distance_to(position)<=17:
			return
		wait_for_exit = false
	if not taken and owner_peer==multiplayer.get_unique_id():
		game.drops.nearby(loot_id)
