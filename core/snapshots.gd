class_name Snapshots
extends RefCounted
## Откуда берётся снимок точки возврата (раздел 5, «Снимки при вариантах»).
## Сочетание вариантов по умолчанию — снимки из данных арки (как раньше, тест 2).
## Другие сочетания — снимки собираются тем же пассивным прогоном и кладутся в кэш
## user://snapshots/<арка>_<ключ>.json; ключ — от выбора вариантов и данных арки.
## Пропал кэш — собираются заново, результат тот же. Память дара в снимки не входит.

const DEFAULT_CACHE_DIR: String = "user://snapshots/"

static var cache_dir: String = DEFAULT_CACHE_DIR
## Собранные в этой сессии наборы: ключ -> {точка -> снимок}.
static var _built: Dictionary = {}
static var _data_hash: Dictionary = {}


static func clear() -> void:
	_built = {}
	_data_hash = {}


## Код точки-пробуждения: «w:<шаг>» (#117).
const WAKE_PREFIX: String = "w:"


static func is_wake(point_id: String) -> bool:
	return point_id.begins_with(WAKE_PREFIX)


## Снимок точки (копия, можно менять): пробуждение этой жизни — из Head.wakes; каноническая
## точка (начало арки, пути, тесты) — для вариантов текущего прохождения.
static func for_point(point_id: String) -> Dictionary:
	if is_wake(point_id):
		return (Head.wake_record(point_id).get("world", {}) as Dictionary).duplicate(true)
	if Variants.is_default(Head.variants):
		return ArcData.snapshot(point_id)
	var snaps: Dictionary = _set_for(Head.variants)
	var snap: Dictionary = snaps.get(point_id, {})
	return snap.duplicate(true)


## Шаг мира точки (-1 — нет такой).
static func point_step(point_id: String) -> int:
	if is_wake(point_id):
		var w: Dictionary = Head.wake_record(point_id)
		return int(w["step"]) if not w.is_empty() else -1
	for p: Dictionary in ArcData.return_points():
		if p["id"] == point_id:
			return int(p["step"])
	return -1


## Подпись точки для игрока: у канонической — из данных, у пробуждения — «после сна».
const WAKE_LABEL: String = "после сна"


static func point_label(point_id: String) -> String:
	if is_wake(point_id):
		return WAKE_LABEL
	return str(ArcData.point(point_id).get("label", ""))


## Убедиться, что снимки для вариантов есть (при новой игре — сразу, а не при первой смерти).
static func prepare(chosen: Dictionary) -> void:
	if not Variants.is_default(chosen):
		_set_for(chosen)


static func key_for(chosen: Dictionary) -> String:
	return ("%s|%s" % [JSON.stringify(chosen, "", true), _arc_hash()]).sha256_text().substr(0, 16)


static func _set_for(chosen: Dictionary) -> Dictionary:
	var key: String = key_for(chosen)
	if _built.has(key):
		return _built[key]
	var path: String = cache_dir + "%s_%s.json" % [ArcData.arc_id(), key]
	var cached: Dictionary = SaveFile.read(path)
	if cached.get("key", "") == key:
		_built[key] = cached["snapshots"]
		return _built[key]
	var result: Dictionary = SnapshotBuilder.build_preserving(chosen)
	var errors: Array = result["errors"]
	for e: Variant in errors:
		push_error("Снимки для вариантов не собраны: %s" % e)
	_built[key] = result["snapshots"]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(cache_dir))
	SaveFile.write(path, {"key": key, "variants": chosen, "snapshots": result["snapshots"]})
	return _built[key]


## Хеш всех файлов данных арки, вместе со снимками по умолчанию: меняются данные — меняется
## ключ кэша; меняется формат мира в коде — снимки по умолчанию пересобирают, и кэш тоже устаревает.
static func _arc_hash() -> String:
	var arc: String = ArcData.arc_id()
	if _data_hash.has(arc):
		return _data_hash[arc]
	var parts: PackedStringArray = []
	for f: String in _files(ArcData.dir()):
		parts.append(f + "\n" + FileAccess.get_file_as_string(f))
	var h: String = "\n".join(parts).sha256_text()
	_data_hash[arc] = h
	return h


static func _files(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".json") or f.ends_with(".dialogue"):
			out.append(dir_path + f)
	for d: String in dir.get_directories():
		out.append_array(_files(dir_path + d + "/"))
	out.sort()
	return out
