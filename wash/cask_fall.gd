extends Node3D
## Живёт вместе с пустой бочкой в узле State. При загрузке сразу ставим
## последнюю позу. Время показа и координаты модели не участвуют в бое.
const Painted = preload("res://scenes/levels/camp_objects.gd")
const Wash = preload("res://wash/effects.gd")
const Air = preload("res://scenes/levels/map_air.gd")
const OilFire = preload("res://wash/oil_fire.gd")
var fire: OilFire
var observer: WorldView
const LAND := .84
const POUR := .20
const HIT := .59
const EMPTY := 3.58
const END := 4.98
const OIL_REACH := 1.78
# Эллипс потока в диаметре 1,92 м, даже на старой сетке 0,5 м
# внутри не более 4×4 центров. Ещё одно место для горловины.
const MAX_OIL_CELLS := 17
const HEIGHT := .94
const FILL_LEVEL := .845
const RIM := .315
const BELLY := .395
const REACH := RIM + HEIGHT
const PUSH := .11
const SURFACE := .019
const HALF_GRAVITY := 4.905
const FIRST_FLIGHT := HIT - POUR
const WATER_SIDE := 37
const WATER_SPAN := float(WATER_SIDE) / Wash.Basins.SCALE
const WATER_STEPS := 12
static var _times := _pivot_times()
static var _launch_down := _initial_fall_speed()
var cask: Painted
var direction: Vector3
var directed := false
var tiles: Array[Vector2i] = []
var shadow: MeshInstance3D
var stream: MeshInstance3D
var pigment: Color
var coats: Array[ShaderMaterial] = []
var age := 0.
var rain: Wash.Basins
var damp := -1.
var sheen: MeshInstance3D
var mouth: Vector3
var sheet: MeshInstance3D
var contacts := PackedVector3Array()
var routes: ImageTexture
var sampled_wet := -1.


## В модели вина в один узел Fill запечены поверхность и ковш.
## Для масла заменяем только этот экземпляр, пока бочка ещё стоит.
static func prepare_oil(thing: Painted) -> void:
	var surface := ImmediateMesh.new()
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.albedo_color = Painted.OIL
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in 19:
		var angle := PI * i / 18.
		var x := RIM * sin(angle)
		var z := RIM * cos(angle)
		surface.surface_add_vertex(Vector3(-x,FILL_LEVEL,z))
		surface.surface_add_vertex(Vector3(x,FILL_LEVEL,z))
	surface.surface_end()
	thing.fill.mesh = surface
	thing.fill.material_override = paint


## После удара скорость растекания убывает до нуля. Та же кривая
## задаёт момент скольжения и движение плёнки по воде.
static func advance(seconds: float) -> float:
	var t := clampf((seconds-HIT)/(END-HIT), 0., 1.)
	return t*(2.-t)


## Напор убывает вместе с уровнем в лежащей бочке.
static func pressure(seconds: float) -> float:
	var left := clampf((EMPTY-seconds)/(EMPTY-LAND), 0., 1.)
	return left*left


func arrival(feet: Vector3) -> float:
	var d := feet - mouth
	d.y = 0.
	var across := d.dot(Vector3.UP.cross(direction)) * (1.38 if directed else .85)
	# Тот же радиус переднего края, что у следа в spill.gdshader.
	var reach := Vector2(d.dot(direction), across).length() - (.095 if directed else .23)
	var t := 1. - sqrt(1. - clampf(reach / (OIL_REACH if directed else 3.1), 0., 1.))
	return HIT + (END - HIT) * t


## Горло к ближайшему месту разлива по ходу толчка. Из двух равных
## вариантов выбираем тот, где бочка меньше закрывает фигуру на экране.
static func heading(base: Vector3, push: Vector3, wet: Array[Vector3]) -> Vector3:
	var best := -INF
	var result := Vector3.RIGHT
	for point: Vector3 in wet:
		var delta := point - base
		delta.y = 0.
		if delta.length() < .25:
			continue
		var dir := delta.normalized()
		var score := push.normalized().dot(dir) - absf(delta.length() - REACH) * 1.35
		score += .22 * absf(dir.x - dir.z) + .15 * (dir.x + dir.z)
		if score > best:
			best = score
			result = dir
	return result


