extends GutTest
## Последний взгляд Ноя (#584): в начале падения глаза смотрят в лицо убийцы, потом взгляд отпускает;
## кого Ной не видел — на того не смотрит.

var _root: Node3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)


func _person(at: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	_root.add_child(n)
	n.global_position = at
	return n


func _eye(tilt: float = 0.0) -> Node3D:
	var e: Node3D = _person(Vector3(0.0, 1.3, 0.0))
	e.rotation.x = tilt
	return e


func _off(eye: Node3D, who: Node3D) -> float:
	return rad_to_deg((-eye.global_basis.z).angle_to(DeathGaze.face_of(who) - eye.global_position))


func test_eyes_hold_the_killer_then_let_go() -> void:
	var who: Node3D = _person(Vector3(0.6, 0.0, -2.0))
	var g: DeathGaze = DeathGaze.new()
	g.pick({"by": "sivy"}, {"sivy": {"node": who}}, {}, Vector3(0.0, 1.3, 0.0), Vector3.FORWARD)
	assert_true(g.active())
	var eye: Node3D = _eye(1.0)  # голова уже запрокинута в небо
	assert_gt(_off(eye, who), 40.0)
	g.aim(eye, 0.5, true)
	assert_lt(_off(eye, who), 1.0, "держит лицо")
	var gap: float = eye.global_position.distance_to(DeathGaze.face_of(who))
	assert_between(gap, DeathGaze.CLOSE - 0.05, Vector3(0.0, 1.3, 0.0).distance_to(DeathGaze.face_of(who)) - 0.2,
			"лицо надвинулось, но камера в него не входит")
	var late: Node3D = _eye(1.0)
	var was: Basis = late.global_basis
	g.aim(late, DeathGaze.LEAVE + 0.1)
	assert_true(late.global_basis.is_equal_approx(was), "дальше взгляд идёт за головой")


func test_blow_from_behind_and_unknown_killer_are_not_looked_at() -> void:
	var g: DeathGaze = DeathGaze.new()
	var back: Node3D = _person(Vector3(0.0, 0.0, 2.0))
	g.pick({"by": "sivy"}, {"sivy": {"node": back}}, {}, Vector3(0.0, 1.3, 0.0), Vector3.FORWARD)
	assert_false(g.active(), "за спиной")
	g.pick({"by": "unknown", "hit": []}, {"sivy": {"node": _person(Vector3(0.0, 0.0, -2.0))}}, {},
			Vector3(0.0, 1.3, 0.0), Vector3.FORWARD)
	assert_false(g.active(), "неизвестный")
	g.pick({}, {}, {}, Vector3.ZERO, Vector3.FORWARD)
	assert_false(g.active())


func test_nameless_fighter_is_found_by_the_side_of_the_blow() -> void:
	var g: DeathGaze = DeathGaze.new()
	var near: Node3D = _person(Vector3(0.0, 0.0, -1.5))
	var aside: Node3D = _person(Vector3(-1.0, 0.0, 0.0))
	g.pick({"by": "kind:goblin", "x": 10, "y": 10, "hit": [10, 9]}, {},
			{"g1": {"node": aside}, "g2": {"node": near}}, Vector3(0.0, 1.3, 0.0), Vector3.FORWARD)
	var eye: Node3D = _eye()
	g.aim(eye, 0.5, true)
	assert_lt(_off(eye, near), 1.0)


## Взгляд дрожит, но лица не теряет; в спокойном режиме стоит ровно; повтор показа — тот же.
func test_the_look_shivers_but_keeps_the_face() -> void:
	var who: Node3D = _person(Vector3(0.0, 0.0, -2.0))
	var g: DeathGaze = DeathGaze.new()
	g.pick({"by": "sivy"}, {"sivy": {"node": who}}, {}, Vector3(0.0, 1.3, 0.0), Vector3.FORWARD)
	var most: float = 0.0
	var turns: int = 0
	var was: float = 0.0
	for i: int in range(20, 63):  # пока взгляд держит лицо (KEEP)
		var t: float = float(i) * 0.01
		var eye: Node3D = _eye()
		g.aim(eye, t)
		most = maxf(most, _off(eye, who))
		var side: float = DeathGaze.tremor(t).y
		if side * was < 0.0:
			turns += 1
		was = side
		assert_eq(DeathGaze.tremor(t), DeathGaze.tremor(t))
	assert_between(most, 1.0, 6.0, "дрожит, но лицо в кадре")
	assert_gt(turns, 3, "дрожь, а не увод в сторону")
	var still: Node3D = _eye()
	g.aim(still, 0.5, true)
	assert_lt(_off(still, who), 0.5, "спокойный режим — без дрожи")
