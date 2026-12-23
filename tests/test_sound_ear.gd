extends GutTest
## Звук с места (#534): уши у Ноя, повёрнуты как камера. Слева на экране — в левом ухе, справа — в правом;
## ближе или дальше по глубине экрана — посередине; громкость — от расстояния до Ноя.

const CAMERA_TURN: Vector3 = Vector3(-50.0, 45.0, 0.0)

var _cam: Camera3D


func before_each() -> void:
	TestKit.reset()
	Sfx.reload()
	Sfx.played.clear()
	for p: AudioStreamPlayer3D in Sfx._pool3d:
		p.stop()
		p.stream = null


func after_each() -> void:
	Sfx.ear.follow(false)
	WorldState.combat = {}


func _camera_basis() -> Basis:
	return Basis.from_euler(CAMERA_TURN * PI / 180.0)


## Направление по земле, куда смотрит сторона экрана (right — вправо по экрану, toward — к зрителю).
func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z).normalized()


func test_numbers_are_in_place() -> void:
	var space: Dictionary = Sfx.data["space"]
	assert_gt(float(space["far"]), float(space["near"]))
	assert_between(float(space["pan"]), 0.0, 1.0)
	assert_gt(float(space["height"]), 0.0)


func test_left_of_the_screen_is_the_left_ear() -> void:
	var basis: Basis = _camera_basis()
	var noah: Vector3 = Vector3(10.5, 0.0, 7.5)
	var ear: Transform3D = SoundEar.pose(noah, basis, 1.2)
	var right: Vector3 = _flat(basis.x)
	assert_lt(SoundEar.side(ear, noah - right * 3.0), -0.9, "слева на экране — левое ухо")
	assert_gt(SoundEar.side(ear, noah + right * 3.0), 0.9, "справа на экране — правое ухо")
	var toward: Vector3 = _flat(basis.z)
	assert_almost_eq(SoundEar.side(ear, noah + toward * 4.0), 0.0, 0.05, "ближе к зрителю — посередине")
	assert_almost_eq(SoundEar.side(ear, noah - toward * 4.0), 0.0, 0.05, "дальше от зрителя — посередине")
	assert_eq(SoundEar.side(ear, ear.origin), 0.0, "в самих ушах — посередине")


func test_side_follows_the_screen_not_where_noah_stands() -> void:
	var basis: Basis = _camera_basis()
	var right: Vector3 = _flat(basis.x)
	for noah: Vector3 in [Vector3(0.5, 0.0, 0.5), Vector3(30.5, 0.0, -12.5)]:
		assert_lt(SoundEar.side(SoundEar.pose(noah, basis, 1.2), noah - right * 2.0), -0.9)


func test_closer_to_noah_is_louder_far_is_silent() -> void:
	var noah: Vector3 = Vector3(0.5, 0.0, 0.5)
	assert_eq(SoundEar.gain(noah, noah + Vector3(1.0, 0.0, 0.0), 2.0, 18.0), 1.0)
	assert_gt(SoundEar.gain(noah, noah + Vector3(5.0, 0.0, 0.0), 2.0, 18.0),
			SoundEar.gain(noah, noah + Vector3(9.0, 0.0, 0.0), 2.0, 18.0))
	assert_eq(SoundEar.gain(noah, noah + Vector3(18.0, 0.0, 0.0), 2.0, 18.0), 0.0)
	assert_eq(SoundEar.gain(noah, noah + Vector3(0.0, 5.0, 0.0), 2.0, 18.0), 1.0, "высота не в счёт")


func test_ears_stand_at_noah_and_turn_like_the_camera() -> void:
	_cam = Camera3D.new()
	_cam.rotation_degrees = CAMERA_TURN
	add_child_autofree(_cam)
	_cam.make_current()
	Sfx.ear.follow(true)
	assert_true(Sfx.ear.on)
	assert_true(Sfx.ear.is_current())
	var noah: Vector3 = WorldView.cell_center(WorldState.noah_cell())
	assert_almost_eq(Sfx.ear.global_position, noah + Vector3.UP * SoundEar.number("height"), Vector3.ONE * 0.001)
	assert_almost_eq(Sfx.ear.global_basis.x, _cam.global_basis.x, Vector3.ONE * 0.001)
	Sfx.ear.follow(false)
	assert_false(Sfx.ear.on, "меню и показ смерти — уши отдают камере")
	assert_false(Sfx.ear.is_current())