## Время прохождения каждого угла из энергии вращения вокруг нижней
## кромки. До перевала сила тяжести тормозит бочку, после — разгоняет.
## Масса сокращается. Таблица общая, частота кадров на траекторию не влияет.
static func _pivot_times() -> PackedFloat32Array:
	var times := PackedFloat32Array([0.])
	var offset := Vector2(RIM, .5*HEIGHT)
	var inertia := offset.length_squared() + HEIGHT*HEIGHT/12. + BELLY*BELLY/4.
	var top := offset.length()
	var step := PI / 180.
	for i: int in 90:
		var angle := (i + .5) * step
		var rise := RIM*sin(angle) + .5*HEIGHT*cos(angle)
		var speed := sqrt(1.45*1.45 + 2.*9.81*(top-rise)/inertia)
		times.append(times[i] + step/speed)
	return times


static func tilt_at(seconds: float) -> float:
	if seconds <= 0.:
		return 0.
	if seconds >= LAND:
		# После удара горло клюёт к земле. На мягкой земле качание быстро затухает.
		var t := seconds - LAND
		return PI*.5 + .26*sin(12.5*t)*exp(-4.9*t)*(1.-smoothstep(.64,1.1,t))
	var clock := seconds*seconds/(2.*PUSH) if seconds < PUSH else seconds - PUSH*.5
	clock *= _times[-1] / (LAND - PUSH*.5)
	var n := clampi(_times.bsearch(clock), 1, 90)
	return deg_to_rad(n - 1 + inverse_lerp(_times[n-1], _times[n], clock))


## Пока точка опоры на ободе, центр идёт по дуге. Удар о бок переходит
## в поперечный перекат без скольжения, без обратного рывка основания.
static func pose(dir: Vector3, seconds: float) -> Transform3D:
	var t := maxf(0., seconds - LAND)
	var tilt := tilt_at(seconds)
	var axis := Vector3.UP.cross(dir)
	var roll_time := clampf((seconds - LAND + .045)/.83, 0., 1.)
	var roll := .54 * (1. - pow(1. - roll_time, 2.6))
	var spin := Basis(axis, tilt) * Basis(Vector3.UP, roll)
	# Профиль сечения совпадает с моделью в tools/art/props/build.py.
	var s := sin(tilt)
	var c := cos(tilt)
	var height := 0.
	for i: int in 9:
		var v := i / 8.
		var r := RIM + (BELLY - RIM) * sin(PI * v)
		height = maxf(height, s * r + (.5 - v) * HEIGHT * c)
	var travel := RIM * (1. - c) + HEIGHT * .5 * s
	travel += .036 * (1. - exp(-7.*t)) * smoothstep(0., .09, t)
	var center := dir * travel + Vector3.UP * height - axis * (BELLY * roll)
	return Transform3D(spin, center - spin.y * (HEIGHT * .5))


static func lip(p: Transform3D, dir: Vector3) -> Vector3:
	return p * (Vector3.UP * HEIGHT) + Vector3.UP.cross(dir).cross(p.basis.y) * .295


## Единственное ограничение от сетки — у ног в мокрых клетках есть масло,
## а центры сухих остаются чистыми. Отдельных квадратных краёв нет.
static func channels(at: Vector2i, wet: Dictionary[Vector2i, Color]) -> PackedVector4Array:
	var out := PackedVector4Array()
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var tile := at + Vector2i(x, y)
			var key := float(posmod(tile.x*113 + tile.y*337 + tile.x*tile.y*19, 991))
			var spread := .31 + .13*sin(key*2.17)
			if not wet.has(tile) and tile != at:
				spread = -.43
			out.append(Vector4(x, y, spread, key))
	return out


func _pool(at: Vector2i, wet: Dictionary[Vector2i, Color], first: MeshInstance3D, film: bool) -> MeshInstance3D:
	var pool := MeshInstance3D.new()
	add_child(pool)
	first.tree_exiting.connect(pool.queue_free)
	pool.global_position = CombatGrid.center(at) + Vector3.UP * (.017 if film else .014)
	Wash.paint_spill(pool, at, wet, CombatGrid.size())
	var span := WATER_SPAN / CombatGrid.size() if film or directed else 5.
	pool.scale = Vector3(span, 1., span)
	var coat := pool.material_override as ShaderMaterial
	coat.set_shader_parameter("whole", true)
	if directed:
		coat.set_shader_parameter("pour_axis", Vector2(direction.x,direction.z))
		coat.set_shader_parameter("oil_reach", OIL_REACH)
	else:
		coat.set_shader_parameter("channels", channels(at, wet))
	if film:
		coat.render_priority = 8
		coat.set_shader_parameter("film", true)
		coat.set_shader_parameter("water_span", WATER_SPAN)
	return pool


