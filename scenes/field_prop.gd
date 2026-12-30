class_name FieldProp
extends Node3D
## Предметы, с которыми Ной что-то делает в бою (#609): жаровня, растяжка палатки, верёвка через брод,
## котёл, колышек пленницы (#719). Модели — из набора field_kit (#619). Состояние — из мира, вид меняется сам;
## только показ.
const VISUALS: Array[String] = ["brazier", "guy_rope", "ford_rope", "stew", "tether"]
const Water = preload("res://scenes/field_water.gdshader")
const Motion = preload("res://scenes/field_motion.gd")
const Kit = preload("res://scenes/levels/prop_kit.gd")
const Painted = preload("res://scenes/levels/camp_objects.gd")
const Contact = preload("res://scenes/field_contact.gd")
var _shadow: Contact
const Awning = preload("res://scenes/field_awning.gd")
const Tip = preload("res://scenes/field_tip.gd")
var _awning: Awning
## Столб от брода у пленницы — колышек по пояс.
const TETHER_POST: float = 0.7

var _id: String = ""
var _visual: String = ""
var _boiling := false
var _earlier: Dictionary = {}
var _steam: Dictionary = {}
var _view: WorldView
var _shown: String = "?"
## Где сработает, относительно предмета, метры.
var _rect: Rect2 = Rect2()
var _glow: OmniLight3D = null
var _motion: Motion
var _yaw: float = 0.0


func _ready() -> void:
	LoopManager.world_restored.connect(_restored)
	var ancestor := get_parent()
	while ancestor != null and not ancestor is WorldView:
		ancestor = ancestor.get_parent()
	_view = ancestor as WorldView


func _restored(_info: Dictionary) -> void:
	if _id != "":
		if _view == null or not _view.held:
			_release_steam()
		_shown = "?"
		_motion = null
		# В игре смена мира пересоздаёт весь WorldView. Не разбираем свет
		# и геометрию исчезающей сцены из обработчика world_restored.
		if _view == null:
			_sync()


func setup(item: Dictionary) -> void:
	_release_steam()
	_shown = "?"
	_id = str(item["id"])
	_visual = str(item["visual"])
	_rect = Rect2()
	var action: Dictionary = {}
	for step: Dictionary in item.get("combat_actions",[]):
		if action.is_empty() or step.get("state","") in ["cut","spilled","tipped"]:
			action = step
		if step.get("state","") in ["cut","spilled","tipped"]:
			break
	_boiling = _visual == "stew" and action.get("area","") == "smoke"
	var raw: Array = action.get("rect", [])
	if raw.size() == 4:
		_rect = Rect2(float(raw[0]) - float(item["cell"][0]) - 0.5, float(raw[1]) - float(item["cell"][1]) - 0.5, float(raw[2]), float(raw[3]))
	_sync()


func _process(delta: float) -> void:
	# На последнем кадре смерти мир уже отмотан. Оставляем отрисованную
	# позу, освещение и ткань до ухода старой сцены.
	if _view != null and (_view.held or _view.is_queued_for_deletion()):
		return
	_sync()
	if _motion != null:
		# Повтор по ходам идёт в пять раз быстрее. Не оставляем позади
		# него движущуюся вещь, если угли уже лежат в клетках боя.
		if _motion.advance(delta,_skip_motion()):
			_motion = null
			if _visual == "brazier":
				_shade_bowl(get_child(0))
				_glow.hide()
				_glow.queue_free()
				_glow = null
			elif _visual == "tether":
				_build()
	elif _visual=="tether" and _shown=="tied" and is_visible_in_tree():
		_aim_tether(get_child(1))
	elif _glow != null:
		_glow.light_energy = 1.4 + 0.2 * sin(Time.get_ticks_msec() * 0.004)
	if _boiling and _view != null and _view.wash != null:
		_steam_frame()
	if _visual == "brazier" and _motion != null:
		_shade_bowl(get_child(0))
	if _awning != null and is_visible_in_tree():
		_awning.cover(_view,_shown == "cut")


static func _skip_motion() -> bool:
	return Replay.active or RunState.building or RunState.simulating


