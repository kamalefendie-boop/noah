extends GutTest
const Book = preload("res://scenes/afterlife/book.gd")
const Leaf = preload("res://scenes/afterlife/leaf.gd")
const Echoes = preload("res://scenes/afterlife/echoes.gd")

const LifeMemory = preload("res://scenes/life_memory.gd")


func before_each() -> void:
	TestKit.reset()
	Settings.calm_flashback = false
	Thoughts.clear()
	WorldState.noah_dir = 0


func after_each() -> void:
	Settings.calm_flashback = false
	Thoughts.clear()
	TestKit.reset()


func _death(cell: Vector2i) -> Dictionary:
	return {"arc": Head.arc, "cause": "debug", "x": cell.x, "y": cell.y,
			"dir": 0, "hit": [cell.x + 1, cell.y], "from": Head.current_point, "rec": -1}


func _memory() -> LifeMemory:
	var trace: DeathTrace = DeathTrace.new()
	add_child_autofree(trace)
	trace.build([] as Array[Texture2D])
	var memory: LifeMemory = LifeMemory.new()
	add_child_autofree(memory)
	memory.build(trace.marks, {})
	return memory


func test_only_previous_visible_deaths_in_this_arc() -> void:
	var cell: Vector2i = WorldState.noah_cell()
	var other: Dictionary = _death(cell + Vector2i.RIGHT)
	other["arc"] = "elsewhere"
	Head.deaths.append(other)
	Head.deaths.append(_death(cell))
	Head.deaths.append(_death(Vector2i(-1, -1)))
	Head.deaths.append(_death(cell + Vector2i.RIGHT * 5))
	Head.deaths.append(_death(cell + Vector2i.LEFT))
	var memory: LifeMemory = _memory()
	memory.advance(0.05, true)
	assert_true(memory.active.is_empty())
	assert_eq(Thoughts.queued(), 0)
	WorldState.noah_dir = 4
	memory.advance(0.05, true)
	assert_eq(memory.active.get("cell"), cell + Vector2i.LEFT)
	assert_eq(memory.active.get("pose"), "back")
	WorldState.noah_dir = 0
	memory.advance(0.05, true)
	assert_true(memory.active.is_empty())


func test_pause_combat_calm_and_one_recollection_per_site() -> void:
	var cell: Vector2i = WorldState.noah_cell() + Vector2i.RIGHT
	Head.deaths.append(_death(cell))
	Head.deaths.append(_death(cell))
	var memory: LifeMemory = _memory()
	memory.advance(0.05, false)
	assert_true(memory.active.is_empty())
	WorldState.combat = {"test": true}
	memory.advance(0.05, true)
	assert_true(memory.active.is_empty())
	WorldState.combat = {}
	Settings.calm_flashback = true
	memory.advance(0.05, true)
	assert_true(memory.active.is_empty())
	Settings.calm_flashback = false
	var fp: String = WorldState.fingerprint()
	memory.advance(0.05, true)
	assert_eq(memory.active.get("death"), 1)
	assert_true(Thoughts.has_kind("death_place"))
	assert_eq(fp, WorldState.fingerprint())
	memory.advance(5.0, true)
	assert_true(memory.active.is_empty())
	memory.advance(10.0, true)
	assert_true(memory.active.is_empty())


func test_step_on_cell_yields_to_existing_echo_and_never_displaces_warning() -> void:
	Head.deaths.append(_death(WorldState.noah_cell() + Vector2i.RIGHT))
	var memory: LifeMemory = _memory()
	Thoughts.push("last_warning", "Стой.")
	Thoughts.tick(0.0)
	memory.advance(0.1, true)
	assert_false(memory.active.is_empty())
	assert_false(Thoughts.has_kind("death_place"))
	WorldState.noah_x += 1
	memory.advance(0.1, true)
	assert_true(memory.active.is_empty())
	assert_eq(Thoughts.text(), "Стой.")


func test_only_witnessed_object_in_retained_record() -> void:
	var id: String = "spike_common_sleep@wine_barrel"
	Recorder.record(WorldState.step, "look:0")
	Recorder.record(WorldState.step, "action:" + id + "#50")
	Head.chains.append(["a:" + id, "e:test"])
	assert_eq(LifeMemory.remembered_objects(), {})
	TestKit.die()
	assert_eq(LifeMemory.remembered_objects(), {"wine_barrel": true})
	Head.chains.clear()
	assert_eq(LifeMemory.remembered_objects(), {})
	Head.chains.append(["a:" + id, "e:test"])
	Head.deaths[-1]["rec"] = -1
	assert_eq(LifeMemory.remembered_objects(), {})


func test_brief_glance_does_not_consume_memory_or_repeat_thought() -> void:
	Head.deaths.append(_death(WorldState.noah_cell() + Vector2i.RIGHT))
	var memory: LifeMemory = _memory()
	memory.advance(0.1, true)
	memory.advance(0.1, false)
	assert_true(memory.active.is_empty())
	Thoughts.clear()
	memory.advance(10.0, false)
	for i: int in 60:
		memory.advance(0.1, true)
	assert_false(memory.active.is_empty())
	assert_false(Thoughts.has_kind("death_place"))


func test_recognition_is_only_an_expression() -> void:
	var face: NoahFace = NoahFace.new()
	add_child_autofree(face)
	var day: DayTasks = DayTasks.new()
	face.show_state(day, 0.0, false)
	var normal: Texture2D = face.texture
	face.recognize()
	face.show_state(day, 0.0, false)
	assert_ne(face.texture, normal)
	face._recognition.custom_step(10.0)
	face.show_state(day, 0.0, false)
	assert_eq(face.texture, normal)


func test_first_death_page_roundtrip() -> void:
	var start := WorldState.step
	Knowledge.learn("dogs_bark_at_night")
	Head.rescued.append("yon:1")
	InkRecord.betray("yon")
	InkRecord.betray("yon")
	InkRecord.choice("dialog","start","answer","Я здесь.")
	TestKit.steps(16)
	assert_false(Head.ink.places.is_empty())
	TestKit.die()
	var d := Head.last_death()
	assert_eq(d.leaf.life,1)
	assert_eq(d.leaf.duration,int(d.step)-start)
	assert_eq(d.leaf.secrets,1)
	assert_eq(d.leaf.rescues,1)
	assert_eq(d.leaf.betrayals,1)
	assert_eq(Head.ink.versions["1"].get("dialog/start"),"Я здесь.")
	assert_true(Head.ink.answers.is_empty())
	var saved := Head.to_dict()
	Head.from_dict(Head.as_saved(saved))
	assert_eq(Head.last_death().leaf,d.leaf)
	assert_eq(Head.previous_ink,saved.previous_ink)
	assert_eq(Leaf.roman(14),"XIV")


