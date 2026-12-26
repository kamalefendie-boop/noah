extends GutTest
## Симуляция боя ботом (#650): tools/fight_sim.gd. Числа боя здесь не проверяются — только что инструмент
## доводит бой до конца, повторяется и честно говорит, чего в игре нет.

const TOOL: String = "res://tools/fight_sim.gd"
const PLAY: String = "res://tools/fight_sim_styles.gd"
const PROFILE: String = "user://test_fight_sim/"

var _sim: GDScript = load(TOOL)
var _play: GDScript = load(PLAY)


func before_each() -> void:
	TestKit.reset(12345, true)


func after_each() -> void:
	TestKit.reset()


func _opts(args: Array[String]) -> Dictionary:
	return _sim.call("options", PackedStringArray(args + (["--profile=" + PROFILE] as Array[String])))


## [получилось ли, весь текст].
func _run(args: Array[String]) -> Array:
	var text: Array[String] = []
	var ok: bool = _sim.call("run", _opts(args), func(t: String) -> void: text.append(t))
	return [ok, "\n".join(PackedStringArray(text))]


func test_the_table_repeats() -> void:
	var args: Array[String] = ["--fight=duel,quiet", "--style=throw,smart", "--runs=2"]
	var first: Array = _run(args)
	assert_true(first[0])
	assert_string_contains(first[1], "бросает издалека")
	assert_string_contains(first[1], "Пропущен", "тихий бой сам не начинается")
	assert_eq(_run(args), first, "те же параметры — та же таблица")


func test_the_player_files_stay_untouched() -> void:
	_run(["--fight=duel", "--style=flee", "--runs=1"])
	assert_eq(LoopManager.save_path, LoopManager.DEFAULT_SAVE_PATH)
	assert_eq(Outcomes.gift_path, Outcomes.DEFAULT_GIFT_PATH)
	assert_eq(Snapshots.cache_dir, TestKit.SNAPSHOT_CACHE)
	assert_false(DirAccess.dir_exists_absolute(PROFILE), "профиль за собой убран")


func test_every_style_plays_the_duel_out() -> void:
	# Манеры новых правил — тоже: без своих команд бот не падает и бой не виснет.
	var opts: Dictionary = _opts(["--turns=8"])
	_play.call("enter", PROFILE)
	var start: Vector2i = (_play.call("_starts", "duel") as Array[Vector2i])[0]
	var ends: Dictionary = {}
	for style: Dictionary in _play.get_script_constant_map()["STYLES"]:
		var r: Dictionary = _play.call("play", "duel", style, start, 0, opts, {})
		ends[style["id"]] = r["end"]
		assert_between(int(r["turns"]), 1, 8, str(style["id"]))
	_play.call("leave", PROFILE)
	gut.p(str(ends))
	for id: String in ["still", "throw", "melee", "flee", "smart"]:
		assert_ne(ends[id], "застрял", "%s доводит бой до конца" % id)


func test_a_style_without_its_command_is_named_not_played() -> void:
	assert_eq(_play.call("missing_verbs", {"needs": ["cmove", "cnothing"]}), ["cnothing"] as Array[String])
	for style: Dictionary in _play.get_script_constant_map()["STYLES"]:
		for verb: String in _play.call("missing_verbs", style):
			assert_string_contains(_run(["--fight=duel", "--style=%s" % style["id"], "--runs=1"])[1], "нет в этой версии: " + verb)


func test_wrong_parameters_are_explained() -> void:
	for args: Array[String] in [["--style=dance"] as Array[String], ["--fight=nowhere"] as Array[String],
			["--runs=many"] as Array[String], ["--wat"] as Array[String], ["--duels", "--pairs=silk/feather:none/light"] as Array[String]]:
		var r: Array = _run(args)
		assert_false(r[0], str(args))
		assert_string_contains(r[1], "Есть" if args[0] != "--runs=many" else "целое число")


func test_fights_without_noah_repeat() -> void:
	var args: Array[String] = ["--duels", "--sizes=1,2", "--pairs=light/heavy:none/light", "--runs=2"]
	var first: Array = _run(args)
	assert_true(first[0])
	assert_string_contains(first[1], "2×2")
	assert_eq(_run(args), first)


func test_memory_of_a_past_life_reaches_the_bot() -> void:
	_play.call("enter", PROFILE)
	var memory: Dictionary = _play.call("_memory", "duel", _opts([]))
	_play.call("leave", PROFILE)
	assert_true((memory["combat_memory"] as Dictionary).has("duel"), "стоял на месте — врага запомнил")


## Сторож (#707): один на один не выигрывают ни терпение, ни неподвижность — только дело.
func test_patience_does_not_beat_thinking() -> void:
	var opts: Dictionary = _opts(["--turns=20"])
	_play.call("enter", PROFILE)
	var starts: Array[Vector2i] = _play.call("_starts", "duel")
	var wins: Dictionary = {"still": 0, "wait": 0, "smart": 0}
	for style: Dictionary in _play.get_script_constant_map()["STYLES"]:
		if wins.has(style["id"]):
			for run: int in 4:
				var r: Dictionary = _play.call("play", "duel", style, starts[run], run, opts, {})
				wins[style["id"]] += 1 if r["end"] == "победа" else 0
	_play.call("leave", PROFILE)
	gut.p(str(wins))
	assert_eq(wins["still"], 0)
	assert_lt(int(wins["wait"]), int(wins["smart"]))


## Бои арки — теми же манерами, и данные арок после этого прежние.
func test_arc_fights_play_and_leave_no_trace() -> void:
	var before: String = ArcData.dir()
	var r: Array = _run(["--arc=srok", "--first=noah", "--fight=lair_alone", "--style=smart", "--runs=1"])
	assert_true(r[0])
	assert_string_contains(r[1], "lair_alone")
	assert_eq([ArcData.dir(), ArenaSession.extra.size()], [before, 0])
	assert_string_contains(_run(["--arc=nowhere"])[1], "Есть")
	assert_string_contains(_run(["--arc=srok", "--first=me"])[1], "Есть")