func _sync() -> void:
	var state: String = str(WorldState.objects.get(_id, ""))
	if state == _shown:
		return
	if _shown != "?" and _view != null and _view.is_playing() and not _skip_motion():
		return
	var live: bool = _shown != "?" and is_inside_tree() and is_visible_in_tree() \
			and not _skip_motion()
	var old: String = _shown
	_shown = state
	_motion = null
	if _visual=="tether" and state=="tied": _yaw=0.
	if _visual == "brazier" and state == "tipped":
		_yaw = Tip.heading(global_position,WorldState.combat,live) if is_inside_tree() else 0.
	elif _visual == "stew" and state == "spilled":
		_yaw = _stew_side() if live else 0.0
	if live and Motion.can_start(_visual, old, state):
		_motion = Motion.new()
		if _visual == "brazier":
			_motion.tip_brazier(get_child(0), _glow, _yaw)
		elif _visual == "guy_rope":
			_motion.drop_canvas(_awning)
		elif _visual == "stew":
			_tip_stew(get_child(0))
		elif _visual == "ford_rope":
			_split_span(get_child(2),_motion)
		elif _visual == "tether":
			# После команды боец может уже выйти из поля зрения. Отпускаем
			# тот отрезок, который был виден на предыдущем кадре.
			_motion.cut_knot(get_child(1),_short_end())
		_motion.advance(0.0)
	else:
		_build()


func _build() -> void:
	var state: String = _shown
	_awning = null
	_shadow = null
	_glow = null
	for child: Node in get_children():
		if child is Painted:
			# При двух setup за кадр снимем местные материалы до удаления
			# модели. Иначе рендер ещё запрашивает уже освобождённую тушь.
			for part: MeshInstance3D in child.find_children("*","MeshInstance3D",true,false):
				for s: int in part.get_surface_override_material_count():
					part.set_surface_override_material(s,null)
		remove_child(child)
		child.queue_free()
	match _visual:
		"brazier": _brazier(state == "lit")
		"guy_rope": _guy(state == "tight")
		"ford_rope": _ford(state == "tight")
		"stew": _stew(state == "full")
		"tether": _tether(state == "tied")


func _put(id: String, at: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part: MeshInstance3D = Kit.make(id)
	add_child(part)
	part.position = at
	return part


func _brazier(whole: bool) -> void:
	var bowl := _put("brazier")
	_shadow = Contact.new(self,Vector3.ZERO,Vector2(4.6,4.6),.44)
	if not whole:
		Tip.new(_yaw).apply(bowl,Tip.REST)
		_shade_bowl(bowl)
		return
	_shade_bowl(bowl)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff8a3c")
	_glow.omni_range = 3.2
	_glow.position = Vector3.UP * 1.1
	add_child(_glow)



func _shade_bowl(bowl: MeshInstance3D) -> void:
	var foot := bowl.position
	var pan := bowl.transform * Vector3.UP*.65
	pan.y = maxf(0.,pan.y-.41)
	_shadow.place(foot,pan,.78)


func _guy(tight: bool) -> void:
	_awning = Awning.new()
	_awning.build(self,_rect,not tight)


## Верёвка поперёк брода; перерезана — конец на берегу.
func _ford(tight: bool) -> void:
	_put("ford_post")
	var far: Vector3 = Vector3(_rect.end.x + 0.4, 0.0, _rect.get_center().y)
	# Столбы остаются в земле, обрывается только верёвка.
	_put("ford_post", far)
	var rope := _put("ford_rope")
	rope.rotation.y = -atan2(far.z, far.x)
	rope.scale.x = maxf(.1,far.length())
	if not tight:
		var rest := Motion.new()
		_split_span(rope,rest)
		rest.advance(Motion.FORD_REST)


func _split_span(rope: MeshInstance3D, motion: Motion) -> void:
	# Один и тот же трос, каждая половина видна только до своего среза.
	var end := _put("ford_rope")
	end.transform = rope.transform
	motion.cut_span(rope,end)


## Колышек и верёвка к той, кто лежит в соседней клетке; срезана — конец на земле.
func _short_end() -> MeshInstance3D:
	var end := _put("ford_cut")
	end.scale = Vector3.ONE*TETHER_POST
	end.rotation.y = _yaw
	return end


func _tether(tied: bool) -> void:
	_put("ford_post").scale = Vector3.ONE * TETHER_POST
	if not tied:
		_short_end()
		return
	var line := _put("ford_rope")
	line.scale = Vector3.ONE*TETHER_POST
	_aim_tether(line)


func _aim_tether(line: MeshInstance3D) -> void:
	var c := WorldState.combat
	var uid := CombatCaptive.who(c)
	if uid == "" or not c.get("units",{}).has(uid) or not is_inside_tree():
		line.hide()
		return
	var link: Dictionary = Combat.combats.get(c.id,{}).get("captive",{})
	if link.get("object","") != _id or not Combat.noah_sees(uid) or CombatSmoke.inside(c,uid):
		line.hide()
		return
	var to := to_local(CombatGrid.center(Combat.pos(c,uid),c)).slide(Vector3.UP)
	if to.length() < .32 or to.length() > 2.25:
		line.hide()
		return
	line.show()
	_yaw = -atan2(to.z,to.x)
	line.rotation.y = _yaw
	line.scale.x = to.length()-.09


func _stew(whole: bool) -> void:
	var pot: Painted = Painted.new()
	add_child(pot)
	pot.setup("stew_cauldron")
	if _boiling:
		pot.fill.hide()
		pot.fill = _water_sheet(Vector2(1.7,.72),.628,false)
		pot.fill.name = "Water"
		pot.add_child(pot.fill)
	if not whole:
		_tip_stew(pot)


func _water_sheet(size: Vector2, height: float, spill: bool) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	plane.center_offset = Vector3.UP*height
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,plane.get_mesh_arrays())
	var wet := ShaderMaterial.new()
	wet.shader = Water
	wet.set_shader_parameter("pool",spill)
	mesh.surface_set_material(0,wet)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


