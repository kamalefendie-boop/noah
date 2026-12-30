extends Node3D
## Эффекты №179. Не участвуют в выборе исхода боя или движении.
const Mark = preload("res://wash/mark.gd")
const Painted = preload("res://scenes/levels/camp_objects.gd")
const SPILL := preload("res://wash/spill.gdshader")
const SETTINGS := "res://wash/wash.json"
const Cinders := preload("res://wash/cinders.gd")
const Turning := preload("res://wash/turning_point.gd")
var cinders := Cinders.new()
var footing := preload("res://wash/underfoot.gd").new()
var scene_cue := Turning.new()
var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
var view: Variant
var camp: Node3D
const Hearth = preload("res://wash/hearth.gd")
const Kit = preload("res://scenes/levels/prop_kit.gd")
var hearths: Array[Hearth] = []
var fires: Array[Vector3] = []
var plumes: Array[InkFx] = []
var areas: Dictionary = {}
var tracks: Array[Mark] = []
var pools: Array[Mark] = []
var night := false
var echo := preload("res://wash/echo.gd").new()
var basins: Basins
const Basins := preload("res://weather/basins.gd")
var flare := preload("res://wash/flare.gd").new()
var age := 0.
var neighbours := 0.
var formation := preload("res://watch/formation.gd").new()


func _init() -> void:
	add_child(scene_cue)


func _ready() -> void:
	view = get_parent()
	if view is WorldView:
		view.contact_shown.connect(_contact)
		Combat.combat_ended.connect(scene_cue.finish)
		LoopManager.world_restored.connect(_clear_presentation)
		_clear_presentation({})
	night = not Clock.is_daylight(WorldState.step)


func _contact(who: String, target: String, kind: String, at: Vector3) -> void:
	if target == Combat.NOAH and kind in ["blunt","blood","wound"]:
		echo.pain = 1.
	var victim: Node3D = WorldView.Motion.entry(view, target).get("node")
	var source: Node3D = WorldView.Motion.entry(view, who).get("node")
	var dir := Vector3.ZERO
	if is_instance_valid(source) and source.is_visible_in_tree():
		dir = at - WorldView.Motion.anchor(view, who)
		if kind in ["blood", "blunt"] and dir.length() < 1.61:
			WorldView.Wear.splash(source.get_node_or_null("Model"))
	WorldView.Strike.accent(view, victim, kind, at, dir)


static func surface_ok(floor_id: String, painted: bool, ford: bool) -> bool:
	return not ford and (floor_id in ["mud", "snow", "soil"] or (painted and floor_id == ""))


static func hot(pos: Vector3, sources: Array[Vector3], distance: float) -> bool:
	for source: Vector3 in sources:
		if Vector2(pos.x - source.x, pos.z - source.z).length_squared() <= distance * distance:
			return true
	return false


static func collect(combat: Dictionary, sources: Array[Vector3], radius: float) -> Dictionary:
	var wanted := {}
	var burnt: Array = combat.get("oil_fire",{}).get("tiles",[])
	for kind: String in ["oil", "smoke", "embers"]:
		for cell: Array in combat.get(kind, []):
			var tile := Vector2i(cell[0], cell[1])
			var pos := CombatGrid.center(tile, combat)
			if kind == "embers" and [tile.x,tile.y] in burnt:
				# Держим прежнюю поверхность до конца горения. Общий огонь
				# ведёт CaskFall, на этих местах нет вторых отдельных костров.
				wanted["oil/%d/%d/0" % [tile.x,tile.y]] = [pos,"oil",false,tile]
				continue
			var lit := kind == "oil" and hot(pos, sources, radius) and not Combat.slick(combat,tile)
			wanted["%s/%d/%d/%d" % [kind, cell[0], cell[1], int(lit)]] = [pos, kind, lit, tile]
	return wanted


