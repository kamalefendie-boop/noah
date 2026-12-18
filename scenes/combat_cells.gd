class_name CombatCells
extends Node3D
## Клетки боя под курсором в ход Ноя — только показ (вынесено из world_view.gd, NO-274):
## «увидел — знаю» (клетки под ударом), сектора удара вокруг врага, ход Ноя (куда дойдёт, укрытия,
## край поля, путь). Мир не меняет: пересобирается по ключу хода и наведения.

## Ход Ноя (U15): куда дойдёт, укрытие, край поля, путь и клетки под ударом на пути.
const COLOR_REACH: Color = Color(0.9, 0.88, 0.8, 0.16)
const COLOR_REACH_COVER: Color = Color(0.45, 0.7, 0.45, 0.32)
const COLOR_FIELD_EDGE: Color = Color(0.9, 0.65, 0.3, 0.28)
const COLOR_PATH: Color = Color(0.95, 0.92, 0.82, 0.85)
const COLOR_PATH_THREAT: Color = Color(0.9, 0.2, 0.15, 0.9)
## Край поля боя рисуется в этом радиусе вокруг Ноя.
const EDGE_RADIUS: int = 12
## Сектора удара: 0 — нож не возьмёт, 1 — рана, 2 — две, 3 — три.
const SECTOR_COLORS: Array[Color] = [Color(0.35, 0.35, 0.38, 0.55), Color(0.85, 0.68, 0.25, 0.5),
		Color(0.85, 0.3, 0.2, 0.55), Color(0.6, 0.08, 0.08, 0.65)]


## Пересобрать по клетке под курсором. Возвращает бойца, вокруг которого нарисованы сектора ("" — нет).
func update(hover_cell: Vector2i, playing: bool) -> String:
	_update_threats(hover_cell, playing)
	var uid: String = _update_sectors(hover_cell, playing)
	_update_noah_turn(hover_cell, playing)
	return uid


func _root() -> Node3D:
	var n: Node3D = Node3D.new()
	add_child(n)
	return n


## Полупрозрачная заливка без света — как WorldView._mat(color, true).
static func _glass(color: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


var _threat_root: Node3D = _root()
var _threat_key: String = ""


## «Увидел — знаю»: в ход Ноя при наведении на клетку подсвечены клетки, которые видимые
## противники держат под ударом, — только у оружия, реакцию которого Ной уже видел.
func _update_threats(hover_cell: Vector2i, playing: bool) -> void:
	var on: bool = Combat.is_noah_turn() and not playing and Grid.is_walkable(hover_cell)
	var key: String = "" if not on else "%s:%d:%d:%d" % [hover_cell, int(WorldState.combat["turn"]),
			int(WorldState.combat["moves"]), Combat.show_serial]
	if key == _threat_key:
		return
	_threat_key = key
	for ch: Node in _threat_root.get_children():
		ch.queue_free()
	if not on:
		return
	for cell: Vector2i in Combat.known_threat_cells():
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.92, 0.02, 0.92)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = _glass(Color(0.75, 0.18, 0.12, 0.45))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = WorldView.cell_center(cell) + Vector3(0, 0.03, 0)
		_threat_root.add_child(mi)


var _sector_root: Node3D = _root()
var _sector_key: String = ""


## Сектора удара (#4): в ход Ноя при наведении на видимого врага — восемь клеток вокруг него
## цветом исхода удара ножом Ноя с той стороны (Combat.blow_preview): не возьмёт / рана / две / три.
func _update_sectors(hover_cell: Vector2i, playing: bool) -> String:
	var uid: String = Combat.target_at(hover_cell) if Combat.is_noah_turn() and not playing else ""
	var key: String = "" if uid == "" else "%s:%s:%d:%d:%d" % [uid, hover_cell, int(WorldState.combat["turn"]),
			int(WorldState.combat["moves"]), Combat.show_serial]
	if key == _sector_key:
		return uid
	_sector_key = key
	for ch: Node in _sector_root.get_children():
		ch.queue_free()
	if uid == "":
		return uid
	var pv: Dictionary = Combat.blow_preview(uid)
	var u: Dictionary = WorldState.combat["units"][uid]
	var tc: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
	for k: int in range(8):
		var cell: Vector2i = tc + WorldState.DIRS[k]
		if not Grid.is_walkable(cell):
			continue
		var n: int = int(pv.get(Combat.side_of(tc, int(u["dir"]), cell), 0))
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.86, 0.02, 0.86)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = box
		mi.material_override = _glass(SECTOR_COLORS[clampi(n, 0, SECTOR_COLORS.size() - 1)])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = WorldView.cell_center(cell) + Vector3(0, 0.035, 0)
		_sector_root.add_child(mi)
	return uid


var _turn_root: Node3D = _root()
var _turn_key: String = ""


## Ход Ноя (U15): куда дойдёт (светлые клетки), укрытия среди них, край поля боя, путь под курсором
## (точки; клетки под ударом, которые Ной знает, — красные). Только показ.
func _update_noah_turn(hover_cell: Vector2i, playing: bool) -> void:
	var on: bool = Combat.is_noah_turn() and not playing
	var key: String = "" if not on else "%s:%d:%d:%s:%d" % [hover_cell, int(WorldState.combat["turn"]),
			int(WorldState.combat["moves"]), WorldState.combat["acted"], Combat.show_serial]
	if key == _turn_key:
		return
	_turn_key = key
	for ch: Node in _turn_root.get_children():
		ch.queue_free()
	if not on:
		return
	var reach: Dictionary = CombatNoah.noah_reach()
	for cell: Variant in reach:
		_turn_patch(cell, COLOR_REACH_COVER if CombatNoah.hide_spot(cell) else COLOR_REACH, 0.92, 0.012)
	if CombatNoah.hide_spot(WorldState.noah_cell()):
		_turn_patch(WorldState.noah_cell(), COLOR_REACH_COVER, 0.92, 0.012)
	var zone: String = str(WorldState.combat.get("zone", ""))
	if zone != "":
		var me: Vector2i = WorldState.noah_cell()
		for dy: int in range(-EDGE_RADIUS, EDGE_RADIUS + 1):
			for dx: int in range(-EDGE_RADIUS, EDGE_RADIUS + 1):
				var cell: Vector2i = me + Vector2i(dx, dy)
				if not Rules.in_zone(cell, zone) or not Grid.is_walkable(cell):
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if Grid.is_walkable(cell + d) and not Rules.in_zone(cell + d, zone):
						_turn_patch(cell, COLOR_FIELD_EDGE, 0.92, 0.016)
						break
	if reach.has(hover_cell):
		var threats: Array[Vector2i] = Combat.known_threat_cells()
		for cell: Vector2i in CombatNoah.path_for_noah(hover_cell):
			_turn_patch(cell, COLOR_PATH_THREAT if threats.has(cell) else COLOR_PATH, 0.28, 0.05)


func _turn_patch(cell: Vector2i, color: Color, size: float, y: float) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(size, 0.02, size)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _glass(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = WorldView.cell_center(cell) + Vector3(0, y, 0)
	_turn_root.add_child(mi)
