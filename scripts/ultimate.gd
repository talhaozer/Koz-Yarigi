extends Node2D

const Art = preload("res://scripts/art.gd")
enum { SWORD, SCYTHE, MAGE, ARCHER }
const FIRE = Color("ff5817")
const BLUE = Color("249aff")
const VIOLET = Color("ae6aff")
const WINDUP = 0.25
const CHANNEL = 2.8
const TORNADO_TIME = 3.0
const TORNADO_RADIUS = 60.0
const STAR_RADIUS = 57.0
const CUT_TIME = 0.1
const ORDER = [0,2,4,1,3,0]
const BEAM_WIDTHS = [53.0,38.0,26.0,18.0,11.0,5.5]

var game
var hero
var kind := SWORD
var age := 0.0
var angle := 0.0
var center := Vector2.ZERO
var start := Vector2.ZERO
var tip := Vector2.ZERO
var glow: Sprite2D
var motes: CPUParticles2D
var ticks := 0
var exploded := false
var done := false
var additive := CanvasItemMaterial.new()
var traces: Array[Line2D] = []
var path := PackedVector2Array()
var cuts: Array[Node2D] = []
var cut_hits := {}
var flash_time := 0.0
var last_cut := -1
var star_tween: Tween
var star_offset := Vector2.ZERO
var spark_z := 0
var muzzle := Vector2.ZERO
var beam_strength := 0.0
var impact: CPUParticles2D
var end_light: Sprite2D
var wind_strength := 0.0

func _ready():
	z_index = 3
	process_physics_priority = 1
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	start = hero.global_position
	if kind!=SWORD:
		angle = hero.mouse_heading().angle()
	var tint := BLUE if kind==MAGE else (VIOLET if kind==SCYTHE else FIRE)
	glow = Art.glow(self,start,Color(tint,0.68),62)
	preload("res://scripts/night.gd").light(glow,Vector2.ZERO,75,tint,1.15)
	motes = Art.sparks(self,tint,54)
	motes.position = start
	motes.initial_velocity_max = 86
	if kind!=ARCHER:
		motes.material = additive
	match kind:
		SWORD: prepare_star()
		MAGE: prepare_beam()
		SCYTHE: prepare_wind()
		ARCHER: glow.modulate = Color("ff681cac")

func line(parent: Node,width: float,tint: Color,add_light: bool=true) -> Line2D:
	var stroke := Line2D.new()
	stroke.width = width
	stroke.default_color = tint
	stroke.joint_mode = Line2D.LINE_JOINT_ROUND
	stroke.begin_cap_mode = Line2D.LINE_CAP_ROUND
	stroke.end_cap_mode = Line2D.LINE_CAP_ROUND
	if add_light:
		stroke.material = additive
	parent.add_child(stroke)
	return stroke

func _physics_process(delta):
	if done:
		return
	age += delta
	match kind:
		SWORD: update_star()
		MAGE: beam(delta)
		SCYTHE: whirlwind(delta)
		ARCHER: nova()
	queue_redraw()

func pose(dir: Vector2):
	hero.facing = dir
	hero.refresh_pose()
	hero.pivot.rotation = dir.angle()
	hero.pivot.z_index = 2

# Sweep each traveled segment, even when a frame covers most of a dash.
func targets(a: Vector2,b: Vector2,radius: float) -> Array:
	if not hero.is_multiplayer_authority():
		return []
	var query := PhysicsShapeQueryParameters2D.new()
	if a.is_equal_approx(b):
		var circle := CircleShape2D.new()
		circle.radius = radius
		query.shape = circle
	else:
		var capsule := CapsuleShape2D.new()
		capsule.radius = radius
		capsule.height = a.distance_to(b)+2*radius
		query.shape = capsule
	query.transform = Transform2D((b-a).angle()-PI/2,(a+b)*0.5)
	query.collision_mask = 4
	var found := {}
	for row in get_world_2d().direct_space_state.intersect_shape(query,128):
		var foe = row.collider
		if foe.health>0:
			found[foe] = true
	return found.keys()

func aim_star(direction: Vector2,reach: float):
	angle = direction.angle()
	star_offset = direction*reach

func cancel():
	done = true
	if star_tween and star_tween.is_valid():
		star_tween.kill()
	queue_free()

