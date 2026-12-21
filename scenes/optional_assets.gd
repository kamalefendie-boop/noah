class_name OptionalAssets
extends RefCounted
## Ресурсы, которых может не быть в репозитории: движения с Fab и Mixamo и печатные текстуры лежат
## только в полной локальной сборке автора (лицензия запрещает их раздавать). Без файла показ
## обходится своими средствами: пустая библиотека, нет клипа — нет и этого движения.

static var _cache: Dictionary = {}


## Ресурс или null, если файла нет.
static func resource(path: String) -> Resource:
	if _cache.has(path):
		return _cache[path]
	var res: Resource = load(path) if ResourceLoader.exists(path) else null
	_cache[path] = res
	return res


## Библиотека движений; без файла — пустая (has_animation даёт false).
static func library(path: String) -> AnimationLibrary:
	var lib: AnimationLibrary = resource(path) as AnimationLibrary
	if lib == null:
		lib = AnimationLibrary.new()
		_cache[path] = lib
	return lib


## Есть ли в репозитории файл с движениями (для тестов, которым он нужен).
static func present(path: String) -> bool:
	return ResourceLoader.exists(path)