func test_play_at_uses_a_placed_voice_and_fades_with_distance() -> void:
	_cam = Camera3D.new()
	_cam.rotation_degrees = CAMERA_TURN
	add_child_autofree(_cam)
	_cam.make_current()
	Sfx.ear.follow(true)
	var noah: Vector3 = WorldView.cell_center(WorldState.noah_cell())
	var far: float = SoundEar.number("far")
	assert_false(Sfx.play_at("blade_swing", noah + Vector3(far + 1.0, 0.0, 0.0)), "дальше far — тишина")
	assert_true(Sfx.play_at("blade_swing", noah + Vector3(3.0, 0.0, 0.0)))
	var voice: AudioStreamPlayer3D = null
	for p: AudioStreamPlayer3D in Sfx._pool3d:
		if p.stream != null:
			voice = p
	assert_not_null(voice, "звучит голос с местом")
	assert_almost_eq(voice.global_position.x, noah.x + 3.0, 0.001, "от своей клетки")
	assert_almost_eq(voice.panning_strength, SoundEar.panning(), 0.001)
	assert_gt(voice.attenuation_filter_cutoff_hz, 20000.0, "высокие частоты не срезаны")
	var base: float = float(Sfx.event_info("blade_swing").get("volume_db", 0.0))
	# У каждой записи своя поправка уровня (#551); какая выпала — зависит от того, что звучало раньше.
	assert_lt(voice.volume_db, base + Sfx._trim, "дальше near — тише")
	assert_has(Sfx.played, "blade_swing")


func test_without_ears_play_at_sounds_in_the_middle() -> void:
	Sfx.ear.follow(false)
	for p: AudioStreamPlayer3D in Sfx._pool3d:
		p.stream = null
	assert_true(Sfx.play_at("blade_swing", Vector3(500.0, 0.0, 500.0)), "меню, показ: как обычный звук")
	for p: AudioStreamPlayer3D in Sfx._pool3d:
		assert_null(p.stream, "голоса с местом не трогаются")


func test_fighter_place_comes_from_the_combat_grid() -> void:
	assert_null(Sfx.fighter_at("g1"), "боя нет")
	WorldState.combat = {"units": {"g1": {"x": 4, "y": 6}, "odd": {}}}
	assert_eq(Sfx.fighter_at("g1"), CombatGrid.center(Vector2i(4, 6)))
	assert_null(Sfx.fighter_at("odd"))
	assert_null(Sfx.fighter_at(""))


## Сколько звука дошло до левого и правого уха, дБ (настоящий микшер, своя шина: чужая музыка не мешает).
func _hear(cap: AudioEffectCapture, at: Vector3) -> Vector2:
	for p: AudioStreamPlayer3D in Sfx._pool3d:
		p.stop()
	await wait_seconds(0.2)
	Sfx._last_ms.clear()
	Sfx._next.clear()
	cap.clear_buffer()
	Sfx.play_at("life_coins", at)
	await wait_seconds(0.4)
	var sum: Vector2 = Vector2.ZERO
	var frames: PackedVector2Array = cap.get_buffer(cap.get_frames_available())
	for v: Vector2 in frames:
		sum += v * v
	var mean: Vector2 = sum / maxf(1.0, float(frames.size()))
	return Vector2(10.0 * log(mean.x + 1e-12) / log(10.0), 10.0 * log(mean.y + 1e-12) / log(10.0))


## Замер каналов (#543): слева от камеры — левый наушник, справа — правый, впереди — оба, далеко — тишина.
func test_channels_are_really_left_and_right() -> void:
	_cam = Camera3D.new()
	_cam.rotation_degrees = CAMERA_TURN
	add_child_autofree(_cam)
	_cam.make_current()
	Sfx.set_process(false)
	Sfx.ear.follow(true)
	var cap: AudioEffectCapture = AudioEffectCapture.new()
	cap.buffer_length = 2.0
	AudioServer.add_bus()
	var bus: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus, "SoundEarTest")
	AudioServer.add_bus_effect(bus, cap)
	Sfx.data = Sfx.data.duplicate(true)
	Sfx.data["events"]["life_coins"]["bus"] = "SoundEarTest"
	var noah: Vector3 = WorldView.cell_center(WorldState.noah_cell())
	var right: Vector3 = _flat(_cam.global_basis.x)
	var left_ear: Vector2 = await _hear(cap, noah - right * 3.0)
	var right_ear: Vector2 = await _hear(cap, noah + right * 3.0)
	var ahead: Vector2 = await _hear(cap, noah + _flat(_cam.global_basis.z) * 3.0)
	var away: Vector2 = await _hear(cap, noah + right * 40.0)
	for p: AudioStreamPlayer3D in Sfx._pool3d:
		p.stop()
		p.bus = "Master"
	AudioServer.remove_bus(bus)
	Sfx.reload()
	Sfx.set_process(true)
	assert_gt(left_ear.x, left_ear.y + 15.0, "слева — левое ухо: %s" % left_ear)
	assert_gt(right_ear.y, right_ear.x + 15.0, "справа — правое ухо: %s" % right_ear)
	assert_almost_eq(ahead.x, ahead.y, 1.0, "впереди — поровну: %s" % ahead)
	assert_gt(left_ear.x, -60.0, "звонкое не заглушено")
	assert_lt(maxf(away.x, away.y), -100.0, "далеко — тишина: %s" % away)
