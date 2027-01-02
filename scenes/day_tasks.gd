class_name DayTasks
extends RefCounted
## Время и дела на экране. Всё состояние показа живёт в сцене, мир и запись команд не меняются.

const CONFIRM: String = "Ещё один щелчок — бросить дело."
const STOPS: Dictionary = {
	"noise": "Шум.", "noticed": "На меня смотрят.", "heard": "Рядом говорят.",
	"shooed": "Меня окликнули.", "alarm": "Тревога.", "caught": "Меня поймали.",
	"combat": "Начался бой.", "collapse": "Свалился с ног.", "command": "Остановился.",
	"done": "Поручение окончено.",
	"tired": "Ноги не держат. Лечь бы."
}
const PARTS: Dictionary = {
	"morning": "утро", "noon": "день", "evening": "вечер", "night": "ночь", "deep_night": "глухая ночь"
}
## То же — ответом на «когда».
const PARTS_WHEN: Dictionary = {
	"morning": "утром", "noon": "днём", "evening": "вечером", "night": "ночью", "deep_night": "глухой ночью"
}

var words: Dictionary = ArcData.load_json("res://data/errands.json")
var warned: String = ""
var edge_seen: bool = false
var _busy_until: int = 0
var _duration: int = 0
var confirming: bool = false


## Солнце и месяц проходят одну дугу за сутки. Засечки — начала частей дня по игровым часам.
class DayArc extends Label:
	const START: float = -2.45
	const END: float = -PI - START
	const CENTER: Vector2 = Vector2(78, 98)
	const RADIUS: float = 83.0
	var _step: int = -1

	func _init() -> void:
		anchor_left = 1.0
		anchor_right = 1.0
		offset_left = -162
		offset_right = -6
		offset_top = 6
		offset_bottom = 67
		mouse_filter = Control.MOUSE_FILTER_STOP

	func set_step(step: int) -> void:
		if _step != step:
			_step = step
			queue_redraw()

	static func marker(step: int) -> Vector2:
		var fraction: float = float(step % Clock.STEPS_PER_DAY) / Clock.STEPS_PER_DAY
		return CENTER + Vector2.from_angle(lerpf(START, END, fraction)) * RADIUS

	func _draw() -> void:
		if _step < 0:
			return
		var rim: Color = Color("e8cc93")
		var engraving: Color = Color("e7c480d3")
		draw_arc(CENTER, RADIUS - 9, START, END, 64, engraving, 0.9, true)
		for i: int in 49:
			var tick: Vector2 = Vector2.from_angle(lerpf(START,END,i / 48.0))
			draw_line(CENTER + tick*(RADIUS-8), CENTER + tick*(RADIUS-(3 if i%4 == 0 else 6)), engraving,1,true)
		draw_arc(CENTER, RADIUS, START, END, 64, Color("171621dd"), 5.0, true)
		draw_arc(CENTER, RADIUS, START, END, 64, rim, 1.5, true)
		for hour: int in Clock.DAY_PART_STARTS:
			var v: Vector2 = Vector2.from_angle(lerpf(START, END, hour / 24.0))
			draw_line(CENTER + v * (RADIUS - 4), CENTER + v * (RADIUS + 4), rim, 2, true)
		var p: Vector2 = marker(_step)
		var ink: Color = Color("191926")
		draw_circle(p, 13, ink, true, -1, true)
		draw_circle(p, 13, rim, false, 1, true)
		if Clock.is_daylight(_step):
			var gold: Color = Color("ffcf62")
			draw_circle(p, 6, gold, true, -1, true)
			for i: int in range(8):
				var ray: Vector2 = Vector2.from_angle(i * TAU / 8)
				draw_line(p + ray * 8, p + ray * 11, gold, 1.5, true)
		else:
			draw_circle(p, 9, Color("c6dcff"), true, -1, true)
			draw_circle(p + Vector2(4, -3), 7.5, ink, true, -1, true)


