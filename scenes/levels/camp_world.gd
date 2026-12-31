extends WorldView

const SkyCycle = preload("res://scenes/levels/sky_cycle.gd")
const Layout = preload("res://scenes/levels/camp_grid.gd")
const Backdrop = preload("res://scenes/levels/camp_backdrop.tscn")
var layout: Layout
var cam: Camera3D
const Routine = preload("res://scenes/levels/camp_motion.gd")
const HealerRoom = preload("res://scenes/levels/healer_room.gd")
const HandLoad = preload("res://scenes/levels/hand_load.gd")
const Loose = preload("res://scenes/levels/loose_props.gd")
var routines: Dictionary[String, Routine] = {}
var load_in_hands: HandLoad
var beds: Dictionary = {}
var _bounce: DirectionalLight3D
var _bounce_step := -1


# Два небольших очага делят атлас локальных теней. На солнце и луну
# этот лимит не распространяется. При смене сцены возвращаем исходный размер.
const FIRE_ATLAS := 1024
const ATLAS_STATE := &"_noah_fire_atlas"


func _enter_tree() -> void:
	var screen := get_viewport()
	# Старый вид уходит через queue_free уже после добавления нового.
	# Исходный размер принадлежит окну и возвращается с последним видом.
	if screen.has_meta(ATLAS_STATE):
		var state: Dictionary = screen.get_meta(ATLAS_STATE)
		state.users += 1
	else:
		screen.set_meta(ATLAS_STATE, {"users": 1, "original": screen.positional_shadow_atlas_size})
		if screen.positional_shadow_atlas_size > FIRE_ATLAS:
			screen.positional_shadow_atlas_size = FIRE_ATLAS


func _exit_tree() -> void:
	var screen := get_viewport()
	if not screen.has_meta(ATLAS_STATE):
		return
	var state: Dictionary = screen.get_meta(ATLAS_STATE)
	state.users -= 1
	if state.users == 0:
		if state.original > FIRE_ATLAS and screen.positional_shadow_atlas_size == FIRE_ATLAS:
			screen.positional_shadow_atlas_size = state.original
		screen.remove_meta(ATLAS_STATE)


func _ready() -> void:
	super()
	_stealth.soften_exploration = true
	noise_color = Color("f6d69262")
	noise_inner_radius = .98
	var goal := TorusMesh.new()
	goal.inner_radius = .305
	goal.outer_radius = .34
	_target.mesh = goal
	_target.material_override = _mat(Color("ffe3a8df"), true)
	for person: Dictionary in _people.values():
		person.node.add_to_group("forest_figures")
	var stage := Backdrop.instantiate()
	stage.bind(noah, cam)
	add_child(stage)
	# После росписи палаток: свои предметы шейдер палатки не перекрашивает.
	var tent: Node3D = stage.objects.healer_tent
	var ward := HealerRoom.new()
	ward.name = "HealerRoom"
	tent.add_child(ward)
	ward.furnish(tent.light_layer)
	if figure._noah_skeleton != null:
		load_in_hands = HandLoad.new()
		load_in_hands.attach(figure._noah_skeleton)
	# Мягкий свет со стороны камеры отделяет фигуры от тёмной земли.
	# Отдельный слой не меняет цвет росписи и расчёт видимости в мире.
	var fill := DirectionalLight3D.new()
	_bounce = fill
	fill.name = "FigureLight"
	fill.light_cull_mask = stage.HERO_LIGHT
	fill.light_energy = .58
	fill.light_specular = 0.
	fill.rotation_degrees = Vector3(-28, 56, 0)
	add_child(fill)
	beds = Routine.Places.bedding(stage)
	for code: String in _people:
		var actor: PersonFigure = _people[code].figure
		if actor != null:
			camp_strap(actor.model, code, actor._key)
			for part: MeshInstance3D in actor.model.find_children("*","MeshInstance3D",true,false):
				if part.layers == 1:
					part.layers |= stage.HERO_LIGHT
			var routine := Routine.new()
			routine.attach(actor.skeleton,routines.size())
			routines[code] = routine
	_update_people()
	var details := preload("res://scenes/afterlife/camp.gd").new()
	details.name = "CampTraces"
	add_child(details)
	details.bind(self, stage)


func _process(delta: float) -> void:
	super(delta)
	if load_in_hands != null:
		load_in_hands.update(str(WorldState.items["hands"]),
				WorldState.combat.is_empty() and not figure._noah_dying, delta)
	if _bounce != null and WorldState.step != _bounce_step:
		_bounce_step = WorldState.step
		set_fill(_bounce, _bounce_step)


