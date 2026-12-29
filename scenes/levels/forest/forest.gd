extends Node3D
## Самостоятельный слой. Автоматически следит за Noah у родителя и группой forest_figures.
const Atlas = preload("res://scenes/levels/forest/atlas.gd")
const INK: Shader = preload("res://shaders/forest.gdshader")
const BUSH_INK: Shader = preload("res://shaders/bush.gdshader")
const LAYOUT := "res://scenes/levels/forest/forest_layout.json"
const BLOCK := 24.
const BUSH_SCALE := .90
const FIGURE_LIMIT := 16
const SIGHT_TIME := .32
const IMPACT_LIMIT := 4
@export var populate: bool = true
var meshes: Array[Mesh] = []
var inks: Array[ShaderMaterial] = []
var bush_ink: ShaderMaterial
var fern_ink: ShaderMaterial
var _fall_pressure := 0.0
var _loads: Dictionary[int,float] = {}
var _bush_view := 0.
var _gaze := Vector2.ZERO
var cells: Dictionary[Vector2i,Array] = {}
var fading: Array[Branch] = []
var shrubs: Array[Branch] = []
var ferns: Array[Branch] = []
var hero: Node3D
var contacts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scenes/levels/forest/contacts.json"))
var _world: WorldView
var _grass: ShaderMaterial
var _impacts: Array[Vector4] = []
var _directions: Array[Vector2] = []
var light_centers := PackedVector2Array()
var lift := 0.
var _view_key: Array = []
var _sight: ImageTexture
var _mask: Image
var _corner := Vector2i.ZERO
var _shown: Image
var _start: PackedByteArray
var _elapsed := SIGHT_TIME
var _unseen: Dictionary[int,bool] = {}
var _look := -1


class Branch:
	var batch: MultiMesh
	var slot: int
	var data: Color
	var foot: Vector3
	var height: float
	var radius: float
	var bare: float
	var lean := 0.
	var lateral := Vector3.ZERO
	var target: float = 0.


func _ready() -> void:
	hero = get_parent().get_node_or_null("Noah") as Node3D
	var grass := get_node_or_null("../Grass")
	if grass != null:
		_grass = grass.get("material") as ShaderMaterial
	for id: int in Atlas.HEIGHTS.size():
		var mesh := load("res://assets/trees/%02d.res"%id) as Mesh
		meshes.append(mesh)
	for sheet: int in Atlas.SHEETS.size():
		var mat := ShaderMaterial.new()
		mat.shader = INK
		mat.set_shader_parameter("birch",sheet==1)
		mat.set_shader_parameter("sheet",load("res://assets/trees/%s.png"%Atlas.SHEETS[sheet]))
		mat.set_shader_parameter("tint",[Vector3(.53,.85,.67),Vector3(.57,.74,.72),
				Vector3(.52,.81,.67),Vector3(.71,.74,.61),Vector3(.58,.68,.59)][sheet])
		inks.append(mat)
	bush_ink = _foliage_material(6)
	fern_ink = _foliage_material(8)
	fern_ink.set_shader_parameter("fern",true)
	if populate:
		plant(JSON.parse_string(FileAccess.get_file_as_string(LAYOUT)) as Array)