static func stop_words(reason: String, step: int) -> String:
	if reason == "waited":
		return "Дождался: " + str(PARTS[Clock.day_part(step)])
	if reason == "errand":
		var what: String = str(Errands.current().get("text", ""))
		return "Зовут: %s." % (what.left(1).to_lower() + what.substr(1)) if what != "" else ""
	return str(STOPS.get(reason, ""))


func update_errand(label: Label) -> void:
	var e: Dictionary = Errands.current()
	var orders: String = "\n".join(Orders.open_texts())  # приказ из события (#561)
	if e.is_empty() or Troubles.task() != "" or orders != "" and str(WorldState.errand["status"]) != "active":
		label.text = orders
		label.tooltip_text = ""
		warned = ""
		return
	var zone: String = str(e["target"])
	label.tooltip_text = str(ArcData.zones()[zone].get("label", ""))
	var state: Dictionary = WorldState.errand
	var suffix: String = ""
	if state["status"] != "active":
		suffix = str(words[state["status"]])
	elif Errands.bringing():
		suffix = str(e["bring"]["text"])
	elif int(state["stay"]) > 0 and Rules.in_zone(WorldState.noah_cell(), zone):
		suffix = str(words["stay"])
	elif int(state["away"]) * 4 >= Errands.abandon_steps * 3:
		var giver: String = str(e["giver"])
		suffix = str(words["warning"]).replace("{name}", ArcData.npc_name(giver)) \
				if giver != "" else str(words["warning_without_name"])
		if warned != str(e["id"]):
			warned = str(e["id"])
			Thoughts.push("errand_warning", suffix.left(1).to_upper() + suffix.substr(1) + ".")
	elif int(state["away"]) > 0 or int(state["stay"]) > 0:
		suffix = str(words["away"])
	label.text = "Поручение: " + str(e["text"]) + (" — " + suffix if suffix != "" else "")


## Длительность фиксируется при начале дела. Переключение Ctrl посреди дела её не меняет.
func progress() -> float:
	if WorldState.busy_action == "":
		_busy_until = 0
		confirming = false
		return 0.0
	var left: int = WorldState.busy_until - WorldState.step
	if _busy_until != WorldState.busy_until:
		_busy_until = WorldState.busy_until
		confirming = false
		var base: int = int(Actions.actions[WorldState.busy_action]["duration"])
		_duration = maxi(1, base * (2 if WorldState.sneak or left > base else 1))
	return clampf(1.0 - float(left) / _duration, 0.0, 1.0)


func portrait_tint(base: Color, on_edge: bool, page_open: bool, seconds: float) -> Color:
	if not on_edge:
		edge_seen = false
		return base
	if page_open:
		edge_seen = true
	if edge_seen:
		return base
	var pulse: float = (1.0 - cos(seconds * TAU)) * 0.5
	return base * Color.WHITE.lerp(Color("ff7878"), pulse)


## Время на слайдах памяти и при начале игры. Длинные арки сохраняют номер дня.
## День арки словами (#261): до десятого — «первый»… «десятый», дальше номером («12-й»). Арка длится
## недели, поэтому день после пятого не застревает.
static func day_words(day: int) -> String:
	var names: Array[String] = ["первый", "второй", "третий", "четвёртый", "пятый", "шестой", "седьмой",
			"восьмой", "девятый", "десятый"]
	return names[day - 1] if day >= 1 and day <= names.size() else "%d-й" % maxi(day, 1)


## Когда: «утром второго дня» (#514).
static func wake_words(step: int) -> String:
	var part: String = Clock.day_part(step)
	return moment_words(step).replace(str(PARTS[part]), str(PARTS_WHEN[part]))


static func moment_words(step: int) -> String:
	var part: String = PARTS[Clock.day_part(step)]
	var day: int = int(Clock.step_to_time(step)["day"])
	var days: Array[String] = ["первого", "второго", "третьего", "четвёртого", "пятого",
			"шестого", "седьмого", "восьмого", "девятого", "десятого"]
	if day > days.size():
		return "%s %d-го дня" % [part, day]
	return "%s %s дня" % [part, days[day - 1]]
