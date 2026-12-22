extends Node2D

func _ready():
	z_index = 10
	show_behind_parent = false
	material = preload("res://scripts/night.gd").unlit()

func _process(_delta):
	queue_redraw()

func _draw():
	var p = get_parent()
	var text := "P1" if p.get_multiplayer_authority()==1 else "P2"
	var tint := Color("ffd276") if text=="P1" else Color("70f1e3")
	var top := -39 if p.charging else -32
	draw_rect(Rect2(-14,top-10,28,16),Color("110f21ec"))
	draw_string(ThemeDB.fallback_font,Vector2(-13,top),text,HORIZONTAL_ALIGNMENT_CENTER,26,10,tint)
	draw_rect(Rect2(-12,top+2,24,2),Color("683744"))
	draw_rect(Rect2(-12,top+2,24*clampf(p.hp/p.max_health,0,1),2),tint)
