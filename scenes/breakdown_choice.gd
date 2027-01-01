class_name BreakdownChoice
extends PanelContainer
## Выбор глубины срыва (#118; вынесено из hud.gd, #198): окно с одной или двумя точками, куда
## проснуться. Выбор уходит прямо в Development.choose_breakdown. Только интерфейс.

var _box: VBoxContainer
var _font: Font
var _key: String = ""


func _init(font: Font) -> void:
	_font = font
	anchor_left = 0.3
	anchor_top = 0.32
	anchor_right = 0.7
	anchor_bottom = 0.62
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.94)
	sb.set_content_margin_all(14)
	sb.set_corner_radius_all(4)
	add_theme_stylebox_override("panel", sb)
	mouse_force_pass_scroll_events = false
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)
	visible = false


## Перестроить окно, если выбор сменился (Head.breakdown_choice).
func show_choice(choice: Dictionary) -> void:
	var key: String = JSON.stringify(choice)
	if key == _key:
		return
	_key = key
	for ch: Node in _box.get_children():
		ch.queue_free()
	if choice.is_empty():
		return
	_box.add_child(Serif.label(_font, "Больше не могу." if not bool(choice.get("voluntary", false)) else "Хватит.", 22, Color(0.92, 0.78, 0.5), 480.0))
	var cost: String = " Только тяжелее станет." if bool(choice.get("voluntary", false)) else ""
	_box.add_child(Serif.label(_font, "Где проснуться? Всё, что было после, забудется. Останется то, что узнал в трёх жизнях. И руки, и шрамы." + cost, 16, Color(0.82, 0.77, 0.68), 480.0))
	var options: Array = [["near", "Ближе"], ["far", "Глубже"]]
	if str(choice["near"]) == str(choice["far"]):
		options = [["near", "Проснуться"]]
	for o: Array in options:
		var point: String = str(choice[o[0]])
		var b: Button = Button.new()
		b.text = "%s — %s, %s" % [o[1], DayTasks.moment_words(maxi(0, Snapshots.point_step(point))), Snapshots.point_label(point)]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(Development.choose_breakdown.bind(str(o[0])))
		_box.add_child(b)
	# Добровольный срыв можно передумать; от предела стресса — нет.
	if bool(choice.get("voluntary", false)):
		var back: Button = Button.new()
		back.text = "Нет. Ещё раз попробую."
		back.focus_mode = Control.FOCUS_NONE
		back.pressed.connect(Development.cancel_breakdown)
		_box.add_child(back)
