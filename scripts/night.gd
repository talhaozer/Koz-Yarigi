extends RefCounted
const FOREST = Color("494e78")
const DEPTHS = Color("101329")
static var radial: Texture2D
static var luminous: CanvasItemMaterial

static func unlit() -> CanvasItemMaterial:
	if not luminous:
		luminous = CanvasItemMaterial.new()
		luminous.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return luminous

static func light(parent: Node,at: Vector2,radius: float,tint: Color,power: float) -> PointLight2D:
	if not radial:
		var im := Image.create(192,192,false,Image.FORMAT_RGBA8)
		for y in 192:
			for x in 192:
				var d := Vector2(x-95.5,y-95.5).length()/96
				var f := pow(1-smoothstep(0.05,1.0,d),1.3)
				im.set_pixel(x,y,Color(f,f,f,1))
		radial = ImageTexture.create_from_image(im)
	var lamp := PointLight2D.new()
	lamp.texture = radial
	lamp.texture_scale = radius/96
	lamp.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lamp.position = at
	lamp.color = tint
	lamp.energy = power
	lamp.range_z_min = -15
	lamp.range_z_max = 15
	parent.add_child(lamp)
	return lamp

static func motes(parent: Node,p: Vector2,fire: bool) -> CPUParticles2D:
	var dust := CPUParticles2D.new()
	dust.amount = 17 if fire else 32
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(7,3) if fire else Vector2(256,160)
	dust.direction = Vector2.UP
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 16 if fire else 3
	dust.initial_velocity_max = 36 if fire else 11
	dust.spread = 23 if fire else 180
	dust.lifetime = 1.05 if fire else 4.0
	dust.preprocess = dust.lifetime
	dust.randomness = 0.45
	dust.position = p
	dust.local_coords = false
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.2
	dust.material = unlit()
	dust.z_index = 3
	dust.color = Color("ffbd52") if fire else Color("c5ff8f")
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0,0.2,0.7,1])
	ramp.colors = PackedColorArray([Color.TRANSPARENT,Color.WHITE,Color(1,1,1,0.66),Color.TRANSPARENT])
	dust.color_ramp = ramp
	parent.add_child(dust)
	return dust
