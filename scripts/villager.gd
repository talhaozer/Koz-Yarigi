extends Node2D
const Art = preload("res://scripts/art.gd")
const Q = preload("res://scripts/quests.gd")
var id: int
var game
var clock := 0.0
var avatar := Sprite2D.new()

func _ready():
	var hat: Array = [
		["....#######....","...#yyyyyyy#...","..#oyyyyyyyo#..","##ooooooooooo##"],
		[".......#.......","......#x#......",".....#xwx#.....","....#xxxXx#...."],
		["...##...##.....","..#y#...#y#....","..#y#####y#....","..#AaaAaaaA#..."],
		[".....#p##......","....#ppxx#.....","...#xxxXxx#....","..#xXxxxXxx#..."],
		["......###......","....##xwx##....","...#xXxwxXx#...","..#XxxwwwxxX#.."]][id]
	var rows := hat+[".##xxxxyxxxx##.",".#X#########X#.",".#X#sssssss#X#.",".#X#s#sss#s#X#.",".#X#sssssss#X#.","..##ddwwwdd##..","..#xxXwwwXxx#..",".#XxxxXwXxxxX#.",".#XxxxyyyxxxX#.",".#ss#xxxxx#ss#.","..##XxxxxxX##..","..#XxxxxxxxX#..","..###########..","...#bb#.#bb#...","...####.####..."]
	for j in rows.size():
		rows[j] = rows[j].replace("x",["o","T","r","V","A"][id]).replace("X",["B","t","b","v","a"][id])
	avatar.texture = Art.icon(rows,"villager"+str(id))
	avatar.scale = Vector2.ONE*1.45
	add_child(avatar)
	Art.glow(self,Vector2(0,-8),Color(Q.COLORS[id],0.45),44).show_behind_parent = true
	if id<2:
		var stall := Sprite2D.new()
		stall.texture = Art.icon(["..###############..",".#yyyyyyyyyyyyyyy#.","#rrwwrrwwrrwwrrwwr#","#rrwwrrwwrrwwrrwwr#","#BBbbBBbbBBbbBBbbB#",".##..##..##..##.##.",".#B#...........#B#.",".#B#...........#B#.",".#B#...........#B#.",".#B#...........#B#.",".#B#...........#B#.",".#B#...........#B#.",".###...........###."],"awning")
		if id==1:
			stall.texture = Art.icon(["........#y#........","......##TTT##......","....##TtTtTtT##....","..##TtTtTtTtTtT##..","##yyyyyyyyyyyyyyy##","#BBBBBBBBBBBBBBBBB#","#byVArb#####AgyVrb#","#bovArb#####Agovrb#","#byyyyb#####yyyyyb#","#bgvAbb#####VVotrB#","#bgVAbb#####VyoTrB#","#bBBBBB#####BBBBBb#","###.............###"],"library")
		stall.modulate = Q.COLORS[id].lightened(0.35)
		stall.position.y = -20
		stall.scale = Vector2.ONE*3
		stall.show_behind_parent = true
		add_child(stall)

func _process(delta):
	clock += delta
	avatar.position.y = -11+roundf(sin(clock*2.6))
	queue_redraw()

func _draw():
	draw_set_transform(Vector2.ZERO,0,Vector2(1,0.34))
	draw_circle(Vector2.ZERO,14,Color("09101ca0"))
	draw_set_transform(Vector2.ZERO)
	var label: String = ["Tüccar","Bilge","Bora","Lale","Saye"][id]
	draw_rect(Rect2(-22,5,44,14),Color("0b151eee"))
	draw_string(ThemeDB.fallback_font,Vector2(-22,16),label,HORIZONTAL_ALIGNMENT_CENTER,44,10,Q.COLORS[id])
	if id>0 and game.quests.stage[id]<3:
		var y := -31+roundf(sin(clock*4)*2)
		draw_rect(Rect2(-2,y,4,6),Color("ffe773"))
		draw_rect(Rect2(-2,y+7,4,2),Color.WHITE)
