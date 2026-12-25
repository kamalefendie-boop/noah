class_name Settings
## Настройки игрока (не сохранение и не мир): лежат в user://settings.json и переживают новую игру.
## Настройки показа, управления и тестовой сборки не входят в состояние мира.

const PATH: String = "user://settings.json"

## «Медленная стрелка» в мини-игре броска и хватки: вдвое медленнее, ширина полосы та же
## (раздел 15, «Бросок ножа»; решено 10 декабря 2026). По умолчанию выключена.
const TEXT_SIZES: Array[int] = [100, 115, 130]
static var text_percent: int = 100


static func reading_size(base: int) -> int:
	return roundi(float(base) * text_percent / 100.0)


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
## Сдвиг камеры по взгляду. По умолчанию выключен (решение автора 23.12.2026, #503: раздражает), включает
## Shift+Home. Ключ в файле новый: прежнее «включено» стояло у всех само и ничего не значит.
static var camera_lead: bool = false
static var wound_shake: bool = true

# --- звук, графика, экран, монитор (#328; решение автора 18.12) ---------------------------------
## Шины звука (default_bus_layout.tres) и их подписи; громкость — доля 0..1.
const BUSES: Array[String] = ["Master", "Music", "Effects", "Ambience", "Voices"]
const DEFAULT_MASTER := 0.65
## Прежнее значение по умолчанию (до 23.12.2026): в профилях микса 1 оно стоит само — поднимаем (#515).
const OLD_DEFAULT_MASTER := 0.25
## Версия микса в settings.json: 2 — общая громкость по умолчанию 65 %.
const MIX_VERSION := 2
static var volume: Dictionary = {"Master": DEFAULT_MASTER, "Music": 0.8, "Effects": 1.0, "Ambience": 0.8, "Voices": 1.0}
## Звук, когда окно игры не в фокусе.
static var sound_unfocused: bool = true
## «Моно» (#576): каждое ухо слышит всё — для одного наушника. Стороны пропадают, расстояние остаётся.
static var mono: bool = false
## Сглаживание: 0 — выкл, 2 или 4 — MSAA.
static var msaa: int = 2
## Тени: off, low, high.
static var shadows: String = "high"
## Доля разрешения 3D-картинки (интерфейс всегда чёткий): 0.5, 0.75, 1.0.
static var render_scale: float = 1.0
## Режим окна: windowed, fullscreen, borderless.
static var window_mode: String = DEFAULT_MODE
## Размер окна в оконном режиме, «ширинаxвысота».
static var window_size: String = "1280x720"
static var vsync: bool = true
## Предел кадров в секунду, 0 — без предела.
static var max_fps: int = 0
## Краткий монитор производительности в углу экрана.
static var perf_monitor: bool = false
## «Бумага и цвет» (#371): общий слой палитры и бумажного зерна поверх всей игры (GradeLayer).
static var paper_grade: bool = true
## Пролог уже пройден хоть раз (#333): «Новая игра» спрашивает — с пролога или сразу в лагерь.
static var prologue_seen: bool = false
## Пауза, когда окно игры теряет фокус (#348): мир не идёт, пока игрок в другом окне. По умолчанию вкл.
static var pause_unfocused: bool = true
## Ход Ноя кончается сам, когда не осталось ни шагов, ни действия (#511). По умолчанию вкл.
static var auto_end_turn: bool = true
const MSAA_CHOICES: Array[int] = [0, 2, 4]
const SHADOW_CHOICES: Array[String] = ["off", "low", "high"]
const SCALE_CHOICES: Array[float] = [0.5, 0.75, 1.0]
const MODE_CHOICES: Array[String] = ["windowed", "fullscreen", "borderless"]
## Первый запуск — окно без рамки во весь экран (#343): на большом мониторе игра не открывается маленьким окном.
const DEFAULT_MODE: String = "borderless"
const SIZE_CHOICES: Array[String] = ["1152x648", "1280x720", "1600x900", "1920x1080"]
const FPS_CHOICES: Array[int] = [0, 30, 60, 120, 144]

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
	text_percent = int(_pick(data.get("text_percent"), TEXT_SIZES, 100))
	slow_needle = bool(data.get("slow_needle", false))
	wound_drops = data.get("wound_drops") is bool and data["wound_drops"]
	precise_key = str(data.get("precise_key", "E"))
	wasd = bool(data.get("wasd", false))
	calm_flashback = bool(data.get("calm_flashback", false))
	forgiving = data.get("forgiving") is bool and data["forgiving"]
	test_build = false  # из файла не читается (В10); старая строка test_build в settings.json ничего не включает
	camera_lead = bool(data.get("camera_lead_on", false))
	wound_shake = not (data.get("wound_shake") is bool) or data["wound_shake"]
	_uses = data["uses"] if data.get("uses") is Dictionary else {}
	var vol: Dictionary = data["volume"] if data.get("volume") is Dictionary else {}
	for bus: String in BUSES:
		var v: Variant = vol.get(bus)
		volume[bus] = clampf(float(v), 0.0, 1.0) if v is float or v is int else _default_volume(bus)
	# Старый профиль с громким миксом. После сохранения выбор игрока имеет приоритет.
	if not data.has("mix_version") and vol.has("Master") and (vol.Master is float or vol.Master is int) and float(vol.Master) <= 1.:
		volume.Master = minf(volume.Master, DEFAULT_MASTER)
	# Микс 1: 25 % общей громкости проставлялись сами (по умолчанию или срезом старого профиля) —
	# поднимаем до нового значения. Другое число — выбор игрока, его не трогаем (#515).
	var mix: Variant = data.get("mix_version")
	if (mix is float or mix is int) and int(mix) < MIX_VERSION and is_equal_approx(float(volume.Master), OLD_DEFAULT_MASTER):
		volume.Master = DEFAULT_MASTER
	sound_unfocused = not (data.get("sound_unfocused") is bool) or data["sound_unfocused"]
	mono = data.get("mono") is bool and data["mono"]
	msaa = _pick(data.get("msaa"), MSAA_CHOICES, 2)
	shadows = _pick(data.get("shadows"), SHADOW_CHOICES, "high")
	render_scale = _pick(data.get("render_scale"), SCALE_CHOICES, 1.0)
	window_mode = _pick(data.get("window_mode"), MODE_CHOICES, DEFAULT_MODE)
	window_size = _pick(data.get("window_size"), SIZE_CHOICES, "1280x720")
	vsync = not (data.get("vsync") is bool) or data["vsync"]
	max_fps = _pick(data.get("max_fps"), FPS_CHOICES, 0)
	perf_monitor = data.get("perf_monitor") is bool and data["perf_monitor"]
	paper_grade = not (data.get("paper_grade") is bool) or data["paper_grade"]
	prologue_seen = data.get("prologue_seen") is bool and data["prologue_seen"]
	pause_unfocused = not (data.get("pause_unfocused") is bool) or data["pause_unfocused"]
	auto_end_turn = not (data.get("auto_end_turn") is bool) or data["auto_end_turn"]


