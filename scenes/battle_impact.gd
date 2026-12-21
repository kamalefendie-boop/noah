extends Node2D
## Короткий штрих в момент подтверждённого результата. Не живёт на фигуре:
## даже если бойца уже убрали, отметка гаснет там, куда пришёлся удар.
const COLORS: Dictionary = {"armor": Color("ffce67"), "miss": Color("c4d7e4"),
		"wound": Color("ff816c"), "death": Color("ff5741"), "pin": Color("ffd89a")}
var at: Vector3
var kind: String
var progress: float = 0.0


static func outcome(word: String) -> String:
	match word:
		"отскочил", "броня", "не берёт": return "armor"
		"мимо": return "miss"
		"ранен", "в спину": return "wound"
		"убит": return "death"
		"пригвождён": return "pin"
	return ""


func play(where: Vector3, result: String) -> void:
	at = where
	kind = result
	var tween: Tween = create_tween()
	tween.tween_property(self, "progress", 1.0, WorldView.WORD_SECONDS)
	tween.tween_callback(queue_free)


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(at):
		hide()
		return
	show()
	global_position = cam.unproject_position(at)
	scale = Vector2.ONE * clampf(get_viewport_rect().size.y / 980.0, .75, 1.4)
	modulate.a = 1.0 - smoothstep(.26, .94, progress)
	queue_redraw()


func _draw() -> void:
	if kind == "":
		return
	var tint: Color = COLORS[kind]
	var t: float = ease(clampf(progress * 2.0, 0.0, 1.0), 0.35)
	match kind:
		"armor":
			for i: int in 9:
				var dir: Vector2 = Vector2.RIGHT.rotated(TAU * i / 9.0)
				_stroke(dir * (4 + t * 22), dir * (18 + t * (32 + i % 3 * 9)), tint)
		"miss":
			for i: int in 2:
				var p: Vector2 = Vector2(15 + 34 * t, -18 + 12 * i)
				_stroke(p, p + Vector2(32, -14), tint)
		"pin":
			_stroke(Vector2(-12, -24), Vector2(0, 4), tint)
			_stroke(Vector2(-15, 5), Vector2(15, 5), tint)
		_:
			var line: Vector2 = Vector2(21, -31)
			_stroke(-line, line * t, tint)
			if kind == "death":
				_stroke(Vector2(-22, -31), Vector2(22, 31) * t, tint)


func _stroke(a: Vector2, b: Vector2, tint: Color) -> void:
	var normal: Vector2 = a.direction_to(b).orthogonal()
	var middle: Vector2 = a.lerp(b, 0.44)
	draw_line(a, b, Color("35170ecc"), 4.0, true)
	draw_colored_polygon(PackedVector2Array([a, middle - normal * 3, b, middle + normal * 3]), tint)
