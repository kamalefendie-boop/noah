extends RefCounted
## Рассыпавшийся жар виден ровно до конца опасности. Сажу и пар можно оставить дольше.
const Ground := preload("res://wash/cinder_floor.gdshader")
const LIMIT := 36
## Первые искры совпадают с падением содержимого чаши (FieldMotion.SPILL_START).
const Tip = preload("res://scenes/field_tip.gd")
const DROP := Tip.SPILL_START
var hot: Dictionary = {}
var cold: Array[Dictionary] = []
var flights: Array[Dictionary] = []
var chunk: ArrayMesh
var enamel: ShaderMaterial
var halo: ShaderMaterial
const EMBER := preload("res://wash/bank.gdshader")
const AROUND := 8
const LEVELS := 9
var tongues: ArrayMesh
var previous: Dictionary = {}
var battle := ""
var turn := 0
var water := 0.
var age := 0.
var lamp: OmniLight3D
var light_at := Vector3.ZERO


static func energy(rain: float, active: bool) -> float:
	return 1. - .69 * smoothstep(.08,.99,rain) if active else 0.


static func trajectory(start: Vector3, end: Vector3, u: float, duration: float) -> Vector3:
	var p := clampf(u,0.,1.)
	var pos := start.lerp(end,p)
	pos.y += 4.905 * duration * duration * p * (1.-p)
	return pos


func busy() -> bool:
	return not hot.is_empty() or not cold.is_empty() or not flights.is_empty()


func reset() -> void:
	for item: Dictionary in hot.values()+cold:
		if is_instance_valid(item.root):
			item.root.queue_free()
	if is_instance_valid(lamp): lamp.queue_free()
	lamp = null
	hot.clear()
	cold.clear()
	flights.clear()
	previous.clear()
	battle = ""
	turn = 0
	water = 0.


## Не пускаем угли второй раз при загрузке. Настоящее место берём из действия с предметом.
func source(combat: Dictionary, around: Vector3) -> Vector3:
	var best := Vector3.INF
	var range2 := INF
	for id: String in Combat.field_actions_data:
		if not Actions.object_cells.has(id): continue
		for action: Dictionary in Combat.field_actions_data[id]:
			if action.get("area") != "embers": continue
			var state: String = WorldState.objects.get(id,"")
			var changed: bool = previous.get(id,state) != state and state == action.get("state")
			previous[id] = state
			if not changed or combat.is_empty(): continue
			var cell: Vector2i = Actions.object_cells[id]
			var point := Vector3(cell.x+.5,0.,cell.y+.5)
			if point.distance_squared_to(around) < range2:
				range2 = point.distance_squared_to(around)
				best = point
	return best


func sync(parent: Variant, c: Dictionary, wanted: Dictionary) -> void:
	var id := str(c.get("id",""))
	var now := int(c.get("turn",0))
	if id != "" and (id != battle or now < turn): reset()
	if not busy() and id=="":
		battle=""
		previous.clear()
		return
	var entering := id != battle
	battle = id
	turn = now
	for key: String in hot.keys():
		if wanted.has(key): continue
		var item: Dictionary = hot[key]
		item.time = 0.
		item.patch.show()
		if is_instance_valid(item.fire): item.fire.hide()
		item.soot.set_shader_parameter("heat",0.)
		item.coal.hide()
		if InkFx.can_show() and item.density>.45 and water<.48:
			var curl := InkFx.fly(item.root,"breath_loop",item.root.global_position+item.pivot+Vector3.UP*.19,Vector3.UP,key)
			curl.dress(1.28,Color("907b649f"))
			curl._loop=false
			curl.create_tween().tween_property(curl,"position",curl.position+Vector3(.15,.57,-.16),.86)
		cold.append(item)
		hot.erase(key)
	while cold.size()>LIMIT:
		var expired: Dictionary = cold.pop_front()
		expired.root.queue_free()
	if c.is_empty():
		previous.clear()
		return
	var places: Array[Vector3] = []
	var keys: Array[String] = []
	var middle := Vector3.ZERO
	for key: String in wanted:
		if wanted[key][1] != "embers" or hot.has(key): continue
		places.append(wanted[key][0])
		keys.append(key)
		middle += places[-1]
	if places.is_empty():
		source(c,Vector3.ZERO)
		return
	middle /= places.size()
	var from := source(c,middle)
	if parent.basins!=null: water = parent.basins.rain
	var animate := not entering and not Replay.active and not Settings.calm_flashback_on()
	var bowl: Tip
	if from == Vector3.INF:
		from = middle
		from.y = .09
	else:
		bowl = Tip.new(Tip.heading(from,c,true))
	light_at = middle
	if not is_instance_valid(lamp):
		lamp = OmniLight3D.new()
		lamp.light_color = Color("ff8f3b")
		lamp.light_specular = .12
		lamp.omni_range = 2.8
		lamp.shadow_enabled = false
		lamp.hide()
		parent.add_child(lamp)
	var side := CombatGrid.size(c)
	var direction := (middle-from).slide(Vector3.UP).normalized()
	if bowl != null: direction = bowl.direction
	if direction.length_squared() < .1: direction = Vector3.RIGHT
	for i: int in places.size():
		_plant(parent,keys[i],places[i],side,from,middle,direction,animate,bowl)


