extends MeshInstance3D
## Один предмет на клетке. Получает последнюю позу снаряда при попадании.
## Повторное обновление сцены и подбор не создают копию.
var _rest: Transform3D
var _source: Transform3D
var _duration: float
var _elapsed: float = 0.0
var _lift: float


func place(blade: Node3D, size: float, center: Vector3, index: int) -> void:
	var steel: MeshInstance3D = blade.find_children("*", "MeshInstance3D", true, false)[0]
	mesh = steel.mesh
	var angle: float = index * 2.4 + 0.42
	var offset: Vector3 = Vector3(sin(angle), 0.0, cos(angle)) * 0.27
	var flat: Basis = Basis(Vector3.UP, angle) * Basis(Vector3.BACK, PI * 0.5)
	transform = Transform3D(flat.scaled(Vector3.ONE * size), center + offset + Vector3.UP * 0.013)
	_rest = transform
	set_process(false)


func fall(start: Transform3D, ricochet: bool) -> void:
	_source = start
	_elapsed = 0.0
	_lift = 0.92 if ricochet else 0.12
	var height: float = maxf(0.0, start.origin.y - _rest.origin.y)
	_duration = (_lift + sqrt(_lift * _lift + 19.6 * height)) / 9.8
	transform = start
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = minf(_elapsed, _duration)
	var u: float = t / _duration
	transform = _source.interpolate_with(_rest, u)
	position.y = _source.origin.y + _lift * t - 4.9 * t * t
	# Не даём кончику пройти сквозь землю, пока клинок ложится плашмя.
	position.y = maxf(position.y, 0.012 - minf(basis.y.y * 0.238, -basis.y.y * 0.067))
	if _elapsed >= _duration:
		transform = _rest
		set_process(false)
