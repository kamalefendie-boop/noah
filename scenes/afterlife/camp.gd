extends Node3D
## Следы живут только на сцене. Порядок событий и проходимость задаёт мир.
const Timber = preload("res://scenes/levels/mill/kit.gd")
const Places = preload("res://scenes/levels/camp_places.gd")
const Kit = preload("res://scenes/levels/prop_kit.gd")
const SkyCycle = preload("res://scenes/levels/sky_cycle.gd")
const Marks = preload("res://scenes/afterlife/marks.gdshader")
const Shell = preload("res://scenes/levels/tent/shell.gd")
const Details = preload("res://scenes/levels/paint_probe/camp_details.gd")
enum { CONTACT, BOOT, HOOF, MIST, GNAT, DUST }
enum { HOME, DARK, SORTED, PACKED }
var view: WorldView
var stage: Node3D
var land: ShaderMaterial
var homes: Array[Dictionary] = []
var footprints: Array[MeshInstance3D] = []
var fog: Array[MeshInstance3D] = []
var motes: Array[MeshInstance3D] = []
var dust: MeshInstance3D
var previous := Vector3.ZERO
var cursor := 0
var last_step := -1
var damp := 0.
var cloud := 0.


static func state(people: Array, now: int) -> int:
	if people.is_empty():
		return HOME
	var age := now
	for who: String in people:
		if not WorldState.dead_at.has(who) or WorldState.npcs.get(who,{}).get("out","") != "dead":
			return HOME
		age = mini(age, now-int(WorldState.dead_at[who].step))
	if age < 0:
		return HOME
	if age >= int(InkRecord.cfg.camp.pack_minutes)*Clock.STEPS_PER_MINUTE:
		return PACKED
	if age >= int(InkRecord.cfg.camp.clear_minutes)*Clock.STEPS_PER_MINUTE:
		return SORTED
	return DARK


func bind(field: WorldView, backdrop: Node3D) -> void:
	view = field
	stage = backdrop
	land = stage.ground_plate.material_override
	LoopManager.world_restored.connect(_reset,CONNECT_DEFERRED)
	for tent: Shell in stage.tents:
		if tent.visible:
			_pitch(tent)
	if DisplayServer.get_name() != "headless":
		for person: Dictionary in view._people.values():
			_stamp(CONTACT, Vector2(.95,.69), Vector3.ZERO, person.node)
		_stamp(CONTACT, Vector2(.76,.59), Vector3.ZERO, view.noah)
		# При наличии скелета отпечатки обеих ступней и пыль уже рисует Wash.
		if view.wash == null or not is_instance_valid(view.figure._noah_skeleton):
			for i: int in int(InkRecord.cfg.camp.track_limit):
				var foot := _stamp(BOOT,Vector2(.145,.262),Vector3.ZERO,self)
				foot.hide()
				footprints.append(foot)
			dust = _stamp(DUST,Vector2(.52,.35),Vector3.ZERO,self)
		for id: String in ["cart_1","cart_2","cart_3"]:
			if not stage.objects.has(id):
				continue
			var wagon: Node3D = stage.objects[id]
			for i: int in 9:
				var pos := Vector3(.21*(-1 if i%2 else 1)+.05*sin(i),0,1.84+.36*i)
				var hoof := _stamp(HOOF,Vector2(.195,.20),pos,wagon)
				hoof.rotation.y = sin(i*1.71)*.29
		for i: int in 7:
			var pos := Vector3(cos(i*2.39)*1.92, .43+.11*i,sin(i*2.39)*1.92)
			motes.append(_stamp(GNAT,Vector2(.027,.017),stage.fire+pos,self,i*8.4))
		for i: int in 6:
			fog.append(_stamp(MIST,Vector2(5.4,1.06),stage.fire+Vector3(i*2-6,.36,3.4*sin(i*1.89)),self,i*6.2))
	_reset({})