## Внутри области боя плотность непрерывно падает от оси струи к краям.
## Ячейка отвечает за срок жара. У каждой головни своя точка остановки.
static func density(p: Vector3, origin: Vector3, axis: Vector3, unit: float) -> float:
	var delta := (p-origin)/unit
	var x := delta.dot(axis)
	var y := delta.dot(axis.cross(Vector3.UP))-.17*sin(2.9*x+.45)
	var width := clampf(.79+.26*x,.41,1.15)
	return exp(-.69*pow(absf(x+.21)/1.32,2.)-.98*y*y/(width*width))


static func spray(key: String, at: Vector3, side: float, start: Vector3, middle: Vector3, axis: Vector3, bowl: Tip = null) -> Array[Dictionary]:
	var list: Array[Dictionary]=[]
	var seed_value := (key+"/bowl").sha256_buffer()
	var shift := Vector2(seed_value[0],seed_value[1])/256.
	var lateral := axis.cross(Vector3.UP)
	for i: int in 49:
		var uv := Vector2(fposmod(shift.x+.75487766*i,1.),fposmod(shift.y+.56984029*i,1.))
		var h := fposmod(float(seed_value[(i+2)%32])/256.+i*.153,1.)
		var r := fposmod(shift.y+float(seed_value[(i+9)%32])*.00390625,1.)
		var dest := at+Vector3(uv.x-.5,0.,uv.y-.5)*side*.97
		var d := density(dest,middle,axis,side)
		if i>0 and h > .018+.93*d: continue
		var spark := i>0 and i%4==2
		var mass := (.026+.057*r*r)*(.69+.64*d)
		var delay := .24*(1.-r)+.073*h
		var lip := start+axis*(.07+delay*1.04)+lateral*(shift.x-.5+uv.x-.5)*.26
		lip.y = maxf(.08,lip.y-delay*1.84)
		if bowl != null:
			var target := (at-start).slide(Vector3.UP)
			if target.length() > 4.0 or target.dot(axis) < .0:
				lip = dest + Vector3.UP*.07
			else:
				# Основная масса проходит при ударе. Позже у края
				# остаются отдельные мелкие головни и искры.
				delay = .026 + .253*pow(1.-r,1.55) + .035*h
				mass *= 1. - .33*smoothstep(.14,.31,delay)
				lip = start + bowl.lip(DROP+delay,(shift.x+uv.x-1.)*.21)
		dest.y += .012+mass*.33
		var delta := (dest-lip).slide(Vector3.UP)
		var reach := delta.length()
		var bounce := (.11+.22*h)*minf(1.,reach)
		var land := dest - delta.normalized()*bounce + lateral*(uv.y-.5)*bounce*.64
		var duration := clampf(sqrt(2.*lip.y/9.81)+.095*(reach-.9)+.09*(h-.5),.19,.61)
		if bowl != null:
			# Низкий обод даёт короткую дугу, затем уголь катится по земле.
			duration = minf(duration, sqrt(2.*maxf(.01,lip.y)/9.81)+.075)
		if spark: duration += .10
		list.append({"start":lip,"land":land,"end":dest,"delay":delay,"span":duration,
			"spark":spark,"radius":mass,"salt":r,"spin":11.*uv.x,"heat":d,"bounce":.135+.16*r})
	return list


## Общая геометрия, индивидуальный скол и рисунок задаются при отрисовке.
static func _charcoal() -> ArrayMesh:
	var body := SphereMesh.new()
	body.radial_segments=7
	body.rings=3
	body.height=1.
	body.radius=.5
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,body.get_mesh_arrays())
	return result


## Тот же профиль огня, что у костра, с низкими языками вдоль россыпи.
static func _jets() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sources := [Vector4(-.093,-.044,.102,.32),Vector4(.046,-.062,.098,.52),
		Vector4(-.014,.077,.085,.28),Vector4(.17,.044,.063,.21)]
	for j: int in sources.size():
		var jet: Vector4 = sources[j]
		var first := j*(LEVELS+1)*(AROUND+1)
		for y: int in LEVELS+1:
			for i: int in AROUND+1:
				mesh.set_uv(Vector2(float(i)/AROUND,float(y)/LEVELS))
				mesh.set_uv2(Vector2(jet.z,jet.w))
				mesh.set_normal(Vector3.UP)
				mesh.set_color(Color(float(j+1)/16.,0.,0.))
				mesh.add_vertex(Vector3(jet.x,.009,jet.y))
		for y: int in LEVELS:
			for i: int in AROUND:
				var a := first+y*(AROUND+1)+i
				var b := a+AROUND+1
				for idx: int in [a,a+1,b,b,a+1,b+1]:
					mesh.add_index(idx)
	return mesh.commit()


