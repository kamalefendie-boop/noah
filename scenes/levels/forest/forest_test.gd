extends "res://scenes/levels/tent_test.gd"
## Та же земля, свет, ходьба и приёмник теней, что в пробе лагеря.
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const Layer = preload("res://scenes/levels/forest/forest.gd")
@onready var trees: Layer = $Forest


func _build_shelters(_view: Vector3) -> void:
	shelter.hide()
	floor_view.camera.rotation_degrees = Atlas.VIEW
	var plane: PlaneMesh = $Receiver.mesh.duplicate() as PlaneMesh
	plane.size = Vector2(62.,62.)
	$Receiver.mesh = plane


func _start() -> void:
	inspect(Vector2(81.,70.),13.)


func _focus(ground: Vector2) -> Vector2:
	return ground


func _update_view(_delta: float) -> void:
	pass


func inspect(point: Vector2, zoom: float) -> void:
	actor.position = Vector3(point.x,0.,point.y)
	actor.rotation.y = .3
	floor_view.inspect_at(point,zoom)
	$Receiver.position = actor.position+Vector3.UP*.021


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var p := Vector2(actor.position.x,actor.position.z)
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			inspect(p,floor_view.camera.size-1.)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			inspect(p,floor_view.camera.size+1.)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_1: inspect(Vector2(96.,12.),13.)
			KEY_2: inspect(Vector2(42.,64.),13.)
			KEY_3: inspect(Vector2(81.,70.),13.)