func _stamp(kind: int, extent: Vector2, pos: Vector3, parent: Node3D, phase := 0.) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var patch := PlaneMesh.new()
	patch.size = extent
	var paint := ShaderMaterial.new()
	paint.shader = Marks
	paint.set_shader_parameter("kind",kind)
	paint.set_shader_parameter("phase",phase)
	node.material_override = paint
	node.mesh = patch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	if kind >= MIST:
		patch.orientation = PlaneMesh.FACE_Z
		node.rotation_degrees = Vector3(-50,45,0)
		node.extra_cull_margin = 1.
	else:
		pos.y = .016
	node.position = pos
	return node


func _prop(parent: Node3D, id: String, pos: Vector3) -> Node3D:
	var part := Kit.make(id if Kit.has(id) else "mug")
	parent.add_child(part)
	part.position = pos
	var shade := _stamp(CONTACT,Vector2(.52,.39),pos,parent)
	part.visibility_changed.connect(func() -> void: shade.visible = part.visible)
	return part


func _pitch(tent: Shell) -> void:
	var porch := Node3D.new()
	add_child(porch)
	porch.global_transform = tent.global_transform
	var kit: Array = Details.PROPS.get(tent.tent_id,["bowl","mug"])
	var things := Node3D.new()
	porch.add_child(things)
	var origin := Vector3(tent.door*(tent.half_length+.19),.01,tent.half_width*.69)
	# Вдоль полога, за краем входа (±.80 м). У возниц меньше места,
	# поэтому рядом с ведром узкая фляга. Вперёд не выступаем (#722).
	var corner := origin
	corner.z = minf(1.40,tent.half_width-.19)
	var gap := .29 if tent.tent_id=="drivers_tent" else .37
	_prop(things,kit[0],corner)
	# Ведро у пятой палатки ближе к косяку, вдали от диагонального шага.
	var small := _prop(things,kit[1],corner-Vector3.BACK*gap)
	small.rotation.y = 0. if kit[1]=="bucket_full" else 1.1
	var packed := Node3D.new()
	porch.add_child(packed)
	_prop(packed,"bundle",origin)
	var post := Vector3(origin.x,.01,-origin.z)
	var lit := _prop(porch,"lantern_post",post)
	var dark := _prop(porch,"lantern_post_out",post)
	Details.dress(lit,dark,tent.door,tent.tent_id)
	lit.hide()
	var layers: Array = []
	var tent_index: int = stage.squad_ink.owners.find(tent)
	if tent_index >= 0:
		layers = stage.squad_ink.layers[tent_index]
	var rolls := Node3D.new()
	porch.add_child(rolls)
	rolls.hide()
	homes.append({"tent":tent,"lit":lit,"dark":dark,"things":things,"packed":packed,
			"layers":layers,"wick":lit.get_node_or_null("WickLight"),"rolls":rolls,"people":[],"beds":Places.beds_of(tent.tent_id)})


# Та же пропитка и фактура, что у палаток. Готовим геометрию только при разборе.
func _stack(rolls: Node3D, tent: Shell) -> void:
	var kit := Timber.new(null)
	var x := tent.half_length
	var z := tent.half_width
	for side: int in [-1,1]:
		var anchor := Vector3(0,0,side*z)
		for end: int in [-1,1]:
			var pos := anchor+Vector3.RIGHT*(x*.48*end)
			_canvas(kit,pos,Vector3.RIGHT.rotated(Vector3.UP,.035*side*end),x*.86)
		for j: int in 3:
			var pos := anchor+Vector3(0,.06+(j%2)*.06,-side*(.19+.062*j))
			kit.round_bar(pos-Vector3.RIGHT*(x-.14*j),pos+Vector3.RIGHT*(x-.15+.07*j),.043,"oak",.85,.033)
		var door := Vector3(tent.door*x,0,side*(z+.76)*.5)
		_canvas(kit,door,Vector3.BACK,maxf(.42,z-.84))
		_canvas(kit,Vector3(-tent.door*x,0,side*z*.48),Vector3.BACK,z*.88)
	for key: String in kit.batches:
		var part := MeshInstance3D.new()
		part.mesh = kit.batches[key].commit()
		var ink := ShaderMaterial.new()
		ink.shader = preload("res://shaders/mill/cut.gdshader")
		if key == "flax":
			ink.set_shader_parameter("paint",preload("res://assets/tent/canvas.png"))
			ink.set_shader_parameter("dye",Vector3(.75,.62,.45))
			ink.set_shader_parameter("weave",true)
		else:
			ink.set_shader_parameter("paint",preload("res://assets/mill/oak.png"))
		part.material_override = ink
		rolls.add_child(part)


