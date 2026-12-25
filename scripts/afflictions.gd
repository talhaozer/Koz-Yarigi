extends Node

const Rings = preload("res://scripts/ring_catalog.gd")
# The host keeps a separate clock per target and effect. The client only
# receives visible flags in snapshots and confirmed hits on the reliable stream.
var states := {}
@onready var game = get_parent()

func apply(target,author: int):
	if not multiplayer.is_server():
		return
	var bits: int = game.drops.account(author).passives()
	if bits==0:
		return
	var effects: Dictionary = states.get(target,{})
	for bit in Rings.TICKS:
		if bits & bit:
			# Preserve the tick phase even under continuous attacks.
			var info: Dictionary = effects.get(bit,{"next":1.0})
			info.left = float(Rings.SECONDS)
			info.guest = author!=1
			effects[bit] = info
	states[target] = effects
	paint(target,flags(target) | bits)

func _physics_process(delta: float):
	if states.is_empty() or not multiplayer.is_server():
		return
	for target in states.keys():
		if not is_instance_valid(target) or target.health<=0 or target.is_queued_for_deletion():
			states.erase(target)
			continue
		var dragon: bool = target==game.boss
		if game.frozen(2 if dragon else target.camp.region()):
			continue
		var effects: Dictionary = states[target]
		var bits := 0
		for bit in effects.keys():
			var info: Dictionary = effects[bit]
			info.left -= delta
			info.next -= delta
			if info.next<=0.00001:
				info.next += 1.0
				var author := 1
				if info.guest:
					author = game.coop.other_id if game.coop.active else -1
				game.coop.commit(target,-1 if dragon else target.net_id,Rings.TICKS[bit],Vector2.ZERO,0.0,author,false,bit)
				if target.health<=0:
					effects.clear()
					break
			if info.left<=0.00001:
				effects.erase(bit)
			else:
				bits |= int(bit)
		if effects.is_empty():
			states.erase(target)
			bits = 0
		paint(target,bits)

func flags(target) -> int:
	return target.get_meta("ailments",0)

func paint(target,bits: int):
	var changed := flags(target) ^ bits
	if changed==0:
		return
	target.set_meta("ailments",bits)
	for bit in Rings.TICKS:
		if not (changed & bit):
			continue
		var key := "Mist"+str(bit)
		var fx = target.get_node_or_null(key)
		if bits & bit:
			var fire: bool = bit==Rings.BURN
			fx = preload("res://scripts/art.gd").sparks(target,Rings.COLORS[bit],18 if fire else 12)
			fx.name = key
			fx.z_index = 2
			fx.position = Vector2(4 if fire else -4,-6)
			fx.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			fx.emission_rect_extents = Vector2(7,4)
			fx.lifetime = 0.44
			fx.gravity = Vector2(0,-68 if fire else -24)
			fx.spread = 52
			fx.direction = Vector2.UP
			fx.material = preload("res://scripts/night.gd").unlit()
		elif fx:
			target.remove_child(fx)
			fx.queue_free()