func test_old_save_starts_blank() -> void:
	var d := Head.to_dict()
	d.erase("ink")
	d.erase("previous_ink")
	Head.from_dict(d)
	assert_eq(InkRecord.vision(WorldState.step),{})
	InkRecord.sample(WorldState.step)
	assert_true(Head.ink.has("start"))


func test_death_only_in_this_arc_and_nearby() -> void:
	TestKit.die()
	var d := Head.last_death()
	var pos := Vector2i(d.x,d.y)
	assert_false(InkRecord.near_death(pos).is_empty())
	assert_eq(InkRecord.near_death(pos+Vector2i(20,0)),{})
	d.arc = "_other"
	assert_eq(InkRecord.near_death(pos),{})


func test_deliberate_disclosure() -> void:
	Knowledge.learn("goblin_tracks_ford")
	assert_true(InkRecord.offers("yon",[]).is_empty())
	TestKit.die()
	TestKit.wait_unfrozen()
	Head.faces["sivy"] = {}
	var near := WorldState.person_cell("yon") + Vector2i.RIGHT
	WorldState.noah_x = near.x
	WorldState.noah_y = near.y
	World.submit("talk:yon")
	World.step()
	var offers := InkRecord.offers("yon",[])
	assert_false(offers.is_empty())
	if offers.is_empty():
		return
	World.submit("say:"+str(offers[0].id))
	World.step()
	assert_eq(WorldState.dialogue.get("node",""),Dialogues.HOW)
	World.submit("say:how.lie.sivy")
	World.step()
	assert_false(Dialogues.is_open())
	assert_false(WorldState.lies.is_empty())
	assert_true(InkRecord.offers("yon",[]).is_empty())


func test_no_drawing_from_an_unseen_future() -> void:
	var step := WorldState.step
	Head.previous_ink = {"seen":{str(step):{"yon":"1,1"},str(step+24):{"yon":"2,1"}}}
	assert_eq(InkRecord.vision(step+1),{})
	var view := Book.new()
	add_child_autofree(view)
	view.refresh()
	assert_gt(view.box.get_child_count(),1)
	var effects := Echoes.new()
	add_child_autofree(effects)
	effects.restart("new_game")
	assert_true(effects.pending.is_empty())

func test_shared_tent_and_return() -> void:
	var camp := preload("res://scenes/afterlife/camp.gd")
	var start := WorldState.step
	WorldState.dead_at["yon"] = {"step":start}
	WorldState.npcs.yon.out = "dead"
	assert_eq(camp.state(["yon","sivy"],start+3*Clock.STEPS_PER_DAY),camp.HOME)
	assert_eq(camp.state(["yon"],start),camp.DARK)
	assert_eq(camp.state(["yon"],start+Clock.STEPS_PER_DAY),camp.SORTED)
	assert_eq(camp.state(["yon"],start+2*Clock.STEPS_PER_DAY),camp.PACKED)
	WorldState.dead_at = {}
	assert_eq(camp.state(["yon"],start),camp.HOME)


func test_vision_only_if_the_path_still_matches() -> void:
	var start := WorldState.step - posmod(WorldState.step,Clock.STEPS_PER_MINUTE)
	var at := WorldState.person_cell("yon")
	var near := at+Vector2i.RIGHT
	WorldState.noah_x = near.x
	WorldState.noah_y = near.y
	WorldState.noah_dir = WorldState.DIRS.find(Vector2i.LEFT)
	var next := at+Vector2i.UP
	var later := start+int(InkRecord.cfg.future_minutes)*Clock.STEPS_PER_MINUTE
	Head.previous_ink = {"seen":{str(start):{"yon":InkRecord.mark(at)},str(later):{"yon":InkRecord.mark(next)}}}
	assert_true(Perception.can_see("noah","yon"))
	assert_true(Perception.noah_sees_cell(next))
	assert_eq(InkRecord.vision(start+1),{"who":"yon","cell":next})
	Head.previous_ink.seen[str(start)].yon = InkRecord.mark(next+Vector2i.LEFT)
	assert_eq(InkRecord.vision(start+1),{})


func test_answers_follow_memory_rollback() -> void:
	var initial := Head.snapshot_for_wake()
	InkRecord.choice("dialog","start","one","Первая встреча")
	TestKit.die()
	assert_false(Head.ink.versions.is_empty())
	assert_false(Head.last_death().leaf.has("answers"))
	Head.restore_memory(initial)
	assert_true(Head.ink.versions.is_empty())
	assert_false(Head.last_death().leaf.is_empty())


func test_sources_do_not_leak_hidden_deaths() -> void:
	Head.faces["sivy"] = {}
	var names := InkRecord.sources("yon")
	assert_has(names,"sivy")
	WorldState.npcs.sivy.out = "dead"
	assert_eq(InkRecord.sources("yon"),names)


func test_oldest_seen_after_json_sort() -> void:
	var page := InkRecord.read_page({"seen":{"10000":{},"9992":{}}})
	assert_eq(page.seen.keys(),["9992","10000"])
	assert_false(page.has("start"))


func test_previous_sounds_expire_and_ignore_interface() -> void:
	var effects := Echoes.new()
	add_child_autofree(effects)
	var audio := load("res://assets/sound/effects/body_fall_01.ogg") as AudioStream
	Sfx.effect_heard.emit("ui_open",audio)
	assert_true(effects.recent.is_empty())
	Sfx.effect_heard.emit("body_fall",audio)
	assert_eq(effects.recent.size(),1)
	TestKit.die()
	assert_eq(Head.last_death().leaf.get("sounds",[]),["body_fall_01.ogg"])
	assert_true(effects.recent.is_empty())


func test_disclosure_choice_remains_stable() -> void:
	Knowledge.learn("goblin_tracks_ford")
	Knowledge.learn("dogs_bark_at_night")
	TestKit.die()
	var choices := InkRecord.offers("yon",[])
	assert_true(choices.any(func(opt: Dictionary) -> bool: return opt.id == "remember.goblin_tracks_ford"))
	Head.corrupted["goblin_tracks_ford"] = true
	assert_false(InkRecord.offers("yon",[]).any(func(opt: Dictionary) -> bool: return opt.id == "remember.goblin_tracks_ford"))


