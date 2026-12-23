extends SkeletonModifier3D
## Вещь в руках Ноя. Тяжёлое и поднос он держит перед собой двумя руками, остальное висит в правой.
## Только показ: что в руках, решает WorldState.items.
const Pose = preload("res://scenes/cast_pose.gd")
const Motion = preload("res://scenes/levels/camp_motion.gd")
const Kit = preload("res://scenes/levels/prop_kit.gd")
const Loose = preload("res://scenes/levels/loose_props.gd")
## Двумя руками: где ладони и низ вещи относительно таза (м при росте взрослого), поворот вещи.
const FRONT: Dictionary[String, Array] = {
	"bucket": [Vector3(.045, .02, .33), Vector3(0, -.425, .33), 0.],
	"bucket_full": [Vector3(.045, .02, .33), Vector3(0, -.425, .33), 0.],
	"firewood": [Vector3(.17, .04, .31), Vector3(0, .05, .33), 0.],
	"tray": [Vector3(.225, .10, .30), Vector3(0, .10, .38), 0.],
}
## Одной рукой: высота ручки над дном.
const HANG: Dictionary[String, float] = {"wine_jug": .29, "lantern": .355}
const RISE: float = 5.
var size: float = 1.
var weight: float = 0.
var item: String = ""
var thing: MeshInstance3D


func attach(sk: Skeleton3D) -> void:
	size = sk.get_bone_global_rest(sk.find_bone("Hips")).origin.y / .94
	sk.add_child(self)
	# Рукава и подол считаются по уже поднятым рукам.
	for child: Node in sk.get_children():
		if child is ClothBones or child is PersonFigure.Fabric:
			sk.move_child(child, -1)
	active = false


## shown — Ной свободен: не дерётся, не падает.
func update(held: String, shown: bool, delta: float) -> void:
	if held != item:
		item = held
		weight = 0.
		if thing != null:
			thing.queue_free()
			thing = null
		if held != "":
			thing = Kit.make(Loose.model_of(held))
			add_child(thing)
			thing.scale = Vector3.ONE / get_skeleton().global_basis.get_scale()
	if thing == null:
		active = false
		return
	thing.visible = shown
	active = shown
	weight = move_toward(weight, 1., delta * RISE) if shown else 0.


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or thing == null:
		return
	var model := Loose.model_of(item)
	if not FRONT.has(model):
		Motion._close(sk, "Right")
		thing.position = Motion._grip(sk, "Right") + Vector3.DOWN * float(HANG.get(model, .2)) * thing.scale.y
		return
	var row: Array = FRONT[model]
	var base := Pose.point(sk, "Hips")
	var spot: Vector3 = row[0]
	for side: String in ["Left", "Right"]:
		var x := 1. if side == "Left" else -1.
		var goal := base + Vector3(spot.x * x, spot.y, spot.z) * size
		var wrist := Pose.point(sk, side + "Hand").lerp(goal, weight)
		Motion._limb(sk, side, "Arm", wrist, Vector3(x * .7, -1., -.5))
		Motion._aim(sk, side + "Hand", side + "MiddleProximal", Vector3(-x * .35, -.15, 1.))
		if model.begins_with("bucket"):
			Motion._close(sk, side)
		else:
			Pose.support(sk, side, "free")
	var at: Vector3 = row[1]
	thing.position = base + Vector3(at.x, at.y / size * thing.scale.y if at.y < 0. else at.y, at.z) * size
	# Пригнувшись, Ной не вдавливает ведро в землю.
	thing.position.y = maxf(thing.position.y, .02)
	thing.rotation.y = row[2]
