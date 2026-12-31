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


func _fight(x: int = 5) -> WorldView:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	var info: Dictionary = original.duplicate(true)
	info.attacker = Combat.NOAH
	info.units = info.units.filter(func(u: Dictionary) -> bool: return u.id == FOE)
	info.units[0].cell = [x, 36]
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


func _throw(lethal: bool, hud: bool = true) -> WorldView:
	WorldState.items["knives"] = 4
	var view: WorldView = _fight(3)
	view.set_process(false)
	if hud:
		Combat.told.connect(view.defer_knife_line)
	var foe: Dictionary = WorldState.combat.units[FOE]
	foe.armor = "none"
	foe.wounds_max = 1 if lethal else 4
	foe.open = "pushed"
	World.submit("cthrow:g_cutter,body,hit")
	World.step()
	if hud:
		Combat.told.disconnect(view.defer_knife_line)
	assert_false(Sfx.played.has("cry_goblin_dead"), "расчёт убийства до полёта")
	assert_false(Sfx.played.has("cry_goblin_hurt"), "расчёт раны до полёта")
	assert_false(Sfx.played.has("kill") or Sfx.played.has("hit_flesh"))
	view.refresh()
	assert_true(view._knife_pending)
	var gear: NoahFigure.HandGear = view.figure._held_knife
	gear.player.seek(gear.impact_time - 0.02, true)
	gear._process_modification()
	view._process(0.016)
	assert_false(Sfx.played.has("knife_land"))
	return view


func _land(view: WorldView) -> void:
	var gear: NoahFigure.HandGear = view.figure._held_knife
	gear.player.seek(gear.impact_time + 0.01, true)
	gear._process_modification()
	view._process(0.016)


func test_lethal_throw_after_combat_plays_once_on_impact_then_on_ground() -> void:
	var view: WorldView = _throw(true)
	WorldState.combat = {}
	Sfx._process(0.0)
	assert_false(Sfx.played.has("body_fall"))
	_land(view)
	assert_eq(Sfx.played.count("knife_land"), 1)
	assert_eq(Sfx.played.count("kill"), 1)
	assert_eq(Sfx.played.count("cry_goblin_dead"), 1)
	assert_eq(view.motion.event.get("k"), "knife_fall")
	assert_false(Sfx.played.has("body_fall"))
	view._advance_play(view.motion.duration)
	view._advance_play(0.1)
	assert_eq(Sfx.played.count("body_fall"), 1)
	assert_eq(Sfx.played.count("cry_goblin_dead"), 1)


func test_wounding_throw_without_hud_still_waits_for_impact() -> void:
	var view: WorldView = _throw(false, false)
	_land(view)
	assert_eq(Sfx.played.count("hit_flesh"), 1)
	assert_eq(Sfx.played.count("cry_goblin_hurt"), 1)
	assert_false(Sfx.played.has("body_fall") or Sfx.played.has("kill"))


func test_throw_at_fading_foe_keeps_result_silent() -> void:
	var view: WorldView = _throw(true)
	view._units[FOE].sight_fade = null
	_land(view)
	assert_false(Sfx.played.has("knife_land") or Sfx.played.has("kill"))
	assert_false(Sfx.played.has("cry_goblin_dead"))
	view._units[FOE].erase("sight_fade")
	view._advance_play(view.motion.duration)
	assert_false(Sfx.played.has("body_fall"))


func test_paused_throw_has_no_timer_and_contact_comes_before_end_of_fall() -> void:
	var view: WorldView = _throw(true)
	view.figure.pause_throw(true)
	await get_tree().create_timer(float(Sfx.event_info("body_fall").delay) + 0.1).timeout
	assert_false(Sfx.played.has("body_fall") or Sfx.played.has("cry_goblin_dead"))
	view.figure.pause_throw(false)
	_land(view)
	var fig: PersonFigure = view._units[FOE].figure
	var rag := fig.fall.space.ragdoll
	for i: int in range(90):
		fig._anim.advance(1.0 / 60.0)
		rag._process_modification_with_delta(1.0 / 60.0)
		view._advance_play(1.0 / 60.0)
		if Sfx.played.has("body_fall"):
			break
	assert_eq(Sfx.played.count("body_fall"), 1)
	assert_eq(view.motion.event.get("k"), "knife_fall")
	assert_gt(rag.frame, 0)
	assert_almost_eq(minf(rag._point[0].y - rag._radius[0], rag._point[1].y - rag._radius[1]), rag._floor, 0.0001)
	view._advance_play(2.0)
	assert_eq(Sfx.played.count("body_fall"), 1)


func test_skip_at_impact_does_not_leave_a_fall_afterwards() -> void:
	var view: WorldView = _throw(true)
	World.skipping = true
	_land(view)
	World.skipping = false
	view._advance_play(2.0)
	for event: String in ["knife_land", "kill", "cry_goblin_dead", "body_fall"]:
		assert_false(Sfx.played.has(event), event)


