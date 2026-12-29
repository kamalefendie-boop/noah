extends RefCounted
## Реакция изображения на уже показанные события. Никаких записей в состояние мира.
const Remains = preload("res://wash/remains.gd")
const RES := 6
var paint: ShaderMaterial
var grass: ShaderMaterial
var extent: Vector2i
var field: Image
var atlas: ImageTexture
var dirty := false
var flush_in := 0.
var remains: Remains
var state := Vector3.ZERO
var wanted := Vector3.ZERO
var pain := 0.
var delay := 0.
var clock := 0.
var last_step := -1
var pressure := 0.
var trauma := 0.
var carried: Dictionary = {}
var resting: Array[Dictionary] = []


func bind(layer: ShaderMaterial, meadow: Node, size: Vector2i) -> void:
	paint = layer
	extent = size
	if meadow != null:
		grass = meadow.get("material")
		grass.set_shader_parameter("scar_extent",Vector2(size))


static func palette(stage: int, danger: float, wounds: int, tired: int) -> Vector3:
	return Vector3(maxf(danger,clampf(float(stage)*.27,0.,.82)),
			clampf(float(wounds)/3.,0.,1.),clampf(float(tired)*.5,0.,1.))


static func sample() -> Vector3:
	var fight := not WorldState.combat.is_empty()
	var danger := .86 if fight else 0.
	if not fight:
		for actor: Dictionary in WorldState.npcs.values():
			if int(actor.get("chase",0))>WorldState.step:
				danger = 1.
				break
	var effort := maxi(Body.tiredness(),Combat.tier(Combat.NOAH) if fight else 0)
	return palette(Growth.stage_index(),danger,WorldState.noah_wounds,effort)


## Короткая тревога от начала боя сама по себе не двоит изображение.
static func strain(stage: int, recalling: bool) -> float:
	if recalling:
		return 1.
	return .48 if stage == 2 else (1. if stage >= 3 else 0.)


func advance(delta: float, held: bool, recalling: bool = false) -> void:
	if paint == null:
		return
	if held:
		pressure = 0.
		paint.set_shader_parameter("pressure",0.)
		paint.set_shader_parameter("feeling",Vector4.ZERO)
		return
	clock += delta
	delay -= delta
	flush_in -= delta
	if delay <= 0.:
		wanted = sample()
		trauma = strain(Growth.stage_index(),false)
		delay = .12
	var aim := 1. if recalling else trauma
	if Settings.calm_flashback_on() or Replay.active or Body.asleep():
		pressure = 0.
	else:
		pressure = move_toward(pressure,aim,delta*(1.85 if recalling else .69))
	paint.set_shader_parameter("pressure",pressure)
	for i: int in 3:
		var speed := 1.48 if wanted[i]>state[i] else .56
		state[i] = move_toward(state[i],wanted[i],delta*speed)
	pain = maxf(0.,pain-delta*.94)
	var pulse := .5+.5*sin(clock*6.9)
	paint.set_shader_parameter("feeling",Vector4(state.x,state.y,state.z,pain*(.76+.24*pulse)))
	if dirty and flush_in <= 0.:
		if atlas == null:
			atlas = ImageTexture.create_from_image(field)
			paint.set_shader_parameter("scar_field",atlas)
			paint.set_shader_parameter("scarred",true)
			if grass != null:
				grass.set_shader_parameter("scar_field",atlas)
				grass.set_shader_parameter("scarred",true)
		else:
			atlas.update(field)
		dirty = false
		flush_in = .09


func press(p: Vector3, radius: float, load_factor: float, red: float = 0.) -> void:
	var center := Vector2(p.x,p.z)*RES
	if extent == Vector2i.ZERO or not Rect2(Vector2.ZERO,Vector2(extent*RES)).has_point(center):
		return
	if field == null:
		field = Image.create_empty(extent.x*RES,extent.y*RES,false,Image.FORMAT_RG8)
		field.fill(Color.BLACK)
	var span := radius*RES
	for y: int in range(maxi(0,floori(center.y-span)),mini(field.get_height(),ceili(center.y+span))):
		for x: int in range(maxi(0,floori(center.x-span)),mini(field.get_width(),ceili(center.x+span))):
			var d := Vector2(x+.5,y+.5).distance_squared_to(center)/(span*span)
			if d >= 1.: continue
			var old := field.get_pixel(x,y)
			var v := 1.-smoothstep(.12,1.,d)
			field.set_pixel(x,y,Color(maxf(old.r,v*load_factor),maxf(old.g,v*red),0.))
	dirty = true


func furrow(a: Vector3, b: Vector3, bloody: bool) -> void:
	var length := a.distance_to(b)
	if length > 1.55 or length < .034: return
	var steps := ceili(length*RES)
	var across := Vector3.UP.cross((b-a).normalized())
	for i: int in range(1,steps+1):
		var p := a.lerp(b,float(i)/steps)
		press(p,.45,.89)
		press(p+across*.09,.205,1.,.85 if bloody else 0.)
		press(p-across*.14,.17,.95,.48 if bloody else 0.)


func landed(body: Node3D, chest: Vector3) -> void:
	press(chest,.71,1.,.4)
	resting.append({"body":weakref(body),"last":body.global_position,"offset":chest-body.global_position})
	if resting.size()>16: resting.pop_front()


func follow(view: Variant) -> void:
	for i: int in range(resting.size()-1,-1,-1):
		var rec: Dictionary = resting[i]
		var body: Node3D = rec.body.get_ref()
		if body == null or not body.is_visible_in_tree() or body.global_position.distance_to(rec.last)>1.55:
			resting.remove_at(i)
			continue
		if body.global_position.distance_to(rec.last)>.07:
			furrow(rec.last+rec.offset,body.global_position+rec.offset,true)
			rec.last = body.global_position
	var current: Dictionary = {}
	var units: Dictionary = WorldState.combat.get("units",{})
	for key: String in units:
		var id := str(units[key].get("carry",""))
		if id == "": continue
		# Во время показа шага двигается несущий. Схваченный в данных
		# переносится в ту же клетку только после завершения пути.
		var bearer: Node3D = WorldView.Motion.entry(view,key).get("node")
		if not is_instance_valid(bearer) or not bearer.is_visible_in_tree(): continue
		var p := bearer.global_position
		var prev: Vector3 = carried.get(id,p)
		if p.distance_to(prev)>.07:
			furrow(prev,p,false)
			prev = p
		current[id] = prev
	carried = current


func impact(parent: Node3D, hit: Dictionary, weapon: String, key: String) -> void:
	if paint == null: return
	var p: Vector3 = hit.point
	press(p,.54,.72)
	var arrow: bool = weapon in ["bow","shortbow","arrow"] and hit.surface != "blood"
	if hit.surface != "wood" and not arrow: return
	if not is_instance_valid(remains):
		remains = Remains.new()
		parent.add_child(remains)
	remains.scatter(p,hit.dir,key,hit.surface=="wood",arrow)


func reset() -> void:
	pressure = 0.
	trauma = 0.
	if paint != null:
		paint.set_shader_parameter("pressure",0.)
		paint.set_shader_parameter("scarred",false)
		paint.set_shader_parameter("scar_field",null)
		paint.set_shader_parameter("feeling",Vector4.ZERO)
	if grass != null:
		grass.set_shader_parameter("scarred",false)
		grass.set_shader_parameter("scar_field",null)
	if is_instance_valid(remains): remains.queue_free()
	remains = null
	carried.clear()
	resting.clear()
	field = null
	atlas = null
	dirty = false
	pain = 0.
	state = Vector3.ZERO
	wanted = Vector3.ZERO
	delay = 0.