func test_card_counts_only_accepted_slander() -> void:
	InkRecord.choice("talk","first",Gossip.LIE + "sivy.assault","")
	assert_eq(Head.ink.betrayed,[])
	Relations.shift("yon","noah","trust",3)
	Gossip.answer("yon",Gossip.LIE+"sivy.assault")
	assert_eq(Head.ink.betrayed,["sivy"])


func test_old_save_immediate_death() -> void:
	var original := WorldState.step
	TestKit.steps(16)
	var legacy := LoopManager.save_data()
	legacy.head.erase("ink")
	legacy.head.erase("previous_ink")
	assert_true(LoopManager.load_save_data(Head.as_saved(legacy)))
	TestKit.die()
	var death := Head.last_death()
	assert_eq(death.leaf.duration, int(death.step)-original)


func test_eye_layer_switch_keeps_original_visibility() -> void:
	var part := MeshInstance3D.new()
	add_child_autofree(part)
	var states: Array = []
	part.visibility_changed.connect(func() -> void: states.append([part.visible, part.layers]))
	var dark := 1 << (WorldView.DARK_LAYER - 1)
	for shown: bool in [true, false]:
		part.visible = shown
		states.clear()
		part.layers = 1
		LastSight.switch_layer(part, 1 << (WorldView.DARK_LAYER - 1))
		assert_eq(part.visible, shown)
		assert_eq(part.layers, 1 << (WorldView.DARK_LAYER - 1))
		LastSight.switch_layer(part, 1)
		assert_eq(part.visible, shown)
		assert_eq(part.layers, 1)
		assert_eq_deep(states, [[false, 1], [true, dark], [false, dark], [true, 1]] if shown else [])


func test_paper_contains_no_letters_and_keeps_print_outside() -> void:
	var view := Book.new()
	add_child_autofree(view)
	view.refresh()
	assert_false(view.tools.visible)
	TestKit.die()
	var d := Head.last_death().duplicate(true)
	d.leaf.life = 7
	Head.deaths.append(d)
	Head.ink.versions = {"1":{"dialog/hello":"Я здесь."}}
	Head.ink.answers = {"dialog/hello":"Я ушёл."}
	var before := Head.to_dict()
	view.refresh()
	assert_true(view.tools.visible)
	assert_eq(view.entries.size(),2)
	assert_false(view.paper.is_ancestor_of(view.caption))
	assert_false(view.paper.is_ancestor_of(view.export_button))
	for type: String in ["Label","RichTextLabel","Button","OptionButton","LineEdit"]:
		assert_true(view.paper.find_children("*",type,true,false).is_empty(),type)
	var first: Control = view.history.get_child(0).get_child(0)
	first.mouse_entered.emit()
	assert_true("Жизнь 7" in view.caption.text)
	first.mouse_exited.emit()
	view._turn(1)
	assert_eq(view.current,1)
	assert_true(view.older.disabled)
	view._turn(-1)
	assert_eq(view.current,0)
	assert_true(view.newer.disabled)
	assert_eq_deep(Head.to_dict(),before)


func test_long_recollection_can_be_read_off_the_paper() -> void:
	var view := Book.new()
	add_child_autofree(view)
	view.size = Vector2(690,420)
	view.refresh()
	var face: Control = view.history.get_child(0).get_child(0)
	var words := "Помню, как мы сидели у костра. ".repeat(25)
	face.set("thought",words)
	face.mouse_entered.emit()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	face.gui_input.emit(click)
	face.mouse_exited.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(face.has_focus())
	assert_eq(view.caption.text,words)
	var key := InputEventKey.new()
	key.keycode = KEY_PAGEDOWN
	key.pressed = true
	face.gui_input.emit(key)
	assert_gt(view.caption.get_v_scroll_bar().value,0.)


func test_rumour_does_not_supply_a_face() -> void:
	Head.faces["yon"] = {"drinks":Faces.HEARD}
	Head.routine_seen.erase("yon")
	Head.ink.erase("portraits")
	assert_eq(Book._witness("yon","yon"),"")
	Head.ink.portraits = {"yon":"yon"}
	InkRecord.begin()
	assert_eq(Book._witness("yon","yon"),"yon")
	Head.ink.portraits = {"yon":"sivy"}
	assert_eq(Book._witness("yon","yon"),"")
	var labels: Dictionary = ArcData.traits_catalog().get("facets",{})
	assert_eq(Book._facet_icon(str(labels.get("weakness","weakness"))),"cup")


func test_patrol_sketch_uses_only_the_observed_patroller() -> void:
	Head.faces["patrol"] = {}
	Head.ink.erase("portraits")
	assert_eq(Book._witness("patrol","patrol_1"),"")
	Head.ink.portraits = {"patrol":"patrol_2"}
	assert_eq(Book._witness("patrol","patrol_1"),"patrol_2")
	InkRecord.begin()
	assert_eq(Book._witness("patrol","patrol_1"),"patrol_2")


func test_people_and_sketch_show_the_same_observed_patroller() -> void:
	Head.playthrough_seed = 4242
	Head.faces["patrol"] = {}
	Head.faces["yon"] = {"drinks": Faces.SEEN}
	var page := PeoplePage.new(ThemeDB.fallback_font)
	add_child_autofree(page)
	for seen: String in ["patrol_2", "patrol_1", "", "yon"]:
		Head.ink.portraits = {"patrol": seen} if seen != "" else {}
		page.refresh()
		var card := page.find_child("card_patrol", true, false)
		var face := card.get_child(0).get_child(0) as TextureRect
		if seen in ["patrol_2", "patrol_1"]:
			assert_not_null(face)
			if face != null:
				assert_eq(face.texture, Portraits.texture(seen, "calm"))
		else:
			assert_null(face, "Без наблюдения или с чужим кодом лицо не подставляем")
	var yon := page.find_child("card_yon", true, false)
	assert_eq((yon.get_child(0).get_child(0) as TextureRect).texture, Portraits.texture("yon", "calm"))


