extends SkeletonModifier3D
## Ось взгляда берём из привязки сетки, поскольку в разных ригах у головы разная исходная ось.
const Pose = preload("res://scenes/cast_pose.gd")
static var profiles: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://polish/level.json"))
var player: AnimationPlayer
var head: int
var neck: int
var bind: Basis
var limit: Array
var relaxed: bool=false

static func install(model: Node3D, skin: Skin, key: String) -> void:
	var sk: Skeleton3D = model.find_child("GeneralSkeleton",true,false)
	if sk==null or sk.has_node("LevelGaze") or key=="noah": return
	for i: int in skin.get_bind_count():
		if skin.get_bind_name(i)!=&"Head": continue
		var fix: SkeletonModifier3D=load("res://polish/level.gd").new()
		fix.name="LevelGaze"
		fix.bind=skin.get_bind_pose(i).basis
		fix.head=sk.find_bone("Head")
		fix.neck=sk.find_bone("Neck")
		fix.limit=profiles[key]
		fix.relaxed=not sk.has_node("Equipment")
		fix.player=model.get_node("PersonAnim")
		sk.add_child(fix)
		return

func _process_modification_with_delta(_delta: float) -> void:
	if not is_instance_valid(player): return
	var clip: String=player.assigned_animation.get_file()
	# Ограничение относится ко всей боевой библиотеке, включая уколы,
	# блоки и реакции. Иначе при смене клипа пропадает поправка привязки головы.
	var combat := player.assigned_animation.begins_with("fight/") or player.assigned_animation.begins_with("arms/") or player.assigned_animation.begins_with("draw/")
	if not combat and clip not in ["idle","walk","run","sneak"]: return
	var sk: Skeleton3D=get_skeleton()
	if relaxed and clip=="idle" and limit.size()>=4:
		# Ладони снаружи одежды, в локтях небольшой несимметричный сгиб.
		for j: int in 2:
			var side: String="Left" if j==0 else "Right"
			var lower: int=sk.find_bone(side+"LowerArm")
			var upper: int=sk.find_bone(side+"UpperArm")
			var opening: float=float(limit[j+2])
			Pose.turn(sk,upper,Quaternion(Vector3.BACK,deg_to_rad(2. if j==0 else -2.)))
			Pose.turn(sk,lower,Quaternion(Vector3.RIGHT,deg_to_rad(-opening)))
			Pose.relax(sk,side)
	var f: Vector3=(sk.get_bone_global_pose(head).basis*bind*Vector3.BACK).normalized()
	var axis: Vector3=Vector3.UP.cross(f).normalized()
	if axis.length_squared()<.9: return
	var current: float=rad_to_deg(asin(clampf(f.y,-1.,1.)))
	# У каждой модели своя посадка глаз. Сохраняем лёгкое движение в стойке.
	var level: float=limit[0]
	var neutral: float=limit[1]
	var target: float=level+1.6*tanh((current-neutral)*.115)
	if combat:
		# Сохраняем кивок при ударе и направление прицела. Ограничиваем только запрокидывание.
		target=minf(current,level+3.)
	elif clip!="idle":
		target=clampf(current,level-16.,level+2.)
	var tilt:=Quaternion(axis,deg_to_rad(current-target))
	Pose.turn(sk,neck,tilt,.28)
	Pose.turn(sk,head,tilt,.72)