func _canvas(kit: Timber, at: Vector3, axis: Vector3, length_m: float) -> void:
	var mid := at+Vector3.UP*.157
	var half := axis*length_m*.5
	kit.round_bar(mid-half,mid+half,.152,"flax",1.03,.144,16)
	kit.round_bar(mid-half+Vector3.UP*.082,mid+half+Vector3.UP*.082,.094,"flax",.85)
	for side: int in [-1,1]:
		var end := mid+half*side
		var cord := mid+half*(.62*side)+Vector3.UP*.014
		for knot: int in [-1,1]:
			var point := cord+axis*(knot*.014)
			kit.round_bar(point-axis*.011,point+axis*.011,.177,"oak",.64)
		kit.round_bar(end,end+axis*.008*side,.116,"flax",.58)
		kit.round_bar(end+axis*.008*side,end+axis*.012*side,.098,"flax",.92)
		kit.round_bar(end+axis*.012*side,end+axis*.019*side,.054,"flax",.43)


func _reset(_info: Dictionary) -> void:
	for foot: MeshInstance3D in footprints:
		foot.hide()
	cloud = 0.
	cursor = 0
	previous = view.noah.global_position
	last_step = -1
	for home: Dictionary in homes:
		home.people.clear()
	for who: String in WorldState.npcs:
		var bed := WorldTraces.bed_of(who)
		for home: Dictionary in homes:
			if bed in home.beds or home.tent.contains(WorldView.cell_center(bed)):
				home.people.append(who)


func _update_day(now: int) -> void:
	var hour := SkyCycle.hour_at(now)
	var wet: Array = InkRecord.cfg.camp.wet_hours
	damp = smoothstep(float(wet.front()),float(wet[1]),hour)*(1.-smoothstep(float(wet[-2]),float(wet.back())+1.,hour))
	land.set_shader_parameter("damp",damp)
	land.set_shader_parameter("reflected_sky",Vector3(.35,.31,.25)*(1.-.68*SkyCycle.dusk(now)))
	for veil: MeshInstance3D in fog:
		veil.visible = damp > .03
		veil.material_override.set_shader_parameter("amount",damp)
	for fly: MeshInstance3D in motes:
		fly.visible = hour > 9. and hour < 21.
	for home: Dictionary in homes:
		var phase := state(home.people,now)
		var lit: bool = phase == HOME and home.wick != null and SkyCycle.dusk(now) > .4
		if home.lit.visible != lit:
			Details.reflect_on_canvas(home.layers,home.wick,lit)
		home.lit.visible = lit
		home.dark.visible = not lit and phase < PACKED
		home.things.visible = phase < SORTED
		home.packed.visible = phase == SORTED
		if phase == PACKED and home.rolls.get_child_count() == 0:
			_stack(home.rolls,home.tent)
		home.rolls.visible = phase == PACKED
		home.tent.visible = phase < PACKED
		home.tent.get_node("CanvasLight").visible = phase == HOME


func _process(dt: float) -> void:
	if view == null or view.held:
		return
	if last_step != WorldState.step:
		last_step = WorldState.step
		_update_day(last_step)
	if footprints.is_empty():
		return
	var pos := view.noah.global_position
	var motion := pos-previous
	cloud = maxf(0.,cloud-dt*2.1)
	if motion.length() >= .49:
		previous = pos
		if motion.length() < 1.6 and pos.y < .04 and not stage.floor_view.on_ford(Vector2(pos.x,pos.z)):
			var step := footprints[cursor]
			step.visible = view.noah.visible
			step.position = pos-motion*.56+motion.normalized().cross(Vector3.UP)*(.093 if cursor%2 else -.093)
			step.position.y = .014
			step.rotation.y = atan2(-motion.x,-motion.z)
			cursor = (cursor+1)%footprints.size()
			cloud = (1.-damp)*.86 if step.visible else 0.
			dust.position = step.position+Vector3.UP*.11
	dust.visible = cloud > .02
	dust.material_override.set_shader_parameter("amount",cloud)
