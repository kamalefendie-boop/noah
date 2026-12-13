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

var _label: Label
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
