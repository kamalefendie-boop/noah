class_name Settings
## Настройки игрока (не сохранение и не мир): лежат в user://settings.json и переживают новую игру.
## Настройки показа, управления и тестовой сборки не входят в состояние мира.

const PATH: String = "user://settings.json"

## «Медленная стрелка» в мини-игре броска и хватки: вдвое медленнее, ширина полосы та же
## (раздел 15, «Бросок ножа»; решено 10 декабря 2026). По умолчанию выключена.
static var slow_needle: bool = false
## Знак ранения под фигурой при наведении. По умолчанию — засечки.
static var wound_drops: bool = false
## Клавиша переключателя «точный бросок» (ревью избыточности B9: Shift — только бег). Имя клавиши,
## как в OS.find_keycode_from_string; по умолчанию E.
static var precise_key: String = "E"
## Ходьба на WASD вне боя (очередь «Управление: слежка и WASD»): клик по клетке работает всегда;
## по умолчанию выключено, переключает F6. Клавиши шлют те же команды move:x,y на соседнюю клетку.
static var wasd: bool = false
## «Спокойный флешбек» (раздел 5, «Подача смерти и возврата»; ux U29): кадры дольше, без рваной
## нарезки, переходы плавные. По умолчанию выключен, переключает F5.
static var calm_flashback: bool = false
## «Прощающий режим» (каркас, раздел 5; #119): после конца арки можно откатиться на неделю.
## По умолчанию выключен.
static var forgiving: bool = false
## «Тестовая сборка»: второй предел не кончает арку. Не настройка игрока (решение автора 17.12, аудит В10):
## включается при запуске — метка `test_build` (Debug → Customize Run Instances → Feature Tags или
## экспорт) или аргумент `-- --test-build`. Поле — только для тестов, файл настроек его не читает.
static var test_build: bool = false
const TEST_BUILD_ARG: String = "--test-build"
## Плавный сдвиг камеры по взгляду. Shift + Home переключает его.
static var camera_lead: bool = true
static var _loaded: bool = false
static var _path: String = PATH
## Подписи клавиш гаснут по отдельности после трёх использований, в том числе в разных жизнях.
const HINT_USES: int = 3
static var _uses: Dictionary = {}


static func load_once() -> void:
	if not _loaded:
		load_from(PATH)


## В тестах настройки, как и сохранение, лежат отдельно от настоящих.
static func load_from(path: String) -> void:
	_path = path
	_loaded = true
	var data: Dictionary = {}
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			data = parsed
	slow_needle = bool(data.get("slow_needle", false))
	wound_drops = data.get("wound_drops") is bool and data["wound_drops"]
	precise_key = str(data.get("precise_key", "E"))
	wasd = bool(data.get("wasd", false))
	calm_flashback = bool(data.get("calm_flashback", false))
	forgiving = data.get("forgiving") is bool and data["forgiving"]
	test_build = false  # из файла не читается (В10); старая строка test_build в settings.json ничего не включает
	camera_lead = bool(data.get("camera_lead", true))
	_uses = data["uses"] if data.get("uses") is Dictionary else {}


## Записать настройки — в файл, из которого они прочитаны (тесты — в свой), или в path.
static func save(path: String = "") -> void:
	var f: FileAccess = FileAccess.open(path if path != "" else _path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"slow_needle": slow_needle, "precise_key": precise_key,
			"wound_drops": wound_drops,
			"wasd": wasd, "calm_flashback": calm_flashback, "forgiving": forgiving,
			"camera_lead": camera_lead, "uses": _uses}, "\t"))
	f.close()


static func test_build_on() -> bool:
	return test_build or OS.has_feature("test_build") or OS.get_cmdline_user_args().has(TEST_BUILD_ARG)


static func needs_hint(key: String) -> bool:
	load_once()
	return int(_uses.get(key, 0)) < HINT_USES


static func used(key: String) -> void:
	if needs_hint(key):
		_uses[key] = int(_uses.get(key, 0)) + 1
		save()


## Скорость стрелки (радианы фазы в секунду): обычная 4, медленная — вдвое меньше.
static func needle_speed() -> float:
	load_once()
	return 2.0 if slow_needle else 4.0


static func wasd_on() -> bool:
	load_once()
	return wasd


static func forgiving_on() -> bool:
	load_once()
	return forgiving


static func calm_flashback_on() -> bool:
	load_once()
	return calm_flashback


## Клавиша точного броска (Key). Неизвестное имя — E.
static func precise_keycode() -> Key:
	load_once()
	var k: Key = OS.find_keycode_from_string(precise_key)
	return k if k != KEY_NONE else KEY_E