func setup(thing: Painted, wash: Wash, cell: Vector2i, live: bool, oid: String = "") -> void:
	cask = thing
	observer = wash.view as WorldView
	var at := CombatGrid.from_world(cell)
	var fight := WorldState.combat
	var wet := Wash.spill_cells(fight)
	directed = oid == Combat.ARENA_CASK and fight.has("oil_tip")
	if directed:
		var saved: Array = fight["oil_tip"]
		var tip := Vector2i(saved[0], saved[1])
		direction = Combat.cask_axis(cell,tip,fight)
		tiles = Combat.cask_cells(fight,cell,tip)
		# Старое сохранение без oil_field восстанавливаем по направлению.
		# Брошенное позже масло в том же месте уже не вытекает из бочки.
		if fight.has("oil_field"):
			var owned:Array=fight.get("oil_fire",{}).get("tiles",fight.oil_field)
			for i:int in range(tiles.size()-1,-1,-1):
				if [tiles[i].x,tiles[i].y] not in owned: tiles.remove_at(i)
	else:
		tiles = CombatGrid.area(at)
	var points: Array[Vector3] = []
	var clear: Array[Vector3] = []
	var busy: Array[Vector2i] = []
	if WorldState.combat.has("units"):
		busy = Combat.occupied(WorldState.combat)
	var faces: Array[MeshInstance3D] = []
	for tile: Vector2i in tiles:
		if not wet.has(tile):
			continue
		var key := "oil/%d/%d/" % [tile.x, tile.y]
		var face: MeshInstance3D = wash.areas.get(key + "0", wash.areas.get(key + "1"))
		if face != null:
			points.append(CombatGrid.center(tile))
			if tile not in busy and tile != at:
				clear.append(CombatGrid.center(tile))
			faces.append(face)
	if not directed:
		var push := global_position - CombatGrid.center(CombatGrid.noah())
		direction = heading(global_position, push, points if clear.is_empty() else clear)
	shadow = _contact_shadow()
	if not faces.is_empty():
		pigment = faces[0].material_override.get_shader_parameter("pigment")
		var seat := CombatGrid.center(at)
		# Оставляем узлы клеток и их огонь у Wash. Рисуем землю одним
		# листом, чтобы берега и потёки свободно пересекали стыки.
		# В старых сохранениях с полуметровой сеткой пятно шире 3×3.
		# Для них оставляем все штатные участки, включая внешний ряд.
		if directed or tiles.size() == 9:
			for face: MeshInstance3D in faces:
				face.material_override.set_shader_parameter("covered", true)
			wet[at] = pigment
			sheet = _pool(at, wet, faces[0], false)
			faces.append(sheet)
		# Тонкая плёнка выходит за край разлива только по воде. Покрытие
		# клеток и поджог по-прежнему определяет мир.
		rain = wash.basins
		if directed and rain != null and rain.relief != null:
			sheen = _pool(at, wet, faces[0], true)
			faces.append(sheen)
		mouth = global_position + jet_at(direction, POUR, HIT)
		if directed:
			# Только настоящие опасные точки. Вспомогательный wet[at] под
			# стоявшей бочкой сюда не попадает.
			var centres := PackedVector2Array()
			for point: Vector3 in points:
				centres.append(Vector2(point.x, point.z))
			assert(centres.size() <= MAX_OIL_CELLS)
			centres.resize(MAX_OIL_CELLS)
			for layer: MeshInstance3D in [sheet,sheen]:
				if layer != null:
					layer.material_override.set_shader_parameter("oil_cells", centres)
					layer.material_override.set_shader_parameter("oil_count", points.size())
					layer.material_override.set_shader_parameter("oil_width", CombatGrid.size())
		if sheen != null:
			# Только след непрерывной струи перед горловиной может достичь
			# воды. Соседние клетки и место, где стояла бочка, её не питают.
			for i: int in 4:
				var point := mouth + direction * (.17*i)
				contacts.append(Vector3(point.x,point.z,.19))
		for face: MeshInstance3D in faces:
			var coat := face.material_override as ShaderMaterial
			coat.set_shader_parameter("mouth", Vector2(mouth.x, mouth.z))
			coat.set_shader_parameter("seat", Vector2(seat.x, seat.z))
			coat.set_shader_parameter("contact", (HIT - POUR) / (END - POUR))
			if is_instance_valid(sheen):
				coat.set_shader_parameter("basin", rain.relief)
				coat.set_shader_parameter("extent", rain.size)
				coat.set_shader_parameter("paper", Air.fibres())
			coats.append(coat)
		faces[0].tree_exiting.connect(_dry)
		if is_instance_valid(sheet):
			var skins:Array[ShaderMaterial]=[sheet.material_override as ShaderMaterial]
			if is_instance_valid(sheen): skins.append(sheen.material_override as ShaderMaterial)
			for face:MeshInstance3D in faces:
				if face!=sheet and face!=sheen: face.set_meta(&"oil_skins",skins)
		if live:
			stream = _jet()
	age = 0. if live else END
	_draw_pose()
	_weather()
	if directed and not live:
		_ignite(false)
	if not live and sheen == null and not directed:
		coats.clear()
	set_process(live or sheen != null or (directed and sheet != null))