## «Сбросить настройки» (#343): все настройки игрока — по умолчанию; счётчики подсказок и отметка
## «пролог пройден» не настройки — остаются. Записывается сразу.
static func reset() -> void:
	var uses: Dictionary = _uses
	var seen: bool = prologue_seen
	var path: String = _path
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("{}")
		f.close()
	load_from(path)
	_uses = uses
	prologue_seen = seen
	save()


## Записать настройки — в файл, из которого они прочитаны (тесты — в свой), или в path.
static func save(path: String = "") -> void:
	var f: FileAccess = FileAccess.open(path if path != "" else _path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"text_percent": text_percent, "slow_needle": slow_needle, "precise_key": precise_key,
			"wound_drops": wound_drops, "wound_shake": wound_shake,
			"wasd": wasd, "calm_flashback": calm_flashback, "forgiving": forgiving,
			"camera_lead_on": camera_lead, "uses": _uses, "prologue_seen": prologue_seen, "pause_unfocused": pause_unfocused, "auto_end_turn": auto_end_turn, "volume": volume, "mix_version": MIX_VERSION, "sound_unfocused": sound_unfocused, "mono": mono,
			"msaa": msaa, "shadows": shadows, "render_scale": render_scale, "window_mode": window_mode,
			"window_size": window_size, "vsync": vsync, "max_fps": max_fps, "perf_monitor": perf_monitor, "paper_grade": paper_grade}, "\t"))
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


## Выучено сразу: одного раза достаточно (подсказки к знакам, #599).
static func learned(key: String) -> void:
	if needs_hint(key):
		_uses[key] = HINT_USES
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
	return k if k not in [KEY_NONE, KEY_5, KEY_HOME] else KEY_E


static func _default_volume(bus: String) -> float:
	if bus == "Master":
		return DEFAULT_MASTER
	return 0.8 if bus in ["Music", "Ambience"] else 1.0


## Значение из файла — только из списка вариантов (числа JSON — float), иначе по умолчанию.
static func _pick(value: Variant, choices: Array, fallback: Variant) -> Variant:
	for c: Variant in choices:
		if (value is float or value is int) and (c is float or c is int) and is_equal_approx(float(value), float(c)):
			return c
		if value is String and c is String and value == c:
			return c
	return fallback


## Размер окна числами.
static func window_size_vec() -> Vector2i:
	var parts: PackedStringArray = window_size.split("x")
	return Vector2i(int(parts[0]), int(parts[1])) if parts.size() == 2 else Vector2i(1280, 720)