func _plant(parent: Node3D, key: String, at: Vector3, side: float, start: Vector3, middle: Vector3, axis: Vector3, animate: bool, bowl: Tip = null) -> void:
	var seed_value := int(key.sha256_buffer()[0])
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at
	var pieces := spray(key,at,side,start,middle,axis,bowl)
	var pivot := Vector3.ZERO
	var largest := 0.
	var delay := 2.
	for bit: Dictionary in pieces:
		delay = minf(delay,bit.delay+bit.span)
		if not bit.spark and bit.radius>largest:
			largest=bit.radius
			pivot=bit.end-at
	var strength := density(at+pivot,middle,axis,side)
	var patch := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1.21,1.96)*side*(.54+.86*strength)
	var soot := ShaderMaterial.new()
	soot.shader = Ground
	soot.render_priority = 7
	soot.set_shader_parameter("salt",float(seed_value))
	patch.mesh = sheet
	patch.material_override = soot
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(patch)
	patch.position = Vector3(pivot.x*.74,.017,pivot.z*.74)
	patch.rotation.y = atan2(axis.x,axis.z)+.48*sin(seed_value*2.16)
	if chunk==null:
		chunk=_charcoal()
		enamel=ShaderMaterial.new()
		enamel.shader=EMBER
		halo=ShaderMaterial.new()
		halo.shader=preload("res://wash/afterglow.gdshader")
		halo.render_priority=8
		enamel.next_pass=halo
		tongues=_jets()
	var batch := MultiMeshInstance3D.new()
	var mesh := MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.mesh=chunk
	mesh.instance_count=pieces.size()
	batch.material_override=enamel
	batch.multimesh=mesh
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(batch)
	var fx: MeshInstance3D
	var rise := (.34+.75*strength)*(.88+.035*(seed_value%9))
	if strength>.31 and InkFx.can_show():
		fx=MeshInstance3D.new()
		fx.mesh=tongues
		fx.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx.custom_aabb=AABB(Vector3(-.57,-.1,-.55),Vector3(1.14,1.,1.1))
		var flame:=ShaderMaterial.new()
		flame.shader=preload("res://wash/flame.gdshader")
		flame.render_priority=9
		flame.set_shader_parameter("fire_ink",preload("res://assets/fx/fx_fire_loop_a.png"))
		fx.material_override=flame
		fx.position=Vector3(pivot.x,.033,pivot.z)
		fx.rotation.y=float(seed_value)
		fx.hide()
		root.add_child(fx)
	var wait := DROP+delay if animate else 0.
	patch.visible = not animate
	var item := {"root":root,"coal":batch,"soot":soot,"fire":fx,"rise":rise,"time":-wait if animate else 1.,
		"seed":seed_value,"patch":patch,"density":strength,"at":at,"pieces":pieces,"mesh":mesh,"pivot":pivot}
	hot[key]=item
	var path := {"entry":item,"time":-DROP if animate else 2.46}
	_drift(path)
	if animate: flights.append(path)
	else: item.pieces.clear()


## Отскок с потерей скорости, затем короткое скольжение по земле.
static func motion(bit: Dictionary, t: float) -> Vector3:
	var s: float = t-bit.delay
	if s < bit.span: return trajectory(bit.start,bit.land,s/bit.span,bit.span)
	var b := clampf((s-bit.span)/bit.bounce,0.,1.)
	var p: Vector3 = bit.land.lerp(bit.end,b*(2.-b))
	p.y += 4.905*bit.bounce*bit.bounce*b*(1.-b)
	return p