func prepare_star():
	hero.begin_star()
	# Identical geometry for local and remote casts, independent of room walls.
	center = start+star_offset
	var first := angle+PI
	for i in ORDER:
		path.append(center+Vector2.from_angle(first+TAU*i/5.0)*STAR_RADIUS)
	if game.depths and (hero.is_multiplayer_authority() or game.crypt.vision.sees(start)):
		hero.z_index = game.crypt.vision.VEIL_Z+2
		spark_z = hero.z_index
		z_index = hero.z_index+3
	hero.fire.visible = true
	hero.fire.emitting = true
	hero.ember.visible = true
	hero.blade.modulate = Color("ffad45")
	hero.blade.scale.x *= 1.22
	hero.afterimage(true)
	game.burst(start,FIRE,14,spark_z)
	# Blink to P0 before the five cuts. No damage on the entry blink.
	hero.global_position = path[0]
	glow.position = path[0]
	motes.position = path[0]
	star_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	for i in 5:
		var cut := Node2D.new()
		add_child(cut)
		cuts.append(cut)
		var widths := [35,19,9,4,1.8]
		var colors := ["ff16001a","ff240040","ff3d00aa","ff923bee","fffbd7"]
		for layer in widths.size():
			var slash := line(cut,widths[layer],Color(colors[layer]))
			var curve := Curve.new()
			curve.add_point(Vector2(0,0.1))
			curve.add_point(Vector2(0.32,1))
			curve.add_point(Vector2(0.78,0.84))
			curve.add_point(Vector2(1,0.14))
			slash.width_curve = curve
		star_tween.tween_method(cut_step.bind(i),0.0,1.0,CUT_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	star_tween.tween_callback(star_burst)
	# Retrace the entry blink while the star fades. No sixth hit query.
	star_tween.tween_property(hero,"global_position",start,0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	star_tween.tween_callback(finish_return)

func finish_return():
	if done:
		return
	hero.end_ultimate()
	if not exploded:
		complete(false)

func cut_step(fraction: float,index: int):
	if done or game.locked or game.ended:
		return
	var a := path[index]
	var b := path[index+1]
	var dir := a.direction_to(b)
	if last_cut!=index:
		cut_hits.clear()
		last_cut = index
		game.sound.play("slash")
		game.burst(a,Color("ffa32b"),13,spark_z)
		game.shake = maxf(2.2,game.shake)
	var previous: Vector2 = hero.global_position
	var at := a.lerp(b,fraction)
	pose(dir)
	hero.pivot.rotation += lerpf(-0.95,0.8,fraction)
	# Interpolate directly along each diagonal. Only the separate hit sweep queries physics.
	var steps := maxi(1,ceili(previous.distance_to(at)/8))
	for j in steps:
		hero.global_position = previous.lerp(at,float(j)/steps)
		hero.afterimage(true)
	hero.global_position = at
	glow.position = at
	motes.position = at
	var points := PackedVector2Array()
	for k in 17:
		points.append(a.lerp(at,k/16.0))
	for stroke in cuts[index].get_children():
		stroke.points = points
	for foe in targets(previous,at,18.5):
		if not cut_hits.has(foe):
			cut_hits[foe] = true
			game.ultimate_hit(foe,40,dir*0.15)
			game.burst(foe.global_position,Color("ffba44"),9,spark_z)

func star_burst():
	if done or game.locked or game.ended:
		return
	exploded = true
	game.sound.play("inferno")
	flash_time = age
	for cut in cuts:
		cut.modulate = Color(1.2,1.22,1.35,1)
	for foe in targets(center,center,69):
		game.ultimate_hit(foe,30,center.direction_to(foe.global_position))
	detonate(center,70)
	for i in 5:
		game.burst(path[i],Color("ffd266"),12,spark_z)

func update_star():
	if not exploded:
		for i in range(last_cut):
			cuts[i].modulate.a = maxf(0.36,1-(age-CUT_TIME*(i+1))*2.7)
	elif not hero.casting and age-flash_time>=0.17:
		complete(false)

func draw_star():
	if not exploded:
		draw_polyline(path,Color("ff69144a"),1)
		if last_cut>=0:
			var p := path[last_cut]
			var d := p.direction_to(path[last_cut+1])
			for j in [-1,1]:
				var v: Vector2 = d.orthogonal()*j
				draw_line(p+v*6,glow.position+v*2,Color("ffce71c4"),1.5)
		return
	var t := clampf((age-flash_time)/0.18,0,1)
	draw_polyline(path,Color(1,1,0.7,1-t),5-4*t)
	draw_circle(center,58*t,Color(1,0.7,0.12,0.4*(1-t)))
	for i in 10:
		var d := Vector2.from_angle(angle+PI*i/5)
		draw_line(center+d*18*t,center+d*(31+56*t),Color(1,0.83,0.42,1-t),3)
	draw_blast(t,70)

func prepare_beam():
	var colors := ["4322cd32","2722e26b","0052ffc5","0099ffee","39edffeb","ffffff"]
	for i in BEAM_WIDTHS.size():
		var layer := line(self,BEAM_WIDTHS[i],Color(colors[i]),i!=3 and i!=5)
		layer.show_behind_parent = i<5
		traces.append(layer)
	impact = Art.sparks(self,Color("48ddff"),78)
	impact.emitting = false
	impact.material = additive
	impact.lifetime = 0.19
	impact.initial_velocity_min = 48
	impact.initial_velocity_max = 174
	impact.gravity = Vector2(0,85)
	impact.scale_amount_max = 2.2
	end_light = Art.glow(self,start,Color("269affdf"),43)
	preload("res://scripts/night.gd").light(end_light,Vector2.ZERO,62,Color("499aff"),0.95)
	end_light.hide()
	motes.emitting = false
	motes.lifetime = 0.16
	glow.modulate = Color("288bffb0")

func beam(delta: float):
	var u := clampf(age/WINDUP,0,1)
	var elapsed := age-WINDUP
	angle = lerp_angle(angle,hero.mouse_heading().angle(),1-exp(-delta*18))
	var d := Vector2.from_angle(angle)
	pose(d)
	hero.blade.position.x = 1+5*ease(u,0.45)
	hero.staff_light.position.x = 31+hero.blade.position.x
	start = hero.pivot.global_position
	tip = start+d*430
	var wall := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(start,tip,1))
	if not wall.is_empty():
		tip = wall.position
	muzzle = start+d*minf(hero.staff_light.position.x,start.distance_to(tip))
	glow.position = muzzle
	motes.position = muzzle
	glow.scale = Vector2.ONE*(0.4+u+0.15*sin(age*49))
	if elapsed<0:
		return
	if not impact.emitting:
		game.sound.play("beam")
		impact.emitting = true
		motes.emitting = true
		end_light.show()
		game.burst(muzzle,Color("72faff"),28)
		game.shake = maxf(3.2,game.shake)
	impact.position = tip
	end_light.position = tip
	beam_strength = smoothstep(0,0.065,elapsed)*(1-smoothstep(CHANNEL-0.13,CHANNEL,elapsed))
	end_light.modulate.a = beam_strength
	glow.modulate.a = beam_strength
	var normal := d.orthogonal()
	var spine := PackedVector2Array()
	for j in 29:
		var f := float(j)/28
		var pulse := sin(f*27-elapsed*41)*0.62+sin(f*55+elapsed*60)*0.24
		spine.append(muzzle.lerp(tip,f)+normal*pulse*sin(f*PI))
	for i in traces.size():
		var stroke := traces[i]
		stroke.points = spine
		var breath := 1+sin(age*27-i*0.73)*(0.13-i*0.019)+0.035*cos(age*82)
		stroke.width = maxf(0.01,BEAM_WIDTHS[i]*breath*beam_strength)
		stroke.modulate.a = minf(1,beam_strength*2)
	game.shake = maxf(game.shake,1.3*beam_strength)
	while ticks<28 and elapsed+0.00001>=ticks*0.1:
		for foe in targets(start,tip,9):
			var contact := Geometry2D.get_closest_point_to_segment(foe.global_position,start,tip)
			game.ultimate_hit(foe,8,d)
			game.burst(contact,Color("40cfff"),14)
		ticks += 1
	if elapsed+0.00001>=CHANNEL:
		impact.emitting = false
		complete()

func draw_sigil():
	var u := clampf(age/WINDUP,0,1)
	var scale_factor := (0.32+0.68*u)*(1-smoothstep(CHANNEL+WINDUP-0.13,CHANNEL+WINDUP,age))
	for layer in 2:
		var radius := (15+layer*7)*scale_factor
		var spin := age*(3.7 if layer==0 else -2.4)
		var ink := Color("86fbff") if layer==0 else Color("739aff")
		draw_arc(muzzle,radius,0,TAU,64,Color(ink,0.46),3)
		draw_arc(muzzle,radius,0,TAU,64,ink,1)
		for i in 6:
			var a := spin+i*TAU/6
			var v := Vector2.from_angle(a)
			var at := muzzle+v*radius
			draw_line(at,muzzle+Vector2.from_angle(a+TAU/3)*radius,Color(ink,0.84),1)
			draw_arc(muzzle,radius+2,a+0.12,a+0.69,12,ink,1.4)
			draw_line(at-v*2,at+v*3,Color.WHITE,1.7)
	if age<WINDUP:
		for i in 38:
			var progress := pow(1-u,0.9)
			var v := Vector2.from_angle(i*2.4+progress*0.75)
			var p := muzzle+v*(5+progress*(22+i%7*5))
			draw_line(p,p+v*(2+progress*8),Color("58e5ff"),1)
			draw_circle(p,1.25,Color.WHITE)
		draw_circle(muzzle,3+5*u,Color("ddfdff"))

func draw_beam():
	if age>=WINDUP+CHANNEL-0.00001:
		return
	draw_sigil()
	if age<WINDUP or beam_strength<0.01:
		return
	var d := Vector2.from_angle(angle)
	var n := d.orthogonal()
	var length_px := muzzle.distance_to(tip)
	if length_px<1:
		return
	var fade := beam_strength
	for side in [-1.0,1.0]:
		var strand := PackedVector2Array()
		for i in 57:
			var f := i/56.0
			var radius := (13+sin(19*f+age*6)*3)*fade
			var wave: float = sin(length_px*f*0.074-age*16)*radius*side
			strand.append(muzzle.lerp(tip,f)+n*wave)
		draw_polyline(strand,Color(0.12,0.72,1,0.3*fade),3)
		draw_polyline(strand,Color(0.81,1,1,0.8*fade),1.3)
	# Narrow rings are viewed almost edge-on as they race away from the staff.
	for j in 6:
		var travel := fposmod(age*295+j*52,312)
		if travel>length_px:
			continue
		var at := muzzle+d*travel
		var radius := (13.5+sin(age*19+j)*2)*fade
		draw_set_transform(at,angle,Vector2(0.32,1))
		draw_arc(Vector2.ZERO,radius,0,TAU,32,Color(0.4,0.93,1,fade),1.6)
		draw_set_transform(Vector2.ZERO)
		for side in [-1,1]:
			var p: Vector2 = at+n*side*radius
			draw_line(p,p-d*minf(travel,15),Color(0.65,0.94,1,fade),1.1)
	for side in [-1,1]:
		var steps := maxi(3,ceili(length_px/7))
		var chain := PackedVector2Array()
		var phase: float = floorf(age*27)*73+side*100
		for k in steps+1:
			var t := float(k)/steps
			var noise := sin(k*83.17+phase)*cos(k*38.65-phase*0.31)
			var offset: float = (14+noise*10+sin(t*21-age*27)*4)*side*fade
			chain.append(muzzle.lerp(tip,t)+n*offset*sin(PI*t*0.87+0.18))
		draw_polyline(chain,Color(0.16,0.4,1,0.4*fade),3.8)
		draw_polyline(chain,Color(0.42,0.88,1,fade),1.2)
	draw_circle(tip,6*fade,Color.WHITE)
	for i in 8:
		var v := Vector2.from_angle(age*6+i*PI/4)
		draw_line(tip,tip+v*(11+6*sin(i+age*62))*fade,Color("adfaff"),1.5)

func prepare_wind():
	game.sound.play("wind")
	hero.pivot.scale = Vector2.ONE*1.33
	hero.blade.modulate = Color("f0dfff")
	motes.amount = 70
	motes.lifetime = 0.29
	motes.initial_velocity_min = 110
	motes.initial_velocity_max = 222
	motes.scale_amount_min = 0.8
	motes.scale_amount_max = 1.7
	motes.gravity = Vector2.ZERO
	glow.modulate = Color("9c4aff64")
	glow.scale = Vector2.ONE*2.25
	var widths := [22,12,6,2.3]
	var colors := ["7022ec47","9231ff85","be8affcb","fdf6ff"]
	for i in 4:
		var stroke := line(self,widths[i],Color(colors[i]))
		var taper := Curve.new()
		taper.add_point(Vector2(0,0))
		taper.add_point(Vector2(0.72,0.68))
		taper.add_point(Vector2(1,1))
		stroke.width_curve = taper
		traces.append(stroke)
	game.burst(start,VIOLET,25)

func whirlwind(delta: float):
	center = hero.global_position
	glow.position = center
	motes.position = center
	angle += delta*TAU*3.5
	pose(Vector2.from_angle(angle))
	hero.pivot.z_index = 4
	wind_strength = smoothstep(0,0.09,age)*(1-smoothstep(2.9,3.0,age))
	for i in traces.size():
		var points := PackedVector2Array()
		for j in 49:
			var f := j/48.0
			var a := angle-0.14-(1-f)*(5.55-i*0.21)
			var radius := 45+14*f+3*(1-f)*sin(a*3-age*19)
			points.append(center+Vector2.from_angle(a)*radius)
		traces[i].points = points
		traces[i].modulate.a = wind_strength
	while ticks<15 and age+0.00001>=ticks*0.2:
		for foe in targets(center,center,TORNADO_RADIUS):
			var dir := center.direction_to(foe.global_position)
			hero.scythe_hit(foe,15,dir*(0.42 if ticks%2==0 else -0.42),true)
			game.burst(foe.global_position,Color("cdabff"),7)
		ticks += 1
	game.shake = maxf(game.shake,(0.7+0.65*pow(cos(age*PI*5),4))*wind_strength)
	if age+0.00001>=TORNADO_TIME:
		game.burst(center,Color("c6acff"),18)
		complete()

func draw_wind():
	var strength := wind_strength
	draw_circle(center,60,Color(0.4,0.12,0.76,0.12*strength))
	for i in 3:
		var r := 36+i*12+sin(age*17+i)*2.5
		var rot := angle*(0.32+i*0.13)+i*2.1
		draw_arc(center,r,0,TAU,80,Color(0.59,0.42,1,0.25*strength),1)
		for k in 3:
			var a := rot+k*TAU/3.0
			var arc := PackedVector2Array()
			for j in 17:
				var t := j/16.0
				arc.append(center+Vector2.from_angle(a+t*1.37)*(r+6*t))
			draw_polyline(arc,Color(0.6,0.21,1,0.28*strength),5)
			draw_polyline(arc,Color(0.83,0.76,1,0.93*strength),1.35)
			draw_line(arc[16],arc[16]-Vector2.from_angle(a+1.37)*5,Color(1,1,1,strength),1.6)
	for j in 22:
		var f := fposmod(age*1.75+j*0.629,1)
		var d := Vector2.from_angle(angle*0.25+j*2.4+f)
		var p := center+d*(20+f*48)
		draw_line(p,p+d.orthogonal()*(3+f*7),Color(0.87,0.75,1,strength*sin(f*PI)),1.6)

func nova():
	var rise := sin(PI*clampf(age/0.51,0,1))
	pose(Vector2.from_angle(angle))
	hero.body.position.y -= rise*12
	hero.pivot.position.y -= rise*12
	hero.draw_bow(clampf(age/0.27,0,1),not exploded)
	glow.position = start
	if age>=0.27 and not exploded:
		exploded = true
		game.sound.play("nova")
		var touched := {}
		for i in (10 if hero.is_multiplayer_authority() else 0):
			game.arrow(start,Vector2.from_angle(angle+TAU*i/10.0),200,1.0,true,touched)
		detonate(start,53)
	if age>=0.51:
		complete()

func detonate(at: Vector2,r: float):
	center = at
	glow.position = at
	motes.position = at
	game.shake = 8.0
	game.burst(at,FIRE,48,spark_z)
	game.burst(at,Color("fff599"),32,spark_z)
	for i in 10:
		game.burst(at+Vector2.from_angle(TAU*i/10)*r*0.68,FIRE,9,spark_z)

func complete(release_hero: bool=true):
	if done:
		return
	done = true
	motes.emitting = false
	if release_hero:
		hero.end_ultimate()
	var tw := create_tween()
	tw.tween_property(self,"modulate:a",0.0,0.18)
	tw.tween_callback(queue_free)


func draw_blast(u: float,radius: float):
	var r := radius*(1-pow(1-u,3))
	draw_circle(center,r,Color(1,0.28,0.03,0.35*(1-u)))
	draw_arc(center,r,0,TAU,64,Color(1,0.66,0.14,1-u),5)
	draw_arc(center,r*0.87,0,TAU,64,Color(1,1,0.74,1-u),2)

func _draw():
	match kind:
		SWORD: draw_star()
		MAGE: draw_beam()
		SCYTHE: draw_wind()
		ARCHER:
			if exploded:
				draw_blast(clampf((age-0.27)/0.24,0,1),60)
			else:
				for i in 10:
					var dir := Vector2.from_angle(angle+TAU*i/10)
					draw_line(start+dir*16,start+dir*(42-age*70),Color("ffc554"),2)