func test_only_known_clear_guesses_are_drawn() -> void:
	var view := Book.new()
	add_child_autofree(view)
	var id := "dogs_bark_at_night"
	Head.guess_marks[id] = "refuted"
	view.refresh()
	assert_eq(view.box.get_child(2).get_child_count(),0)
	Knowledge.learn(id)
	view.refresh()
	var picture: Control = view.box.get_child(2).get_child(0)
	assert_true(picture.get("crossed"))
	assert_true(ArcData.fact_text(id) in str(picture.get("thought")))
	Head.corrupted[id] = true
	view.refresh()
	assert_eq(view.box.get_child(2).get_child_count(),0)


func test_map_markers_use_known_places_only() -> void:
	const Chart = preload("res://scenes/afterlife/chart.gd")
	assert_eq(Chart.symbol("возле мельницы"),"mill")
	assert_eq(Chart.symbol("у костра"),"fire")
	assert_eq(Chart.symbol("в палатке"),"tent")
	assert_eq(Chart.symbol("Кости лежат у реки."),"river")
	assert_eq(Chart.symbol("У него секрет.","eye"),"eye")
	assert_eq(Chart.symbol("Принесли вино."),"cup")
	var page := Chart.new()
	add_child_autofree(page)
	assert_eq(page.dots.back(),Vector2(WorldState.noah_cell()))
	assert_true(page.deaths.is_empty())
	for name_in_map: String in page.landmarks:
		assert_true(page.landmarks[name_in_map].spot in page.dots)


func test_different_sites_at_same_minute() -> void:
	TestKit.die()
	var d := Head.last_death()
	var site := Vector2i(d.x,d.y)
	var another := d.duplicate(true)
	another.x += 1
	Head.deaths.append(another)
	assert_eq(InkRecord.near_death(site,{site+Vector2i.RIGHT:true}),d)
	assert_ne(InkRecord.thought(d),"")


func test_only_visited_cells_accept_pins_and_wake_restores_paper() -> void:
	var initial := Head.snapshot_for_wake()
	var key := InkRecord.mark(WorldState.noah_cell())
	WorldState.items.hands = "bread"
	InkRecord.sample(WorldState.step)
	assert_true(InkRecord.sketches().ground.has(key))
	assert_true(InkRecord.sketches().has("bread"))
	assert_false(InkRecord.annotate("pins","-1,-1","danger"))
	assert_false(InkRecord.annotate("pins",key,"made_up"))
	assert_true(InkRecord.annotate("pins",key,"shelter"))
	TestKit.die()
	Head.from_dict(Head.as_saved(Head.to_dict()))
	assert_eq(InkRecord.sketches().pins[key],"shelter")
	assert_eq(InkRecord.sketches().bread,1)
	Head.restore_memory(initial)
	assert_false(InkRecord.sketches().has("pins"))
	assert_false(InkRecord.sketches().has("bread"))


func test_only_consecutive_direct_observations_make_a_track() -> void:
	Head.faces["yon"] = {}
	Head.ink.seen = {}
	var atlas := Book.Atlas.new()
	add_child_autofree(atlas)
	var minute := Clock.STEPS_PER_MINUTE
	var seen := {"0":{"yon":"6,7"},str(minute*2):{"yon":"6,8"}}
	atlas._trace(seen)
	assert_false(atlas.people.has("yon"))
	atlas._trace({str(minute):{"yon":"6,8"},"0":{"yon":"6,7"}})
	assert_eq(atlas.people.yon.size(),1)
	assert_false(atlas.people.has("sivy"))


func test_all_sketch_sections_leave_words_off_paper() -> void:
	var view := Book.new()
	add_child_autofree(view)
	view.refresh()
	var before := Head.to_dict()
	for i: int in [1,2,3,4,0]:
		view.open_page(i)
		for type: String in ["Label","RichTextLabel","Button","OptionButton","LineEdit"]:
			assert_true(view.paper.find_children("*",type,true,false).is_empty(),type)
		assert_true(view.tabs.get_child(i).button_pressed)
	assert_eq_deep(Head.to_dict(),before)


func test_sketch_connections_are_reversible_and_do_not_reveal_facts() -> void:
	Knowledge.learn("dogs_bark_at_night")
	Head.guess_marks["dogs_bark_at_night"] = "refuted"
	Head.ink.sketch = {"bread":1}
	var view := Book.new()
	add_child_autofree(view)
	view.open_page(2)
	var board: Book.Board = view.box.get_child(0)
	var key := "fact/dogs_bark_at_night"
	assert_true(board.nodes[key].crossed)
	var facts := Head.facts.duplicate()
	board.choose(key)
	board.choose("item/bread")
	board.choose(key)
	board.choose(key)
	assert_true(board.nodes[key].circled)
	assert_eq(InkRecord.sketches().ties.size(),1)
	Head.from_dict(Head.as_saved(Head.to_dict()))
	view.open_page(2)
	board = view.box.get_child(0)
	assert_true(board.nodes[key].circled)
	board.choose("item/bread")
	board.choose(key)
	assert_true(InkRecord.sketches().ties.is_empty())
	board.choose(key)
	board.choose(key)
	assert_false(board.nodes[key].circled)
	assert_eq(Head.facts,facts)
	Head.corrupted["dogs_bark_at_night"] = true
	view.open_page(2)
	assert_false(view.box.get_child(0).nodes.has(key))


func test_moments_never_name_an_unknown_executioner() -> void:
	var at_wake := Head.snapshot_for_wake()
	Head.note_death_seen("yon",7,"sivy")
	Head.rescued.append("yon:7")
	InkRecord.episode("yon","saved")
	var view := Book.new()
	add_child_autofree(view)
	var items := view._episodes()
	assert_eq(items.size(),2)
	assert_eq(items.back().kind,"heart")
	for item: Dictionary in items:
		assert_false(ArcData.npc_name("sivy") in str(item.words))
		assert_false("sivy" in str(item))
	Head.restore_memory(at_wake)
	assert_true(view._episodes().is_empty())
	assert_false(Head.rescued.is_empty())


func test_charcoal_follows_stress_practice_and_breakdown() -> void:
	Head.stress = 0
	var early := Book.Sign.new("hand","")
	add_child_autofree(early)
	Head.life += int(InkRecord.cfg.sketch.steady_after)
	Head.stress = Growth.limit
	Head.deaths.append({"cause":Head.BREAKDOWN})
	var late := Book.Sign.new("hand","")
	add_child_autofree(late)
	assert_gt(late.practice,early.practice)
	assert_gt(late.strain,early.strain)
	assert_true(late.erased)
	var view := Book.new()
	add_child_autofree(view)
	view.open_page(3)
	assert_eq(view.box.get_child(1).get_child(0).kind,"eye")


