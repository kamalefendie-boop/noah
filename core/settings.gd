class_name Settings
## Настройки игрока (не сохранение и не мир): лежат в user://settings.json и переживают новую игру.
## Мир от них не зависит — только показ.

const PATH: String = "user://settings.json"

## «Медленная стрелка» в мини-игре броска и хватки: вдвое медленнее, ширина полосы та же
## (раздел 15, «Бросок ножа»; решено 10 декабря 2026). По умолчанию выключена.
static var slow_needle: bool = false
static var _loaded: bool = false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var text: String = FileAccess.get_file_as_string(PATH)
	var data: Variant = JSON.parse_string(text)
	if data is Dictionary:
		slow_needle = bool((data as Dictionary).get("slow_needle", false))


static func save() -> void:
	var f: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"slow_needle": slow_needle}, "\t"))
	f.close()


## Скорость стрелки (радианы фазы в секунду): обычная 4, медленная — вдвое меньше.
static func needle_speed() -> float:
	load_once()
	return 2.0 if slow_needle else 4.0