func _ignite(animate: bool) -> void:
	if not directed or fire != null or not is_instance_valid(sheet) or sheet.is_queued_for_deletion():
		return
	var event: Dictionary = WorldState.combat.get("oil_fire",{})
	if event.is_empty():
		return
	fire = OilFire.new()
	add_child(fire)
	fire.rain = rain
	fire.light(sheet,sheen,mouth,direction,event,animate)


func _dry() -> void:
	if is_instance_valid(fire):
		fire.queue_free()
		fire = null
	sheet = null
	coats.clear()
	sheen = null
	routes = null
	if is_instance_valid(stream):
		stream.queue_free()
		stream = null
	if age >= END:
		set_process(false)


## Считаем путь по воде с разрешением карты низин. Сухой берег отсекает
## соседнюю лужу, а в той же луже плёнка огибает выступы суши.
static func water_paths(site: Wash.Basins, origin: Vector3, sources: PackedVector3Array, axis: Vector2 = Vector2.ZERO) -> Image:
	var distance := PackedByteArray()
	distance.resize(WATER_SIDE * WATER_SIDE)
	distance.fill(255)
	# Красный канал — путь по воде, зелёный — сколько до берега
	# от места, где струя ударила о землю. Вторая лужа ждёт свой ручей.
	var data := PackedByteArray()
	data.resize(2 * distance.size())
	data.fill(255)
	var queue: Array[Vector2i] = []
	var step := 1. / Wash.Basins.SCALE
	var start := origin - Vector3(1.,0.,1.) * (.5*(WATER_SPAN-step))
	var hit := Vector2(sources[0].x, sources[0].y) if not sources.is_empty() else Vector2.ZERO
	for y: int in WATER_SIDE:
		for x: int in WATER_SIDE:
			var pos := start + Vector3(x,0.,y)*step
			var index := x + y * WATER_SIDE
			# На сухом краю сохраняем время подхода, иначе линейный фильтр
			# интерполирует с бесконечностью и обрезает берег по сетке.
			var offset := Vector2(pos.x,pos.z)-hit
			var land := offset.length()
			data[2*index+1] = roundi(255.*clampf((.93*land-.12)/3.1,0.,1.))
			if offset.dot(axis) < -.25 or site.level(pos) < .018:
				continue
			distance[index] = 254
			for source: Vector3 in sources:
				if Vector2(pos.x-source.x,pos.z-source.y).length_squared() <= source.z*source.z:
					distance[index] = 0
					queue.append(Vector2i(x,y))
					break
	var bounds := Rect2i(0,0,WATER_SIDE,WATER_SIDE)
	var cursor := 0
	while cursor < queue.size():
		var p := queue[cursor]
		cursor += 1
		# Десятые доли шага. Диагональ не проходит сквозь мыс или щель.
		for offset:Vector2i in [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,
				Vector2i(-1,-1),Vector2i(-1,1),Vector2i(1,1),Vector2i(1,-1)]:
			var q := p + offset
			if not bounds.has_point(q):
				continue
			var i := q.x + q.y*WATER_SIDE
			var diagonal:=offset.x!=0 and offset.y!=0
			var cost:=distance[p.x+p.y*WATER_SIDE]+(14 if diagonal else 10)
			if cost>=10*WATER_STEPS or distance[i]==255: continue
			if diagonal and (distance[p.x+q.y*WATER_SIDE]==255 or distance[q.x+p.y*WATER_SIDE]==255): continue
			if distance[i]>cost:
				distance[i] = cost
				data[2*i+1] = data[2*(p.x+p.y*WATER_SIDE)+1]
				queue.append(q)
	for i: int in distance.size():
		data[2*i] = roundi(255.*minf(1., float(distance[i])/(10.*WATER_STEPS)))
	return Image.create_from_data(WATER_SIDE, WATER_SIDE, false, Image.FORMAT_RG8, data)