func test_annotations_cannot_consume_combat_undo_or_modify_replay() -> void:
	var before := Head.ink.duplicate(true)
	WorldState.combat = {"side":"noah"}
	assert_false(InkRecord.annotate("rings","who/yon","yes"))
	WorldState.combat = {}
	Replay.active = true
	assert_false(InkRecord.annotate("ties","pair","yes"))
	Replay.active = false
	assert_eq_deep(Head.ink,before)


func test_stations_ford_and_hit_on_shifted_picture() -> void:
	var atlas := Book.Atlas.new()
	add_child_autofree(atlas)
	atlas.known = {"62,88":true,"83,110":true,"83,106":true,"83,103":true}
	atlas._camp()
	var signs := {}
	for entry: Dictionary in atlas.points:
		signs[entry.icon.thought] = entry.cell
	assert_eq(signs.get("Брод"),Vector2(83,106))
	assert_eq(signs.get("Оружейная стойка"),Vector2(62,88))
	var last: Dictionary = atlas.points.back()
	last.icon.position = Vector2(161,164)
	last.icon.size = Vector2(45,45)
	atlas.mode = "danger"
	assert_eq(atlas._nearest(Vector2(178,183)),InkRecord.mark(Vector2i(last.cell)))


func test_old_death_site_accepts_pin_without_recorded_walk() -> void:
	Head.ink.erase("sketch")
	Head.deaths.append(_death(Vector2i(2,3)))
	assert_true(InkRecord.annotate("pins","2,3","return"))
	assert_true(InkRecord.annotate("pins","2,3",""))
	assert_true(InkRecord.sketches().pins.is_empty())


func test_map_keyboard_only_marks_known_cells() -> void:
	var map := Book.Atlas.new()
	add_child_autofree(map)
	map.mode = "shelter"
	var accept := InputEventKey.new()
	accept.keycode = KEY_ENTER
	accept.pressed = true
	map._gui_input(accept)
	var pin := InkRecord.mark(WorldState.noah_cell())
	assert_eq(InkRecord.sketches().get("pins",{}).get(pin,""),"shelter")
	map.cursor = Vector2i(-1,-1)
	map._gui_input(accept)
	assert_false(InkRecord.sketches().get("pins",{}).has("-1,-1"))


func test_survey_never_sees_behind_noah_and_ignores_simulation() -> void:
	var painted := Grid.painted_camp
	Grid.painted_camp = true
	var pos := WorldState.noah_cell()
	var original := Head.ink.duplicate(true)
	RunState.simulating = true
	InkRecord.sample(WorldState.step)
	RunState.simulating = false
	assert_eq_deep(Head.ink,original)
	InkRecord.sample(WorldState.step)
	Grid.painted_camp = painted
	var ground: Dictionary = InkRecord.sketches().ground
	assert_true(ground.has(InkRecord.mark(pos)))
	assert_false(ground.has(InkRecord.mark(pos-WorldState.DIRS[WorldState.noah_dir])))
	for key: String in ground:
		var cell := InkRecord.cell(key)
		assert_true(Perception.noah_sees_cell(cell))
		assert_lte(Grid.metres(pos,cell),Perception.noah_view_range(cell))


func test_food_sketch_happens_at_pickup_not_on_a_timer() -> void:
	var step := WorldState.step
	WorldState.items.pockets = []
	watch_signals(Head)
	WorldState.give_item("bread")
	WorldState.take_item("bread")
	assert_eq(WorldState.step,step)
	assert_eq(InkRecord.sketches().bread,Head.life)
	WorldState.give_item("bread")
	assert_signal_emit_count(Head,"sketch_added",1)
	for i: int in range(1,WorldState.MAX_POCKETS):
		WorldState.give_item("bread")
	WorldState.give_item("supper_bowl")
	assert_false(InkRecord.sketches().has("supper_bowl"))
	WorldState.take_item("bread")
	WorldState.give_item("supper_bowl")
	assert_eq(InkRecord.sketches().supper_bowl,Head.life)
	assert_signal_emit_count(Head,"sketch_added",2)


func _voices() -> Array:
	WorldState.step = Clock.time_to_step(2,12,0)
	WorldState.noah_x = 20
	WorldState.noah_y = 30
	WorldState.noah_dir = 0
	var lines := []
	for who: String in ["yon","sivy"]:
		var n: Dictionary = WorldState.npcs[who]
		n.x = 21+lines.size()
		n.y = 30
		n.out = ""
		n.states.awake = 1
		Head.faces[who] = {}
		lines.append({"id":"test_voice_"+who,"who":who,"text":"Слышишь?","fact":""})
	return lines


func test_only_one_visible_conversation_links_people() -> void:
	var lines := _voices()
	var wake := Head.snapshot_for_wake()
	Perception.overhear([lines[0]])
	Perception.overhear([lines[1]])
	assert_false(InkRecord.sketches().has("talks"))
	WorldState.noah_dir = 4
	Perception.overhear(lines)
	assert_false(InkRecord.sketches().has("talks"))
	WorldState.noah_dir = 0
	Perception.overhear([lines[0],{"who":"noah","id":"my_line","text":"Да.","fact":""},lines[1]])
	assert_false(InkRecord.sketches().has("talks"))
	Perception.overhear(lines)
	lines.reverse()
	Perception.overhear(lines)
	assert_eq(InkRecord.sketches().get("talks",{}).size(),1)
	var view := Book.new()
	add_child_autofree(view)
	view.open_page(2)
	var board: Book.Board = view.box.get_child(0)
	assert_eq(board.voices.size(),1)
	board.choose("who/sivy")
	board.choose("who/yon")
	board.choose("who/yon")
	board.choose("who/sivy")
	assert_eq(board.voices.size(),1)
	assert_eq(InkRecord.sketches().get("talks",{}).size(),1)
	Head.restore_memory(wake)
	assert_false(InkRecord.sketches().has("talks"))


