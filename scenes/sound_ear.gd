class_name SoundEar
extends AudioListener3D
## Уши игрока (#534; решение автора 23.12.2026): стоят там, где Ной, а повёрнуты как камера.
## Сторона звука — по экрану: человек слева на экране звучит в левом наушнике; ракурс фиксирован,
## поэтому лево и право не прыгают, когда Ной поворачивается. Громкость — от расстояния до Ноя
## (SoundEar.gain), а не до камеры: шаги за палаткой слышны, даже если камера отъехала.
## Ближе или дальше по глубине экрана — та же сторона, только тише или громче.
## Числа — раздел space в data/sounds.json. Только показ: мир и слух людей этого не видят.
## В меню и на показе смерти уши не нужны: слушает текущая камера, как раньше.

## Общие числа, если в data/sounds.json нет раздела space.
const DEFAULTS: Dictionary = {"near": 2.0, "far": 18.0, "pan": 1.0, "height": 1.2}

## Включены ли уши сейчас (только в мире, не в меню и не на показе смерти).
var on: bool = false


## Число раздела space (или общее по умолчанию); у события может быть своё near / far.
static func number(key: String, info: Dictionary = {}) -> float:
	if info.has(key):
		return float(info[key])
	var space: Variant = Sfx.data.get("space")
	if space is Dictionary and (space as Dictionary).has(key):
		return float((space as Dictionary)[key])
	return float(DEFAULTS[key])


## Где стоят уши: над клеткой Ноя на высоте головы, поворот — камеры (её basis); нет камеры — без поворота.
static func pose(noah_at: Vector3, camera_basis: Basis, height: float) -> Transform3D:
	return Transform3D(camera_basis.orthonormalized(), noah_at + Vector3.UP * height)


## Сторона звука для ушей ear: -1 — целиком слева, 0 — посередине, 1 — целиком справа (по экрану).
static func side(ear: Transform3D, at: Vector3) -> float:
	var local: Vector3 = ear.affine_inverse() * at
	var flat: float = Vector2(local.x, local.z).length()
	return 0.0 if flat < 0.001 else clampf(local.x / flat, -1.0, 1.0)


## Доля громкости по расстоянию от Ноя по земле (в метрах = клетках): до near — полная, к far — до нуля.
static func gain(noah_at: Vector3, at: Vector3, near: float, far: float) -> float:
	return FireSound.share(Vector2(at.x - noah_at.x, at.z - noah_at.z).length(), near, far)


## Раз в кадр из Sfx: в мире — на место Ноя и под поворот камеры, иначе уступить камере.
func follow(world: bool) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	on = world and cam != null
	if not on:
		if is_current():
			clear_current()
		return
	global_transform = pose(WorldView.cell_center(WorldState.noah_cell()), cam.global_basis, number("height"))
	if not is_current():
		make_current()
