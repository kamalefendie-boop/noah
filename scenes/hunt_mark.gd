class_name HuntMark
extends RefCounted
## Знак над тем, кого послали за Ноем (Hunts, #620), и над тем, кто идёт к нему сам (Troubles, #680): человек в
## прицеле. Тот, кто зовёт Ноя с приказом (Orders, #756), — под флажком поручения. Виден, пока Ной видит этого человека; за кадром — у края экрана. Встаёт рядом со знаком внимания
## (EdgeMarks), а не поверх него.

const MARK: String = "hunt"
const FLAG: String = "⚑"
const INK: Color = Color("1a1210ee")
const RED: Color = Color("ff8061")
const SIDE: float = 32.0


## Добавить знак к знакам кадра; frame — поле, за которое знаки не выходят.
static func add(marks: Array[Dictionary], view: WorldView, camera: Camera3D, frame: Rect2) -> void:
	_mark(marks, Orders.caller(), view, camera, frame, FLAG)
	_mark(marks, Hunts.hunter(), view, camera, frame)
	if Troubles.marked() != Hunts.hunter():
		_mark(marks, Troubles.marked(), view, camera, frame)


static func _mark(marks: Array[Dictionary], who: String, view: WorldView, camera: Camera3D, frame: Rect2, mark: String = MARK) -> void:
	if who == "" or not WorldState.combat.is_empty() or not Perception.present(who) or not view._people.has(who):
		return
	var node: Node3D = view._people[who]["node"]
	if not is_instance_valid(node) or not node.visible:
		return
	var p: Vector2 = camera.unproject_position(node.global_position + Vector3(0, 2.6, 0)) - Vector2(0, 24)
	var dir: Vector2 = (p - frame.get_center()).normalized()
	if not frame.has_point(p):
		p = p.clamp(frame.position, frame.end) - dir * 23.0
	for m: Dictionary in marks:
		if str(m["mark"]) != "" and p.distance_to((m["pos"] as Vector2) - ((m["dir"] as Vector2) * 23.0 if bool(m["edge"]) else Vector2.ZERO)) < SIDE:
			p.x += SIDE if p.x + SIDE < frame.end.x else -SIDE
			break
	marks.append({"pos": p, "dir": dir, "edge": false, "mark": mark, "fill": 0.0, "alert": false, "enemy": false})


## Где знак на экране; пусто — его нет.
static func rect(marks: Array[Dictionary]) -> Rect2:
	for m: Dictionary in marks:
		if str(m["mark"]) == MARK:
			return Rect2((m["pos"] as Vector2) - Vector2.ONE * 15.0, Vector2.ONE * 30.0)
	return Rect2()


static func paint(on: CanvasItem, p: Vector2) -> void:
	on.draw_circle(p, 15.0, INK, true, -1, true)
	for i: int in 4:
		var a: float = float(i) * PI * 0.5
		on.draw_arc(p, 12.0, a + 0.35, a + PI * 0.5 - 0.35, 10, RED, 2.0, true)
		on.draw_line(p + Vector2.from_angle(a) * 9.0, p + Vector2.from_angle(a) * 14.0, RED, 2.0, true)
	on.draw_circle(p + Vector2(0, -2.6), 2.8, RED, true, -1, true)
	on.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 6), p + Vector2(-3.6, 2.2), p + Vector2(0, 0.9),
			p + Vector2(3.6, 2.2), p + Vector2(5, 6)]), RED)