func test_menu_during_fall_does_not_play_a_late_thud() -> void:
	var view: WorldView = _throw(true)
	_land(view)
	assert_has(Sfx.played, "cry_goblin_dead")
	var menu: StartMenu = StartMenu.new()
	add_child_autofree(menu)
	assert_eq(Sfx.music_state(), "menu")
	view._advance_play(2.0)
	menu.hide()
	assert_ne(Sfx.music_state(), "menu")
	view._advance_play(0.1)
	assert_false(Sfx.played.has("body_fall"))


func test_cut_after_release_shows_the_result_once_without_a_late_timer() -> void:
	var view: WorldView = _throw(true)
	view.figure._noah_anim.stop()
	view._process(0.016)
	view.refresh()
	assert_false(view.throwing())
	for event: String in ["knife_land", "kill", "cry_goblin_dead", "body_fall"]:
		assert_eq(Sfx.played.count(event), 1, event)


func test_ambush_keeps_queued_word_without_repeating_the_cry() -> void:
	WorldState.items["knives"] = 4
	var view: WorldView = _fight(3)
	var c: Dictionary = WorldState.combat
	c.units[FOE].wounds_max = 1
	c.units[FOE].open = "pushed"
	Combat._show_begin(c)
	CombatStrikes.throw(c, FOE, "body", "hit", "knife")
	Combat.showing = false
	var words: Array[String] = []
	view.said.connect(func(_t: String, _who: String, word: String) -> void: words.append(word))
	view.refresh()
	view._advance_play(0.0)
	assert_true(view.throwing())
	assert_false(Sfx.played.has("cry_goblin_dead"))
	_land(view)
	assert_eq(Sfx.played.count("cry_goblin_dead"), 1)
	Sfx._goblin.stop()
	view._advance_play(3.0)
	assert_eq(words.count("убит"), 1)
	assert_eq(Sfx.played.count("cry_goblin_dead"), 1)
	assert_eq(Sfx.played.count("body_fall"), 1)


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



func test_line_bank_is_lossless_and_licensed() -> void:
	var licensed: Array[String] = Sfx.licensed_files()
	var n: int = 0
	for event: String in Sfx.data.events:
		if not event.begins_with("goblin_"):
			continue
		n += 1
		assert_eq(Sfx.event_info(event).bus, "Voices")
		assert_eq(Sfx.files.get(event, []).size(), 1, event)
		var path: String = Sfx.files[event][0]
		assert_eq(licensed.count(path.get_file()), 1)
		var wav: AudioStreamWAV = Sfx.load_stream(path) as AudioStreamWAV
		assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS)
		assert_eq(wav.mix_rate, 48000)
		assert_false(wav.stereo)
		assert_eq(wav.loop_mode, AudioStreamWAV.LOOP_DISABLED)
		assert_true(wav.data == AudioStreamWAV.load_from_file(path).data, path)
	assert_eq(n, 30)


func test_first_line_is_positional_and_yields_to_the_swing() -> void:
	_fight()
	Sfx.life._left["foes"] = 0.0
	Sfx.life._foes(0.2)
	assert_eq(Sfx.played, ["goblin_meat"] as Array[String])
	assert_eq(Sfx._goblin.pitch_scale, 1.0)
	assert_gt(Sfx.mood.duck_left, 0.0)
	assert_eq(Sfx._speaking, FOE)
	assert_false(Sfx.goblin_voice(FOE, "cry_goblin_laugh", true))
	assert_true(Sfx.goblin_voice(FOE, "cry_goblin_attack"))
	assert_eq(Sfx._speaking, "")
	Sfx._goblin.stop()
	assert_false(Sfx.life.lines.idle(FOE, Sfx.life.data.goblin_lines))
	Sfx.life.lines.advance(9.1, Sfx.life.data.goblin_lines)
	assert_true(Sfx.life.lines.idle(FOE, Sfx.life.data.goblin_lines))
	assert_ne(Sfx.played.back(), "goblin_meat")


func test_miss_reply_waits_and_silences_the_group() -> void:
	var view: WorldView = _fight()
	var cfg: Dictionary = Sfx.life.data.goblin_lines
	view.said.emit("", FOE, "мимо")
	assert_true(Sfx.life.lines.advance(0.4, cfg))
	assert_false(Sfx.played.has("goblin_missed"))
	Sfx.life._foes(0.7)
	assert_eq(Sfx.played, ["goblin_missed"] as Array[String])
	Sfx._goblin.stop()
	Combat.told.emit("", Combat.NOAH, "увернулся")
	Sfx.life.lines.advance(12.0, cfg)
	assert_false(Sfx.played.has("goblin_flinch"))
	assert_false(Sfx.life.lines.idle(FOE, cfg))
	Sfx.life.lines.advance(2.1, cfg)
	Combat.told.emit("", Combat.NOAH, "увернулся")
	Sfx.life._foes(1.0)
	assert_has(Sfx.played, "goblin_flinch")