func test_fates_are_distinct_across_lives_and_survive_save() -> void:
	Head.faces["yon"] = {}
	Head.note_death_seen("yon",WorldState.step,"sivy")
	TestKit.die()
	InkRecord.episode("yon","saved")
	InkRecord.episode("yon","saved")
	LoopManager.die("beaten_yon",WorldState.person_cell("yon"),"yon")
	LoopManager.resolve_death()
	Head.from_dict(Head.as_saved(Head.to_dict()))
	var lives: Dictionary = InkRecord.sketches().lives.yon
	assert_eq(lives["1"],["lost"])
	assert_eq(lives["2"],["saved","killer"])
	var view := Book.new()
	add_child_autofree(view)
	view.subject_filter = "yon"
	var before := Head.to_dict()
	view.open_page(4)
	var sequence := view.box.find_child("Lives",true,false)
	assert_not_null(sequence)
	assert_eq(sequence.get_child_count(),2)
	assert_eq(sequence.get_child(1).get_child_count(),3)
	assert_true(view.actions.visible)
	assert_eq_deep(Head.to_dict(),before)


func test_unclear_death_cannot_change_portrait_or_suggest_a_killer() -> void:
	Head.faces["yon"] = {}
	LoopManager.die("ravine_unknown",WorldState.person_cell("yon"),"yon")
	LoopManager.resolve_death()
	assert_false(InkRecord.sketches().get("lives",{}).has("yon"))


func test_fates_follow_deeds_and_do_not_record_simulation() -> void:
	Head.faces["yon"] = {}
	Head.faces["sivy"] = {}
	var old := Head.snapshot_for_wake()
	RunState.simulating = true
	WorldState.give_item("bread")
	InkRecord.episode("yon","warm")
	InkRecord.conversation("sivy","yon")
	RunState.simulating = false
	assert_false(InkRecord.sketches().has("bread"))
	assert_false(InkRecord.sketches().has("lives"))
	assert_false(InkRecord.sketches().has("talks"))
	Growth.closeness("yon")
	InkRecord.betray("sivy")
	WorldState.npcs.sivy.x = WorldState.noah_x
	WorldState.npcs.sivy.y = WorldState.noah_y
	Growth.on_kill("sivy")
	assert_eq(InkRecord.sketches().lives.yon["1"],["warm"])
	assert_eq(InkRecord.sketches().lives.sivy["1"],["betrayed","killed"])
	Head.restore_memory(old)
	assert_false(InkRecord.sketches().has("lives"))


func test_same_loss_and_rescue_in_different_lives_reward_only_once() -> void:
	var who := "yon"
	var step := WorldState.step
	for life: int in [1,2]:
		Head.life = life
		WorldState.npcs[who].x = WorldState.noah_x
		WorldState.npcs[who].y = WorldState.noah_y
		WorldState.npcs[who].out = "dead"
		Rescues.after_step()
		assert_true(InkRecord.in_this_life(who,"lost"))
	assert_eq(Head.deaths_seen.size(),1)
	WorldState.npcs[who].out = ""
	WorldState.dead_at.clear()
	WorldState.step = step+Rescues.margin_steps()
	Rescues.note_acted(who)
	for life: int in [3,4]:
		Head.life = life
		Head.stress = 6
		Rescues._check()
		assert_true(InkRecord.in_this_life(who,"saved"))
		assert_eq(Head.rescued.size(),1)
	assert_eq(Head.stress,6)


func test_unobserved_kill_does_not_warn_or_disclose_fate() -> void:
	Head.faces["sivy"] = {}
	WorldState.npcs.sivy.x = 0
	WorldState.npcs.sivy.y = 0
	WorldState.npcs.sivy.out = "dead"
	var cruelty := Head.cruelty
	watch_signals(Head)
	Growth.on_kill("sivy")
	assert_eq(Head.cruelty,cruelty+1)
	assert_false(InkRecord.in_this_life("sivy","killed"))
	assert_signal_not_emitted(Head,"sketch_added")
	assert_false(InkRecord.clear_cause(Combat.fallback_cause()))


func test_new_conversation_before_first_card_shows_only_after_both_known() -> void:
	var lines := _voices()
	Head.faces.erase("yon")
	Head.faces.erase("sivy")
	Perception.overhear(lines)
	assert_eq(InkRecord.sketches().get("talks",{}).size(),1)
	var view := Book.new()
	add_child_autofree(view)
	view.open_page(2)
	assert_true(view.box.get_child(0).voices.is_empty())
	Head.faces["yon"] = {}
	Head.faces["sivy"] = {}
	view.open_page(2)
	assert_eq(view.box.get_child(0).voices.size(),1)


func test_save_before_dated_moments_allows_new_rescue_but_no_fabricated_life() -> void:
	var at := WorldState.step-Rescues.margin_steps()
	Head.note_death_seen("yon",at,"")
	Head.ink.sketch = {"people":{"yon":{"lost":true}}}
	Head.from_dict(Head.as_saved(Head.to_dict()))
	assert_false(InkRecord.in_this_life("yon","lost"))
	Rescues.note_acted("yon")
	Rescues._check()
	assert_true(InkRecord.in_this_life("yon","saved"))


func test_lethal_push_into_fire_adds_only_an_observed_moment() -> void:
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	var unit := {"id":"g","name":"g","kind":"goblin","wounds_max":1,"armor":"none","ai":"melee",
			"cause":"goblin_arrow","side":"enemy","cell":[10,18],"dir":4}
	Combat.combats["test_ink_push"] = {"label":"Тест","zone":"camp","round_steps":16,"attacker":"noah",
			"subdivision":1,"units":[unit],"ours":[] as Array[String],
			"on_win":[] as Array[Dictionary],"on_flee":[] as Array[Dictionary]}
	Combat.start("test_ink_push")
	var fight := WorldState.combat
	fight.noah_force = CombatForce.FULL
	fight.embers = [[11,18,9]]
	CombatPush.noah_push("g")
	assert_eq(fight.units.g.out,"dead")
	assert_true(InkRecord.in_this_life("","killed"))
	Combat.combats.erase("test_ink_push")


