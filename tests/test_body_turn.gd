extends GutTest
## Стоящий Ной поворачивается телом туда, куда смотрит (#367): тело и взгляд не расходятся. Только показ.

var _scene: Node3D
var _view: WorldView


func before_each() -> void:
	TestKit.reset()
	assert_true(LoopManager.save())
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)
	_view = _scene.get("_view")
	Clock.running = false
	WorldState.path.clear()


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false


func _dir_angle(i: int) -> float:
	var d: Vector2i = WorldState.DIRS[i]
	return atan2(float(d.y), float(d.x))


func test_standing_body_turns_to_the_look_smoothly() -> void:
	_view.face_angle(_dir_angle(0))
	WorldState.noah_dir = 2
	_view._update_noah(0.016)
	var after_one: float = _view.body_angle()
	assert_gt(after_one, 0.0, "начал поворачиваться")
	assert_lt(after_one, _dir_angle(2) - 0.1, "не рывком")
	for i: int in range(60):
		_view._update_noah(0.016)
	assert_almost_eq(_view.body_angle(), _dir_angle(2), 0.01, "довернулся туда, куда смотрит")
	var fp: String = WorldState.fingerprint()
	_view._update_noah(0.016)
	assert_eq(WorldState.fingerprint(), fp, "мир не трогает")


func test_aim_and_combat_keep_their_own_body() -> void:
	_view.face_angle(_dir_angle(0))
	WorldState.noah_dir = 4
	_view.facing_locked = true
	for i: int in range(30):
		_view._update_noah(0.016)
	assert_almost_eq(_view.body_angle(), _dir_angle(0), 0.001, "в прицеле тело ведёт прицел")
	_view.facing_locked = false
	WorldState.combat = {"units": {}}
	for i: int in range(30):
		_view._update_noah(0.016)
	assert_almost_eq(_view.body_angle(), _dir_angle(0), 0.001, "в бою тело по правилам боя")
	WorldState.combat = {}


func test_rebuilt_view_faces_the_look_at_once() -> void:
	WorldState.noah_dir = 6
	_view._update_noah()
	assert_almost_eq(_view.body_angle(), _dir_angle(6), 0.001)


func test_participant_faces_combat_heading_even_when_looking_elsewhere() -> void:
	_view.face_angle(_dir_angle(0))
	WorldState.noah_dir = 4
	WorldState.noah_heading = 2
	WorldState.combat = {"units": {}, "noah": true}
	_view._update_noah()
	assert_almost_eq(_view.body_angle(), _dir_angle(2), 0.001)
	WorldState.combat = {}