func test_no_hidden_dead_or_dodging_banter() -> void:
	var view: WorldView = _fight()
	var enemy: Node3D = WorldView.Motion.entry(view, FOE).node
	view.said.emit("", FOE, "мимо")
	enemy.hide()
	Sfx.life._foes(1.0)
	assert_false(Sfx.played.has("goblin_missed"))
	enemy.show()
	view.said.emit("", FOE, "броня")
	WorldState.combat.units[FOE].out = "dead"
	Sfx.life._foes(1.0)
	assert_false(Sfx.played.has("goblin_taunting"))
	WorldState.combat.units[FOE].out = ""
	var phase: String = WorldState.combat.phase
	assert_true(Sfx.life.lines.idle(FOE, Sfx.life.data.goblin_lines))
	WorldState.combat.phase = CombatDodge.PHASE
	Sfx._process(0.0)
	assert_false(Sfx._goblin.playing)
	assert_false(Sfx.goblin_voice(FOE, "goblin_stink", true))
	WorldState.combat.phase = phase


func test_context_depends_on_visible_allies_and_the_knife_pickup() -> void:
	_fight()
	var c: Dictionary = WorldState.combat
	var alone: Array[String] = GoblinLines.options(c, FOE)
	for line: String in ["rush", "behind", "flank", "ankles", "knife_lost", "shield"]:
		assert_false(alone.has(line), line)
	var u: Dictionary = c.units[FOE]
	u.plan = {"way": "flee"}
	assert_eq(GoblinLines.options(c, FOE), ["flee"] as Array[String])
	u.plan = {}
	u.down = 1
	assert_eq(GoblinLines.options(c, FOE), ["panic"] as Array[String])
	u.down = 0
	u.traits.clear()
	Combat.told.emit("", Combat.NOAH, "+1")
	assert_eq(Sfx.life.lines._reply, "")
	u.traits.append("thief")
	Combat.told.emit("", Combat.NOAH, "+1")
	Sfx.life._foes(1.0)
	assert_has(Sfx.played, "goblin_knife_lost")


func test_visible_pack_and_shield_ignore_fading_figures() -> void:
	var view: WorldView = _fight()
	var c: Dictionary = WorldState.combat
	# В бою размер клетки может отличаться от лагеря.
	var at: Vector2i = CombatGrid.noah(c)
	c.units[FOE].x = at.x - 2
	c.units[FOE].y = at.y
	c.units[FOE].dir = 0
	var pal: Dictionary = c.units[FOE].duplicate(true)
	pal.x = at.x - 1
	pal.y = at.y - 1
	c.units["pal"] = pal
	view._update_units()
	assert_true(GoblinLines.can_speak("pal"))
	var group: Array[String] = GoblinLines.options(c, FOE)
	assert_has(group, "rush")
	assert_false(group.has("ankles"))
	c.units[FOE].x = at.x - 1
	c.units[FOE].dir = 7
	assert_has(GoblinLines.options(c, FOE), "ankles")
	c.units[FOE].x = at.x - 2
	c.units[FOE].dir = 0
	assert_false(group.has("shield"))
	var node: Node3D = view._units.pal.node
	node.hide()
	assert_false(GoblinLines.options(c, FOE).has("rush"))
	node.show()
	view._units.pal["sight_fade"] = true
	assert_false(GoblinLines.options(c, FOE).has("rush"))
	view._units.pal.erase("sight_fade")
	pal.side = Combat.OURS
	pal.kind = "human"
	pal.figure = "knight"
	c.units["pal2"] = c.units[FOE].duplicate(true)
	c.units.pal2.x = at.x - 1
	c.units.pal2.y = at.y + 1
	view._update_units()
	assert_has(GoblinLines.options(c, FOE), "shield")
	node.hide()
	assert_false(GoblinLines.options(c, FOE).has("shield"))


func test_menu_forgets_pending_reply_and_weapon_wins_even_on_cooldown() -> void:
	var view: WorldView = _fight()
	view.said.emit("", FOE, "мимо")
	assert_eq(Sfx.life.lines._reply, "missed")
	Clock.menu_open = true
	Sfx.life.advance(0.2, false)
	Clock.menu_open = false
	assert_eq(Sfx.life.lines._reply, "")
	assert_true(Sfx.life.lines.idle(FOE, Sfx.life.data.goblin_lines))
	Sfx._last_ms["cry_goblin_attack"] = Time.get_ticks_msec()
	var enemy: Node3D = WorldView.Motion.entry(view, FOE).node
	Sfx.play_at("blade_swing", enemy.global_position)
	assert_has(Sfx.played, "blade_swing")
	assert_false(Sfx._goblin.playing)
	assert_false(Sfx.played.has("cry_goblin_attack"))