func _weather() -> void:
	if not is_instance_valid(sheen) or is_equal_approx(damp, rain.wet):
		return
	damp = rain.wet
	sheen.visible = damp > .12
	# При неизменном уровне дождя один расчёт на весь разлив.
	if sheen.visible and (routes == null or absf(sampled_wet-damp) >= .012):
		sampled_wet = damp
		var paths := water_paths(rain, sheen.global_position, contacts, Vector2(direction.x,direction.z))
		if routes == null:
			routes = ImageTexture.create_from_image(paths)
			sheen.material_override.set_shader_parameter("routes", routes)
		else:
			routes.update(paths)
	for coat: ShaderMaterial in coats:
		coat.set_shader_parameter("damp", damp)


func _process(delta: float) -> void:
	if is_instance_valid(observer) and observer.held:
		if is_instance_valid(fire): fire.set_process(false)
		return
	_weather()
	if directed and age >= HIT:
		_ignite(true)
	if age >= END:
		return
	age = minf(END, age + delta)
	_draw_pose()
	if age >= END and sheen == null and not directed:
		coats.clear()
		set_process(false)


func _draw_pose() -> void:
	var p := pose(direction, age)
	cask.pose_cask(p, age < .085)
	var support := smoothstep(1.21,1.58,tilt_at(age))
	shadow.position = p * (Vector3.UP * .47)
	shadow.position += direction * smoothstep(0., .25, age) * (1.-support) * (RIM-shadow.position.dot(direction))
	shadow.position.y = .016
	shadow.rotation.y = atan2(-direction.z, direction.x)
	shadow.scale.x = .68 + .44 * support
	var f := clampf((age - POUR) / (END - POUR), 0., 1.)
	if age > HIT:
		f = lerpf((HIT - POUR) / (END - POUR), 1., advance(age))
	for coat: ShaderMaterial in coats:
		coat.set_shader_parameter("front", f)
	if stream != null:
		if age >= EMPTY:
			stream.queue_free()
			stream = null
		elif age >= .085:
			_pour(p)


func _contact_shadow() -> MeshInstance3D:
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(.5,.5)
	fade.fill_to = Vector2(1.,.5)
	fade.gradient = Gradient.new()
	fade.gradient.colors = PackedColorArray([Color("100802ed"), Color("10080200")])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = fade
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.render_priority = 1
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.42, 1.02)
	var face := MeshInstance3D.new()
	face.mesh = plane
	face.material_override = mat
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(face)
	return face


func _jet() -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var jet := MeshInstance3D.new()
	jet.material_override = mat
	jet.mesh = ImmediateMesh.new()
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(jet)
	return jet


## Горизонтальная поверхность внутри наклонённой бочки. Пересекаем
## горизонт с кольцами клёпок и берём хорду в каждом сечении.
func _inside(mesh: ImmediateMesh, p: Transform3D, side: Vector3, rim: Vector3) -> void:
	var up := p.basis.y
	var along := side.cross(up)
	var s := -along.y
	var c := up.y
	var level := minf(FILL_LEVEL, rim.y + .064*smoothstep(POUR, LAND, age)*pressure(age) - .07*smoothstep(LAND, EMPTY, age))
	var first := .05
	var last := .938
	if absf(c) > .001:
		var a := (level - p.origin.y - .365*s) / c
		var b := (level - p.origin.y + .365*s) / c
		first = maxf(first,minf(a,b))
		last = minf(last,maxf(a,b))
	if first >= last:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in 25:
		var h := lerpf(first, last, i / 24.)
		var x := (p.origin.y + c * h - level) / s
		var r := .282 + .08 * sin(PI * h / HEIGHT)
		var half := sqrt(maxf(0., r*r - x*x))
		var point := p.origin + up*h + along*clampf(x,-r,r)
		var depth := smoothstep(.40,.93,h)
		var tint := pigment.darkened(.46*(1.-depth))
		var gleam := maxf(0.,1.-absf(i-18.-1.5*sin(8.*age)))
		mesh.surface_set_color(tint.lerp(Color("fcdfa4"), .17*gleam*depth))
		mesh.surface_add_vertex(point - side*half)
		mesh.surface_add_vertex(point + side*half)
	mesh.surface_end()


