extends GutTest
## Упрощения по ревью избыточности (B2, B7, B8): личного подозрения нет, мысли Ноя — один канал,
## граница мест — мысль и тон по краю.


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()


func after_each() -> void:
	Thoughts.clear()


# --- один канал -----------------------------------------------------------

func test_table_is_valid_and_covers_every_kind_in_use() -> void:
	assert_eq(Thoughts.check_data(), [] as Array[String])
	for kind: String in ["last_warning", "revenge", "sleep_warning", "border", "relief", "debt", "guess", "guess_checked"]:
		assert_true(Thoughts.rank_of(kind) >= 0 and Thoughts.rank_of(kind) < 5, kind)
	assert_lt(Thoughts.rank_of("last_warning"), Thoughts.rank_of("border"), "цена важнее опасности")
	assert_lt(Thoughts.rank_of("border"), Thoughts.rank_of("debt"), "опасность важнее состояния")
	assert_lt(Thoughts.rank_of("debt"), Thoughts.rank_of("guess"), "состояние важнее подсказки")


func test_meeting_the_dead_has_own_look() -> void:
	assert_lt(Thoughts.rank_of("border"), Thoughts.rank_of("met_dead"), "опасность важнее памяти")
	assert_lt(Thoughts.rank_of("met_dead"), Thoughts.rank_of("debt"), "память важнее состояния")
	assert_ne(Thoughts.color_of("met_dead"), Thoughts.color_of("debt"), "свой цвет строки")
	assert_eq(Thoughts.color_of("debt"), Thoughts.DEFAULT_COLOR)
	assert_true(Thoughts.flinches("met_dead"), "портрет вздрагивает")
	assert_false(Thoughts.flinches("border"))


func test_one_line_most_important_first_next_waits_for_a_step() -> void:
	Thoughts.push("guess", "догадка")
	Thoughts.push("debt", "долг")
	Thoughts.push("last_warning", "цена")
	assert_true(Thoughts.tick(0.0))
	assert_eq(Thoughts.text(), "цена")
	Thoughts.tick(Thoughts.duration("цена") + 0.1)
	assert_eq(Thoughts.text(), "", "Ной не сделал шаг — следующая ждёт")
	Thoughts.tick(10.0)
	assert_eq(Thoughts.text(), "")
	Thoughts.step_taken()
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "долг")
	Thoughts.tick(Thoughts.duration("долг") + 0.1)
	Thoughts.step_taken()
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "догадка")
	assert_eq(Thoughts.queued(), 0)


func test_duration_uses_characters_and_both_limits() -> void:
	for n: int in [5, 60, 150]:
		var line: String = "я".repeat(n)
		var seconds: float = clampf(n * 0.07, 2.5, 7.0)
		Thoughts.step_taken()
		Thoughts.push("guess", line)
		Thoughts.tick(0.0)
		Thoughts.tick(seconds - 0.01)
		assert_eq(Thoughts.text(), line)
		Thoughts.tick(0.02)
		assert_eq(Thoughts.text(), "")


func test_more_important_takes_the_line_at_once_and_same_kind_replaces() -> void:
	Thoughts.push("guess", "догадка 1")
	Thoughts.tick(0.0)
	Thoughts.push("guess", "догадка 2")
	Thoughts.push("guess", "догадка 3")
	assert_eq(Thoughts.queued(), 1, "тот же вид в очереди заменяется")
	Thoughts.push("border", "сюда нельзя")
	assert_eq(Thoughts.text(), "сюда нельзя", "опасность встаёт поверх подсказки сразу")
	assert_eq(Thoughts.queued(), 2, "вытесненная вернулась в очередь")


func test_after_return_only_the_most_important_one() -> void:
	Thoughts.push("guess", "старое")
	var cands: Array[Dictionary] = [
		{"kind": "sleep_warning", "text": "до ночи не дотяну"},
		{"kind": "last_warning", "text": "ещё одна — и всё"},
	]
	Thoughts.after_return(cands)
	assert_eq(Thoughts.text(), "ещё одна — и всё")
	assert_eq(Thoughts.queued(), 0, "остальные после возврата забыты")
	Thoughts.after_return([{"kind": "sleep_warning", "text": "до ночи не дотяну"}] as Array[Dictionary])
	assert_eq(Thoughts.text(), "до ночи не дотяну")


func test_debt_thought_goes_into_the_channel_with_its_kind() -> void:
	var got: Array = []
	var f: Callable = func(kind: String, text: String) -> void: got.append([kind, text])
	Head.noah_thought.connect(f)
	Head.noah_thought.emit("debt", "x")
	Head.noah_thought.disconnect(f)
	assert_eq(got, [["debt", "x"]])