func _tip_stew(pot: Painted) -> void:
	var pool: MeshInstance3D
	if _boiling:
		pool = _water_sheet(Vector2(1.31,.98),.028,true)
		add_child(pool)
		pool.position = Vector3(-1.02,0.,0.)
	else:
		pool = _put("stew_spill",Vector3(-1.02,0.,0.))
	pool.add_to_group(&"spilled_stew")
	pot.rotation.y = _yaw
	# Направление пролива не поворачивает неподвижные камни и поленья.
	for key: String in ["Hearth", "Ember"]:
		var fixed: Node3D = pot.find_child(key, true, false)
		fixed.rotation.y = -_yaw
	pool.transform = Transform3D(pot.basis, pot.basis * pool.position)
	if _motion != null:
		_motion.pour(pot, pool, _boiling)
	else:
		if not _boiling:
			Motion.Serving.new(pot,pot.fill).pose(Motion.Kettle.REST)
		var bowl := pot.find_child("Body",true,false) as MeshInstance3D
		Motion.Kettle.new(bowl,_yaw).finish(pot,bowl)


func _stew_side() -> float:
	if is_inside_tree() and Combat.is_active():
		var away: Vector3 = global_position - CombatGrid.center(CombatGrid.noah(WorldState.combat))
		if Vector2(away.x, away.z).length() < 2.5:
			return atan2(away.z, -away.x)
	return 0.0


## У Wash уже есть дым в игровых клетках. При проливе задерживаем только
## новые клубы именно этого котла. Расчёт обзора и чужой дым остаются прежними.
func _steam_frame() -> void:
	var areas: Dictionary = _view.wash.areas
	if _shown == "full" and WorldState.objects.get(_id) == "full":
		if not _steam.is_empty(): _release_steam()
		_earlier.clear()
		for key: String in areas:
			if key.begins_with("smoke/"):
				_earlier[areas[key].get_instance_id()] = true
		return
	var pending: bool = _shown == "full" and WorldState.objects.get(_id) == "spilled" and is_visible_in_tree()
	var seconds := _motion.elapsed if _motion != null else 0.
	if (_motion == null and not pending) or _skip_motion() or seconds >= Motion.Kettle.LAND+.24:
		if not _steam.is_empty() or not _earlier.is_empty(): _release_steam()
		return
	if _steam.is_empty() and not areas.is_empty() and Actions.object_cells.has(_id) and Combat.is_active():
		var c := WorldState.combat
		var at := CombatGrid.from_world(Actions.object_cells[_id],c)
		_catch_steam(areas,at,c)
	_time_steam(seconds)


func _time_steam(seconds: float) -> void:
	# Собственный tween клубов привязан к их узлам. Пока вода летит,
	# приостанавливаем и его, иначе пар сразу появится в полном объёме.
	for cloud: Variant in _steam:
		if not is_instance_valid(cloud): continue
		var ready_now: bool = seconds >= _steam[cloud]
		var mode := Node.PROCESS_MODE_INHERIT if ready_now else Node.PROCESS_MODE_DISABLED
		if ready_now == cloud.visible and cloud.process_mode == mode: continue
		cloud.process_mode = mode
		cloud.visible = ready_now


func _catch_steam(areas: Dictionary, at: Vector2i, c: Dictionary) -> void:
	# Как в Combat.area: клубы появляются и над непроходимыми клетками.
	for spot: Vector2i in CombatGrid.area(at,c):
		var cloud: Node3D = areas.get("smoke/%d/%d/0" % [spot.x,spot.y])
		if cloud == null or not cloud.visible or _earlier.has(cloud.get_instance_id()): continue
		if cloud.process_mode == Node.PROCESS_MODE_INHERIT:
			_steam[cloud] = Motion.Kettle.LAND+minf(.16,at.distance_to(spot)*.075)


func _exit_tree() -> void:
	_release_steam()


func _release_steam() -> void:
	_time_steam(INF)
	_steam.clear()
	_earlier.clear()
