extends RefCounted
## Источники берём из тех же описаний, что и Senses. У скрытой фигуры
## нет ни пятна на земле, ни видимого факела. В мир ничего не записываем.
const Hearth := preload("res://wash/hearth.gd")
const Grip := preload("res://scenes/levels/camp_motion.gd")
const LIMIT := 3
var world: Node3D
var host: Node3D
var lights: Array[OmniLight3D] = []
var sticks: Dictionary = {}
var points := PackedVector4Array()


func setup(parent: Node3D, view: Node3D) -> void:
	host = parent
	world = view
	points.resize(LIMIT)


static func brightness(t: float, night: float, open: bool) -> float:
	var energy := .94+.048*sin(t*5.7)+.026*sin(t*11.5+.3)
	return energy*(1. if open else .78)*smoothstep(.02,.88,night)


func _place(at: Vector3, radius: float, t: float, night: float, index: int, exposed: bool) -> void:
	if index == lights.size():
		var light := OmniLight3D.new()
		light.name = "CarryLight"+str(index)
		light.light_color = Color("ffad58")
		light.light_cull_mask = 1
		light.light_specular = 1.3
		light.shadow_enabled = index == 0
		light.shadow_bias = .05
		light.shadow_normal_bias = .58
		light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
		light.omni_attenuation = 1.35
		host.add_child(light)
		lights.append(light)
	var lamp := lights[index]
	var heat := brightness(t,night,exposed)
	lamp.visible = heat > .001
	lamp.global_position = at
	lamp.light_energy = .64*heat
	lamp.omni_range = clampf(radius,1.5,5.)
	points[index] = Vector4(at.x,at.y,at.z,heat)


func _stick() -> Node3D:
	var pivot := Node3D.new()
	host.add_child(pivot)
	var wood := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.radial_segments = 8
	rod.rings = 1
	rod.top_radius = .035
	rod.bottom_radius = .019
	rod.height = .59
	var coat := StandardMaterial3D.new()
	coat.albedo_color = Color("623e26")
	rod.material = coat
	wood.mesh = rod
	wood.position.y = .14
	wood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(wood)
	var fire := Hearth.new()
	fire.name = "Wick"
	fire.small = true
	pivot.add_child(fire)
	fire._build_fire()
	fire.position.y = .42
	fire.scale = Vector3(.34,.59,.34)
	return pivot


func update(t: float, night: float, wind: Vector4, paint: ShaderMaterial) -> void:
	points.fill(Vector4.ZERO)
	for stick: Node3D in sticks.values():
		stick.visible = false
	var num := 0
	var hands := str(WorldState.items.get("hands",""))
	var load_out: Variant = world.get("load_in_hands")
	if Senses._item_lights.has(hands) and load_out != null and load_out.item == hands:
		var thing: MeshInstance3D = load_out.thing
		if is_instance_valid(thing) and thing.is_visible_in_tree() and night > .02:
			thing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_place(thing.to_global(Vector3.UP*.124),float(Senses._item_lights[hands][1]),t,night,num,false)
			num += 1
	var people: Dictionary = world.get("_people")
	var hero: Node3D = world.get("noah")
	for code: String in Senses._npc_lights:
		if num >= LIMIT or not people.has(code) or night <= .02:
			continue
		var person: Dictionary = people[code]
		var node: Node3D = person.node
		if person.has("sight_fade") or not node.is_visible_in_tree() or person.figure == null:
			continue
		if not Perception.present(code) or hero.global_position.distance_squared_to(node.global_position)>400.:
			continue
		var sk: Skeleton3D = person.figure.skeleton
		if not is_instance_valid(sk) or not sk.is_visible_in_tree() or sk.find_bone("LeftHand") < 0:
			continue
		if not sticks.has(code):
			sticks[code] = _stick()
		var stick: Node3D = sticks[code]
		stick.visible = true
		stick.global_position = sk.to_global(Grip._grip(sk,"Left"))
		stick.global_basis = node.global_basis.orthonormalized()*Basis(Vector3.BACK,-.47)*Basis(Vector3.RIGHT,.34)
		var wick := stick.get_node("Wick") as Hearth
		wick.global_basis = Basis.from_scale(Vector3(.34,.59,.34))
		wick.fire.set_shader_parameter("squall",wind)
		wick.fire.set_shader_parameter("flow",Vector4(t*4.4,t,.51,1.35))
		_place(wick.global_position+Vector3.UP*.09,float(Senses._npc_lights[code][1]),t,night,num,true)
		num += 1
	for i: int in range(num,lights.size()):
		lights[i].visible = false
	paint.set_shader_parameter("hand_lamps",points)
	paint.set_shader_parameter("carried_count",num)