func test_one_person_keeps_both_warmth_and_fear_in_separate_drawings() -> void:
	var wake := Head.snapshot_for_wake()
	Head.faces["yon"] = {}
	InkRecord.episode("yon","warm")
	Head.life += 1
	InkRecord.episode("yon","killer")
	Head.from_dict(Head.as_saved(Head.to_dict()))
	var before := Head.to_dict()
	var both := Book.Sign.feeling("yon")
	assert_true(both.warm)
	assert_gt(float(both.threat),0.)
	var view := Book.new()
	add_child_autofree(view)
	view.open_page(3)
	var scenes := view.box.get_child(0)
	assert_eq(scenes.get_child_count(),2)
	for row: Control in scenes.get_children():
		var drawing: Book.Sign = row.get_child(-1)
		var shade: ShaderMaterial = row.get_child(0).get_child(0).material
		assert_true(drawing.vignette)
		assert_eq(shade.get_shader_parameter("warm"),drawing.kind=="hearth")
		assert_eq(shade.get_shader_parameter("threat"),1. if drawing.kind=="shadow" else 0.)
	assert_eq_deep(Head.to_dict(),before)
	Head.restore_memory(wake)
	assert_eq(Book.Sign.feeling("yon"),{"warm":false,"threat":0.})


func test_moment_sheet_stays_within_each_cell_and_zoom_is_read_only() -> void:
	var cells := {}
	for motif: String in Book.Sign.CELLS:
		var icon := Book.Sign.new(motif,"")
		add_child_autofree(icon)
		icon.scene()
		var material: ShaderMaterial = icon.get_child(0).material
		var bounds: Vector4 = material.get_shader_parameter("cell")
		var rect := Rect2(bounds.x,bounds.y,bounds.z,bounds.w)
		assert_true(Rect2(0,0,1,1).encloses(rect))
		for used: Rect2 in cells:
			assert_false(rect.intersects(used))
		cells[rect] = true
	assert_eq(cells.size(),9)
	var view := Book.new()
	add_child_autofree(view)
	InkRecord.carried("bread")
	InkRecord.carried("supper_bowl")
	var before := Head.to_dict()
	view.open_page(3)
	var page := view.box.get_child(0)
	assert_eq(page.get_child_count(),2)
	var small: Control = page.get_child(0).get_child(0)
	view._inspect_later("item/bread","")
	var detail := view.box.get_child(0)
	assert_eq(detail.get_child_count(),1)
	assert_eq(detail.get_child(0).get_child_count(),1)
	var large: Book.Sign = detail.get_child(0).get_child(0)
	assert_eq(large.kind,"loaf")
	assert_gt(large.custom_minimum_size.x,small.custom_minimum_size.x)
	view._inspect_later("item/bread","item/bread")
	assert_eq(view.box.get_child(0).get_child_count(),2)
	view.open_page(3,"lost/unknown")
	assert_eq(view.enlarged,"")
	assert_eq_deep(Head.to_dict(),before)


func test_enter_returns_to_last_visible_drawing_on_a_long_page() -> void:
	for who: String in ["yon","sivy"]:
		for kind: String in Book.STORIES:
			InkRecord.episode(who,kind)
	var view := Book.new()
	add_child_autofree(view)
	view.size = Vector2(670,355)
	view.open_page(3)
	for frame: int in 4:
		await get_tree().process_frame
	view.paper.scroll_vertical = 3000
	assert_gt(view.paper.scroll_vertical,0)
	var last: Control = view.box.get_child(0).get_child(-1).get_child(-1)
	last.grab_focus()
	for turn: int in 2:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = true
		get_viewport().push_input(key,true)
		key = key.duplicate()
		key.pressed = false
		get_viewport().push_input(key,true)
		for frame: int in 5:
			await get_tree().process_frame
		assert_eq(view.enlarged,"killer/sivy" if turn==0 else "")
	var returned: Control = view.box.get_child(0).get_child(-1).get_child(-1)
	assert_true(returned.has_focus())
	assert_true(view.paper.get_global_rect().has_point(returned.get_global_rect().get_center()))


func test_sources_and_hand_follow_the_original_life_not_today() -> void:
	Head.faces["yon"] = {}
	var wake := Head.snapshot_for_wake()
	Head.life = 1
	var first := WorldState.step
	InkRecord.episode("yon","saved")
	InkRecord.carried("bread")
	Head.note_death_seen("yon",first-5,"sivy")
	assert_eq(InkRecord.sketches().sources["lost/yon"]["1"].step,first)
	WorldState.step += 44
	InkRecord.episode("yon","saved")
	assert_false(InkRecord.sketches().sources.has("saved/yon"))
	Head.life = 15
	InkRecord.begin()
	InkRecord.episode("yon","saved")
	Head.from_dict(Head.as_saved(Head.to_dict()))
	assert_eq(InkRecord.dates("saved/yon"),PackedStringArray(["1","15"]))
	assert_eq(Book.Sign.origin("saved/yon",15),"Жизнь 15.")
	var view := Book.new()
	add_child_autofree(view)
	var before := Head.to_dict()
	view.open_page(3,"saved/yon")
	var early: Book.Sign = view.box.get_child(0).get_child(0).get_child(-1)
	assert_eq(early.practice,0.)
	assert_true("Жизнь 1." in early.thought)
	assert_false("sivy" in early.thought)
	view.open_page(3,"saved/yon",15)
	var late: Book.Sign = view.box.get_child(0).get_child(0).get_child(-1)
	assert_eq(late.practice,1.)
	assert_true("Жизнь 15." in late.thought)
	var ink: ShaderMaterial = late.get_child(0).material
	assert_eq(ink.get_shader_parameter("practice"),1.)
	view.open_page(3,"saved/yon",13)
	assert_eq(view._life,1)
	assert_eq_deep(Head.to_dict(),before)
	Head.restore_memory(wake)
	assert_true(InkRecord.dates("saved/yon").is_empty())