## Только бой задаёт мокрые клетки. Пустая бочка подсказывает цвет в пределах
## своего разлива, в остальных местах (например, бросок) остаётся масло.
static func spill_cells(combat: Dictionary) -> Dictionary[Vector2i, Color]:
	var wet: Dictionary[Vector2i, Color] = {}
	for cell: Array in combat.get("oil_fire",{}).get("tiles",[]):
		wet[Vector2i(cell[0],cell[1])] = Painted.OIL
	for cell: Array in combat.get("oil", []):
		wet[Vector2i(cell[0], cell[1])] = Painted.OIL
	if wet.is_empty():
		return wet
	for item: Dictionary in ArcData.objects():
		if WorldState.objects.get(item.id) != "empty" or not Actions.object_cells.has(item.id):
			continue
		for action: Dictionary in item.get("combat_actions", []):
			if action.get("area") != "oil":
				continue
			var at := CombatGrid.from_world(Actions.object_cells[item.id], combat)
			for tile: Vector2i in CombatGrid.area(at, combat):
				if wet.has(tile):
					wet[tile] = Painted.liquid(item)
	return wet


## Один квадрат ровно на клетку. Кромка только у сухих соседей, в том числе
## у непроходимой клетки самой бочки. После нового разлива стыки обновляются.
static func paint_spill(face: MeshInstance3D, tile: Vector2i, wet: Dictionary[Vector2i, Color], side: float) -> void:
	var mat := face.material_override as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = SPILL
		face.material_override = mat
		face.set_meta(&"spill_face",true)
		face.mesh = PlaneMesh.new()
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane := face.mesh as PlaneMesh
	if plane.size != Vector2.ONE * side:
		plane.size = Vector2.ONE * side
	mat.set_shader_parameter("pigment", wet[tile])
	mat.set_shader_parameter("edges", Vector4(
			float(wet.has(tile + Vector2i.LEFT)), float(wet.has(tile + Vector2i.RIGHT)),
			float(wet.has(tile + Vector2i.UP)), float(wet.has(tile + Vector2i.DOWN))))
	mat.set_shader_parameter("corners", Vector4(
			float(wet.has(tile + Vector2i(-1, -1))), float(wet.has(tile + Vector2i(1, -1))),
			float(wet.has(tile + Vector2i(-1, 1))), float(wet.has(tile + Vector2i(1, 1)))))


func _plume(parent: Node3D, at: Vector3, key: String, size: float, phase: int) -> void:
	var fx := InkFx.fly(parent, "smoke_loop", at, Vector3.ZERO, key)
	fx.dress(size, Color(cfg.smoke_night if night else cfg.smoke_day), phase)
	fx._mat.set_shader_parameter("mirror", phase % 2 == 1)
	plumes.append(fx)


func _glow(parent: Node3D, at: Vector3, size: float) -> MeshInstance3D:
	var face := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size
	face.mesh = plane
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tint := ShaderMaterial.new()
	tint.shader = preload("res://wash/embers.gdshader")
	tint.render_priority = 2
	face.material_override = tint
	parent.add_child(face)
	face.global_position = at + Vector3.UP * .018
	return face


func hearth(stage: Node3D, at: Vector3, key: String) -> void:
	camp = stage
	view.set_meta(&"painted_soil", true)
	var size := float(cfg.campfire_m[1 if key=="small_fire" else 0])
	fires.append(at)
	var effect := Hearth.new()
	effect.ground_glow = _glow(self, at, size * 4.2).material_override as ShaderMaterial
	add_child(effect)
	effect.setup(stage.get("objects")[key],key,size,cfg,night)
	hearths.append(effect)


## Границы считаются при смене состава разлива. Маска отдельных опор
## по-прежнему ограничивает ручейки у стен и вокруг сухих островов.
static func pool_bounds(fields: Dictionary, side: float) -> void:
	var waiting:Dictionary={}
	for key:String in fields:
		var face:Variant=fields[key]
		if not key.begins_with("oil/") or not face is MeshInstance3D: continue
		var xy:=key.split("/")
		waiting[Vector2i(int(xy[1]),int(xy[2]))]=face
	while not waiting.is_empty():
		var queue:Array[Vector2i]=[waiting.keys()[0]]
		var pieces:Array[MeshInstance3D]=[]
		var lo:=Vector2.INF
		var hi:=-lo
		while not queue.is_empty():
			var at:Vector2i=queue.pop_back()
			if not waiting.has(at): continue
			var piece:MeshInstance3D=waiting[at]
			waiting.erase(at)
			pieces.append(piece)
			var p:=Vector2(piece.global_position.x,piece.global_position.z)
			lo=lo.min(p)
			hi=hi.max(p)
			for d:Vector2i in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				if waiting.has(at+d): queue.append(at+d)
		var hub:=(lo+hi)*.5
		var extent:=(hi-lo+Vector2.ONE*side)*.5
		for piece:MeshInstance3D in pieces:
			piece.material_override.set_shader_parameter("sheet_bounds",Vector4(hub.x,hub.y,extent.x,extent.y))