func _drift(path: Dictionary) -> void:
	var item: Dictionary = path.entry
	var mesh: MultiMesh = item.mesh
	for i: int in item.pieces.size():
		var bit: Dictionary = item.pieces[i]
		var u: float = path.time-bit.delay
		var rest: float = u-bit.span-bit.bounce
		var p := motion(bit,path.time)
		var r: float = bit.salt
		var w: float = bit.radius if u>=0. else .0
		var angle: float = bit.spin+(11.+9.*r)*minf(u,bit.span+bit.bounce)
		var value := 1.08-.21*r
		if bit.spark:
			var up := maxf(0.,rest)
			p += Vector3((.32+sin(bit.spin)*.57)*up,(.61+1.07*r)*up+.08*sin(6.*up),.14*sin(5.*up+bit.spin)*up)
			w = minf(w,.017)*(1.-smoothstep(.09,.82,up))
		else:
			var ember := clampf(.60+.44*bit.heat-.16*r,.32,.99)
			value=lerpf(value,ember,smoothstep(-.07,.35,rest))
		var rotation := Basis(Vector3.UP,angle)*Basis(Vector3.BACK,.22*sin(angle)+maxf(0.,-rest)*angle)
		if w<=.0001:
			mesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.0001),Vector3(0.,-.05,0.)))
			mesh.set_instance_custom_data(i,Color(0.,0.,0.,0.))
			continue
		var shape := rotation.scaled_local(Vector3(1.48+.39*r,.91,1.47-.23*r)*w)
		if bit.spark: shape=Basis(Vector3.BACK,.34*sin(angle)).scaled_local(Vector3(.79,2.6,.85)*w)
		mesh.set_instance_transform(i,Transform3D(shape,p-item.at))
		mesh.set_instance_custom_data(i, ember_data(bit, path.time, value))


## С первого касания земли дождь постепенно гасит и сам скол, и его ореол.
static func ember_data(bit: Dictionary, t: float, value: float) -> Color:
	var exposure := smoothstep(0., .34, t - bit.delay - bit.span)
	return Color(value, fposmod(bit.salt+bit.spin, 1.), float(bit.spark), exposure)


func advance(dt: float, rain: float, night: bool, wind: Vector4=Vector4.ZERO) -> void:
	age += dt
	water = move_toward(water,rain,dt*.68)
	var heat := energy(water,true)
	if enamel!=null:
		enamel.set_shader_parameter("wet",water)
		enamel.set_shader_parameter("phase",age)
		halo.set_shader_parameter("wet",water)
		halo.set_shader_parameter("phase",age)
	var brightness := 0.
	for key: String in hot:
		var item: Dictionary = hot[key]
		item.time += dt
		if item.time<0.: continue
		item.patch.show()
		item.soot.set_shader_parameter("amount",smoothstep(0.,.19,item.time)*(.58+.42*item.density))
		var tick: float = age*5.+item.seed
		var wave: float = .81+.18*sin(tick)+.12*sin(tick*1.79)
		item.soot.set_shader_parameter("heat",heat*wave*item.density)
		item.soot.set_shader_parameter("dark",float(night))
		var fire: MeshInstance3D = item.fire
		if is_instance_valid(fire):
			var tail:float = .69*item.density if item.density>.56 else 0.
			var burst:=1.-smoothstep(.13,1.32,item.time)
			var height:float=smoothstep(.0,.12,item.time)*(tail+burst)*(1.-.83*water)
			fire.visible=height>.04 and water<.84
			if fire.visible:
				var breadth:float=item.rise*(.71+.37*burst)
				fire.scale=Vector3(breadth,item.rise*height,breadth)
				fire.position.y=.062
				fire.material_override.set_shader_parameter("flow",Vector4(tick,age,wave,1.38 if night else 1.17))
				fire.material_override.set_shader_parameter("burn",1.-water)
				fire.material_override.set_shader_parameter("squall",wind)
		if InkFx.can_show() and water>.48 and item.density>.24 and item.seed%2==0 and not item.has("steam"):
			item.steam = true
			var puff := InkFx.fly(item.root,"breath_loop",item.root.global_position+item.pivot+Vector3.UP*.13,Vector3.UP,key)
			puff.dress(.9,Color("cfc4b3d9"))
			puff._mat.render_priority=10
			puff._loop = false
			puff.create_tween().tween_property(puff,"position",puff.position+Vector3(.11+.36*wind.x,.59,-.07+.36*wind.y),.72)
		brightness = maxf(brightness,smoothstep(0.,.15,item.time)*wave*(1.46-.62*smoothstep(.22,1.,item.time)))
	for i: int in range(flights.size()-1,-1,-1):
		var flight := flights[i]
		flight.time += dt
		if not is_instance_valid(flight.entry.coal):
			flights.remove_at(i)
			continue
		if flight.entry.coal.visible: _drift(flight)
		if flight.time>2.42 or not flight.entry.coal.visible:
			flight.entry.pieces.clear()
			flights.remove_at(i)
	for i: int in range(cold.size()-1,-1,-1):
		var item := cold[i]
		item.time += dt*(1.+water*2.)
		item.soot.set_shader_parameter("amount",(.58+.42*item.density)*(1.-smoothstep(7.,19.,item.time)))
		if item.time>19.:
			item.root.queue_free()
			cold.remove_at(i)
	if is_instance_valid(lamp):
		lamp.visible = brightness>.001
		lamp.global_position = light_at+Vector3.UP*.54
		lamp.light_energy = brightness*heat*(2.38 if night else 1.02)
