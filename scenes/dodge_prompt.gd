class_name DodgePrompt
extends Control
## Уворот (#641): показ встал на ударе по Ною. Видно, кто и куда бьёт, и куда можно уйти; щелчок по клетке —
## ответ. Принять удар — кнопкой в ряду (Hud). Мышь берёт только на своих клетках, поле под ней живёт как жило.

signal command(cmd: String)

const FREE: Color = UiSigns.JADE
const BLOW: Color = UiSigns.RED

## Клетка под мышью; (-1, -1) — нет.
var hover: Vector2i = Vector2i(-1, -1)
var _cells: Array[Vector2i] = []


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
		return
	_cells = CombatDodge.cells(WorldState.combat, CombatDodge.striker())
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
	_arrow(from, me, BLOW)
	for cell: Vector2i in _cells:
		_tile(cell, FREE, 0.42 if cell == hover else 0.16)
	if hover.x >= 0:
		_arrow(me, _middle(hover), FREE)
	# Знакомый удар: промахнётся — и открыт.
	if CombatDodge.known(c, by):
		UiSigns.stamp(self, "strike", from + Vector2.UP * 92.0, 26.0, FREE)


func _tile(cell: Vector2i, tint: Color, fill: float) -> void:
	var t: PackedVector2Array = tile(cell)
	draw_colored_polygon(t, Color(tint, fill))
	t.append(t[0])
	draw_polyline(t, Color(tint, 0.95), 2.0, true)


func _arrow(from: Vector2, to: Vector2, tint: Color) -> void:
	var dir: Vector2 = from.direction_to(to)
	var end: Vector2 = to - dir * 12.0
	draw_line(from + dir * 14.0, end, UiSigns.INK, 6.0, true)
	draw_line(from + dir * 14.0, end, tint, 3.0, true)
	draw_colored_polygon(PackedVector2Array([to - dir * 2.0, end + dir.orthogonal() * 7.0, end - dir.orthogonal() * 7.0]), tint)