func sync(combat: Dictionary) -> void:
	if view is WorldView and view.held: return
	var wanted := collect(combat, fires, cfg.heat_m)
	var wet := spill_cells(combat)
	cinders.sync(self, combat, wanted)
	var changed:=false
	for key: String in areas.keys():
		if not wanted.has(key):
			areas[key].queue_free()
			areas.erase(key)
			changed=true
	for key: String in wanted:
		var point: Vector3 = wanted[key][0]
		if wanted[key][1] == "oil":
			var face: MeshInstance3D = areas.get(key)
			if face == null:
				changed=true
				face = MeshInstance3D.new()
				add_child(face)
				areas[key] = face
				face.global_position = point + Vector3.UP * .014
				if wanted[key][2]:
					flare.ignite(self,face,point,key,fires,CombatGrid.size(combat))
			paint_spill(face, wanted[key][3], wet, CombatGrid.size(combat))
			continue
		if areas.has(key):
			continue
		var phase := int(key.sha256_buffer()[0])
		if wanted[key][1] == "smoke":
			var cloud := Node3D.new()
			add_child(cloud)
			for i: int in 3:
				var spread := Vector3(.21 * (i - 1), .53 + .11 * i, .16 * (1 - i))
				_plume(cloud, point + spread, key, cfg.smoke_m * (.83 + i * .12), phase + i * 3)
			areas[key] = cloud
		elif wanted[key][1] == "embers":
			continue


	if changed and not wet.is_empty(): pool_bounds(areas,CombatGrid.size(combat))


## Синхронизация пропускает знакомые клетки. При откате времени сбрасываем и
## сами прогретые пятна, иначе у восстановленного разлива пропадёт пламя.
func _reset_flare() -> void:
	flare.reset()
	for key:String in areas.keys():
		if key.begins_with("oil/") and key.ends_with("/1"):
			if is_instance_valid(areas[key]): areas[key].queue_free()
			areas.erase(key)


func _freeze_contact() -> void:
	steps.clear()
	footing.reset()
	scene_cue.stop()


func _clear_presentation(_info: Dictionary) -> void:
	_freeze_contact()
	# Пока камера держит момент смерти, данные уже из следующей жизни.
	# Старая сцена сохраняет свои угли и кровь до конца показа.
	if view is WorldView and view.held: return
	for mark:Mark in tracks+pools:
		if is_instance_valid(mark):
			mark.hide()
			mark.queue_free()
	tracks.clear()
	pools.clear()
	echo.reset()
	echo.last_step=WorldState.step
	cinders.reset()
	_reset_flare()
	scene_cue.reset()
	if not WorldState.combat.is_empty():
		scene_cue.resume(WorldState.combat)



func spill(pos: Vector3, key: String, death: bool = false, outline: int = -1) -> Mark:
	var mark := Mark.new()
	add_child(mark)
	var id := "ink_death" if death else "blood_pool"
	var ink := Color("180f0df5") if death else Color(cfg.blood)
	mark.draw(id, Vector3(pos.x, 0., pos.z), key, ink, 1.65 if death else float(cfg.blood_pool_m), .18 if death else .54, camp != null)
	if not death and mark.impression != null:
		mark.spread(float(cfg.blood_pool_seconds), _land_material(), posmod(key.hash(), 3) if outline < 0 else outline)
	pools.append(mark)
	if pools.size() > int(cfg.pools):
		var faded: Variant = pools.pop_front()
		if is_instance_valid(faded): faded.queue_free()
	return mark


func _land_material() -> ShaderMaterial:
	if camp != null:
		var ground := camp.get("floor_view") as Node3D
		var plane := ground.get_node_or_null("Land") as MeshInstance3D
		if plane != null:
			return plane.material_override as ShaderMaterial
	return null


