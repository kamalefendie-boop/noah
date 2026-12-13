class_name CombatHud
extends Control
## Интерфейс боя для игрока (#4 и «Бой рассказывает, что произошло»). Только показ: читает
## WorldState и Combat, в мир не пишет. Здесь — то, что не живёт в Hud: лента боя слева.
##
## Лента (U13): последние строки Combat.tell — три в бою; после боя строки гаснут через
## LINE_SECONDS. Пока идёт ход остальных, строки приходят тогда, когда показ до них доиграл
## (WorldView.said), а не тогда, когда ход посчитан.
##
## Очередь хода — полоска сверху по центру (Combat.queue_view): кто уже сходил, кто сейчас, кто следом;
## свои светлым, враги красноватым.

const LINES: int = 3
## После боя (и вне боя) строка держится столько секунд.
const LINE_SECONDS: float = 7.0
const FONT_SIZE: int = 17

## Вид мира (ставит camp при пересборке): какой боец под курсором (WorldView.sector_uid).
var view: WorldView
var _label: Label
var _hover: Label
var _bar: ZoneBar
var _hover_key: String = ""
var _cursor: Label
var _queue: RichTextLabel
var _queue_key: String = ""
## [текст, сколько секунд осталось]
var _lines: Array[Array] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_top = 0.32
	anchor_bottom = 0.32
	position.x = 16
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", Color(0.93, 0.9, 0.82))
	_label.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04))
	_label.add_theme_constant_override("outline_size", 6)
	add_child(_label)
	_queue = RichTextLabel.new()
	_queue.bbcode_enabled = true
	_queue.fit_content = true
	_queue.scroll_active = false
	_queue.autowrap_mode = TextServer.AUTOWRAP_OFF
	_queue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_queue.add_theme_font_size_override("normal_font_size", 16)
	_queue.add_theme_font_size_override("bold_font_size", 17)
	_queue.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04))
	_queue.add_theme_constant_override("outline_size", 5)
	get_parent().add_child.call_deferred(_queue)
	_hover = Label.new()
	_hover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover.add_theme_font_size_override("font_size", 15)
	_hover.add_theme_color_override("font_color", Color(0.93, 0.9, 0.82))
	_hover.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04))
	_hover.add_theme_constant_override("outline_size", 5)
	get_parent().add_child.call_deferred(_hover)
	_bar = ZoneBar.new()
	get_parent().add_child.call_deferred(_bar)
	_cursor = Label.new()
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.add_theme_font_size_override("font_size", 13)
	_cursor.add_theme_color_override("font_color", Color(0.93, 0.9, 0.82))
	_cursor.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04))
	_cursor.add_theme_constant_override("outline_size", 4)
	_cursor.visible = false
	get_parent().add_child.call_deferred(_cursor)


## Новая строка ленты. Пустую не берём; повтор подряд той же строки — тоже.
func push(text: String) -> void:
	if text == "" or (not _lines.is_empty() and str(_lines[-1][0]) == text):
		return
	_lines.append([text, LINE_SECONDS])
	while _lines.size() > LINES:
		_lines.remove_at(0)
	_redraw()


func clear() -> void:
	_lines.clear()
	_redraw()


## Строки ленты сейчас (для тестов).
func lines() -> Array[String]:
	var out: Array[String] = []
	for l: Array in _lines:
		out.append(str(l[0]))
	return out


## Время идёт только вне боя: в бою последние строки держатся, пока их не сменят новые.
func tick(delta: float, in_combat: bool) -> void:
	if in_combat or _lines.is_empty():
		return
	var changed: bool = false
	for l: Array in _lines:
		l[1] = float(l[1]) - delta
	while not _lines.is_empty() and float(_lines[0][1]) <= 0.0:
		_lines.remove_at(0)
		changed = true
	if changed:
		_redraw()


func _process(delta: float) -> void:
	tick(delta, not WorldState.combat.is_empty())
	_refresh_queue()
	_refresh_hover()
	_refresh_cursor()


## Шаги и действие Ноя — у курсора (U15), в его ход.
static func cursor_words(cells: int, acted: bool) -> String:
	return "шагов %d · %s" % [cells, "действие потрачено" if acted else "действие есть"]


func _refresh_cursor() -> void:
	if _cursor == null or not is_instance_valid(_cursor):
		return
	var on: bool = Combat.is_noah_turn() and (view == null or not is_instance_valid(view) or not view.is_playing())
	_cursor.visible = on
	if not on:
		return
	_cursor.text = cursor_words(Combat.noah_cells_left(), bool(WorldState.combat["acted"]))
	_cursor.position = get_viewport().get_mouse_position() + Vector2(18, 14)