func _expect_once(watch: QuietThoughts, kind: String, line: String) -> void:
	Thoughts.step_taken()
	watch.update()
	Thoughts.tick(0.0)
	assert_eq(Thoughts.current.get("kind"), kind)
	assert_eq(Thoughts.text(), line)
	Thoughts.tick(8.0)
	Thoughts.step_taken()
	watch.update()
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "", "повторный опрос того же состояния молчит")
	assert_eq(Thoughts.queued(), 0)


func test_body_changes_once_on_entering_a_state() -> void:
	var watch: QuietThoughts = QuietThoughts.new()
	Body.eat()
	WorldState.noah_woke_at = WorldState.step
	watch.reset()
	WorldState.noah_fed_at -= Body.hunger_steps()
	_expect_once(watch, "hunger", Thoughts.body_text("hunger"))
	Body.eat()
	watch.update()
	WorldState.noah_fed_at -= Body.hunger_steps()
	_expect_once(watch, "hunger", Thoughts.body_text("hunger"))
	WorldState.noah_woke_at = WorldState.step - int(Growth.stage()["sleepy_hours"]) * Clock.STEPS_PER_HOUR
	_expect_once(watch, "sleepy", Thoughts.body_text("sleepy"))
	WorldState.noah_woke_at = WorldState.step - int(Growth.stage()["collapse_hours"]) * Clock.STEPS_PER_HOUR
	_expect_once(watch, "collapsing", Thoughts.body_text("collapsing"))
	WorldState.noah_woke_at = WorldState.step
	watch.update()
	assert_eq(Thoughts.queued(), 0, "пробуждение не объявляет сонливость")


func _reload_poison() -> QuietThoughts:
	assert_true(LoopManager.save())
	WorldState.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	Thoughts.clear()
	var watch: QuietThoughts = QuietThoughts.new()
	watch.reset()
	return watch


func test_reload_keeps_original_poison_halfway_without_repeating_it() -> void:
	WorldState.poison(2)
	var halfway: int = WorldState.step + Clock.STEPS_PER_HOUR
	WorldState.step += 20
	var watch: QuietThoughts = _reload_poison()
	WorldState.step = halfway - 1
	watch.update()
	assert_eq(Thoughts.queued(), 0)
	WorldState.step = halfway
	_expect_once(watch, "poison_half", Thoughts.body_text("poison_half"))
	watch = _reload_poison()
	WorldState.step += 20
	watch.update()
	assert_eq(Thoughts.queued(), 0, "после середины предупреждение не повторяется")


func test_poison_shorter_deadline_survives_load_and_cure_clears_reminder() -> void:
	WorldState.poison(6)
	WorldState.step += 10
	WorldState.poison(2)
	var halfway: int = WorldState.step + Clock.STEPS_PER_HOUR
	WorldState.step += 10
	WorldState.poison(4)
	var watch: QuietThoughts = _reload_poison()
	WorldState.step = halfway
	_expect_once(watch, "poison_half", Thoughts.body_text("poison_half"))
	WorldState.cure_poison()
	assert_false(WorldState.snapshot().has("poison_half_step"))
	WorldState.poison(2)
	watch = _reload_poison()
	WorldState.cure_poison()
	WorldState.step += Clock.STEPS_PER_HOUR
	watch.update()
	assert_eq(Thoughts.queued(), 0)


func test_legacy_poison_has_same_fingerprint_and_no_guessed_reminder() -> void:
	WorldState.poison(2)
	var fp: String = WorldState.fingerprint()
	var old: Dictionary = WorldState.snapshot()
	assert_true(old.erase("poison_half_step"))
	WorldState.restore(old)
	assert_eq(WorldState.fingerprint(), fp)
	var watch: QuietThoughts = QuietThoughts.new()
	watch.reset()
	WorldState.step += Clock.STEPS_PER_HOUR
	watch.update()
	assert_eq(Thoughts.queued(), 0)


func test_poison_halfway_once_and_cure_cancels_warning() -> void:
	var watch: QuietThoughts = QuietThoughts.new()
	watch.reset()
	WorldState.poison(2)
	WorldState.step += 1
	_expect_once(watch, "poison", Thoughts.body_text("poison"))
	WorldState.step = WorldState.noah_poison - Clock.STEPS_PER_HOUR - 1
	watch.update()
	assert_eq(Thoughts.queued(), 0)
	WorldState.step += 1
	_expect_once(watch, "poison_half", Thoughts.body_text("poison_half"))
	WorldState.cure_poison()
	watch.update()
	WorldState.poison(2)
	_expect_once(watch, "poison", Thoughts.body_text("poison"))
	WorldState.cure_poison()
	WorldState.step += Clock.STEPS_PER_HOUR
	watch.update()
	assert_eq(Thoughts.queued(), 0)


