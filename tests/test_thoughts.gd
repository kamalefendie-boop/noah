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
		assert_true(Thoughts.rank_of(kind) >= 0 and Thoughts.rank_of(kind) < 4, kind)
	assert_lt(Thoughts.rank_of("last_warning"), Thoughts.rank_of("border"), "цена важнее опасности")
	assert_lt(Thoughts.rank_of("border"), Thoughts.rank_of("debt"), "опасность важнее состояния")
	assert_lt(Thoughts.rank_of("debt"), Thoughts.rank_of("guess"), "состояние важнее подсказки")


func test_one_line_most_important_first_next_waits_for_a_step() -> void:
	Thoughts.push("guess", "догадка")
	Thoughts.push("debt", "долг")
	Thoughts.push("last_warning", "цена")
	assert_true(Thoughts.tick(0.0))
	assert_eq(Thoughts.text(), "цена")
	Thoughts.tick(Thoughts.SHOW_SECONDS + 0.1)
	assert_eq(Thoughts.text(), "", "Ной не сделал шаг — следующая ждёт")
	Thoughts.tick(10.0)
	assert_eq(Thoughts.text(), "")
	Thoughts.step_taken()
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "долг")
	Thoughts.tick(Thoughts.SHOW_SECONDS + 0.1)
	Thoughts.step_taken()
	Thoughts.tick(0.0)
	assert_eq(Thoughts.text(), "догадка")
	assert_eq(Thoughts.queued(), 0)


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
	World.noah_thought.connect(f)
	World.noah_thought.emit("debt", "x")
	World.noah_thought.disconnect(f)
	assert_eq(got, [["debt", "x"]])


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
	assert_eq(Hud.portrait_expr("sivy", ""), "calm")
	WorldState.npcs["sivy"]["catches"] = 1
	assert_eq(Hud.portrait_expr("sivy", ""), "wary", "раз ловил — насторожен")
	WorldState.npcs["sivy"]["catches"] = 2
	assert_eq(Hud.portrait_expr("sivy", ""), "angry", "дважды и больше — зол")
	WorldState.set_npc_state("sivy", "drunk", 1)
	assert_eq(Hud.portrait_expr("sivy", ""), "drunk_angry")
	assert_eq(Hud.portrait_expr("sivy", "afraid"), "afraid", "тег реплики важнее")
	Perception.catch("laska", "test", WorldState.step)
	assert_eq(WorldState.counter("camp_suspicion"), before, "поимка — не громкое")
