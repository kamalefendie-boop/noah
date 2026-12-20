extends "res://scenes/levels/tent_test.gd"
## Цифры 1–3 переключают слои, F1/F2 — луга. WASD и колесо — ходьба и масштаб.
const Meadow = preload("res://scenes/levels/grass/grass.gd")
@onready var grass: Meadow = $Grass


func _build_shelters(_view: Vector3) -> void:
	shelter.hide()


func _start() -> void:
	inspect(Vector2(24.,68.),13.)


func _focus(ground: Vector2) -> Vector2:
	return ground


func _update_view(_delta: float) -> void:
	pass


func inspect(point: Vector2,zoom: float) -> void:
	actor.position = Vector3(point.x,0.,point.y)
	actor.rotation.y = .3
	floor_view.camera.rotation_degrees = Vector3(-50.,45.,0.)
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
			KEY_1,KEY_2,KEY_3:
				grass.wind = event.physical_keycode!=KEY_1
				grass.press = event.physical_keycode==KEY_3
			KEY_F1: inspect(Vector2(24.,68.),13.)
			KEY_F2: inspect(Vector2(37.,86.),13.)
