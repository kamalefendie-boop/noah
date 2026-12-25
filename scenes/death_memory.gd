extends RefCounted
## Воспоминание идёт один к одному со съёмкой, без замедлений (решение автора 25.12.2026).
## До удара держим только скользящее окно в памяти.
var frames: Array[Dictionary] = []
var clock: float = 0.0
var due: float = 0.0
var lead: float = 0.0
var impact: float = 0.0
var finish: float = 0.0
var duration: float = 0.0
var _config: Dictionary


func _init(config: Dictionary) -> void:
	_config = config


func reset() -> void:
	frames.clear()
	clock = 0.0
	due = 0.0


func tick(delta: float) -> bool:
	clock += delta
	while not frames.is_empty() and clock - float(frames[0].at) > float(_config.history):
		frames.pop_front()
	if clock + 0.00001 < due:
		return false
	var fps: float = float(_config.fps)
	due = (floorf(clock * fps + 0.00001) + 1.0) / fps
	return true


func push(img: Image) -> void:
	if img != null and not img.is_empty():
		frames.append({"at": clock, "image": img})


## Префикс p сортируется перед t. Пишем понемногу по ходу падения, не при каждом шаге игры.
func flush_one(dir: String) -> String:
	if frames.is_empty():
		return ""
	var sample: Dictionary = frames.pop_front()
	var ms: int = roundi(1000.0 * (float(_config.history) + float(sample.at) - clock))
	var path: String = "%sp%07d.jpg" % [dir, maxi(0, ms)]
	return path if (sample.image as Image).save_jpg(path, DeathShow.JPG) == OK else ""


## Секунды клипа относительно удара. Короткая жизнь и пропущенные кадры сохраняют порядок.
func edit(paths: Array[String]) -> Array[float]:
	var times: Array[float] = []
	if paths.size() < 2 or not paths[0].get_file().begins_with("p"):
		return []
	var last: float = -INF
	for path: String in paths:
		var stamp: String = path.get_file().get_basename()
		if stamp.length() != 8 or stamp[0] not in ["p", "t"] or not stamp.substr(1).is_valid_int():
			return []
		var t: float = float(stamp.substr(1).to_int()) / 1000.0
		if stamp[0] == "p":
			t -= float(_config.history)
		if t < last or t < -float(_config.history) or t > float(_config.max_source):
			return []
		if t == last:
			t += 0.0001
		times.append(t)
		last = t
	if last <= 0.0 or times[0] >= 0.0:
		return []
	# Из прошлого показываем только миг перед ударом; что было раньше, пролетает на первом кадре.
	lead = minf(-times[0], float(_config.lead))
	impact = lead + minf(float(_config.hit_span), last * 0.25)
	finish = lead + last
	duration = finish + float(_config.hold)
	for i: int in times.size():
		times[i] = maxf(times[i] + lead, 0.00001 * float(i))
	return times


## Сначала всплывает похожий способ смерти, затем тот же исполнитель, затем ближайшая по времени.
static func associations(deaths: Array, n: int, limit: int, count: int) -> Array[int]:
	var result: Array[int] = []
	if count <= 0 or n <= 1 or n > deaths.size():
		return result
	var now: Dictionary = deaths[n - 1]
	for key: String in ["way", "by", ""]:
		var value: String = str(now.get(key, ""))
		if key != "" and value in ["", "unknown"]:
			continue
		for i: int in range(n - 1, maxi(0, n - limit), -1):
			if i in result or (key != "" and str(deaths[i - 1].get(key, "")) != value):
				continue
			result.append(i)
			if result.size() == count:
				return result
	return result