func test_leads_open_and_close_by_their_own_text_without_changing_world() -> void:
	var watch: QuietThoughts = QuietThoughts.new()
	watch.reset()
	Knowledge.learn("sivy_drinks_evenings")
	var lead: Dictionary = Knowledge.open_leads(1)[0]
	var fp: String = WorldState.fingerprint()
	var order: Dictionary = Head.lead_order.duplicate()
	_expect_once(watch, "lead_open", str(lead["text"]))
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq(Head.lead_order, order)
	Knowledge.learn("sivy_fears_horst")
	_expect_once(watch, "lead_closed", str(lead["text"]))
	watch.reset()
	watch.update()
	assert_eq(Thoughts.queued(), 0)


func test_return_keeps_lead_in_journal_and_respects_priority() -> void:
	var watch: QuietThoughts = QuietThoughts.new()
	Knowledge.learn("sivy_drinks_evenings")
	watch.reset()
	var lead: String = str(Knowledge.open_leads(1)[0]["text"])
	var words: String = "Упал.\nСнова здесь."
	watch.after_return([], words, true)
	assert_eq(Thoughts.text(), "Снова здесь.")
	assert_eq(str(Knowledge.open_leads(1)[0]["text"]), lead)
	Thoughts.tick(8.0)
	watch.update()
	assert_eq(Thoughts.queued(), 0)
	watch.after_return([{"kind": "last_warning", "text": "Осторожно."}], words, false)
	assert_eq(Thoughts.text(), words + "\nОсторожно.")
	assert_eq(Thoughts.queued(), 0)


func test_only_new_stage_and_scars_in_card_header() -> void:
	var watch: QuietThoughts = QuietThoughts.new()
	watch.reset()
	assert_eq(watch.card_changes(), "")
	var next: Dictionary = Development.stages[1]
	Head.stress = int(next["from"]) - Growth.death_cost(false, false)
	TestKit.die("debug")
	assert_string_contains(watch.card_changes(), str(next["label"]))
	assert_string_contains(watch.card_changes(), str(next["scar"]["name"]))
	watch.reset()
	assert_eq(watch.card_changes(), "")


func test_inventory_keeps_body_and_modes_in_place_with_long_names() -> void:
	var parent: Control = Control.new()
	add_child_autofree(parent)
	parent.size = Vector2(1152, 648)
	var line: InventoryLine = InventoryLine.new()
	parent.add_child(line)
	WorldState.items["hands"] = ""
	WorldState.items["pockets"] = []
	line.refresh("1", "")
	var start: Rect2 = line.body.get_global_rect()
	var end: Rect2 = line.modes.get_global_rect()
	WorldState.items["hands"] = "Очень длинное название предмета".repeat(3)
	WorldState.combat = {"noah_tired": int(ArcData.fatigue_data()["spent"])}
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps()
	WorldState.noah_woke_at = WorldState.step - int(Growth.stage()["collapse_hours"]) * Clock.STEPS_PER_HOUR
	WorldState.poison(2)
	WorldState.sneak = true
	Clock.speed = 5
	line.refresh("1", "")
	assert_eq(line.body.get_global_rect(), start)
	assert_eq(line.modes.get_global_rect(), end)
	assert_true(line.body.text.begins_with("Раны: 1"))
	assert_string_contains(line.body.text, "яд")
	assert_string_contains(line.body.text, Combat.noah_tired_icon())
	assert_string_contains(line.body.tooltip_text, Body.sleep_icon())
	var width: float = line.body.get_theme_font("font").get_string_size(line.body.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, line.body.get_theme_font_size("font_size")).x
	assert_lte(width, start.size.x, "все состояния читаются на 1152 × 648")
	assert_string_contains(line.modes.text, "крадётся")
	assert_string_contains(line.modes.text, "x5")
	assert_string_contains(line.items.tooltip_text, str(WorldState.items["hands"]))
	assert_lte(start.end.x, line.items.global_position.x)
	assert_lte(line.items.get_global_rect().end.x, end.position.x)
	assert_lte(end.end.y, parent.size.y - 24.0)


