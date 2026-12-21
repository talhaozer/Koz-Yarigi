extends Node2D
const Art = preload("res://scripts/art.gd")
var radius := 62.0
var progress := 0.0

func _ready():
	z_index = 3
	var shine := Art.glow(self,Vector2.ZERO,Color("d676ff"),radius*1.65)
	var tw := create_tween()
	tw.tween_method(expand,0.0,1.0,0.38)
	tw.parallel().tween_property(shine,"modulate:a",0.0,0.33)
	tw.tween_callback(queue_free)

func expand(t: float):
	progress = t
	queue_redraw()

func _draw():
	var f := 1-progress
	var r := radius*(1-pow(f,4))
	draw_circle(Vector2.ZERO,radius,Color(0.76,0.32,1,0.28*f*f))
	draw_arc(Vector2.ZERO,r,0,TAU,60,Color(0.78,0.48,1,f),8*f+1)
	draw_arc(Vector2.ZERO,r+1,0,TAU,60,Color(1,1,1,f),2)
	for i in 18:
		var dir := Vector2.from_angle(i*TAU/18)
		draw_line(dir*r*0.65,dir*(r+8*(i%2)),Color(1,0.82,1,f*f),2)