## Первое касание должно совпадать с появлением плёнки. После отрыва
## каждая порция летит от того положения обода, из которого вышла.
static func _initial_fall_speed() -> float:
	var height := lip(pose(Vector3.RIGHT,POUR),Vector3.RIGHT).y
	return (height-SURFACE)/FIRST_FLIGHT - HALF_GRAVITY*FIRST_FLIGHT


static func jet_at(dir: Vector3, released: float, now: float) -> Vector3:
	var start := lip(pose(dir,released),dir)
	var travel := maxf(0.,now-released)
	var head := smoothstep(POUR, LAND, released)
	var power := pressure(released)
	var forward := lerpf(1.63, .95, head) * sqrt(power)
	var down := _launch_down + .85*head*power
	start.y += .042*head*power
	return start + dir*forward*travel - Vector3.UP*travel*(down + HALF_GRAVITY*travel)


## Находим старейшую порцию, ещё не ушедшую в землю. При уменьшении
## высоты горловины струя становится короче, её конец не скачет за ободом.
static func first_in_air(dir: Vector3, now: float) -> float:
	if now <= HIT:
		return POUR
	var a := maxf(POUR, now-FIRST_FLIGHT)
	var b := now
	for i: int in 10:
		var mid := (a+b)*.5
		if jet_at(dir,mid,now).y < SURFACE:
			a = mid
		else:
			b = mid
	return b


func _pour(p: Transform3D) -> void:
	var mesh := stream.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var side := Vector3.UP.cross(direction)
	_inside(mesh, p, side, lip(p,direction))
	if age <= POUR:
		return
	var first := first_in_air(direction, age)
	var bands := [-1., -.87, -.78, -.46, -.19, .33, .42, .87, 1.]
	var glazes := [.015,.68,.07,.19,.015,.54,.09,.025]
	var points := PackedVector3Array()
	var phases := PackedFloat32Array()
	for i: int in 15:
		var f := i / 14.
		var released := lerpf(age,first,f)
		var center := jet_at(direction,released,age)
		var head := smoothstep(POUR,LAND,released)
		var drain := pressure(released)
		var phase := -22.*(released - .5*pow(maxf(0.,released-LAND),2.)/(EMPTY-LAND))
		phases.append(phase)
		var width := (.031 + .127*head) * pow(drain,.72) * (.94+.06*sin(phase))
		var span := width * (1. - .21*sin(f*PI) + .11*sin(phase*1.6))
		var splash := smoothstep(.65,1.,f)*smoothstep(HIT-.06,HIT+.06,age)
		for j: int in bands.size():
			var a: float = bands[j]
			var edge := side * span * (a+.12*sin(.61*phase+1.7*a)*f)
			edge -= side.cross(p.basis.y) * (.052*a*a*head*drain*(1.-f))
			edge += direction * drain * (.024*(1.-a*a)*sin(f*PI)+splash*(.03*cos(a*9.+phase)-.05*a*a))
			points.append(center+edge)
	for k: int in glazes.size():
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in phases.size():
			var shine: float = glazes[k] * (.6+.4*cos(phases[i]+float(k)))
			mesh.surface_set_color(pigment.lerp(Color("f8e6bf"),shine))
			var at := i*bands.size()+k
			mesh.surface_add_vertex(points[at])
			mesh.surface_add_vertex(points[at+1])
		mesh.surface_end()
	if age >= HIT and age < HIT+.43:
		_splash(mesh, side)


## Несколько капель отделяются при первом ударе, у вязкого дёгтя ниже.
func _splash(mesh: ImmediateMesh, side: Vector3) -> void:
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 12:
		var t := maxf(0., age - HIT - (i%4)*.032)
		var speed := .78 + .23*(i%3)
		if pigment == Painted.TAR:
			speed *= .72
		var pos := mouth - global_position + direction*(.035 + sin(i*2.39)*.48*t)
		pos += side * (cos(i*2.39) * (.095 + .96*t))
		pos.y = .024 + (speed - 4.905*t)*t
		var size := (.012 + .004*(i%4)) * smoothstep(.0,.046,t)*smoothstep(.01,.05,pos.y)
		mesh.surface_set_color(pigment.lerp(Color("ffe8b4"), .62 if i%3==0 else .15))
		mesh.surface_add_vertex(pos - side*size)
		mesh.surface_add_vertex(pos + side*size)
		mesh.surface_add_vertex(pos + Vector3.UP*size*2.4)
	mesh.surface_end()