func test_camp_repeats_return_only_after_cards_and_keeps_lines_apart() -> void:
	var camp: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(camp)
	Clock.running = false
	var hud: Hud = camp.get("_hud")
	Head.skill_points = 1  # очко копилки (#120): карты на смерти
	Head.stress = int(Development.stages[1]["from"]) - 1
	TestKit.die("debug")
	var splash: Tween = camp.get("_splash")
	if splash != null:
		splash.custom_step(2.0)
	hud._cards_shown = Head.skill_deal.size()
	hud._refresh_skills()
	await wait_process_frames(3)
	assert_true(hud.skill_panel.visible)
	var change: Label = hud.skill_box.get_child(1)
	assert_string_contains(change.text, str(Growth.stage()["label"]))
	assert_string_contains(change.text, str(Growth.stage()["scar"]["name"]))
	var title: Control = hud.skill_box.get_child(2)
	var cards: HBoxContainer = hud.skill_box.get_child(-1)
	assert_lte(change.get_global_rect().end.y, title.global_position.y)
	assert_lte(title.get_global_rect().end.y, cards.global_position.y)
	var hint: Label = camp.get("_replay_hint")
	assert_lte(cards.get_global_rect().end.y, hint.global_position.y)
	var line: Label = camp.get("_thought")
	camp.call("_update_thoughts", 12.0)
	assert_false(line.visible)
	hud.take_card(0)
	camp.call("_update_thoughts", 0.1)
	assert_false(hud.skill_panel.visible)
	assert_true(line.visible)
	assert_string_contains(line.text, hud.return_line.get_slice("\n", 1))
	camp.call("_update_player_view")
	assert_lte(hint.get_global_rect().end.y, camp.bar._gear.global_position.y)
	assert_false(hint.get_global_rect().intersects(camp.bar._gear.get_global_rect()))
	var precise: Button = hud.get("_precise_btn")
	assert_lte(precise.get_global_rect().end.y, hud.inventory.global_position.y)
	LoopManager.booted = false
	Hud.debug = false


# --- граница мест ---------------------------------------------------------

func test_border_text_from_zone_or_generic() -> void:
	assert_ne(Thoughts.border_text("suspicious"), "")
	assert_ne(Thoughts.border_text("forbidden"), "")
	assert_ne(Thoughts.border_text("suspicious"), Thoughts.border_text("forbidden"))
	assert_eq(Thoughts.border_text("forbidden", "своя"), "своя")


func test_zone_thought_reads_the_strictest_zone_and_respects_the_errand_pass() -> void:
	var zones: Dictionary = ArcData.zones()
	var code: String = ""
	for z: Variant in zones:
		if not str(z).begins_with("_") and str((zones[z] as Dictionary).get("access", "allowed")) == "forbidden":
			code = str(z)
			break
	assert_ne(code, "", "в данных есть запретное место")
	var r: Array = zones[code]["rect"]
	var cell: Vector2i = Vector2i(int(r[0]), int(r[1]))
	assert_eq(Perception.access_at(cell), "forbidden")
	assert_eq(Perception.zone_thought(cell), "", "своей мысли нет — общая из thoughts.json")
	(Perception.zone_access_data[code] as Dictionary)["thought"] = "проба"
	assert_eq(Perception.zone_thought(cell), "проба")
	(Perception.zone_access_data[code] as Dictionary)["thought"] = ""


# --- личного подозрения нет ----------------------------------------------

func test_no_personal_suspicion_state() -> void:
	assert_false(Rules.STATES.has("suspicion"))
	var errors: Array[String] = []
	Rules.compile_effects(["suspicion:sivy+1"], "проба", errors)
	assert_false(errors.is_empty(), "последствия suspicion больше нет")


func test_catch_does_not_raise_camp_suspicion_and_face_follows_catches() -> void:
	var before: int = WorldState.counter("camp_suspicion")
	assert_eq(Portraits.expression("sivy", ""), "calm")
	WorldState.npcs["sivy"]["catches"] = 1
	assert_eq(Portraits.expression("sivy", ""), "wary", "раз ловил — насторожен")
	WorldState.npcs["sivy"]["catches"] = 2
	assert_eq(Portraits.expression("sivy", ""), "angry", "дважды и больше — зол")
	WorldState.set_npc_state("sivy", "drunk", 1)
	assert_eq(Portraits.expression("sivy", ""), "drunk_angry")
	assert_eq(Portraits.expression("sivy", "afraid"), "afraid", "тег реплики важнее")
	Perception.catch("laska", "test", WorldState.step)
	assert_eq(WorldState.counter("camp_suspicion"), before, "поимка — не громкое")


## Цена и опасность не ждут шага Ноя (решение автора 18.12, #353): Ной стоит в укрытии — предупреждение
## приходит; память, состояние и подсказки по-прежнему ждут шага.
func test_price_and_danger_do_not_wait_for_a_step() -> void:
	Thoughts.push("debt", "долг")
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "долг")
	Thoughts.tick(Thoughts.duration("долг") + 0.1)
	assert_eq(Thoughts.text(), "")
	Thoughts.push("border", "опасность")
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "опасность", "без шага")
	Thoughts.tick(Thoughts.duration("опасность") + 0.1)
	Thoughts.push("last_warning", "цена")
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "цена", "без шага")
	Thoughts.tick(Thoughts.duration("цена") + 0.1)
	Thoughts.push("guess", "догадка")
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "", "подсказка ждёт шага")
	Thoughts.step_taken()
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "догадка")
	assert_eq(Thoughts.check_data(), [] as Array[String])
