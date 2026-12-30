extends RefCounted
## В плоскости падения ищем общую касательную к ножке и ободу.
## Ручка иногда касается земли раньше обруча. Учитываем её по вершинам того же GLB.
const Kit = preload("res://scenes/levels/prop_kit.gd")
const SPILL_START := .30
const IMPACT := .68
const REST := 1.29
var direction: Vector3
var foot: Vector2
var rim: Vector2
var angle: float
var _profile: PackedVector2Array
static var _shell: ArrayMesh


## Движение чаши и головни используют один толчок. Старые угли и
## загоревшееся вдали масло не разворачивают жаровню вбок.
static func heading(origin: Vector3, battle: Dictionary, fresh: bool) -> float:
	var cell := Vector2i(floori(origin.x),floori(origin.z))
	if fresh and battle.has("units") and WorldState.noah_cell().distance_squared_to(cell) <= 2:
		var push := (CombatGrid.from_world(cell,battle) - CombatGrid.noah(battle)).sign()
		if push != Vector2i.ZERO:
			return atan2(float(push.y),-float(push.x))
	var sum := Vector3.ZERO
	var nearby: Array[Vector3] = []
	var nearest := INF
	for spot: Array in battle.get("embers",[]):
		var delta := CombatGrid.center(Vector2i(int(spot[0]),int(spot[1])),battle)-origin
		var distance := delta.length()
		if distance < .15 or distance > 4.5:
			continue
		nearby.append(delta)
		nearest = minf(nearest,distance)
	for delta: Vector3 in nearby:
		if delta.length() < nearest+.5:
			sum += delta.normalized()
	return atan2(sum.z,-sum.x) if sum.length_squared()>.001 else 0.


func _init(yaw: float) -> void:
	direction = Vector3.LEFT.rotated(Vector3.UP, yaw)
	var points := PackedVector2Array()
	Kit.has("brazier")
	var mesh: Mesh = Kit._meshes["brazier"]
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v: Vector3 in vertices:
		points.append(Vector2(direction.dot(v), v.y))
	_profile = Geometry2D.convex_hull(points)
	for i: int in range(1, _profile.size()):
		var a := _profile[i-1]
		var b := _profile[i]
		if minf(a.x, b.x) > 0. and absf(a.y-b.y) > .43:
			foot = a if a.y < b.y else b
			rim = b if a.y < b.y else a
			break
	angle = (rim-foot).angle()


func pose(seconds: float) -> Transform3D:
	if seconds <= 0.:
		return Transform3D.IDENTITY
	var t := minf(seconds / IMPACT, 1.)
	var dt := maxf(0., seconds - IMPACT)
	# Короткий толчок, перевал через опору, разгон под собственным весом.
	var turn := angle*t*(.68-.40*t+.72*t*t)
	var rock := sin(23.*dt)*exp(-8.1*dt)*(1.-smoothstep(.32,.53,dt))
	turn += .083*rock
	var rotation := Basis(Vector3.UP.cross(direction), turn)
	var pivot := foot if turn <= angle else rim
	var along := foot.x if turn <= angle else foot.x + foot.distance_to(rim)
	var shift := along - pivot.x * cos(turn) - pivot.y * sin(turn)
	var height := -INF
	var down := Vector2(sin(turn),-cos(turn))
	for v: Vector2 in _profile:
		height = maxf(height, down.dot(v))
	# После удара железо проскальзывает только на несколько сантиметров.
	shift += .042 * (1.-exp(-9.*dt))
	return Transform3D(rotation, direction*shift + Vector3.UP*height)


func lip(seconds: float, across: float = 0.) -> Vector3:
	var radial := direction * sqrt(maxf(0.,.39*.39-across*across))
	return pose(seconds) * (Vector3.UP*.766 + radial + direction.cross(Vector3.UP)*across)


## Убираем запечённую в чашу золу и чёрные угольки. Само железо остаётся
## тем же вплоть до последней заклёпки. Не используем вторую модель с пятном.
static func empty(bowl: MeshInstance3D) -> void:
	if _shell == null:
		_shell = ArrayMesh.new()
		for s: int in bowl.mesh.get_surface_count():
			var arrays: Array = bowl.mesh.surface_get_arrays(s)
			var xyz: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for i: int in range(0,index.size(),3):
				for k: int in 3:
					var p: Vector3 = xyz[index[i+k]]
					if p.y < .59 or Vector2(p.x,p.z).length() > .344:
						keep.append_array(index.slice(i,i+3))
						break
			arrays[Mesh.ARRAY_INDEX] = keep
			_shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			_shell.surface_set_material(s,bowl.mesh.surface_get_material(s))
	var materials: Array[Material] = []
	for s: int in bowl.mesh.get_surface_count():
		materials.append(bowl.get_surface_override_material(s))
	bowl.mesh = _shell
	for s: int in materials.size():
		bowl.set_surface_override_material(s,materials[s])


func apply(bowl: MeshInstance3D, seconds: float, lamp: OmniLight3D = null) -> void:
	bowl.transform = pose(seconds)
	var hot: MeshInstance3D = bowl.get_node("Hot")
	var slide := smoothstep(SPILL_START-.095,IMPACT-.09,seconds)
	if slide > .34 and bowl.mesh != _shell:
		empty(bowl)
	hot.visible = slide < 1.
	if hot.visible:
		# Угли идут по внутренней стенке к низкому краю, не сквозь дно.
		var shrink := Vector3(1. - .94*slide,1.-.6*slide,1.-.94*slide)
		hot.scale = shrink
		hot.position = direction * (.385*slide) + Vector3.UP * (.698*(1.-shrink.y)+.065*slide)
	if lamp != null:
		var travel := smoothstep(SPILL_START,IMPACT+.17,seconds)
		lamp.position = bowl.transform * Vector3.UP*.89 + direction * (.39*slide + .24*travel)
		lamp.position.y = maxf(.19,lamp.position.y)
		lamp.light_energy = 1.4*(1.-travel)