func test_investigation_order_and_dismissals_survive_without_giving_knowledge() -> void:
	Head.faces["yon"] = {}
	Head.faces["sivy"] = {}
	var known := Head.facts.duplicate()
	InkRecord.conversation("yon","sivy")
	var wake := Head.snapshot_for_wake()
	var view := Book.new()
	add_child_autofree(view)
	view.open_page(2)
	var board: Book.Board = view.box.get_child(0)
	var first := board._order()[0]
	assert_true(board.move_face(first,1))
	assert_eq(board._order()[1],first)
	assert_false(board.move_face("who/unknown",0))
	assert_false(InkRecord.arrange(["who/yon","who/yon"]))
	var a := "who/sivy"
	var b := "who/yon"
	var tie := JSON.stringify([a,b])
	board.choose(a)
	board.choose(b)
	board.choose_mode(2)
	board.choose(b)
	board.choose(a)
	assert_true(InkRecord.sketches().struck.has(tie))
	assert_true(InkRecord.sketches().ties.has(tie))
	Head.from_dict(Head.as_saved(Head.to_dict()))
	view.open_page(2)
	board = view.box.get_child(0)
	assert_eq(board._order()[1],first)
	assert_true(InkRecord.sketches().struck.has(tie))
	assert_eq(board.voices.size(),1)
	Replay.active = true
	var stored := Head.ink.duplicate(true)
	assert_false(board.move_face(first,0))
	board._strike(tie)
	Replay.active = false
	WorldState.combat = {"side":"noah"}
	assert_false(board.move_face(first,0))
	board._strike(tie)
	WorldState.combat = {}
	assert_eq_deep(Head.ink,stored)
	board.choose(a)
	board.choose(b)
	assert_false(InkRecord.sketches().struck.has(tie))
	assert_eq(Head.facts,known)
	Head.restore_memory(wake)
	assert_false(InkRecord.sketches().has("order"))
	assert_false(InkRecord.sketches().has("struck"))


func test_first_conversation_is_not_overwritten_or_counted_twice() -> void:
	var key := JSON.stringify(["sivy","yon"])
	InkRecord.conversation("sivy","yon")
	var step := WorldState.step
	WorldState.step += 15
	InkRecord.conversation("yon","sivy")
	Head.life = 4
	InkRecord.conversation("yon","sivy")
	Head.from_dict(Head.as_saved(Head.to_dict()))
	assert_eq(InkRecord.sketches().talks[key],1)
	assert_eq(InkRecord.dates("talk/"+key),PackedStringArray(["1","4"]))
	assert_eq(InkRecord.sketches().sources["talk/"+key]["1"].step,step)
	assert_eq(InkRecord.sketches().sources["talk/"+key]["4"].step,step+15)
	Head.ink.sketch = {"talks":{key:1},"people":{"yon":{"warm":true}},"bread":1}
	InkRecord.conversation("sivy","yon")
	assert_eq(InkRecord.dates("talk/"+key,1),PackedStringArray(["1","4"]))
	assert_eq(Book.Sign.origin("item/bread",1),"Жизнь 1.")
	assert_true(InkRecord.dates("warm/yon").is_empty())


func test_inspection_returns_to_the_board_and_rejects_missing_map_pin() -> void:
	InkRecord.carried("bread")
	var at := InkRecord.mark(WorldState.noah_cell())
	assert_true(InkRecord.annotate("pins",at,"danger"))
	var book := Book.new()
	add_child_autofree(book)
	book.open_page(2)
	var board: Book.Board = book.box.get_child(0)
	assert_true(board.nodes.has("pin/"+at))
	var before := Head.to_dict()
	board.choose_mode(1)
	book._investigate("item/bread",board)
	assert_eq(book.enlarged,"item/bread")
	book._inspect_later("item/bread","item/bread")
	assert_true(book.tabs.get_child(2).button_pressed)
	assert_eq(book.box.get_child(0).mode,1)
	assert_eq(book.actions.get_child(0).selected,1)
	book._investigate("pin/"+at,book.box.get_child(0))
	assert_true(book.tabs.get_child(1).button_pressed)
	assert_eq(book.box.get_child(0).cursor,WorldState.noah_cell())
	assert_eq_deep(Head.to_dict(),before)
	book._back_to_board("pin/"+at)
	assert_true(InkRecord.annotate("pins",at,""))
	book._investigate("pin/"+at,book.box.get_child(0))
	assert_true(book.tabs.get_child(2).button_pressed)


func test_replacing_a_pin_does_not_reuse_the_old_guess() -> void:
	var spot := InkRecord.mark(WorldState.noah_cell())
	var key := "pin/"+spot
	var tie := JSON.stringify(["item/bread",key])
	assert_true(InkRecord.annotate("pins",spot,"danger"))
	assert_true(InkRecord.annotate("rings",key,"yes"))
	assert_true(InkRecord.annotate("ties",tie,"yes"))
	assert_true(InkRecord.annotate("struck",tie,"yes"))
	assert_true(InkRecord.annotate("rings","item/bread","yes"))
	assert_true(InkRecord.annotate("pins",spot,"shelter"))
	var page := InkRecord.sketches()
	assert_false(page.ties.has(tie))
	assert_false(page.struck.has(tie))
	assert_false(page.rings.has(key))
	assert_true(page.rings.has("item/bread"))


func test_shift_arrow_moves_one_face_and_enter_visits_the_observation() -> void:
	Head.faces["yon"] = {}
	Head.faces["sivy"] = {}
	InkRecord.conversation("sivy","yon")
	InkRecord.episode("yon","warm")
	var book := Book.new()
	add_child_autofree(book)
	book.size = Vector2(780,490)
	book.open_page(2)
	var board: Book.Board = book.box.get_child(0)
	for frame: int in 4:
		await get_tree().process_frame
	var first := board._order()[0]
	var original: Control = board.nodes[first]
	original.grab_focus()
	var arrow := InputEventKey.new()
	arrow.keycode = KEY_RIGHT
	arrow.shift_pressed = true
	arrow.pressed = true
	get_viewport().push_input(arrow,true)
	arrow = arrow.duplicate()
	arrow.pressed = false
	get_viewport().push_input(arrow,true)
	for frame: int in 3:
		await get_tree().process_frame
	assert_eq(board._order()[1],first)
	assert_true(original.has_focus())
	assert_eq(board.chosen,"")
	board.choose_mode(1)
	board.nodes["warm/yon"].grab_focus()
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	get_viewport().push_input(key,true)
	key = key.duplicate()
	key.pressed = false
	get_viewport().push_input(key,true)
	for frame: int in 4:
		await get_tree().process_frame
	assert_eq(book.enlarged,"warm/yon")
	assert_eq(book._life,1)
	assert_false(InkRecord.sketches().has("ties"))


func test_thread_avoids_intervening_portrait() -> void:
	var board := Book.Board.new()
	add_child_autofree(board)
	var line := board._route(Rect2(0,0,97,112),Rect2(308,0,97,112),true,true)
	var stranger := Rect2(154,0,97,112)
	assert_gt(line.size(),3)
	for i: int in range(1,line.size()):
		for n: int in 12:
			assert_false(stranger.has_point(line[i-1].lerp(line[i],n/12.)))
