class_name ClothBones
extends SkeletonModifier3D
## Кости ткани у моделей героев (риг Codex, 17 декабря 2026): подол и юбка (Hem.L/R, Skirt.L/R),
## плащ (Cape), фартук (Apron). Своих дорожек в анимациях у них нет — после AnimationPlayer
## кость ткани поворачивается долей поворота таза и ног (спины для плаща), иначе ткань стоит
## колом, а ноги проходят сквозь неё. Только вид. Доли — как в просмотрщике Codex (cloth.gd).

## Доля поворота таза в повороте ткани (остальное — нога или спина).
const HEM_HIP: float = 0.66
## Подол: своя нога и чуть-чуть другая.
const HEM_OTHER_LEG: float = 0.15
## Юбка ниже: голени, другая нога сильнее.
const SKIRT_OTHER_LEG: float = 0.3
const CAPE_HIP: float = 0.7
const APRON_HIP: float = 0.59

## Кости ткани, которые знает этот модификатор.
const BONES: Array[String] = ["Hem.L", "Hem.R", "Skirt.L", "Skirt.R", "Cape", "Apron"]


## Есть ли у скелета кости ткани (иначе модификатор не нужен).
static func has_cloth(sk: Skeleton3D) -> bool:
	for b: String in BONES:
		if sk.find_bone(b) >= 0:
			return true
	return false


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	var hip: Quaternion = _turn(sk, "Hips")
	var l: Quaternion = _turn(sk, "LeftUpperLeg")
	var r: Quaternion = _turn(sk, "RightUpperLeg")
	if sk.find_bone("Hem.L") >= 0:
		var a: Quaternion = _turn(sk, "LeftLowerLeg")
		var b: Quaternion = _turn(sk, "RightLowerLeg")
		_apply(sk, "Hem.L", hip.slerp(l.slerp(r, HEM_OTHER_LEG), HEM_HIP))
		_apply(sk, "Hem.R", hip.slerp(r.slerp(l, HEM_OTHER_LEG), HEM_HIP))
		_apply(sk, "Skirt.L", hip.slerp(a.slerp(b, SKIRT_OTHER_LEG), HEM_HIP))
		_apply(sk, "Skirt.R", hip.slerp(b.slerp(a, SKIRT_OTHER_LEG), HEM_HIP))
	if sk.find_bone("Cape") >= 0:
		_apply(sk, "Cape", hip.slerp(_turn(sk, "UpperChest"), CAPE_HIP))
	if sk.find_bone("Apron") >= 0:
		_apply(sk, "Apron", hip.slerp(l.slerp(r, 0.5), APRON_HIP))


## Насколько кость повернулась от покоя (в осях скелета). Нет кости — без поворота.
static func _turn(sk: Skeleton3D, bone: String) -> Quaternion:
	var j: int = sk.find_bone(bone)
	if j < 0:
		return Quaternion.IDENTITY
	return sk.get_bone_global_pose(j).basis.get_rotation_quaternion() \
			* sk.get_bone_global_rest(j).basis.get_rotation_quaternion().inverse()


## Повернуть кость ткани на turn от её покоя, пересчитав в оси родителя.
static func _apply(sk: Skeleton3D, bone: String, turn: Quaternion) -> void:
	var j: int = sk.find_bone(bone)
	if j < 0:
		return
	var parent: Quaternion = Quaternion.IDENTITY
	if sk.get_bone_parent(j) >= 0:
		parent = sk.get_bone_global_pose(sk.get_bone_parent(j)).basis.get_rotation_quaternion()
	var rest: Quaternion = sk.get_bone_global_rest(j).basis.get_rotation_quaternion()
	sk.set_bone_pose_rotation(j, (parent.inverse() * turn * rest).normalized())
