extends Node
## Игровое время и перевод реального времени в шаги мира.
## Номер шага хранится только в WorldState; Clock его не дублирует.
## Шаг 0 = д1 00:00. 8 шагов на игровую минуту, 11 520 на игровой день.

const STEPS_PER_MINUTE: int = 8
const MINUTES_PER_DAY: int = 1440
const STEPS_PER_HOUR: int = STEPS_PER_MINUTE * 60
const STEPS_PER_DAY: int = STEPS_PER_MINUTE * MINUTES_PER_DAY
const DAY_REAL_SECONDS: float = 1080.0  # игровой день = 18 минут реального времени
const STEPS_PER_SECOND: float = float(STEPS_PER_DAY) / DAY_REAL_SECONDS  # 10,67
const MAX_STEPS_PER_FRAME: int = 200

## Сцена лагеря включает ход времени. В тестах выключено: шаги идут только через advance().
var running: bool = false
## Часы, с которых начинаются части дня (day_part).
const DAY_PART_STARTS: Array[int] = [2, 5, 11, 17, 22]
var speed: int = 1  # 1, 5 (автопоручение) или 20 (ожидание)
var paused: bool = false
## Накопленная доля следующего шага (0..1). Нужна и для плавного движения фигурок.
var fraction: float = 0.0


func reset() -> void:
	running = false
	speed = 1
	paused = false
	fraction = 0.0


func _process(delta: float) -> void:
	if not running or paused:
		return
	fraction += delta * STEPS_PER_SECOND * float(speed)
	var n: int = floori(fraction)
	if n <= 0:
		return
	fraction -= float(n)
	if n > MAX_STEPS_PER_FRAME:
		n = MAX_STEPS_PER_FRAME
		fraction = 0.0
	advance(n)


## Сделать до n шагов мира. После смерти в этом кадре шагов больше нет.
## Возвращает число сделанных шагов.
func advance(n: int) -> int:
	var done: int = 0
	var life_before: int = Head.life
	while done < n and WorldState.arc_outcome == "":
		World.step()
		done += 1
		if Head.life != life_before:
			fraction = 0.0
			break
	return done


# --- перевод времени ------------------------------------------------------

func time_to_step(day: int, hour: int, minute: int) -> int:
	return (day - 1) * STEPS_PER_DAY + (hour * 60 + minute) * STEPS_PER_MINUTE


## Шаг -> {day, hour, minute}. День считается с 1.
func step_to_time(step: int) -> Dictionary:
	var day: int = _idiv(step, STEPS_PER_DAY) + 1
	var minute_of_day: int = _idiv(step % STEPS_PER_DAY, STEPS_PER_MINUTE)
	return {"day": day, "hour": _idiv(minute_of_day, 60), "minute": minute_of_day % 60}


## «д1 19:00»
func format_step(step: int) -> String:
	var t: Dictionary = step_to_time(step)
	return "д%d %02d:%02d" % [int(t["day"]), int(t["hour"]), int(t["minute"])]


## Обратно из «d1 19:00» (так время пишется в данных арки; «д1 19:00» тоже понимается).
## Если не разобрать — -1.
func try_parse_time(text: String) -> int:
	var re: RegEx = RegEx.create_from_string("^[dд](\\d+)\\s+(\\d{1,2}):(\\d{2})$")
	var m: RegExMatch = re.search(text.strip_edges())
	if m == null:
		return -1
	var hour: int = m.get_string(2).to_int()
	var minute: int = m.get_string(3).to_int()
	if hour > 23 or minute > 59 or m.get_string(1).to_int() < 1:
		return -1
	return time_to_step(m.get_string(1).to_int(), hour, minute)


func parse_time(text: String) -> int:
	var s: int = try_parse_time(text)
	if s < 0:
		push_error("Clock: не разобрать время «%s», нужно «dN ЧЧ:ММ»" % text)
		return 0
	return s


## Часть дня (раздел 6): утро 05–11, полдень 11–17, вечер 17–22, ночь 22–02, глухая ночь 02–05.
func day_part(step: int) -> String:
	var hour: int = int(step_to_time(step)["hour"])
	if hour >= 5 and hour < 11:
		return "morning"
	if hour >= 11 and hour < 17:
		return "noon"
	if hour >= 17 and hour < 22:
		return "evening"
	if hour >= 22 or hour < 2:
		return "night"
	return "deep_night"


## Шаг начала следующей части дня (строго позже step): границы 02, 05, 11, 17, 22.
func next_day_part_step(step: int) -> int:
	var day: int = int(step_to_time(step)["day"])
	for d: int in [day, day + 1]:
		for hour: int in DAY_PART_STARTS:
			var at: int = time_to_step(d, hour, 0)
			if at > step:
				return at
	return step + STEPS_PER_DAY


## Светло ли (для дальности взгляда): с 06:00 до 20:00.
func is_daylight(step: int) -> bool:
	var hour: int = int(step_to_time(step)["hour"])
	return hour >= 6 and hour < 20


func _idiv(a: int, b: int) -> int:
	@warning_ignore("integer_division")
	return a / b