## Затемнение начинается, пока пятно ещё растёт. Падение идёт в обычном темпе (#635).
## Камера глаз её не видит: в последнем взгляде крови хватает своей. На воде лужи нет.
func bleed(at: Vector3, death_number: int) -> Mark:
	if Senses.floor_at(Vector2i(floori(at.x), floori(at.z))) == "water" \
			or (camp != null and camp.get("floor_view").on_ford(Vector2(at.x, at.z))):
		return null
	var mark := spill(at, "noah:%d" % death_number, false, pool_outline(death_number))
	if mark.impression == null:
		return null
	for part: VisualInstance3D in mark.find_children("*", "VisualInstance3D", true, false):
		part.layers = 1 << (WorldView.DARK_LAYER - 1)
	return mark


## Форма зависит только от номера смерти. Повторный показ не меняет рисунок.
static func pool_outline(death_number: int) -> int:
	return posmod(death_number - 1, 3)


func after_fall(actor: Node3D, sk: Skeleton3D, key: String, seconds: float) -> void:
	# Упавшая грудь часто дальше клетки, в которой начался удар.
	var sample := [actor.global_position]
	var grounded := [Vector3.INF]
	var take := func() -> void:
		var chest := sk.find_bone("Chest")
		var hip := sk.find_bone("Hips")
		if chest >= 0 and hip >= 0:
			var joint := sk.get_bone_global_pose(chest).origin.lerp(sk.get_bone_global_pose(hip).origin, .22)
			sample[0] = sk.to_global(joint)
			var at: Vector3 = sample[0]
			if at.y<.52 and actor.is_visible_in_tree() and not view.held:
				at.y = 0.
				if grounded[0] == Vector3.INF:
					grounded[0] = at
				elif at.distance_to(grounded[0])>.06:
					echo.furrow(grounded[0],at,true)
					grounded[0] = at
	# Снимаем позу при обновлении костей. После кадра Godot откатывает изменения модификаторов.
	if is_instance_valid(sk):
		sk.skeleton_updated.connect(take)
	await get_tree().create_timer(seconds + .09, false).timeout
	if is_instance_valid(sk) and sk.skeleton_updated.is_connected(take):
		sk.skeleton_updated.disconnect(take)
	if is_inside_tree() and not view.held:
		spill(sample[0], key)
		if is_instance_valid(actor) and actor.is_visible_in_tree():
			echo.landed(actor,sample[0])


const Stride = preload("res://wash/stride.gd")
var steps: Dictionary = {}
var breaths := 0
var dust_count := 0
var actors: Array[Node3D] = []
var rigs: Array[Skeleton3D] = []

const SOLES := [Color("250205ac"), Color("2e0206e4"), Color("320205fc")]


static func blood_step(model: Node3D, water: bool, step: bool) -> int:
	if model == null: return 0
	var left := clampi(model.get_meta(&"sable_blood", 0), 0, SOLES.size())
	if left == 0: return 0
	if water:
		model.set_meta(&"sable_blood", 0)
		return 0
	if not step: return 0
	model.set_meta(&"sable_blood", left - 1)
	return left


func _wind() -> Vector4:
	return basins.wind if basins!=null else Vector4.ZERO


func landing(at: Vector3) -> float:
	var floor_id:=Senses.floor_at(Vector2i(floori(at.x),floori(at.z)))
	if floor_id=="water" or (camp!=null and camp.get("floor_view").on_ford(Vector2(at.x,at.z))): return 1.
	if basins==null or floor_id=="snow": return 0.
	return basins.level(at)