## Что даст удар ножом с каждой стороны — словами (сектора удара, #4).
static func blow_words(pv: Dictionary) -> String:
	if pv.is_empty():
		return ""
	var words: Array[String] = ["не возьмёт", "рана", "две раны", "три раны"]
	var parts: Array[String] = []
	for side: String in ["front", "side", "back"]:
		parts.append("%s — %s" % [{"front": "спереди", "side": "сбоку", "back": "сзади"}[side],
				words[clampi(int(pv.get(side, 0)), 0, words.size() - 1)]])
	return "Нож вплотную: " + " · ".join(parts)


## Бросок ножа по бойцу словами (U14б): ширина полосы — та же, что в мини-игре.
static func throw_words(zone: float, sure: bool) -> String:
	if sure or zone < 0.0:
		return "Бросок: наверняка"
	if zone == 0.0:
		return "Бросок: нож не возьмёт"
	return "Бросок: полоса"


func _refresh_hover() -> void:
	if _hover == null or not is_instance_valid(_hover) or _bar == null or not is_instance_valid(_bar):
		return
	var uid: String = view.sector_uid if view != null and is_instance_valid(view) else ""
	var zone: float = Combat.throw_zone(uid) if uid != "" else 0.0
	var key: String = "" if uid == "" else "%s:%s:%d" % [uid, zone, Combat.show_serial]
	if key == _hover_key:
		return
	_hover_key = key
	_hover.visible = uid != ""
	_bar.visible = uid != "" and zone > 0.0 and not Combat.sure_hit()
	if uid == "":
		return
	var lines: Array[String] = [blow_words(Combat.blow_preview(uid))]
	if Combat.can_target_throw(uid, "knife"):
		lines.append(throw_words(zone, Combat.sure_hit()))
		_bar.zone = zone
		_bar.precise = Combat.throw_zone(uid, "precise")
		_bar.queue_redraw()
	else:
		_bar.visible = false
	_hover.text = "\n".join(lines)
	_hover.reset_size()
	var w: float = get_viewport_rect().size.x
	_hover.position = Vector2((w - _hover.size.x) * 0.5, 72.0)
	_bar.position = Vector2((w - ZoneBar.WIDTH) * 0.5 + 60.0, 72.0 + _hover.size.y - 14.0)


## Полоса броска до броска (U14б): вся шкала, зона попадания по центру и узкая «точная» внутри.
class ZoneBar extends Control:
	const WIDTH: float = 120.0
	const HEIGHT: float = 8.0
	var zone: float = 0.0
	var precise: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(WIDTH, HEIGHT)
		visible = false

	func _draw() -> void:
		draw_rect(Rect2(0, 0, WIDTH, HEIGHT), Color(0.1, 0.09, 0.08, 0.8))
		var w: float = WIDTH * clampf(zone, 0.0, 1.0)
		draw_rect(Rect2((WIDTH - w) * 0.5, 0, w, HEIGHT), Color(0.85, 0.75, 0.45))
		var p: float = WIDTH * clampf(precise, 0.0, 1.0)
		if p > 0.0:
			draw_rect(Rect2((WIDTH - p) * 0.5, 0, p, HEIGHT), Color(0.95, 0.5, 0.3))


## Полоска очереди: «Очередь: ~~гоблин~~ · [Ной] · латник». Пересобирается, только когда очередь сменилась.
static func queue_bbcode(view: Array[Dictionary]) -> String:
	if view.is_empty():
		return ""
	var parts: Array[String] = []
	for q: Dictionary in view:
		var color: String = "#e8e2d0" if str(q["side"]) == Combat.CAMP else "#e08a78"
		match str(q["state"]):
			"done":
				parts.append("[color=#7a756c]%s[/color]" % q["name"])
			"now":
				parts.append("[b][color=%s]▸ %s[/color][/b]" % [color, q["name"]])
			_:
				parts.append("[color=%s]%s[/color]" % [color, q["name"]])
	return "Очередь: " + " · ".join(parts)


func _refresh_queue() -> void:
	if _queue == null or not is_instance_valid(_queue):
		return
	var text: String = queue_bbcode(Combat.queue_view())
	if text == _queue_key:
		return
	_queue_key = text
	_queue.text = text
	_queue.visible = text != ""
	_queue.reset_size()
	var w: float = get_viewport_rect().size.x
	_queue.position = Vector2(maxf(0.0, (w - _queue.get_content_width()) * 0.5), 44.0)


func _redraw() -> void:
	_label.text = "\n".join(lines())
