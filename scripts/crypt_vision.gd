extends Node2D

signal view_changed

# The physical contour is also the only source of visibility edges. A straight
# wall of adjacent tiles is a single segment, with no seams between blocks.
const FIELD = Vector2(896,704)
const MASK = preload("res://scripts/crypt_mask.gdshader")
const REACH = 590.0
const VEIL_Z = 4000
var screen := SubViewport.new()
var shade := ShaderMaterial.new()
var light: PointLight2D
var hero: Node2D
var body: Sprite2D
var actor_root: Node2D
var effect_root: Node2D
var original := {}
var prior := Vector2.INF
var projections := Projections.new()

# Cast through both endpoints of each visible face. The union of these
# projected wedges is the exact complement of the star-shaped sight polygon.
class Projections extends Node2D:
	var origin: Vector2
	var walls: PackedVector2Array
	var inward: PackedVector2Array
	var nearby := PackedInt32Array()

	func configure(points: PackedVector2Array):
		walls = points
		var sign_in := 1.0 if Geometry2D.is_polygon_clockwise(points) else -1.0
		for i in walls.size():
			var edge := walls[i]-walls[i-1]
			inward.append(edge.orthogonal().normalized()*sign_in)

	func update_from(p: Vector2):
		origin = p
		position = FIELD*0.5-p.floor()
		nearby.clear()
		var view := Rect2(p.floor()-FIELD*0.5,FIELD)
		for i in walls.size():
			var a := walls[i-1]
			var b := walls[i]
			if (p-a).dot(inward[i])<=0.0:
				continue
			if view.intersects(Rect2(a,b-a).abs(),true):
				nearby.append(i)
		queue_redraw()

	func _draw():
		for i in nearby:
			var a := walls[i-1]
			var b := walls[i]
			var closest := Geometry2D.get_closest_point_to_segment(origin,a,b)
			var k := 1.0+REACH/maxf(0.01,origin.distance_to(closest))
			var far_a := origin+(a-origin)*k
			var far_b := origin+(b-origin)*k
			draw_colored_polygon(PackedVector2Array([a,b,far_b,far_a]),Color.BLACK)

	func occluded(p: Vector2) -> bool:
		for i in nearby:
			if Geometry2D.segment_intersects_segment(origin,p,walls[i-1],walls[i])!=null:
				return true
		return false

func setup(points: PackedVector2Array,tiles: Image,stone: Texture2D):
	var blocker := LightOccluder2D.new()
	blocker.name = "WallsAndDoorways"
	blocker.sdf_collision = false
	var shape := OccluderPolygon2D.new()
	shape.closed = true
	shape.cull_mode = OccluderPolygon2D.CULL_DISABLED
	shape.polygon = points
	blocker.occluder = shape
	add_child(blocker)

	screen.name = "SightField"
	screen.size = Vector2i(FIELD)
	screen.disable_3d = true
	screen.transparent_bg = true
	screen.world_2d = World2D.new()
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	screen.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	add_child(screen)
	screen.add_child(projections)
	projections.configure(points)

	# Keep the dungeon covered. Reserve higher Z values for the sword star
	# crossing a wall, without revealing the scenery or enemies underneath.
	var veil := Polygon2D.new()
	veil.name = "SightMask"
	veil.z_as_relative = false
	veil.z_index = VEIL_Z
	var extent := Vector2(stone.get_size())+FIELD
	veil.polygon = PackedVector2Array([-FIELD,Vector2(extent.x,-FIELD.y),extent,Vector2(-FIELD.x,extent.y)])
	shade.shader = MASK
	shade.set_shader_parameter("shadows",screen.get_texture())
	shade.set_shader_parameter("tiles",ImageTexture.create_from_image(tiles))
	shade.set_shader_parameter("stone",stone)
	veil.material = shade
	add_child(veil)
	process_priority = 90
	set_process(false)

func shadow(lamp: PointLight2D):
	lamp.shadow_enabled = true
	lamp.shadow_filter = Light2D.SHADOW_FILTER_PCF13
	lamp.shadow_filter_smooth = 0.85
	lamp.shadow_color = Color.BLACK

func dynamic_light(node: Node):
	if node is PointLight2D and (effect_root.is_ancestor_of(node) or actor_root.is_ancestor_of(node)):
		shadow(node)

func enter(player: Node2D,lamp: PointLight2D,actors: Node2D,effects: Node2D):
	hero = player
	light = lamp
	actor_root = actors
	effect_root = effects
	body = hero.get_node("Sprite2D")
	original = {"sprite_material":body.material,"position":light.position,"enabled":light.shadow_enabled,"filter":light.shadow_filter,
		"smooth":light.shadow_filter_smooth,"color":light.shadow_color}
	# The original light is six pixels above the feet. At the north wall that
	# would put its centre directly on the occluder.
	light.position = Vector2.ZERO
	# The hero's head projects above the physical wall when standing against it.
	# Preserve the silhouette even where the light must stop.
	body.material = preload("res://scripts/night.gd").unlit()
	for root in [get_parent(),actors,effects]:
		for source in root.find_children("*","PointLight2D",true,false):
			shadow(source)
	get_tree().node_added.connect(dynamic_light)
	prior = Vector2.INF
	refresh()
	set_process(true)

func leave():
	set_process(false)
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	get_tree().node_added.disconnect(dynamic_light)
	light.shadow_enabled = original.enabled
	light.shadow_filter = original.filter
	light.shadow_filter_smooth = original.smooth
	light.shadow_color = original.color
	light.position = original.position
	body.material = original.sprite_material
	body = null
	hero = null
	light = null
	effect_root = null
	actor_root = null

func refresh():
	# A star vertex can lie in solid stone. Never cast sight rays from there.
	var anchor: Vector2 = hero.get_parent().to_global(hero.save_position())
	light.global_position = anchor
	var eye := to_local(anchor)
	if eye==prior:
		return
	prior = eye
	projections.update_from(eye)
	shade.set_shader_parameter("eye",eye)
	screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	view_changed.emit()

func sees(p: Vector2) -> bool:
	return Rect2(prior.floor()-FIELD*0.5,FIELD).has_point(p) and not projections.occluded(p)

func _process(_delta):
	refresh()
