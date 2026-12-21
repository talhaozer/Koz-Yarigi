extends Area2D

const Art = preload("res://scripts/art.gd")
const HEAL = 25
const LIFETIME = 9.0
signal collected(at: Vector2,amount: float)
var clock := 0.0
var light: Sprite2D

func _ready():
	$Sprite2D.texture = Art.icon(Art.HEART,"heart")
	light = Art.glow(self,Vector2.ZERO,Color("ff315a99"),22)
	light.show_behind_parent = true

func _physics_process(delta):
	clock += delta
	if clock>=LIFETIME-0.00001:
		queue_free()
		return
	if clock>=LIFETIME-2:
		modulate.a = 0.32 if int(clock*9)%2==0 else 1.0
	$Sprite2D.position.y = -3+roundf(sin(clock*3.8)*2)
	light.position = $Sprite2D.position
	for hero in get_overlapping_bodies():
		if hero.has_method("heal") and hero.hp>0:
			var gained: float = hero.heal(HEAL)
			if gained>0 or not hero.reaper:
				collected.emit(hero.global_position,gained)
				queue_free()
				return
