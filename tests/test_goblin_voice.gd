extends GutTest
## Голос видимой фигуры в показе боя (#739).
const ID: String = "goblin_ravine"
const FOE: String = "g_cutter"
var original: Dictionary


func before_each() -> void:
	TestKit.reset()
	original = Combat.combats[ID]
	Combat.no_quiet = true
	Sfx.reload()
	Sfx.life.reload()
	Sfx.played.clear()
	Sfx._last_ms.clear()
	Sfx._goblin.stop()
	Sfx.mood.silence_left = 0.0


func after_each() -> void:
	Sfx.ear.follow(false)
	Sfx._goblin.stop()
	Sfx._shown_units = {}
	Sfx._death = false
	WorldState.combat = {}
	Combat.combats[ID] = original
	Combat.showing = false
	Combat.no_quiet = false
	Sfx.life.reload()


func _fight() -> WorldView:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	var info: Dictionary = original.duplicate(true)
	info.attacker = Combat.NOAH
	info.units = info.units.filter(func(u: Dictionary) -> bool: return u.id == FOE)
	info.units[0].cell = [5, 36]
	info.units[0].dir = 0
	Combat.combats[ID] = info
	Combat.start(ID)
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	var camera: Camera3D = Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees = Vector3(-50, 45, 0)
	camera.size = 7
	camera.make_current()
	view._update_units()
	Sfx.ear.follow(true)
	Sfx.played.clear()
	return view


func test_six_lossless_variants_per_event() -> void:
	var licensed: Array[String] = Sfx.licensed_files()
	for suffix: String in ["laugh", "attack", "hurt", "dead"]:
		var event: String = "cry_goblin_" + suffix
		var info: Dictionary = Sfx.event_info(event)
		var key: String = str(info.get("files", event))
		assert_eq(info.bus, "Voices")
		assert_eq((Sfx.files[key] as Array).size(), 6)
		for path: String in Sfx.files[key]:
			assert_has(licensed, path.get_file())
			var voice: AudioStreamWAV = Sfx.load_stream(path) as AudioStreamWAV
			assert_not_null(voice)
			assert_eq(voice.format, AudioStreamWAV.FORMAT_16_BITS)
			assert_eq(voice.mix_rate, 48000)
			assert_false(voice.stereo)
			assert_eq(voice.loop_mode, AudioStreamWAV.LOOP_DISABLED)
			assert_true(voice.data == AudioStreamWAV.load_from_file(path).data, path)


func test_swing_reactions_and_priority() -> void:
	var view: WorldView = _fight()
	var lane: WorldView.Motion = view.motion
	lane.attacker = WorldView.Motion.entry(view, FOE).node
	lane.event = {"who": FOE, "k": "hit"}
	lane.contact = 1.0
	lane.cue = 0.1
	view.advance_contact(lane, 0.05)
	assert_false(Sfx.played.has("cry_goblin_attack"))
	view.advance_contact(lane, 0.06)
	view.advance_contact(lane, 0.02)
	assert_eq(Sfx.played.count("blade_swing"), 1)
	assert_eq(Sfx.played.count("cry_goblin_attack"), 1)
	assert_false(Sfx.goblin_voice(FOE, "cry_goblin_laugh", true))
	view.said.emit("", FOE, "ранен")
	assert_eq(Sfx.played.count("cry_goblin_hurt"), 1)
	assert_eq(Sfx._goblin.pitch_scale, 1.0)
	Sfx._process(0.0)
	WorldState.combat = {}
	view.said.emit("", FOE, "убит")
	assert_eq(Sfx.played.count("cry_goblin_dead"), 1)
	assert_false(Sfx.goblin_voice(FOE, "cry_goblin_attack"))
	assert_true(Sfx._goblin.stream.resource_path.contains("voice_goblin_dead"))


func test_visible_idle_foe_and_hidden_or_dead_foe() -> void:
	var view: WorldView = _fight()
	Sfx.life._turn["foes"] = 2
	Sfx.life._left["foes"] = 0.0
	Sfx.life._foes(0.2)
	assert_has(Sfx.played, "cry_goblin_laugh")
	assert_false(Sfx.played.has("cry_goblin_threat"))
	Sfx._goblin.stop()
	assert_false(Sfx.goblin_voice(FOE, "cry_goblin_laugh", true))
	var enemy: Node3D = WorldView.Motion.entry(view, FOE).node
	enemy.hide()
	view.said.emit("", FOE, "ранен")
	assert_false(Sfx.played.has("cry_goblin_hurt"))
	enemy.show()
	WorldState.combat.units[FOE].out = "dead"
	Sfx.life._left["foes"] = 0.0
	Sfx.life._foes(1.0)
	assert_false(Sfx.played.has("cry_goblin_threat"))
	Sfx._death = true
	view.said.emit("", FOE, "убит")
	assert_false(Sfx.played.has("cry_goblin_dead"))


func test_immediate_hit_uses_one_voice_and_keeps_the_weapon() -> void:
	_fight()
	Combat.told.emit("", FOE, "ранен")
	assert_eq(Sfx.played.count("hit_flesh"), 1)
	assert_eq(Sfx.played.count("cry_goblin_hurt"), 1)
	Combat.told.emit("", FOE, "ранен")
	assert_eq(Sfx.played.count("cry_goblin_hurt"), 1)
	assert_false(Sfx.goblin_voice(Combat.NOAH, "cry_goblin_attack"))
