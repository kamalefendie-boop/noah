extends Node
## F2. Реальная граница поля зрения каждого наблюдателя и наихудшее последствие в клетке.

const COLORS: Array[Color] = [Color.LIGHT_GRAY, Color.GOLD, Color.TOMATO]
const RADIUS := 8
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]


func _ready() -> void:
	set_process(false)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_F2:
		set_process(not is_processing())


func _process(_delta: float) -> void:
	if get_viewport().get_camera_3d() == null or WorldState.npcs.is_empty():
		return
	var area := Rect2i(WorldState.noah_cell(), Vector2i.ONE).grow(RADIUS)
	var nearby: Array[String] = []
	var reach := area.grow(Senses.max_view())
	for who: String in WorldState.npcs:
		if reach.has_point(WorldState.person_cell(who)) and Perception.present(who):
			nearby.append(who)
	draw_field(Engine.get_singleton("DebugDraw3D"), nearby, area)


func draw_field(draw: Object, watchers: Array[String], area: Rect2i) -> void:
	var cells: Dictionary[Vector2i, int] = {}
	for who: String in watchers:
		var field: Dictionary = Perception.danger_map(who)
		for cell: Vector2i in field:
			if not area.has_point(cell):
				continue
			cells[cell] = maxi(cells.get(cell, -1), field[cell])
			for side: Vector2i in SIDES:
				if not field.has(cell + side):
					var normal := Vector3(side.x, 0, side.y)
					var mid := _center(cell) + normal * .5
					var half := normal.cross(Vector3.UP) * .5
					draw.call("draw_line", mid - half, mid + half, Color.CYAN)
	for cell: Vector2i in cells:
		draw.call("draw_box", _center(cell), Quaternion.IDENTITY, Vector3(.84, .04, .84),
				COLORS[cells[cell]], true)


static func _center(cell: Vector2i) -> Vector3:
	return Vector3(cell.x + .5, .12, cell.y + .5)
