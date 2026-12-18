extends "res://scenes/levels/tent_test.gd"
## Самостоятельная примерка лагеря. В мир игры не пишет.
const Mill = preload("res://scenes/levels/mill/mill.gd")
const Wheel = preload("res://scenes/levels/mill/wheel.gd")
const Kitchen = preload("res://scenes/levels/mill/kitchen.gd")
const LAYOUT: String = "res://scenes/levels/camp/camp_layout.json"
const Block = preload("res://scenes/levels/camp/blocks.gd")
const Profile = preload("res://scenes/levels/camp/profile.gd")
const Captions = preload("res://scenes/levels/camp/labels.gd")

@onready var captions: Captions = $Names/Captions
const HERO_LIGHT: int = 1 << 19
var fill: OmniLight3D
var tents: Array[Shell] = []
var objects: Dictionary[String,Node3D] = {}
var origin: Vector2
var fire: Vector3
var mill: Mill
var wheel: Wheel
var kitchen: Kitchen
var phase: float
var wheel_axis: float


func _build_shelters(view: Vector3) -> void:
	var profile: Profile = Profile.new()
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))
	origin = Vector2(layout.camp_origin[0],layout.camp_origin[1])
	captions.camera = floor_view.camera
	# Весь лагерь виден сверху, в том числе тени у границ.
	var receiver: MeshInstance3D = $Receiver
	var plane: PlaneMesh = receiver.mesh.duplicate() as PlaneMesh
	plane.size = Vector2(106,106)
	receiver.mesh = plane
	for row: Dictionary in layout.items:
		if row.id=="big_fire":
			fire = _point(row)
		if row.id=="mill_wheel":
			wheel_axis = _point(row).x
	for row: Dictionary in layout.items:
		var node: Node3D
		if row.kind=="tent":
			var tent: Shell = shelter if tents.is_empty() else Shell.new()
			if tent != shelter:
				tent.add_child(shelter.get_node("CanvasLight").duplicate())
				add_child(tent)
			tents.append(tent)
			node = tent
		elif row.id in ["mill","mill_wheel","kitchen","cauldron"]:
			match row.id:
				"mill":
					mill = Mill.new()
					node = mill
				"mill_wheel":
					wheel = Wheel.new()
					node = wheel
				_:
					node = Kitchen.new()
					if row.id=="kitchen":
						kitchen = node
			$Blocks.add_child(node)
			captions.mark(node,row.name,row.height,true)
		else:
			var block: Block = Block.new()
			$Blocks.add_child(block)
			block.build(row)
			captions.mark(block,row.name,row.height)
			node = block
		node.name = row.id
		node.position = _point(row)
		node.rotation_degrees.y = -float(row.rot_deg)
		node.visible = row.get("enabled",true)
		objects[row.id] = node
		if node is Mill:
			mill.build(row,wheel_axis-node.position.x)
		elif node is Wheel:
			wheel.build(row)
		elif node is Kitchen:
			node.build(row)
		if node is Shell:
			var title: String = profile.apply(node,row,fire,1 << tents.size())
			node.build(view)
			node.move_child(node.get_node("CanvasLight"),-1)
			captions.mark(node,title,0.,true)


func _point(row: Dictionary) -> Vector3:
	return Vector3(row.world[0],0,row.world[1])


func _start() -> void:
	_set_actor_layer(1 | HERO_LIGHT)
	fill = shelter.get_node("CanvasLight").duplicate() as OmniLight3D
	fill.name = "ActorLight"
	fill.light_cull_mask = HERO_LIGHT
	fill.hide()
	add_child(fill)
	inspect(Vector2(fire.x,fire.z)+Vector2(1.6,1.4),13.)


func _focus(ground: Vector2) -> Vector2:
	return ground


func inspect(point: Vector2, zoom: float) -> void:
	actor.position = Vector3(point.x,0,point.y)
	actor.rotation.y = .3
	var cam: Camera3D = floor_view.camera
	cam.rotation_degrees = Ground.VIEW
	cam.far = 160.
	floor_view.inspect_at(point,zoom)
	$Receiver.position = actor.position+Vector3.UP*.021
	_update_view(1.)


func overview() -> void:
	var cam: Camera3D = floor_view.camera
	cam.rotation_degrees = Vector3(-90,0,0)
	var center: Vector2 = origin + Vector2(32.,23.)
	cam.position = Vector3(center.x,55.,center.y)
	cam.size = 49.
	$Receiver.position = Vector3(center.x,.021,center.y)


func _update_view(delta: float) -> void:
	var view: Vector3 = floor_view.camera.global_basis.z
	mill.follow(actor.global_position,view,delta)
	kitchen.follow(actor.global_position,view,delta)
	wheel.follow(actor.global_position,view,delta,false)
	var active: Shell = null
	for tent: Shell in tents:
		tent.follow_actor(actor.global_position,delta)
		if tent.contains(actor.global_position):
			active = tent
	# Не меняем слой движущейся модели в зоне пересекающихся источников.
	# У Ноя отдельная копия света только текущей палатки.
	if active != null:
		var lamp: OmniLight3D = active.get_node("CanvasLight")
		fill.global_position = lamp.global_position
		fill.omni_range = lamp.omni_range
	fill.visible = active!=null
	if mill.contains(actor.global_position):
		var nearest: OmniLight3D = mill.lamps[0]
		for lamp: OmniLight3D in mill.lamps:
			if actor.global_position.distance_squared_to(lamp.global_position) < actor.global_position.distance_squared_to(nearest.global_position):
				nearest = lamp
		fill.global_position = nearest.global_position
		fill.omni_range = nearest.omni_range
		fill.show()


func _process(delta: float) -> void:
	super(delta)
	set_phase(phase+delta*Wheel.SPEED)


func set_phase(angle: float) -> void:
	phase = fposmod(angle,TAU*2.)
	wheel.rotor.rotation.z = phase
	wheel.foam_material.set_shader_parameter("angle",phase)
	mill.gear.rotation.z = phase
	var driven: float = phase*Wheel.CAMS/float(Wheel.PINS)
	mill.pinion.rotation.y = driven
	mill.runner.rotation.y = driven


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_L:
			captions.visible = not captions.visible
		elif event.physical_keycode==KEY_H:
			var tree: Node3D = objects["hanging_tree"]
			tree.visible = not tree.visible
			captions.queue_redraw()