func _foliage_material(id: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BUSH_INK
	for param: String in ["sheet","tint"]:
		mat.set_shader_parameter(param,inks[Atlas.sheet(id)].get_shader_parameter(param))
	inks.append(mat)
	return mat


func plant(layout: Array) -> void:
	var bins: Dictionary[Vector3i,Array] = {}
	for row: Dictionary in layout:
		var id: int = Atlas.mesh_id(row.type,int(row.variant))
		var pos := Vector3(row.cell[0]+.5,0.,row.cell[1]+.5)
		var key := Vector3i(floori(pos.x/BLOCK),floori(pos.z/BLOCK),id)
		if not bins.has(key):
			bins[key] = []
		bins[key].append(row)
	for key: Vector3i in bins:
		_batch(key.z,bins[key])


func _batch(id: int, rows: Array) -> void:
	var node := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = meshes[id]
	batch.instance_count = rows.size()
	node.material_override = bush_ink if id in [6,7] else inks[Atlas.sheet(id)]
	if id in [8,9]:
		node.material_override = fern_ink
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		var pos := Vector3(row.cell[0]+.5,0.,row.cell[1]+.5)
		var size: float = row.scale
		# Один масштаб для росписи и радиуса касания. Клетка укрытия остаётся прежней.
		if row.type=="bush":
			size *= BUSH_SCALE
		var basis3 := Basis(Vector3.UP,deg_to_rad(row.rotation)).scaled(Vector3.ONE*size)
		if row.get("mirror",false):
			basis3 = basis3*Basis(Vector3(.0,.0,1.),Vector3.UP,Vector3(1.,.0,.0))
		var phase := fposmod(pos.x*3.13+pos.z*1.35+id*2.7,TAU)
		var data := Color(phase,.95+.16*sin(phase*3.5),0.,float(row.type=="bush"))
		batch.set_instance_transform(i,Transform3D(basis3,pos))
		batch.set_instance_custom_data(i,data)
		if row.type=="fern":
			var fern := Branch.new()
			fern.foot = pos
			fern.radius = size*(.92 if id==8 else 1.05)
			fern.batch = batch
			fern.slot = i
			fern.data = data
			ferns.append(fern)
		elif row.type=="bush":
			var bush := Branch.new()
			bush.foot = pos
			bush.lateral = basis3.inverse().transposed()*Vector3(.707107,0.,-.707107)
			bush.radius = size*(1.22 if id==6 else 1.4)
			bush.batch = batch
			bush.slot = i
			bush.data = data
			shrubs.append(bush)
		elif Atlas.tree(id):
			var tree := Branch.new()
			tree.foot = pos
			tree.data = data
			tree.height = Atlas.HEIGHTS[id]*size
			tree.radius = (3.4 if id>=16 else [3.4,2.77,1.42][id/2])*size
			if id==17:
				# Смещение вершины на листе snag с учётом зеркального отражения.
				tree.lean = 3.*size*(-1. if row.get("mirror",false) else 1.)
			tree.bare = Atlas.bare(id)*size
			tree.batch = batch
			tree.slot = i
			var key := Vector2i(floori(pos.x/8.),floori(pos.z/8.))
			if not cells.has(key):
				cells[key] = []
			cells[key].append(tree)
	node.multimesh = batch
	node.extra_cull_margin = .85 if id in [6,7,8,9] else .1
	add_child(node)


func _bend_bushes(delta: float, targets: Array[Vector3]) -> void:
	for bush: Branch in shrubs:
		var foot := bush.foot
		var nearest := bush.radius*bush.radius
		for target: Vector3 in targets:
			var squared := target.distance_squared_to(bush.foot)
			if squared<nearest:
				nearest = squared
				foot = target
		if nearest>=bush.radius*bush.radius and bush.data.b==0.:
			continue
		var amount := 1.-smoothstep(.32,bush.radius,sqrt(nearest))
		# Быстро уступаем шагу, отпускаем ветви за те же 1,5 с, что и траву.
		var duration := .14 if amount>bush.data.b else 1.5
		var bend := move_toward(bush.data.b,amount,delta/duration)
		# В альфа-канале куста храним место касания относительно оси рисунка.
		var contact := bush.data.a
		if amount>0. and (amount>=bush.data.b or amount>=.72):
			var side := clampf((foot-bush.foot).dot(bush.lateral),-.76,.76)
			# Первая точка контакта сразу на краю. При выходе ветка
			# пружинит на месте и не тянется за уходящей фигурой.
			var response := 1. if bush.data.b==0. else 1.-exp(-16.*delta)
			contact = lerpf(contact,1.+side*.5,response)
		if bend==0.:
			contact = 1.
		if bend!=bush.data.b or not is_equal_approx(contact,bush.data.a):
			bush.data.a = contact
			bush.data.b = bend
			bush.batch.set_instance_custom_data(bush.slot,bush.data)


## У папоротника плоская розетка. Храним обе координаты шага в G и A,
## чтобы после ухода нога не тянула за собой уже согнутые листья.
func _bend_ferns(delta: float, targets: Array[Vector3]) -> void:
	for fern: Branch in ferns:
		var nearest := fern.radius*fern.radius
		var offset := Vector3.ZERO
		for target: Vector3 in targets:
			var d := target-fern.foot
			if d.length_squared() < nearest:
				nearest = d.length_squared()
				offset = d
		var amount := 1.-smoothstep(.24,fern.radius,sqrt(nearest))
		if amount == 0. and fern.data.b == 0.:
			continue
		var data := fern.data
		if amount > 0.:
			var follow_step := 1. if data.b == 0. else 1.-exp(-22.*delta)
			data.g = lerpf(data.g,offset.x,follow_step)
			data.a = lerpf(data.a,offset.z,follow_step)
		data.b = move_toward(data.b,amount,delta/(.09 if amount > data.b else 1.2))
		if data != fern.data:
			fern.data = data
			fern.batch.set_instance_custom_data(fern.slot,data)


func _set_pressure(param: StringName, value: Variant) -> void:
	for ink: ShaderMaterial in inks:
		ink.set_shader_parameter(param,value)
	if _grass != null:
		_grass.set_shader_parameter(param,value)


func _bind_world(world: WorldView) -> void:
	if _world == world:
		return
	if is_instance_valid(_world) and _world.contact_shown.is_connected(_on_contact):
		_world.contact_shown.disconnect(_on_contact)
	_world = world
	if world != null:
		world.contact_shown.connect(_on_contact)


func _on_contact(who: String, target: String, kind: String, at: Vector3) -> void:
	if kind not in ["blood","wound","blunt","armor"]:
		return
	var victim: Node3D = WorldView.Motion.entry(_world,target).get("node")
	if not is_instance_valid(victim) or not victim.is_visible_in_tree():
		return
	var actor: Node3D = WorldView.Motion.entry(_world,who).get("node")
	var direction := Vector2.ZERO
	if is_instance_valid(actor) and actor.is_visible_in_tree():
		var offset := at-actor.global_position
		direction = Vector2(offset.x,offset.z).normalized()
	_impact(at,direction,contacts.hit_radius)


## Точка удара остаётся на земле, пока фигура отшатывается.
func _impact(at: Vector3, direction: Vector2, radius: float) -> void:
	if _impacts.size() == IMPACT_LIMIT:
		_impacts.pop_front()
		_directions.pop_front()
	_impacts.append(Vector4(at.x,at.z,radius,0.))
	_directions.append(direction)


func _advance_impacts(delta: float) -> void:
	if _impacts.is_empty():
		return
	for i: int in range(_impacts.size()-1,-1,-1):
		_impacts[i].w += delta/float(contacts.duration)
		if _impacts[i].w >= 1.:
			_impacts.remove_at(i)
			_directions.remove_at(i)
	_set_pressure("impact_count",_impacts.size())
	if _impacts.is_empty():
		return
	var points := PackedVector4Array()
	for hit: Vector4 in _impacts:
		# Один прогиб и более слабый обратный ход.
		var t := hit.w
		hit.w = sin(TAU*t)*(1.-t)*(1.-t)*1.55
		points.append(hit)
	var dirs := PackedVector2Array(_directions)
	points.resize(IMPACT_LIMIT)
	dirs.resize(IMPACT_LIMIT)
	_set_pressure("impact_points",points)
	_set_pressure("impact_dirs",dirs)


## При падении опора Ноя остаётся на месте, а тело ложится вдоль земли.
## Снимаем позу с проигрываемой модели, пока мир уже восстановлен после смерти.
func _press_foliage(world: WorldView, delta: float) -> void:
	if world == null or not world.held or not world.figure._noah_dying:
		if _fall_pressure > 0.0:
			_fall_pressure = move_toward(_fall_pressure, 0.0, delta / 1.5)
			_set_pressure("fall_pressure", _fall_pressure)
		return
	var sk := world.figure._noah_skeleton
	if not is_instance_valid(sk):
		return
	var head_id := sk.find_bone(&"Head")
	var hips_id := sk.find_bone(&"Hips")
	if head_id < 0 or hips_id < 0:
		return
	var base := hero.global_position
	var hips := sk.to_global(sk.get_bone_global_pose(hips_id).origin)
	var head := sk.to_global(sk.get_bone_global_pose(head_id).origin)
	var height := lerpf(hips.y, head.y, .45) - base.y
	# Ветки не отскакивают вслед за коротким движением головы после удара о землю.
	var load_amount := 1.0 - smoothstep(.44, 1.23, height)
	var previous := _fall_pressure
	_fall_pressure = move_toward(_fall_pressure, maxf(load_amount, _fall_pressure), delta * 5.0)
	if previous < contacts.landing and _fall_pressure >= contacts.landing:
		_impact(hips.lerp(head,.45),Vector2.ZERO,contacts.fall_radius)
	_set_pressure("fall_pressure", _fall_pressure)
	_set_pressure("fall_base", Vector2(base.x,base.z))
	_set_pressure("fall_hips", Vector2(hips.x,hips.z))
	_set_pressure("fall_head", Vector2(head.x,head.z))


# При переносе из боя в FallenView сохраняется тот же узел, в том числе у жителей.
func _press_actors(world: WorldView, delta: float) -> void:
	var loads: Dictionary[int,float] = {}
	var axes := PackedVector4Array()
	var tips := PackedVector4Array()
	if world != null:
		for group: Array in [world._units.values(),world._people.values(),world.fallen.entries]:
			for data: Dictionary in group:
				if loads.size() >= FIGURE_LIMIT:
					break
				var actor: Node3D = data.node
				var fig: PersonFigure = data.get("figure")
				if fig == null or fig.fall == null or not actor.is_visible_in_tree():
					continue
				if not fig._dead and fig.current_anim() != fig.fall.clip_name:
					continue
				var id := actor.get_instance_id()
				if loads.has(id) or actor.global_position.distance_squared_to(world.noah.global_position) > 625.:
					continue
				var sk := fig.skeleton
				var h := sk.find_bone(&"Head")
				var pelvis := sk.find_bone(&"Hips")
				if h < 0 or pelvis < 0:
					continue
				var base := actor.global_position
				var hips := sk.to_global(sk.get_bone_global_pose(pelvis).origin)
				var head := sk.to_global(sk.get_bone_global_pose(h).origin)
				var height := lerpf(hips.y,head.y,.45)-base.y
				var weight := 1.-smoothstep(.44,1.23,height)
				var old: float = _loads.get(id,0.)
				loads[id] = move_toward(old,maxf(old,weight),delta*5.)
				if old < contacts.landing and loads[id] >= contacts.landing and not fig._dead:
					_impact(hips.lerp(head,.45),Vector2.ZERO,contacts.fall_radius)
				axes.append(Vector4(base.x,base.z,hips.x,hips.z))
				tips.append(Vector4(head.x,head.z,loads[id],0.))
	if loads.size() != _loads.size():
		_set_pressure("body_count",loads.size())
	_loads = loads
	if not loads.is_empty():
		axes.resize(FIGURE_LIMIT)
		tips.resize(FIGURE_LIMIT)
		_set_pressure("body_axes",axes)
		_set_pressure("body_tips",tips)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var targets: Array[Vector3] = []
	var live := is_instance_valid(hero) and hero.is_visible_in_tree() and hero.get_parent() is WorldView
	_bind_world(hero.get_parent() as WorldView if live else null)
	_press_foliage(hero.get_parent() as WorldView if live else null, delta)
	_press_actors(hero.get_parent() as WorldView if live else null,delta)
	_advance_impacts(delta)
	var inside := live and not (hero.get_parent() as WorldView).held and Grid.in_bush(WorldState.noah_cell())
	var open := move_toward(_bush_view,1. if inside else 0.,delta/SIGHT_TIME)
	if open != _bush_view:
		_bush_view = open
		bush_ink.set_shader_parameter("bush_view",open)
	if inside:
		var aim := Vector2(WorldState.DIRS[WorldState.noah_dir]).normalized()
		if _gaze != aim:
			_gaze = aim if _gaze == Vector2.ZERO else _gaze.move_toward(aim,delta*2./SIGHT_TIME)
			bush_ink.set_shader_parameter("look_dir",_gaze)
	elif open == 0.:
		_gaze = Vector2.ZERO
	_update_sight(live)
	_blend_sight(delta)
	if is_instance_valid(hero) and hero.is_visible_in_tree():
		targets.append(to_local(hero.global_position))
	# Сначала видимые бойцы, чтобы жители вне кадра не заняли лимит шейдера.
	if camera!=null and live and not WorldState.combat.is_empty():
		var world := hero.get_parent() as WorldView
		var hidden_now: Dictionary[int,bool] = {}
		for unit: Dictionary in world._units.values():
			var actor: Node3D = unit.node
			var id := actor.get_instance_id()
			if not actor.is_visible_in_tree() or unit.has("sight_fade"):
				hidden_now[id] = true
				continue
			if camera.is_position_in_frustum(actor.global_position+Vector3.UP*.88):
				targets.append(to_local(actor.global_position))
				if _look!=WorldState.noah_dir and _unseen.has(id):
					_reveal_actor(actor)
		_unseen = hidden_now
		_look = WorldState.noah_dir
	else:
		_unseen.clear()
		_look = -1
	for figure: Node in get_tree().get_nodes_in_group("forest_figures"):
		if figure is Node3D and figure.is_visible_in_tree():
			var pos := to_local(figure.global_position)
			if not targets.has(pos):
				targets.append(pos)
	_bend_bushes(delta,targets)
	_bend_ferns(delta,targets)
	if camera!=null:
		follow(targets,global_basis.inverse()*camera.global_basis,delta)


# Только появление уже обнаруженной модели. Не меняем visible, наведение и ход боя.
static func _reveal_actor(actor: Node3D) -> void:
	var tween: Tween
	for part: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if part.is_visible_in_tree() and part.layers!=0 and part.transparency==0.:
			if tween==null:
				tween = actor.create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
			part.transparency = .96
			tween.tween_property(part,"transparency",0.,SIGHT_TIME).set_ease(Tween.EASE_IN_OUT)
			part.set_meta("forest_reveal", tween)
			tween.finished.connect(part.remove_meta.bind("forest_reveal"), CONNECT_ONE_SHOT)


# Маска применяется только к лесу между камерой и видимой клеткой.
# Решение о показе самих бойцов остаётся у WorldView.
static func sight_cells() -> Dictionary[Vector2i,int]:
	var combat: Dictionary = WorldState.combat
	if combat.is_empty():
		return StealthOverlay.visible_cells(["noah"])
	var lit: Dictionary[Vector2i,int] = {}
	var origin := WorldState.noah_cell()
	var area := Grid.astar.region.intersection(Rect2i(origin,Vector2i.ONE).grow(Senses.max_view()))
	for y: int in range(area.position.y,area.end.y):
		for x: int in range(area.position.x,area.end.x):
			var cell := Vector2i(x,y)
			if Combat.noah_sees_cell(combat, CombatGrid.from_world(cell, combat)):
				lit[cell] = 1
	return lit


func _update_sight(live: bool) -> void:
	if not live:
		if not _view_key.is_empty():
			_view_key.clear()
			_shown = null
			_elapsed = SIGHT_TIME
			for ink: ShaderMaterial in inks:
				ink.set_shader_parameter("has_sight",false)
		return
	var origin := WorldState.noah_cell()
	var combat: Dictionary = WorldState.combat
	var key := [origin,StealthOverlay.CampSight.key(),Senses.view_light_key(),Body.view_minus(),
			CombatGrid.noah(combat),CombatGrid.kind(combat),combat.get("smoke",[]).duplicate(true),Senses.max_view()]
	if key==_view_key:
		return
	_view_key = key
	var radius := Senses.max_view()+1
	var corner := origin-Vector2i.ONE*radius
	var side := 2*radius+1
	if _mask==null or _mask.get_width()!=side:
		_mask = Image.create_empty(side,side,false,Image.FORMAT_R8)
	else:
		_mask.fill(Color.BLACK)
	for cell: Vector2i in sight_cells():
		_mask.set_pixelv(cell-corner,Color.WHITE)
	# Даже при развороте на полпути начинаем с показанного кадра.
	# При ходьбе оставляем старый просвет на прежних мировых клетках.
	if _shown==null or _shown.get_width()!=side:
		_shown = _mask.duplicate()
		_sight = ImageTexture.create_from_image(_shown)
		_elapsed = SIGHT_TIME
	else:
		if corner!=_corner:
			var shifted := Image.create_empty(side,side,false,Image.FORMAT_R8)
			shifted.blit_rect(_shown,Rect2i(Vector2i.ZERO,_shown.get_size()),_corner-corner)
			_shown = shifted
		_start = _shown.get_data()
		_elapsed = 0.
	_corner = corner
	for ink: ShaderMaterial in inks:
		ink.set_shader_parameter("has_sight",true)
		ink.set_shader_parameter("sight",_sight)
		ink.set_shader_parameter("sight_corner",Vector2(corner))


func _blend_sight(delta: float) -> void:
	if _elapsed>=SIGHT_TIME:
		return
	_elapsed = minf(SIGHT_TIME,_elapsed+delta)
	var t := smoothstep(0.,SIGHT_TIME,_elapsed)
	var pixels := _mask.get_data()
	for i: int in pixels.size():
		if pixels[i]!=_start[i]:
			pixels[i] = roundi(lerpf(_start[i],pixels[i],t))
	_shown.set_data(_mask.get_width(),_mask.get_height(),false,Image.FORMAT_R8,pixels)
	_sight.update(_shown)


func follow(targets: Array[Vector3], view: Basis, delta: float) -> void:
	var centers := PackedVector2Array()
	for point: Vector3 in targets:
		var world := to_global(point)
		centers.append(Vector2(world.x,world.z))
		if centers.size()==FIGURE_LIMIT:
			break
	if centers!=light_centers:
		light_centers = centers.duplicate()
		var count := centers.size()
		centers.resize(FIGURE_LIMIT)
		for ink: ShaderMaterial in inks:
			ink.set_shader_parameter("figures",centers)
			ink.set_shader_parameter("figure_count",count)
	for tree: Branch in fading:
		tree.target = 0.
	for point: Vector3 in targets:
		var tile := Vector2i(floori(point.x/8.),floori(point.z/8.))
		for z: int in range(tile.y-1,tile.y+4):
			for x: int in range(tile.x-1,tile.x+4):
				var key := Vector2i(x,z)
				if not cells.has(key):
					continue
				for tree: Branch in cells[key]:
					if tree.target>0. or not obscures(point,view,tree.foot,tree.height,tree.radius,tree.bare,tree.lean):
						continue
					tree.target = 1.
					if tree.data.b==0.:
						fading.append(tree)
	for i: int in range(fading.size()-1,-1,-1):
		var tree: Branch = fading[i]
		if tree.data.b!=tree.target:
			tree.data.b = move_toward(tree.data.b,tree.target,delta/.30)
			tree.batch.set_instance_custom_data(tree.slot,tree.data)
		if tree.data.b==0.:
			fading.remove_at(i)
	var amount := move_toward(lift,0. if fading.is_empty() or targets.is_empty() else .5,delta/.6)
	if amount!=lift:
		lift = amount
		for ink: ShaderMaterial in inks:
			ink.set_shader_parameter("shadow_lift",lift)


static func obscures(point: Vector3, view: Basis, foot: Vector3, height: float, radius: float, bare: float, lean: float=0.) -> bool:
	var relative: Vector3 = view.transposed()*(point+Vector3.UP*.88-foot)
	var top: float = height*view.y.y
	if top<=0. or relative.z>radius or relative.y<bare-.73 or relative.y>top+.81:
		return false
	var spread := 1.-.77*smoothstep(.35,1.,relative.y/top)
	return absf(relative.x-lean*clampf(relative.y/top,0.,1.))<radius*spread+.56