func _print_step(contact: Dictionary, key: String, quiet: bool, model: Node3D) -> void:
	var at: Vector3 = contact.at
	var dir: Vector3 = contact.dir
	var cell := Vector2i(floori(at.x),floori(at.z))
	var floor_id := Senses.floor_at(cell)
	var ford: bool = camp != null and camp.get("floor_view").on_ford(Vector2(at.x,at.z))
	var earth := surface_ok(floor_id,camp != null,ford)
	var pool:=footing._nearest(at)
	if pool!=null:
		if (pool is MeshInstance3D and pool.has_meta(&"spill_face") or pool is Mark and pool.spread_seconds==0.) and not contact.pivot:
			var strength:=clampf(contact.speed/3.,.55,1.12)*(.56 if quiet else 1.)
			footing.stir(at,contact.side,strength)
		return
	var depth:=0.
	var damp:=basins.wet if basins != null else 0.
	if not ford and floor_id not in ["water","snow"] and damp>.01 and (earth or basins.level(at)>.075):
		depth=basins.contact(self,model,contact,key,quiet)
	var fresh:=blood_step(model,ford or floor_id=="water" or depth>.68,earth and not contact.pivot)
	if not earth: return
	if not WorldState.combat.is_empty():
		echo.press(at,.43,.78)
	var running: bool = contact.speed > 3.75
	if not contact.pivot:
		var mark := Mark.new()
		add_child(mark)
		var ink: Color = SOLES[fresh - 1] if fresh > 0 else Color(cfg.wet)
		if fresh == 0:
			ink = ink.lerp(Color("281811cc"),damp*.8)
		ink.a *= 1.-.87*depth
		ink.a *= .51 if quiet else (1. if running else .85)
		var side := 1. if contact.side == 0 else -1.
		var stamp: int = contact.side + (3 if fresh == SOLES.size() else 0)
		mark.draw("footprints",at,key,ink,float(cfg.print_m)*(.89 if quiet else (1.08 if running else 1.)),0.,camp != null,stamp,cfg.print_s)
		mark.rotation.y = atan2(-dir.x,-dir.z)+side*.09
		tracks.append(mark)
		if tracks.size()>int(cfg.prints):
			var old: Variant = tracks.pop_front()
			if is_instance_valid(old): old.queue_free()
	if quiet or damp > .31 or (basins != null and basins.rain > .27) or floor_id in ["mud","snow"]: return
	var strength := .44 if contact.pivot else (1. if running else .49)
	var tint := Color(cfg.dust_dark if night else cfg.dust_sun)
	tint.a *= strength
	var plume := InkFx.fly(self,"dust_run",at+Vector3.UP*.096,-dir,key)
	if plume == null: return
	dust_count += 1
	plume.lift(8)
	plume.dress(float(cfg.dust_m)*(.45+strength*.48),tint)
	plume._mat.set_shader_parameter("mirror",contact.side==1)
	plume._fps = 15. if running else 12.
	var flow:=_wind()
	var wind := -dir*.18*strength + Vector3.UP*.108 + Vector3(flow.x,0.,flow.y)*.34
	plume.create_tween().tween_property(plume,"position",plume.position+wind,.54).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _nearby() -> void:
	actors.clear()
	rigs.clear()
	for group: Dictionary in [view._people, view._units]:
		for code: String in group:
			var data: Dictionary = group[code]
			var actor: Node3D = data.node
			var fig := data.figure as PersonFigure
			if fig==null or fig._dead or not is_instance_valid(fig.skeleton) or not actor.is_visible_in_tree(): continue
			if actor.global_position.distance_squared_to(view.noah.global_position)>36.: continue
			if WorldState.npcs.get(code,{}).get("activity","")=="sleep": continue
			if actor in actors: continue
			actors.append(actor)
			rigs.append(fig.skeleton)
			if actors.size()>=int(cfg.near_limit): return

func _actor(actor: Node3D, rig: Skeleton3D, hero: bool, delta: float, outdoors: bool) -> void:
	if not is_instance_valid(rig) or not is_instance_valid(actor) or not actor.is_visible_in_tree(): return
	if actor.get_meta("fallen",false) or (view.motion.victim==actor and view.motion.landed and view.motion.event.get("killed",false)): return
	if hero and (view.figure._noah_dying or WorldState.noah_sleep!=""): return
	var id := actor.get_instance_id()
	var key := "noah" if hero else str(actor.name)
	if not steps.has(id):
		var fresh := Stride.new()
		fresh.next_breath = .37 if hero else .52+float(key.hash()%21)*.067
		steps[id]=fresh
	var state: Stride = steps[id]
	if age-state.last_seen>.55: state.last = Vector3.INF
	state.last_seen=age
	var quiet: bool = hero and WorldState.sneak
	var contact := state.sample(actor,rig,delta,float(cfg.step_m),quiet)
	footing.follow(self,actor,rig,state)
	var attack: bool = view.motion.attacker==actor and view.motion.event.get("k","")=="hit"
	if attack: state.effort = maxf(state.effort,.84)
	if outdoors and not contact.is_empty():
		_print_step(contact,key+str(contact.index),quiet,actor.get_node_or_null("Model") as Node3D)
	if basins != null:
		basins.coat(actor.get_node_or_null("Model") as Node3D,delta)
	if not outdoors or not night or not cfg.cold_nights: return
	state.next_breath -= delta
	if state.next_breath>0. or attack: return
	exhale(actor,rig,key,state.effort)
	state.next_breath = Stride.breath_period(cfg.breath_seconds,state.effort)

