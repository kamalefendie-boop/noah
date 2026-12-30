class_name DodgePrompt
extends Control
## Уворот (#641): показ встал на ударе по Ною. Видно, кто и куда бьёт, и куда можно уйти; щелчок по клетке —
## ответ. Клетка, где от кого-то из остальных уже не уйти, — красная, со знаком почему (#679). Знак «открыт» над
## врагом — промахнётся и откроется, на клетке под мышью — уйдёт туда последними силами и откроется сам (#732). Принять удар —
## кнопкой в ряду (Hud). Мышь берёт только на своих клетках, поле под ней живёт как жило.

signal command(cmd: String)

const FREE: Color = UiSigns.JADE
const BLOW: Color = UiSigns.RED

## Клетка под мышью; (-1, -1) — нет.
var hover: Vector2i = Vector2i(-1, -1)
var _cells: Array[Vector2i] = []
## Клетка -> чем она плоха (BattleReach.danger_after). Время стоит: считаем один раз на вопрос.
var _danger: Dictionary = {}
var _asked: Dictionary = {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	visible = false
	mouse_exited.connect(func() -> void: hover = Vector2i(-1, -1))


## can — сейчас можно отвечать: показ кончился, окон нет, это не повтор.
func refresh(can: bool) -> void:
	visible = can and CombatDodge.is_asking()
	if not visible:
		hover = Vector2i(-1, -1)
		_asked = {}
		return
	_cells = CombatDodge.cells(WorldState.combat, CombatDodge.striker())
	if not is_same(_asked, WorldState.combat["blow"]):
		_asked = WorldState.combat["blow"]
		_danger = {}
		for cell: Vector2i in _cells:
			_danger[cell] = BattleReach.danger_after(cell)
	# Камера едет, а мышь стоит: клетка под ней уже другая.
	hover = cell_at(get_viewport().get_mouse_position()) if get_viewport().gui_get_hovered_control() == self else Vector2i(-1, -1)
	queue_redraw()


func _has_point(at: Vector2) -> bool:
	return cell_at(at).x >= 0


func cell_at(at: Vector2) -> Vector2i:
	for cell: Vector2i in _cells:
		if Geometry2D.is_point_in_polygon(at, tile(cell)):
			return cell
	return Vector2i(-1, -1)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		hover = cell_at((event as InputEventMouse).position)
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and hover.x >= 0:
		accept_event()
		command.emit("cdodge:%d,%d" % [hover.x, hover.y])


## Клетка боя на экране.
func tile(cell: Vector2i) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return out
	var half: float = CombatGrid.size(WorldState.combat) * 0.46
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(camera.unproject_position(CombatGrid.center(cell) + Vector3(corner.x * half, 0.03, corner.y * half)))
	return out


func _middle(cell: Vector2i) -> Vector2:
	var t: PackedVector2Array = tile(cell)
	return (t[0] + t[2]) * 0.5


func _draw() -> void:
	if not CombatDodge.is_asking() or get_viewport().get_camera_3d() == null:
		return
	var c: Dictionary = WorldState.combat
	var by: String = CombatDodge.striker()
	for cell: Vector2i in CombatDodge.swing(c, by):
		_tile(cell, BLOW, 0.26)
	var from: Vector2 = _middle(Combat.pos(c, by))
	var me: Vector2 = _middle(CombatGrid.noah(c))
	UiSigns.arrow(self, from, me, BLOW)
	for cell: Vector2i in _cells:
		_tile(cell, tint(cell), 0.42 if cell == hover else 0.16)
		if _danger.get(cell, "") != "":
			UiSigns.stamp(self, _danger[cell], _middle(cell), 24.0, BLOW)
	if hover.x >= 0:
		UiSigns.arrow(self, me, _middle(hover), tint(hover))
		# Последние силы: уйдёт — и до передышки открыт сам.
		if CombatDodge.drains(c, by) and _danger.get(hover, "") == "":
			UiSigns.stamp(self, "open", _middle(hover), 24.0, BLOW)
	# Знакомый удар: промахнётся — и открыт.
	if CombatDodge.opens(c, by):
		UiSigns.stamp(self, "open", from + Vector2.UP * 92.0, 26.0, FREE)


func tint(cell: Vector2i) -> Color:
	return FREE if _danger.get(cell, "") == "" else BLOW


func _tile(cell: Vector2i, color: Color, fill: float) -> void:
	var t: PackedVector2Array = tile(cell)
	draw_colored_polygon(t, Color(color, fill))
	t.append(t[0])
	draw_polyline(t, Color(color, 0.95), 2.0, true)

