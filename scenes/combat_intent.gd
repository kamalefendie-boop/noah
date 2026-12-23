class_name CombatIntent
extends Control
## Щелчок, сделанный во время показа, и ответ на щелчок (#511). Пока играет чужой ход или шаг самого
## Ноя, команда ждёт здесь; показ кончился — MainScene проверяет её заново и отправляет. В мир и в
## запись попадает только сама команда.
const Marks = preload("res://scenes/battle_marks.gd")
const PULSE: float = 0.38
const NOTE: float = 1.5

enum Kind { NONE, MOVE, TARGET, STAB, FALLEN, END, PICK }

var view: WorldView
var kind: Kind = Kind.NONE
var cell: Vector2i = Vector2i(-1, -1)
var uid: String = ""
var part: String = "body"
var fallen: int = -1
var _pulses: Array[Dictionary] = []
var _note: String = ""
var _note_cell: Vector2i = Vector2i(-1, -1)
var _note_left: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func waiting() -> bool:
	return kind != Kind.NONE


func hold(what: Kind, at: Vector2i = Vector2i(-1, -1), who: String = "", where: String = "body", body: int = -1) -> void:
	kind = what
	cell = at
	uid = who
	part = where
	fallen = body
	queue_redraw()


func drop() -> void:
	if kind != Kind.NONE:
		kind = Kind.NONE
		queue_redraw()


## Отдать команду и забыть её.
func take() -> Dictionary:
	var out: Dictionary = {"kind": kind, "cell": cell, "uid": uid, "part": part, "fallen": fallen}
	drop()
	return out


## Щелчок принят — кольцо расходится; нельзя — крестик и причина рядом с клеткой.
func answer(at: Vector2i, refusal: String = "") -> void:
	if at == Vector2i(-1, -1):
		return
	_pulses.append({"cell": at, "left": PULSE, "ok": refusal == ""})
	_note = refusal
	_note_cell = at
	_note_left = NOTE if refusal != "" else 0.0
	queue_redraw()


func note() -> String:
	return _note if _note_left > 0.0 else ""


func clear() -> void:
	drop()
	_pulses.clear()
	_note_left = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _pulses.is_empty() and _note_left <= 0.0 and kind == Kind.NONE:
		return
	# Ответ на щелчок не ускоряется вместе с показом.
	var real: float = delta / maxf(Engine.time_scale, 0.01)
	_note_left = maxf(0.0, _note_left - real)
	for i: int in range(_pulses.size() - 1, -1, -1):
		_pulses[i]["left"] = float(_pulses[i]["left"]) - real
		if float(_pulses[i]["left"]) <= 0.0:
			_pulses.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or not is_instance_valid(view) or view.held:
		return
	var unit: float = clampf(get_viewport_rect().size.y / 930.0, 0.8, 1.35)
	for p: Dictionary in _pulses:
		var at: Vector2 = _point(cam, p["cell"])
		var gone: float = 1.0 - float(p["left"]) / PULSE
		if bool(p["ok"]):
			draw_arc(at, (8.0 + 20.0 * gone) * unit, 0.0, TAU, 40, Color(Marks.GOLD, 1.0 - gone), 3.0 * unit, true)
		else:
			var r: float = 9.0 * unit
			for d: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
				draw_line(at - d * r, at + d * r, Color(Marks.INK, 1.0 - gone * gone), 6.0 * unit, true)
				draw_line(at - d * r, at + d * r, Color(Marks.RED, 1.0 - gone * gone), 3.0 * unit, true)
	if kind != Kind.NONE and kind != Kind.END:
		_waiting_mark(_point(cam, _marked_cell()), unit)
	if _note_left > 0.0:
		# Отказ — знаком (#548); для чего знака нет («Ноя задели — решай заново») — словами.
		var icon: String = UiSigns.why(_note)
		var over: Vector2 = _point(cam, _note_cell) + Vector2(0, -34.0 * unit)
		if icon != "":
			UiSigns.stamp(self, icon, over, 26.0 * unit, Color(Marks.RED, minf(1.0, _note_left / 0.3)))
		else:
			_text(over + Vector2(0, 8.0 * unit), _note, Marks.RED, minf(1.0, _note_left / 0.3))
	if kind == Kind.END:
		UiSigns.stamp(self, "end", cam.unproject_position(view.noah.global_position) + Vector2(0, 34.0 * unit), 24.0 * unit, Marks.GOLD)


## Команда ждёт: бегущий пунктир вокруг клетки.
func _waiting_mark(at: Vector2, unit: float) -> void:
	var turn: float = float(Time.get_ticks_msec()) / 420.0
	for i: int in 6:
		var a: float = turn + TAU * i / 6.0
		draw_arc(at, 17.0 * unit, a, a + 0.62, 8, Marks.INK, 6.0 * unit, true)
		draw_arc(at, 17.0 * unit, a, a + 0.62, 8, Marks.GOLD, 2.6 * unit, true)


func _marked_cell() -> Vector2i:
	if uid != "" and is_instance_valid(view):
		if view._show_pos.has(uid):
			return view._show_pos[uid]
		if WorldState.combat.get("units", {}).has(uid):
			return Combat.pos(WorldState.combat, uid)
	return cell


func _point(cam: Camera3D, at: Vector2i) -> Vector2:
	return cam.unproject_position(CombatGrid.center(at, Combat.show_grid if WorldState.combat.is_empty() else WorldState.combat) + Vector3.UP * 0.05)


func _text(at: Vector2, text: String, tint: Color, alpha: float) -> void:
	var font: Font = get_theme_default_font()
	var size_px: int = Settings.reading_size(17)
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var pos: Vector2 = (at - Vector2(w * 0.5, 0)).clamp(Vector2(8, 130), get_viewport_rect().size - Vector2(w + 8, 150))
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 7, Color(Marks.INK, alpha))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(tint, alpha))
