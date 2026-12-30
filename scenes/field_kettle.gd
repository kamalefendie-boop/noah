extends RefCounted
## Котёл переваливается через ножку и ложится на бок. Изменяем только
## визуальную позу. Время всех фаз отсчитываем от одного события.
const Painted = preload("res://scenes/levels/camp_objects.gd")
const POUR := .445
const LAND := .650
const HIT := .57
const EMPTY := .91
const LAST_FLIGHT := .15
const END_STREAM := EMPTY + LAST_FLIGHT
const RINGS := 13
const REST := 1.21
const STEPS := 48
var spin: Basis
var _profile: PackedVector2Array
var _distance: PackedFloat32Array
var _rest_angle: float
var _floor: float
var _step: float


func _init(body: MeshInstance3D, yaw: float) -> void:
	# Модель уже повёрнута родителем в сторону пролива. Компенсируем
	# этот поворот всё время, чтобы ушки и ножки не вращались вокруг оси.
	spin = Basis(Vector3.UP,-yaw)
	_rest_angle = acos(Painted.TIPPED.basis.y.y)
	var points := PackedVector2Array()
	var xyz: PackedVector3Array = body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v: Vector3 in xyz:
		points.append(Vector2(-(spin*v).x,v.y))
	_profile = Geometry2D.convex_hull(points)
	_floor = _height(0.)
	_step = _rest_angle/STEPS
	# Путь переката равен интегралу высоты оси над текущей опорой
	# по углу. Заранее получаем его для всего профиля, включая обод.
	_distance.append(0.)
	var prev := _floor
	for i: int in range(1,STEPS+1):
		var h := _height(_step*i)
		_distance.append(_distance[i-1]+(prev+h)*.5*_step)
		prev = h


func _height(a: float) -> float:
	var normal := Vector2(sin(a),-cos(a))
	var h := -INF
	for v: Vector2 in _profile:
		h = maxf(h,normal.dot(v))
	return h


func angle(t: float) -> float:
	var u := clampf(t/HIT,0.,1.)
	# Вода и железо сначала сопротивляются. После перевала — разгон.
	var turn := _rest_angle*u*(.52-.08*u+.56*u*u)
	var d := maxf(.0,t-HIT)
	var rebound := .101*absf(sin(19.*d))*exp(-9.*d)*(1.-smoothstep(.32,.49,d))
	return turn - rebound


func tilt(a: float) -> Transform3D:
	var f := clampf(a/_step,0.,float(STEPS))
	var i := mini(floori(f),STEPS-1)
	var travel := lerpf(_distance[i],_distance[i+1],f-i)
	var pivot := Vector3(-travel,_height(a)-_floor,0.)
	return Transform3D(Basis(Vector3.BACK,a),pivot)


func finish(pot: Painted, body: MeshInstance3D) -> void:
	pot.tip()
	body.transform = tilt(_rest_angle)*Transform3D(spin,Vector3.ZERO)


## Движение каждой порции задаёт нижняя точка обода в момент отрыва.
## Как у бочки, с падением напора последние порции летят ближе.
func lip(t: float) -> Vector3:
	return tilt(angle(t)) * Vector3(-.35, .685, 0.)


static func pressure(t: float) -> float:
	var left := 1. - clampf((t-POUR)/(EMPTY-POUR),0.,1.)
	return left*left


static func duration(t: float) -> float:
	return lerpf(LAND-POUR,LAST_FLIGHT,clampf((t-POUR)/(EMPTY-POUR),0.,1.))


func packet(t: float, now: float) -> Vector4:
	var at := lip(t)
	var flight := duration(t)
	var age := clampf(now-t,0.,flight)
	var u := age/flight
	var head := pressure(t)
	at.x -= age*2.03*sqrt(head)
	at.y = lerpf(at.y,.029,u) + 4.905*age*(flight-age)
	var radius := .112*pow(head,.72)*smoothstep(POUR-.008,POUR+.085,t)
	return Vector4(at.x,at.y,.016*u*sin(t*48.),radius*(1.-.12*u))


func stream(now: float) -> PackedVector4Array:
	var rows := PackedVector4Array()
	# Обратное отображение времени приземления в момент отрыва.
	var oldest := lerpf(POUR,EMPTY,clampf((now-LAND)/(END_STREAM-LAND),0.,1.))
	for i: int in RINGS:
		var t := lerpf(clampf(now,POUR,EMPTY),oldest,float(i)/(RINGS-1))
		rows.append(packet(t,now))
	return rows