## У Лии и Пии одна модель. На личном материале Лии используем
## уже нарисованную перевязь. Палитра, меш, общий комплект и портреты прежние.
static func camp_strap(model: Node3D, code: String, outfit: String) -> void:
	if code == "lia" and outfit == "pia" and model.has_meta(&"field_material"):
		var cloth := model.get_meta(&"field_material") as ShaderMaterial
		if cloth != null:
			cloth.set_shader_parameter("baldric", 1.)


## Ночью мягкий отражённый свет идёт ниже, к лицу и груди.
## Верх плеч уже ловит луну и огонь. Слой фигур не освещает декорации.
static func set_fill(lamp: DirectionalLight3D, step: int) -> void:
	var height := SkyCycle.direction(SkyCycle.hour_at(step)).y
	var low := 1. - smoothstep(.30,.86,height)
	var night := SkyCycle.dusk(step)
	lamp.light_energy = .58 + .34 * low + .28 * night
	lamp.light_color = Color.WHITE.lerp(Color("fff0d7"), night)
	lamp.rotation_degrees.x = lerpf(-28., -16., night)


func _update_people(delta: float = 0.0) -> void:
	super(delta)
	for code: String in routines:
		if not WorldState.npcs.has(code):
			continue
		var npc: Dictionary = WorldState.npcs[code]
		var row: Dictionary = Schedules.entries[code][npc.entry] if npc.entry >= 0 else {}
		routines[code].update(_people[code],npc,row,beds,layout.anchors["big_fire"],delta)
	if Hud.debug or _pointed == null or not WorldState.combat.is_empty():
		return
	for code: String in _people:
		var person: Dictionary = _people[code]
		if person.body != _pointed or not person.node.visible:
			continue
		var npc: Dictionary = WorldState.npcs[code]
		if npc.out == "" and npc.path.is_empty() and npc.activity not in ["idle", "sleep"]:
			var activity := str(_activity_labels.get(npc.activity, ""))
			if activity != "":
				(person.label as Label3D).text += "\n" + activity
		break


func _add_loose(cell: Vector2i, color: Color, item: String, index: int = 0) -> MeshInstance3D:
	var piece := super(cell, color, item, index)
	if not piece is GroundKnife and item != Combat.KNIFE_ITEM:
		Loose.dress(piece, item, index)
	return piece


func _build_ground() -> void:
	pass


func _set_ground_grid(_show_grid: bool) -> void:
	pass


func _build_props() -> void:
	pass


func _build_objects() -> void:
	super()
	for id: String in _object_bodies:
		var body: MeshInstance3D = _object_bodies[id]
		LastSight.switch_layer(body, 0)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not layout.anchors.has(id):
			body.hide()
			_objects[id].hide()
			_objects.erase(id)
			continue
		var point := Vector2(layout.anchors[id])
		body.position = Vector3(point.x, .45, point.y)
		_objects[id].position = body.position + Vector3.UP * .95
		(body.mesh as CylinderMesh).top_radius = .55
		(body.mesh as CylinderMesh).bottom_radius = .55


func pick_at(camera: Camera3D, screen: Vector2) -> FigurePick:
	var hit := super(camera, screen)
	for id: String in _object_bodies:
		if hit.body == _object_bodies[id] and layout.anchors.has(id):
			# В бою клетки мельче: без пересчёта щелчок по бочке уходил в чужую клетку (#609).
			hit.cell = CombatGrid.from_world(Actions.object_cells.get(id, Vector2i(-1, -1)))
			break
	return hit


func _update_objects() -> void:
	super()
	if not WorldState.combat.is_empty():
		for label: Label3D in _objects.values():
			label.hide()


func _update_units() -> void:
	super()
	for unit: Dictionary in _units.values():
		var root: Node3D = unit.node
		if not root.is_in_group("forest_figures"):
			root.add_to_group("forest_figures")
		var actor := unit.get("figure") as PersonFigure
		if _bounce != null and actor != null and is_instance_valid(actor.model):
			light_fighter(actor.model, _bounce.light_cull_mask)


## Боец может получить модель после появления мишени. Назначаем слой
## один раз на модель, не затрагивая скрытые меши и служебные проходы.
static func light_fighter(model: Node3D, light_mask: int) -> void:
	if model.has_meta(&"camp_fill"):
		return
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.layers == 1:
			LastSight.switch_layer(part, 1 | light_mask)
	model.set_meta(&"camp_fill", true)