func exhale(actor: Node3D, sk: Skeleton3D, key: String, effort: float = 0.) -> void:
	if not is_instance_valid(sk) or not actor.is_visible_in_tree() or actor.get_meta("fallen", false):
		return
	var head := sk.find_bone("Head")
	if head < 0:
		return
	var dir := actor.global_basis.z.normalized()
	var mouth := sk.to_global(sk.get_bone_global_pose(head).origin) + dir * .12 + Vector3.UP * .049
	var fx := InkFx.fly(self, "breath_loop", mouth, dir, key)
	if fx == null: return
	breaths += 1
	fx._loop = false
	var tint := Color(cfg.breath)
	tint.a *= .75+.25*effort
	fx.dress(float(cfg.breath_size)*(.86+.31*effort),tint)
	fx.lift(9)
	fx._fps = 7.6+2.7*effort
	var drift := dir*(.12+.15*effort)+Vector3.UP*.16
	fx.create_tween().tween_property(fx,"position",fx.position+drift,.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fx._mat.set_shader_parameter("directed", true)
	fx._mat.set_shader_parameter("anchor", .26)


func _process(delta: float) -> void:
	if view is WorldView and view.held:
		echo.advance(delta,true)
		_freeze_contact()
		return
	if view != null:
		if WorldState.step < echo.last_step:
			echo.reset()
			cinders.reset()
			_reset_flare()
			if InkFx.can_show() and not WorldState.combat.is_empty(): sync(WorldState.combat)
			scene_cue.reset()
		echo.last_step = WorldState.step
		var recall: bool = view.memory != null and not view.memory.active.is_empty()
		echo.advance(delta,view.held,recall)
		if not view.held and (not echo.resting.is_empty() or not WorldState.combat.is_empty() or not echo.carried.is_empty()):
			echo.follow(view)
	if view == null or not view.is_visible_in_tree() or view.held:
		scene_cue.stop()
		if not footing.sheets.is_empty() or not footing.surfaces.is_empty(): footing.reset()
		steps.clear()
		return
	var dark := not Clock.is_daylight(WorldState.step)
	for i: int in range(plumes.size() - 1, -1, -1):
		if not is_instance_valid(plumes[i]):
			plumes.remove_at(i)
			continue
		if plumes[i]._ink_smoke: plumes[i]._mat.set_shader_parameter("wind",Vector2(_wind().x,_wind().y))
		if dark != night:
			plumes[i]._mat.set_shader_parameter("tint", Color(cfg.smoke_night if dark else cfg.smoke_day))
	if dark!=night:
		for area: Variant in areas.values():
			if is_instance_valid(area) and area is Mark and area.coat!=null:
				area.coat.set_shader_parameter("night",float(dark))
	night = dark
	age += delta
	formation.update(view, delta)
	scene_cue.advance(view,delta)
	if cinders.busy():
		cinders.advance(delta,basins.rain if basins != null else 0.,night,_wind())
	for effect: Hearth in hearths:
		var burn := 1. if basins == null else Basins.flame(basins.soaked,basins.rain,effect.small)
		effect.update_heat(age,night,burn)
	flare.tick(delta,_wind(),float(night),basins.rain if basins!=null else 0.)
	var outdoors: bool = camp==null or not camp.get("fill").visible
	footing.begin(self,outdoors)
	_actor(view.noah,view.figure._noah_skeleton,true,delta,outdoors)
	neighbours -= delta
	if neighbours<=0.:
		neighbours=.35
		_nearby()
		for id: int in steps.keys():
			if age-steps[id].last_seen>1.: steps.erase(id)
	for i: int in actors.size():
		if is_instance_valid(actors[i]) and is_instance_valid(rigs[i]):
			_actor(actors[i],rigs[i],false,delta,outdoors)
	footing.finish()
