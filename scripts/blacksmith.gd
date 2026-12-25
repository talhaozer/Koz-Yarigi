extends Node2D

const Art = preload("res://scripts/art.gd")
const Night = preload("res://scripts/night.gd")
const REACH = 43.0
const SMITH = [
	".....######.....","....#BBoooo#....","...#BoooyooB#...","...#bbbbbbbb#...",
	"..#ByssssssyB#..","..#Bss#ss#ssB#..","..#BssssssssB#..","...#BBossBoB#...",
	".###BoyBByoB###.","#sA##BoyyoB##As#","#ssab#BBBB#bass#",
	"#ss#dybbbbyd#ss#","#dd#dbbyybbd#dd#","#aa#BbbddbbB#aa#",
	".##bBByyyyBBb##.","...#dBBBBBBd#...","...#bbbbbbbb#...","...#aa#..#aa#...",
	"..#bbb#..#bbb#..","..#####..#####.."]
const FURNACE = [
	".....######.....",".....#Aaaa#.....",".....#aa#a#.....","....##aaab##....",
	"...#AAaa#aaa#...","..#aa##aaa##a#..",".#Aaa######aaA#.","#Aa##bbBBbb##aa#",
	"#a#bbBBrroBbb#a#","#a#bBrooyorBb#a#","#a#Brooywyyor#a#","#a#royywwwyyo#a#",
	"#a############a#","#AaaAAAaaAaaaaa#","#abbb#bbb#bbbba#","################"]
const ANVIL = ["###############","#WWAAAAAAAAAAA#",".#aAaaaaaaaAa#.","..###aaaaaa##.",".....#aa#a#...","....#aAa#aa#..","...##########.","...#BbbBbbBb#.","...#dbbdbbdb#.","...##########."]
const HAMMER = [".######.","#WAAAaa#","#Aaaaaa#",".##BB##.","...#o#..","...#o#..","...#d#..","...#B#..","...###.."]
var light: PointLight2D
var hammer: Sprite2D
var sparks: CPUParticles2D
var clock := 0.0

func sprite(rows: Array,key: String,at: Vector2,zoom: float) -> Sprite2D:
	var image := Sprite2D.new()
	image.texture = Art.icon(rows,"smith_"+key)
	image.position = at
	image.scale = Vector2.ONE*zoom
	add_child(image)
	return image

func _ready():
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite(FURNACE,"furnace",Vector2(-29,-19),2)
	light = Night.light(self,Vector2(-29,-14),67,Color("ff963c"),1.15)
	Night.motes(self,Vector2(-29,-16),true)
	sprite(SMITH,"npc",Vector2(0,-13),1.5)
	hammer = sprite(HAMMER,"hammer",Vector2(9,-11),1.4)
	hammer.offset = Vector2(0,-4)
	sprite(ANVIL,"anvil",Vector2(20,-4),1.4)
	sparks = Art.sparks(self,Color("ffba43"),10)
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector2.UP
	sparks.spread = 65
	sparks.position = Vector2(19,-11)
	sparks.gravity = Vector2(0,140)
	sparks.initial_velocity_min = 25
	sparks.initial_velocity_max = 58
	sparks.material = Night.unlit()

func _process(delta):
	var before := clock
	clock = fmod(clock+delta,2.1)
	light.energy = 1.13+0.08*sin(clock*15)+0.06*sin(clock*27)
	hammer.rotation = lerpf(0.1,1.37,smoothstep(0.49,0.65,clock)-smoothstep(0.76,1.5,clock))
	if before<0.65 and clock>=0.65:
		sparks.restart()

func _draw():
	draw_set_transform(Vector2(-6,1),0,Vector2(1,0.19))
	draw_circle(Vector2.ZERO,38,Color("080d16ad"))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(-23,6,46,14),Color("0b151eee"))
	draw_string(ThemeDB.fallback_font,Vector2(-23,17),"Demirci",HORIZONTAL_ALIGNMENT_CENTER,46,10,Color("ffce76"))
