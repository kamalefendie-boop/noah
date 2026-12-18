extends GutTest
## Драматург (#128): план цикла по миру, заметность, окно, «не добивать», откат с миром.
## Ритм и куски — подмена данных (ArcData.overlay); у заглушек арки drama.json нет.

const DRAMA: Dictionary = {
	"cycle_days": 4,
	"phases": ["rest", "pressure", "pressure", "crisis"],
	"allow": {"rest": ["light"], "pressure": ["light", "medium"], "crisis": ["medium", "strong"]},
	"shape": [2],
	"notice": {"acts": {"theft": 2}, "extra_every": 4, "about_noah_from": 2, "heavier_from": 100},
	"hold": {"wounds": 2, "death_minutes": 60, "death_range": 7},
}
const PIECES: Array = [
	{"id": "p_light", "piece": {"strength": "light", "time": "20:00"}, "then": ["state:sivy.mood=angry"]},
	{"id": "p_med", "piece": {"strength": "medium", "time": "12:00"}, "then": ["state:yon.mood=angry"]},
	{"id": "p_strong", "piece": {"strength": "strong", "time": "21:00"}, "then": ["state:horst.mood=angry"]},
	{"id": "p_noah", "piece": {"strength": "light", "time": "10:00", "about_noah": true}, "then": ["state:agnes.mood=angry"]},
	{"id": "p_window", "piece": {"strength": "strong", "time": "15:00", "window": [2, 2]}, "then": ["state:laska.mood=angry"]},
	{"id": "p_drunk", "piece": {"strength": "light", "time": "11:00", "window": [9, 9]}, "if": ["state:sivy.drunk>=2"],
			"then": ["state:sivy.mood=angry"]},
]


var _base: Array = []


func before_each() -> void:
	TestKit.reset()
	_base = ArcData.events().duplicate(true)
	_use(DRAMA, PIECES)


func after_each() -> void:
	ArcData.overlay.clear()
	World.load_arc()


func _use(drama: Dictionary, pieces: Array) -> Array[String]:
	var events: Array = _base.duplicate(true)
	events.append_array(pieces.duplicate(true))
	ArcData.overlay["events.json"] = {"events": events}
	ArcData.overlay["drama.json"] = drama.duplicate(true)
	var errors: Array[String] = World.read_arc()
	DramaState.of().drama = {}
	return errors


func _at(day: int, time: String) -> int:
	var hm: PackedStringArray = time.split(":")
	return Clock.time_to_step(day, int(hm[0]), int(hm[1]))


func _ids() -> Array[String]:
	var out: Array[String] = []
	for e: Variant in DramaState.of().drama["plan"]:
		out.append(str((e as Array)[1]))
	return out


func _mood(who: String) -> String:
	return str(WorldState.npc_state(who, "mood"))


func test_data_loads() -> void:
	assert_eq(_use(DRAMA, PIECES), [] as Array[String])
	assert_true(Drama.enabled())


func test_plan_follows_shape_and_window() -> void:
	Drama.on_minute(_at(1, "00:01"))
	assert_eq(int(DramaState.of().drama["cycle"]), 0)
	assert_eq(_ids().size(), 2, "форма арки: два куска")
	assert_true(_ids().has("p_window"), "окно кончается в этом цикле — обязательно")
	assert_true(DramaState.of().drama["plan"].has([_at(2, "15:00"), "p_window"]), "день окна, даже если фаза не та")
	assert_false(_ids().has("p_noah"), "незаметного Ноя куски «про Ноя» не ищут")
	assert_false(_ids().has("p_drunk"), "условие не верно — не в выборе")


func test_notice_adds_pieces_and_brings_noah_pieces() -> void:
	FacesState.of().knows_noah = {"sivy": ["theft"], "yon": ["theft"]}
	assert_eq(Drama.notice(), 4)
	Drama.on_minute(_at(1, "00:01"))
	assert_eq(_ids().size(), 3, "заметность добавила кусок")
	assert_true(_ids().has("p_noah"), "заметного Ноя достают куски про него")


func test_same_cycle_same_plan_after_restore() -> void:
	Drama.on_minute(_at(1, "00:01"))
	var plan: Array = (DramaState.of().drama["plan"] as Array).duplicate(true)
	var saved: Variant = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	FacesState.of().knows_noah = {"sivy": ["theft"], "yon": ["theft"]}
	Drama.on_minute(_at(1, "06:00"))
	assert_eq(DramaState.of().drama["plan"], plan, "внутри цикла план не перестраивается")
	WorldState.restore(saved)
	assert_eq(DramaState.of().drama["plan"], plan, "план — в мире и снимках")


func test_piece_fires_in_its_hour() -> void:
	Drama.on_minute(_at(1, "00:01"))
	Drama.on_minute(_at(2, "15:00"))
	assert_eq(_mood("laska"), "angry", "кусок сработал")
	assert_true((DramaState.of().drama["done"] as Array).has("p_window"))
	assert_false(_ids().has("p_window"))


func test_strong_waits_for_rest_when_noah_is_hurt() -> void:
	DramaState.of().drama = {"cycle": 0, "notice": 0, "plan": [[_at(4, "21:00"), "p_strong"]], "held": [], "done": []}
	WorldState.noah_wounds = 2
	var before: String = _mood("horst")
	Drama.on_minute(_at(4, "21:00"))
	assert_eq(_mood("horst"), before, "Ноя не добивают")
	assert_true((DramaState.of().drama["held"] as Array).has("p_strong"), "отложен, не отменён")
	WorldState.noah_wounds = 0
	Drama.on_minute(_at(5, "00:01"))
	assert_true(DramaState.of().drama["plan"].has([_at(5, "21:00"), "p_strong"]), "в передышке нового цикла")


func test_false_condition_returns_piece_to_pool() -> void:
	DramaState.of().drama = {"cycle": 2, "notice": 0, "plan": [[_at(9, "11:00"), "p_drunk"]], "held": [], "done": []}
	Drama.on_minute(_at(9, "11:00"))
	assert_false((DramaState.of().drama["done"] as Array).has("p_drunk"), "не случился — снова в выборе")


func test_bad_data_is_an_error() -> void:
	var bad_cycle: Dictionary = DRAMA.duplicate(true)
	bad_cycle["cycle_days"] = 3
	assert_gt(_use(bad_cycle, PIECES).size(), 0, "цикл короче 4 дней")
	assert_gt(_use(DRAMA, [{"id": "x", "at": "d1 10:00", "piece": {"strength": "light", "time": "10:00"}}]).size(), 0,
			"кусок с жёстким временем")
	assert_gt(_use(DRAMA, [{"id": "x", "piece": {"strength": "huge", "time": "10:00"}}]).size(), 0, "сила")
	assert_gt(_use({}, [{"id": "x", "piece": {"strength": "light", "time": "10:00"}}]).size(), 0, "куски без drama.json")
