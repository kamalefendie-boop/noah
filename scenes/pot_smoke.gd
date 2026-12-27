class_name PotSmoke
extends Node3D
## Время и место задаёт EmbersState. Этот узел отвечает только за рисунок.
const SOUND: String = "pots_fall"
const RISE := .60
const FADE := 1.60
const PUFFS: Array[Vector4] = [
	Vector4(-.94, .42, .30, 2.42), Vector4(.90, .52, -.39, 2.65),
	Vector4(.08, .24, .92, 2.14), Vector4(-.16, 1.02, -.74, 2.42),
	Vector4(.02, .83, .15, 2.65)]
var _clouds: Dictionary = {}


func _process(delta: float) -> void:
	sync()
	for k: Variant in _clouds.keys():
		var c: Dictionary = _clouds[k]
		c["age"] = float(c["age"]) + delta
		if bool(c["over"]):
			c["gone"] = float(c["gone"]) + delta
			if float(c["gone"]) >= FADE:
				(c["root"] as Node3D).queue_free()
				_clouds.erase(k)
				continue
		_dress(c)


## Облака на экране — те, что есть в мире; лишние расходятся.
func sync() -> void:
	var now: Dictionary = {}
	for row: Variant in EmbersState.of().smoke:
		var r: Array = row
		var k: String = "%d,%d,%d" % [int(r[0]), int(r[1]), int(r[2])]
		now[k] = true
		if not _clouds.has(k):
			_clouds[k] = _cloud(Vector2i(int(r[0]), int(r[1])))
			if is_inside_tree() and not Replay.skipping_path():
				Sfx.play_at(SOUND, (_clouds[k]["root"] as Node3D).global_position)
	for k: Variant in _clouds:
		if not now.has(k):
			_clouds[k]["over"] = true


func count() -> int:
	return _clouds.size()


func _cloud(cell: Vector2i) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	root.position = WorldView.cell_center(cell)
	var body: Array[InkFx] = []
	if InkFx.can_show():
		for i: int in PUFFS.size():
			var key := "%d/%d/%d" % [cell.x, cell.y, i]
			var fx := InkFx.fly(root, "billows", root.global_position, Vector3.ZERO, key)
			fx.dress(.1, Color.TRANSPARENT, i * 3)
			fx._mat.set_shader_parameter("mirror", i % 2 == 0)
			fx._fps *= 1.0 + .07 * i
			fx.lift(8 + i)
			body.append(fx)
	return {"root": root, "body": body, "age": 0.0, "over": false, "gone": 0.0}


static func _dress(c: Dictionary) -> void:
	var body: Array = c.body
	var night := not Clock.is_daylight(WorldState.step)
	var tint := Color("a79f96") if night else Color("c6b9a5")
	for i: int in body.size():
		var fx: InkFx = body[i]
		var age := float(c.age)
		var p := PUFFS[i]
		var grown := ease(clampf((age - .04 * (i % 4)) / RISE, 0., 1.), .37)
		var gone := clampf(float(c.gone) / FADE * (1. + .12 * i), 0., 1.)
		var drift := sin(age * 1.3 + i * 2.1)
		fx.position = Vector3(p.x * grown + .11 * drift, p.y * grown + .11 * sin(age + i) + .31 * gone, p.z * grown)
		fx.recolor(p.w * (.29 + .71 * grown + .12 * gone), Color(tint, (.79 if i == 4 else .60) * grown))
		fx._mat.set_shader_parameter("break_up", gone)


## Каждому горшку своё подключение: у bind с разными аргументами один и тот же Callable.
static func plume(parent: Node3D, at: Vector3, phase: int) -> void:
	if not parent.is_inside_tree():
		parent.ready.connect(func() -> void: plume(parent, at, phase), CONNECT_ONE_SHOT)
		return
	var fx := InkFx.fly(parent, "pot_wisp", parent.to_global(at - Vector3.UP * .45), Vector3.ZERO, str(phase))
	if fx != null:
		fx.dress(1.06 + .036 * phase, Color("eadac4bb"), phase)
		fx._fps *= .83 + .055 * phase
		fx._mat.set_shader_parameter("mirror", phase % 2 == 1)
