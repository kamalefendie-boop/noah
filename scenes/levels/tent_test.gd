extends Node3D
## Только проба вида. Движение и камера не затрагивают состояние мира.
const Ground = preload("res://scenes/levels/ground_test.gd")
const Shell = preload("res://scenes/levels/tent/shell.gd")
const SPEED: float = 1.65

@onready var floor_view: Ground = $Floor
@onready var shelter: Shell = $Shelter
@onready var actor: Node3D = $Noah
var player: AnimationPlayer
var figure_parts: Array[MeshInstance3D] = []
var stride: float
var _step_distance: float
var grade: CanvasLayer
var grade_visible: bool


func _ready() -> void:
	# Сравниваем только слой по O, без наложения общей цветокоррекции.
	grade = get_node_or_null("/root/Grade") as CanvasLayer
	if grade != null:
		grade_visible = grade.visible
		grade.hide()
	floor_view.set_process(false)
	var cam: Camera3D = floor_view.camera
	floor_view.inspect_at(Vector2(shelter.position.x,shelter.position.z),7.)
	_build_shelters(cam.basis.z)
	$Receiver.position = shelter.position + Vector3.UP*.021
	$Sun.look_at(Vector3(1.,-1.25,-.11),Vector3.UP)
	NoahFigure.new().build(actor,null,null)
	player = actor.get_node("Model/NoahAnim") as AnimationPlayer
	var sk: Skeleton3D = actor.find_child("GeneralSkeleton",true,false) as Skeleton3D
	stride = NoahFigure.stride_speed(player.get_animation(&"walk"),sk)
	_ink()
	_start()


func _build_shelters(view: Vector3) -> void:
	shelter.build(view)


func _start() -> void:
	place(Vector3(.29,0,2.52))


func _exit_tree() -> void:
	if is_instance_valid(grade):
		grade.visible = grade_visible


func _ink() -> void:
	# Только копии материалов экземпляра. Второй проход выводит перекрытые пиксели.
	for node: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		figure_parts.append(node)
		# В режиме без рендера оставляем расчёт освещения и пропускаем второй проход трафарета.
		if DisplayServer.get_name() == "headless":
			continue
		for i: int in node.mesh.get_surface_count():
			var mat: BaseMaterial3D = node.get_active_material(i).duplicate() as BaseMaterial3D
			mat.stencil_mode = BaseMaterial3D.STENCIL_MODE_XRAY
			mat.stencil_color = Color("21160f")
			node.set_surface_override_material(i,mat)


func place(p: Vector3) -> void:
	actor.position = shelter.to_global(p)
	actor.rotation.y = .3
	_update_view(1.)


func _process(delta: float) -> void:
	var move: Vector2 = Vector2(
		int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W)))
	_step(move,delta)


func _step(move: Vector2, delta: float) -> void:
	var walking: bool = move.length_squared() > 0.
	if walking:
		var dir: Vector2 = move.normalized().rotated(-PI/4.)
		var target: Vector3 = actor.position + Vector3(dir.x,0,dir.y)*delta*SPEED
		var ground: Vector2 = Vector2(target.x,target.z).clamp(Vector2.ZERO,Ground.WORLD)
		var previous: Vector3 = actor.position
		actor.position = Vector3(ground.x,0,ground.y)
		_step_distance += actor.position.distance_to(previous)
		if _step_distance >= .72:
			_step_distance = fmod(_step_distance,.72)
			if InkFx.can_show() and floor_view.on_ford(ground):
				InkFx.fly(self,"water_splash",actor.position+Vector3.UP*.2,
						actor.position-previous,"ford")
		actor.rotation.y = atan2(dir.x,dir.y)
		var follow: Vector2 = _focus(ground)
		floor_view.inspect_at(follow,floor_view.camera.size)
		$Receiver.position = Vector3(follow.x,.021,follow.y)
	var clip: StringName = NoahFigure.noah_anim_for(walking,"walk",false,false)
	if player.current_animation != clip:
		player.play(clip,NoahFigure.ANIM_BLEND)
	player.speed_scale = SPEED/stride if walking and stride > .0 else 1.
	_update_view(delta)


func _focus(ground: Vector2) -> Vector2:
	var center: Vector2 = Vector2(shelter.position.x,shelter.position.z)
	return ground - (ground-center).limit_length(2.6)


func _update_view(delta: float) -> void:
	shelter.follow_actor(actor.global_position,delta)
	# К лампе относятся только вещи и фигура внутри. Земля, внешняя ткань
	# и герой за порогом остаются на первом слое.
	var layer: int = Shell.INTERIOR_LAYER if shelter.contains(actor.global_position) else 1
	_set_actor_layer(layer)


func _set_actor_layer(layer: int) -> void:
	for part: MeshInstance3D in figure_parts:
		if part.layers != layer:
			part.layers = layer
