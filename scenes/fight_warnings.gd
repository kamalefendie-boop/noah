class_name FightWarnings
extends Control
## Знаки на поле боя, которым не мешает мышь на кнопке (#646): «открыт» — над бойцом и над Ноем, пока он
## открыт; «Конец хода» под курсором — линии от тех, кто достанет Ноя, и на кого хватит сил увернуться.
## Только видимые бойцы. Мира не меняет, мышь не перехватывает.

const Marks = preload("res://scenes/battle_marks.gd")
const SIDE: float = 24.0
## Знак — сбоку от головы: над ней уже стоят намерение и подпись.
const HEAD: Vector3 = Vector3.UP * 1.9
const ASIDE: Vector2 = Vector2(30, 0)

## Кто достанет, пока мышь на «Конце хода»; иначе пусто.
var threats: Array[Dictionary] = []
var _panel: FightPanel
var _hud: Hud
var _marks: Marks = Marks.new()
var _reach: BattleReach = BattleReach.new()


func _init(panel: FightPanel, hud: Hud) -> void:
	_panel = panel
	_hud = hud
	mouse_filter = MOUSE_FILTER_IGNORE
	show_behind_parent = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	threats = ending() if _on() and _hud.end_turn_btn.is_hovered() else ([] as Array[Dictionary])
	queue_redraw()


func _on() -> bool:
	return is_visible_in_tree() and Combat.is_noah_turn() and is_instance_valid(_panel.view) \
			and not _panel.view.is_playing() and not _hud.is_modal() and not Clock.menu_open


## Кто достанет Ноя, если закончить ход сейчас.
func ending() -> Array[Dictionary]:
	var c: Dictionary = WorldState.combat
	var key: String = str([CombatGrid.noah(c), WorldState.noah_heading, c["turn"], CombatForce.left(c), Combat.show_serial, WorldState.step])
	return _reach.threats(CombatGrid.noah(c), key)


## Открытые бойцы, которых Ной видит; он сам — последним.
static func open_ones() -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = WorldState.combat
	if c.is_empty():
		return out
	for uid: String in Combat.unit_ids(c):
		if Combat.active(c, uid) and Combat.noah_sees(uid) and CombatOpen.state(c, uid) != "":
			out.append(uid)
	if CombatOpen.state(c, Combat.NOAH) != "":
		out.append(Combat.NOAH)
	return out


## Где на экране знаки над открытыми врагами (подсказка первого появления).
func open_enemies() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not _on():
		return out
	for id: String in open_ones():
		var at: Vector2 = _place(camera, id)
		if id != Combat.NOAH and Combat.opponents(WorldState.combat, id, Combat.NOAH) \
				and get_viewport_rect().grow_individual(-60, -90, -60, -150).has_point(at):
			out.append(at)
	return out


static func _place(camera: Camera3D, id: String) -> Vector2:
	return camera.unproject_position(CombatGrid.center(Combat.pos(WorldState.combat, id)) + HEAD) + (-ASIDE if id == Combat.NOAH else ASIDE)


func _draw() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or not _on():
		return
	if not threats.is_empty():
		_marks.paint_end(self, camera, threats)
	for id: String in open_ones():
		var foe: bool = id != Combat.NOAH and Combat.opponents(WorldState.combat, id, Combat.NOAH)
		UiSigns.stamp(self, "open", _place(camera, id), SIDE, UiSigns.JADE if foe else UiSigns.RED)
