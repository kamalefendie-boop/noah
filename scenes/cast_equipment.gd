extends SkeletonModifier3D
## Визуальный хват. Местное начало каждого предмета находится в рукояти.
## Размещать на GeneralSkeleton после коррекции ткани. В мир не пишет.

const DIRECTORY: String = "res://assets/weapons/"
const Handling = preload("res://duel/handling.gd")
var aim_world: Vector3
var aiming := false
const BoardGrip = preload("res://impact/guard.gd")
const Pose = preload("res://scenes/cast_pose.gd")
const Fall = preload("res://scenes/fall_pose.gd")
const Drop = preload("res://scenes/fall_equipment.gd")
var _drop: Drop
var preserve_free_pose: bool = false
const ARROW_CLIP: StringName = &"shooting_arrow"
## Движения копья — из полной локальной сборки; без файла копьё держится как обычное оружие.
static var POLEARMS: AnimationLibrary = OptionalAssets.library("res://assets/anim/polearm.res")
const POLE_IDLE := "polearm_idle"
const POLE_ATTACK := "polearm_thrust"
const RELEASE: float = 3.16
const GRIPS: String = "res://assets/characters/grips.json"
static var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GRIPS))
var _poses: Dictionary = {}
var _targets: Dictionary = {}
var _last_move := ""
var _last_at := -1.
var _wrists: Dictionary[String, Quaternion] = {}
static var _clearance: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/anim/clearance.json"))
var _last_fit := ""
var _guard_time := 0.

var player: AnimationPlayer
var main: Node3D
var palm_factor: float = 1.0
var offhand: Node3D
var quiver: Node3D
var _accessories: Array[GeometryInstance3D] = []
var _draw_alpha := 1.
var arrow: Node3D
var strings: Array[MeshInstance3D] = []
var _blade: MeshInstance3D
var _drawing_blade := false
var _blade_extent := 0.
var _blade_draw_material: ShaderMaterial
var _blade_original: Material
var weapon: String
var clearance := preload("res://duel/clearance.gd").new()
var grip: float = 1.0
var item_scale: float = 1.0


## Конец непетлевого удара плавно возвращается в исходную стойку.
static func combat_pose(mixer: AnimationPlayer, sk: Skeleton3D, seconds: float) -> void:
	var length: float = mixer.current_animation_length
	var speed: float = 0.72 if mixer.current_animation.ends_with("_attack_4") else 0.81
	var stroke: float = length / speed
	var phase: float = fposmod(seconds, stroke + 0.74)
	if phase < stroke:
		mixer.seek(phase * speed, true)
		return
	mixer.seek(length - 0.001, true)
	var rotations: Array[Quaternion] = []
	for i: int in sk.get_bone_count():
		rotations.append(sk.get_bone_pose_rotation(i))
	var hip: int = sk.find_bone("Hips")
	var end_pos: Vector3 = sk.get_bone_pose_position(hip)
	mixer.seek(0.0, true)
	var factor: float = smoothstep(stroke, stroke + 0.56, phase)
	sk.set_bone_pose_position(hip, end_pos.lerp(sk.get_bone_pose_position(hip), factor))
	for i: int in sk.get_bone_count():
		sk.set_bone_pose_rotation(i, rotations[i].slerp(sk.get_bone_pose_rotation(i), factor))


func is_bow() -> bool:
	return weapon == "bow" or weapon == "shortbow"


func equip(mixer: AnimationPlayer, item: String, shield: bool = false) -> void:
	player = mixer
	weapon = item
	_drop = null
	_prepare_grips()
	for child: Node in get_children():
		child.free()
	strings.clear()
	main = _item(item)
	_blade = null
	_blade_draw_material = null
	if item in ["sword","falchion"]:
		var meshes := main.find_children("*","MeshInstance3D",true,false)
		if not meshes.is_empty():
			_blade = meshes[0] as MeshInstance3D
	_drawing_blade = false
	offhand = _item("shield") if shield and not is_bow() else null
	quiver = null
	_accessories.clear()
	_draw_alpha = 1.
	if is_bow():
		quiver = _item("reed_quiver" if item == "shortbow" else "quiver")
		arrow = _item("arrow")
		var cord: StandardMaterial3D = StandardMaterial3D.new()
		cord.albedo_color = Color("c2ae84")
		for i: int in 2:
			var segment: MeshInstance3D = MeshInstance3D.new()
			var cylinder: CylinderMesh = CylinderMesh.new()
			cylinder.height = 1.0
			cylinder.top_radius = 0.0016
			cylinder.bottom_radius = 0.0016
			cylinder.radial_segments = 6
			segment.mesh = cylinder
			segment.material_override = cord
			add_child(segment)
			strings.append(segment)
	var extra := quiver if is_bow() else offhand
	if extra != null:
		if extra is GeometryInstance3D:
			_accessories.append(extra)
		for mesh: GeometryInstance3D in extra.find_children("*","GeometryInstance3D",true,false):
			_accessories.append(mesh)


func _item(key: String) -> Node3D:
	var scene: PackedScene = load(DIRECTORY + key + ".glb") as PackedScene
	var prop: Node3D = scene.instantiate() as Node3D
	add_child(prop)
	return prop


## Вариант с гравюрой уже поддерживает blade_limit. Для обычного GLB
## временно берём те же карты цвета, рельефа и блеска из материала меча.
func _blade_visible_to(limit: float) -> void:
	if limit > 0. and not _drawing_blade:
		var base := _blade.get_active_material(0) as StandardMaterial3D
		if base != null:
			_blade_original = _blade.material_override
			if _blade_draw_material == null:
				_blade_draw_material = ShaderMaterial.new()
				_blade_draw_material.shader = preload("res://shaders/draw_blade.gdshader")
			_blade_draw_material.set_shader_parameter("steel_color",base.albedo_texture)
			_blade_draw_material.set_shader_parameter("steel_normal",base.normal_texture)
			_blade_draw_material.set_shader_parameter("steel_finish",base.roughness_texture)
			_blade.material_override = _blade_draw_material
	elif limit == 0. and _drawing_blade and _blade.material_override == _blade_draw_material:
		_blade.material_override = _blade_original
	_drawing_blade = limit > 0.
	_blade_extent = limit
	_blade.set_instance_shader_parameter(&"blade_limit",limit)


## Видимость оружия и обеих половин тетивы меняется в тот же кадр,
## когда кисть доходит до рукояти. Вне вступления оружием управляет фигура.
func sync_draw() -> void:
	var pulling := player != null and player.current_animation.begins_with("draw/")
	if not _accessories.is_empty():
		var fade := smoothstep(.06, .30, player.current_animation_position) if pulling else 1.
		if fade != _draw_alpha:
			_draw_alpha = fade
			for mesh: GeometryInstance3D in _accessories:
				mesh.transparency = 1. - fade
				mesh.visible = fade > 0.
	if not pulling and main.visible and not _drawing_blade:
		return
	var dt := player.current_animation_position - player.get_animation(player.current_animation).get_marker_time(&"grip") if pulling else 0.
	var held := not pulling or dt >= -.00001
	if _blade != null:
		# В Draw Sword 2 кисть проходит от гарды до конца клинка за 18 кадров при 60 Гц.
		# Убираем скрытую часть вместе с засечками, не меняя размер оружия и хват.
		var limit := lerpf(.135, .86 if weapon == "sword" else .67, smoothstep(0., .30, dt))
		_blade_visible_to(limit if pulling and dt < .30 else 0.)
	main.visible = held
	for cord: MeshInstance3D in strings:
		cord.visible = held
	if pulling and arrow != null:
		arrow.hide()


func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or main == null or not visible:
		return
	sync_draw()
	var pulling := player != null and player.assigned_animation.begins_with("draw/")
	if pulling and (is_bow() or offhand != null) and player.current_animation_position < .20:
		# В начале записи рука ещё свободна. Подводим кисти к скобе и
		# рукояти до маркера захвата, сохраняя исходные плечи и локти.
		var left := sk.find_bone("LeftHand")
		var right := sk.find_bone("RightHand")
		var a := sk.get_bone_pose_rotation(left)
		var b := sk.get_bone_pose_rotation(right)
		_apply_equipment(sk, pulling)
		var mix := smoothstep(0., .20, player.current_animation_position)
		sk.set_bone_pose_rotation(left, a.slerp(sk.get_bone_pose_rotation(left), mix))
		sk.set_bone_pose_rotation(right, b.slerp(sk.get_bone_pose_rotation(right), mix))
		return
	_apply_equipment(sk, pulling)


func _apply_equipment(sk: Skeleton3D, pulling: bool) -> void:
	var recorded: bool = pulling or (player != null and (player.assigned_animation.begins_with("fight/") or player.assigned_animation.begins_with("arms/")) \
			and preload("res://scenes/cast_style.gd").data.recordings.has(player.get_meta(&"cast_style", "")))
	var free_recorded := recorded or (player != null and player.assigned_animation.begins_with("fight/") and weapon in ["sword","falchion","heavy_axe"])
	if free_recorded and offhand == null and not is_bow():
		Pose.support(sk, "Left", "free")
		Pose.fingers(sk, "Left", Pose.axes(sk,"Left"), "open", .74)
	if not free_recorded and not preserve_free_pose and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
		if not is_bow() and offhand == null and weapon != "spear":
			if weapon in ["sword", "axe", "heavy_axe", "falchion"]:
				Pose.balance(sk, "Left")
			Pose.relax(sk, "Left")
	if is_bow():
		if not preserve_free_pose and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
			Pose.steady_head(sk)
		_archery(sk)
		_fall(sk)
		return
	var clip := player.current_animation.get_file().trim_prefix("alt_") if player != null else ""
	if not recorded and clip in ["knife_thrust","knife_cut"] and weapon in ["hunter","thrower"]:
		var dt := player.current_animation_position - player.get_animation(player.current_animation).get_marker_time(&"contact")
		var point := sk.to_local(aim_world) if aiming else Vector3(0.,.85,.96)
		var weight := 1. - smoothstep(.042,.23,absf(dt))
		Handling.knife(sk,point,(.264 if weapon == "hunter" else .238)*item_scale,dt,clip=="knife_cut",weight)
	var phase := player.current_animation_position / maxf(.01,player.current_animation_length) if aiming or clip == "boss_swing" else 0.
	if not recorded and aiming and (clip.ends_with("melee_attack_horizontal") or clip.ends_with("melee_attack_downward")):
		Handling.slash(sk,weapon,phase,sk.to_local(aim_world))
	# Поправка выпада вращает позвоночник. Направление взгляда ограничиваем после неё.
	if not preserve_free_pose and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
		Pose.steady_head(sk, recorded or (player != null and player.current_animation.begins_with("fight/")))
	if weapon == "spear" and POLEARMS.has_animation(POLE_IDLE) and not preserve_free_pose and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
		var key := player.assigned_animation.get_file().trim_prefix("alt_") if player != null else ""
		var active_clip := key in [POLE_IDLE, POLE_ATTACK]
		var motion := player.get_animation(player.assigned_animation) if active_clip else POLEARMS.get_animation(POLE_IDLE)
		var time := player.current_animation_position if active_clip else 0.0
		# При первом входе в бой подводим обе руки к древку за время
		# перехода из мирной позы. При возврате из выпада хват уже есть.
		var entering := key == POLE_IDLE and bool(player.get_meta(&"pole_enter", false))
		var mix := 1.0
		var initial: Dictionary[int, Quaternion] = {}
		if entering:
			mix = smoothstep(0., .24, time / maxf(.001, absf(player.get_playing_speed())))
			if mix < 1.:
				for limb: String in ["RightUpperArm","RightLowerArm","RightHand","LeftUpperArm","LeftLowerArm","LeftHand"]:
					var bone := sk.find_bone(limb)
					if bone >= 0:
						initial[bone] = sk.get_bone_pose_rotation(bone)
			else:
				player.remove_meta(&"pole_enter")
		var shaft := _polearm(sk, motion, time / motion.length, sk.to_local(aim_world) if aiming else Vector3.ZERO)
		for bone: int in initial:
			sk.set_bone_pose_rotation(bone, initial[bone].slerp(sk.get_bone_pose_rotation(bone), mix))
		if mix < .96:
			main.visible = false
		main.transform = shaft.scaled_local(Vector3.ONE * item_scale)
		return
	if not recorded and offhand != null and not preserve_free_pose and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
		BoardGrip.sword_clearance(sk, player)
	if not recorded and weapon != "heavy_axe" and not preserve_free_pose and player != null and player.current_animation.begins_with("fight/"):
		_smooth_hands(sk)
	if recorded and weapon in ["hunter","thrower"]:
		_knife_wrist(sk)
	var right: Transform3D = _palm(sk, "Right", grip)
	# По сечению исходных GLB у фальшиона и охотничьего ножа спуски
	# со стороны -Z. Ось Y проходит сквозь рукоять и остаётся в кулаке.
	# В записанном взмахе фальшион ориентируется по предплечью после подгонки хвата.
	if weapon == "hunter" or (weapon == "falchion" and not free_recorded):
		right.basis *= Basis(Vector3.UP, PI)
	if not recorded and weapon in ["hunter","thrower"] and clip=="knife_cut":
		# Поворачиваем весь хват вокруг оси рукояти. Овал не прокручивается в пальцах.
		var gap:=absf(player.current_animation_position-player.get_animation(player.current_animation).get_marker_time(&"contact"))
		var roll:=Quaternion(right.basis.y.normalized(),deg_to_rad(42.)*(1.-smoothstep(.043,.21,gap)))
		var wrist:=sk.find_bone("RightHand")
		var pivot:=sk.get_bone_global_pose(wrist).origin
		Pose.turn(sk,wrist,roll)
		right=Transform3D(Basis(roll)*right.basis,pivot+roll*(right.origin-pivot))
	if offhand != null and recorded:
		if weapon == "sword":
			# В стойке выпрямляем запястье вместе с рукоятью. Оставляем
			# движение кисти из записи на замахе и в момент контакта.
			var at := player.current_animation_position
			var key := player.assigned_animation
			var settle := 1.
			if key != player.get_meta(&"guard_key",""):
				var remaining := player.get_animation(key).length - at
				settle = 1. - smoothstep(0., .26, remaining if pulling else minf(at,remaining))
			var arm := Pose.point(sk, "RightLowerArm").direction_to(Pose.point(sk, "RightHand"))
			var palm := Pose.axes(sk,"Right").y
			Pose.turn(sk, sk.find_bone("RightHand"), Quaternion(palm,arm), .8 * settle)
		right = _palm(sk, "Right", grip)
	if offhand != null and recorded and clip.ends_with("melee_attack_horizontal"):
		var dt := player.current_animation_position - player.get_animation(player.current_animation).get_marker_time(&"contact")
		var target := sk.to_local(aim_world) if aiming else Vector3(0.,1.05,1.35)
		var edge := right.origin.direction_to(target)
		var secondary := player.assigned_animation.contains("alt_")
		var sweep_end := .245 if dt < 0. else .18
		var arc := 1. - smoothstep(.055, (.15 if dt < 0. else .165) if secondary else sweep_end, absf(dt))
		if arc > .0:
			# Кромка проходит сквозь точку контакта вдоль взмаха.
			# Если всё время целиться в одну точку, меч останавливается у щита.
			var forearm := Pose.point(sk, "RightLowerArm").direction_to(Pose.point(sk, "RightHand"))
			var cut := forearm.slide(edge).normalized()
			var travel := (.22 if secondary else -.12) * tanh(dt * 24.)
			edge = right.origin.direction_to(target + cut * (travel - .035 * item_scale) * (1. - smoothstep(.055, .125, absf(dt))))
			var line := right.basis.y.slerp(edge,arc).normalized()
			# На возврате держим клинок по внутреннюю сторону щита.
			var side := clampf((.14 - right.origin.x) / .86, 0., .98)
			if not secondary and line.x > side:
				line = Vector3.RIGHT * side + line.slide(Vector3.RIGHT).normalized() * sqrt(1.-side*side)
			right = _align(sk,"Right",right,_supported_by_arm(sk,"Right",line))
	if offhand != null and recorded:
		# Ограничиваем итоговое вращение после наведения, сохраняя хват.
		_smooth_hands(sk)
		right = _palm(sk, "Right", grip)
	if weapon in ["axe","heavy_axe"] and free_recorded:
		# У обоих топоров режущая кромка со стороны +Z. На обратном
		# замахе доворачиваем круглое топорище до начала рубки.
		var heavy := weapon == "heavy_axe"
		if player.assigned_animation.contains("alt_"):
			var release := smoothstep(.59,.94,phase) if heavy else smoothstep(.355,.55,phase)
			var turn := smoothstep(.02,.285,phase) * (1.-release)
			right.basis *= Basis(Vector3.UP, PI * turn)
		if aiming and (clip == "boss_swing" or clip.ends_with("melee_attack_horizontal")):
			var hit := player.get_animation(player.current_animation).get_marker_time(&"contact")
			var dt := player.current_animation_position - hit
			var weight := 1. - smoothstep(.015, .175 if heavy else .14, absf(dt))
			var blade := Vector3(0, .594, .156) if heavy else Vector3(0, .42, .24)
			# Ведём лезвие через точку удара без остановки на ней.
			var travel := right.basis.z * (.12 * tanh(dt * 30.))
			right = _aim_edge(sk, right, blade * item_scale, weight, travel)
	if clip in ["knife_thrust","knife_cut"] and weapon in ["hunter","thrower"]:
		var tip := (.264 if weapon == "hunter" else .238) * item_scale
		if recorded:
			var take := player.get_animation(player.current_animation)
			if aiming:
				var dt := absf(player.current_animation_position - take.get_marker_time(&"contact"))
				right = _aim_edge(sk, right, Vector3.UP * tip, 1. - smoothstep(.035,.21,dt))
		right = Handling.clear_face(sk,right,tip)
	if weapon == "spear":
		var left: Transform3D = _palm(sk, "Left", grip)
		# При повороте ладоней сдвигаются и центры хватов. Уточняем ось древка.
		for pass_id: int in 4:
			var line: Vector3 = (left.origin - right.origin).normalized()
			right = _align(sk, "Right", right, line)
			left = _align(sk, "Left", left, line)
		var shaft: Vector3 = (left.origin - right.origin).normalized()
		right.basis = Basis(Quaternion(right.basis.y, shaft)) * right.basis
		right.origin = right.origin.lerp(left.origin, 0.4)

	if free_recorded and weapon in ["sword","falchion","heavy_axe","axe"]:
		var length := .66 if weapon == "heavy_axe" else .44
		var back := (.29 if weapon == "heavy_axe" else .15) * item_scale
		if weapon in ["sword","falchion"]:
			length = .86 if weapon == "sword" else .67
			if _drawing_blade:
				length = _blade_extent
		if pulling and weapon != "axe":
			var at := player.get_animation(player.assigned_animation).get_marker_time(&"grip")
			var w := smoothstep(at-.18,at,player.current_animation_position)
			right = Handling.clear_draw(sk,right,length*item_scale,back,weapon=="heavy_axe",w)
		elif not pulling and not (offhand != null and recorded and clip.ends_with("melee_attack_horizontal")):
			right = Handling.clear_face(sk,right,length*item_scale,back)
	if free_recorded:
		right = _fit_grip(sk,right)
	if weapon in ["sword","falchion"] and free_recorded:
		# У меча две кромки по оси Z, у фальшиона заточена только сторона −Z.
		var arm := Pose.point(sk, "RightLowerArm").direction_to(Pose.point(sk, "RightHand"))
		# Когда запястье согнуто к локтю, гарда упирается в наруч.
		# Убираем лишний сгиб поворотом кисти вместе с рукоятью.
		var bend := arm.angle_to(right.basis.y)
		var limit := deg_to_rad(116.)
		if bend > limit:
			var turn := Quaternion.IDENTITY.slerp(Quaternion(right.basis.y,arm), 1. - limit/bend)
			var pivot := Pose.point(sk, "RightHand")
			Pose.turn(sk, sk.find_bone("RightHand"), turn)
			right = Transform3D(Basis(turn)*right.basis, pivot + turn*(right.origin-pivot))
		var edge := arm.slide(right.basis.y).normalized()
		if weapon == "falchion":
			edge = -edge
		right.basis = Basis(right.basis.y.cross(edge), right.basis.y, edge)
		if offhand == null:
			# В горизонтальном ударе без щита дуга идёт под углом к предплечью.
			var offset := deg_to_rad(17.)
			if pulling:
				offset *= smoothstep(.60,.95,player.current_animation_position)
			right.basis *= Basis(Vector3.UP, offset)
		if aiming and weapon == "sword" and clip.ends_with("melee_attack_horizontal"):
			var take := player.get_animation(player.assigned_animation)
			var peak := take.get_marker_time(&"contact") if take.has_marker(&"contact") else take.length * .4
			var at := player.current_animation_position - peak
			var contact := 1. - smoothstep(.04, .18, absf(at))
			if offhand == null:
				# Корректируем высоту дуги от плеча, сохраняя скорость вдоль кромки.
				right.basis *= Basis(Vector3.UP, deg_to_rad(8.) * contact)
				var target := sk.to_local(aim_world)
				var downward := clampf(.059 + (1. - target.y) * .14, .0, .10)
				var pivot := Pose.point(sk, "RightUpperArm")
				var adjust := Quaternion(Vector3.RIGHT, downward * contact)
				Pose.turn(sk, sk.find_bone("RightUpperArm"), adjust)
				right = Transform3D(Basis(adjust) * right.basis, pivot + adjust * (right.origin - pivot))
			elif player.assigned_animation.contains("alt_"):
				# Вторая дуга идёт вверх при высоком контакте, вниз при низком.
				var rise := smoothstep(.86,1.11,sk.to_local(aim_world).y)
				right.basis *= Basis(Vector3.UP, deg_to_rad(lerpf(44.,-23.,rise)) * contact)
		if pulling:
			# Разворачиваем гарду, когда она вышла из-за пояса.
			var at := player.get_animation(player.assigned_animation).get_marker_time(&"grip")
			var flat := 1. - smoothstep(at+.07, at+.39, player.current_animation_position)
			right.basis *= Basis(Vector3.UP, PI*.5*flat)
	main.transform = _contact_limit(sk,right).scaled_local(Vector3.ONE * item_scale)
	if offhand != null:
		if preserve_free_pose or (player != null and Fall.SECONDS.has(player.assigned_animation)):
			offhand.transform = _palm(sk, "Left", grip).scaled_local(BoardGrip.SCALE)
		elif recorded:
			# В записях кисть держит скобу поперёк предплечья. Щит смотрит
			# наружу, а не вдоль пальцев. Локоть и плечо следуют записи.
			var shoulder := Pose.point(sk, "LeftUpperArm")
			var wrist := Pose.point(sk, "LeftHand")
			var spread := BoardGrip.open_side(player)
			var reach := wrist - shoulder
			# В бою вся фигура стоит дальше от центра клетки, точки щита — вместе с ней.
			var back: float = WorldView.Motion.STAND_OFF[weapon] if not pulling else 0.
			var safe := Vector3(maxf(.16,wrist.x),wrist.y,maxf(wrist.z,.35-back))
			var second := player.assigned_animation.contains("alt_")
			var outward_grip := Vector3(.56,wrist.y-.1,-.14-back) if second else Vector3(.65,maxf(wrist.y,1.24),.03-back)
			safe = safe.lerp(outward_grip,spread)
			if second and player.current_animation_position > player.current_animation_length * .70:
				safe.y += .14 * sin(PI * spread)
			if not second and spread > 0.:
				safe.y = maxf(safe.y, lerpf(.76,1.19,smoothstep(.02,.4,spread)))
			var lift := smoothstep(0., .24, player.current_animation_position) if pulling else 1.
			Pose.turn(sk,sk.find_bone("LeftUpperArm"),Quaternion(reach.normalized(),shoulder.direction_to(safe)),lift)
			wrist = Pose.point(sk, "LeftHand")
			var arm := Pose.point(sk, "LeftLowerArm").direction_to(wrist)
			var yaw := lerpf(.36 + .24 * arm.x, 1.40, spread)
			var face := _supported(sk,Basis(Vector3.UP,yaw) * Basis(Vector3.RIGHT,-.08))
			# Локоть остаётся с внутренней стороны щита.
			if not second and arm.dot(face.z) < .20:
				var outward := arm.slide(face.y).normalized()
				var turn := face.z.signed_angle_to(outward,face.y)
				var limit := acos(clampf(.2/maxf(.25,arm.slide(face.y).length()),.0,1.))
				face = Basis(face.y,clampf(turn-clampf(turn,-limit,limit),-.58,.58)) * face
			var hand := _align(sk,"Left",_palm(sk,"Left",grip),face.y)
			offhand.transform = Transform3D(face.scaled_local(BoardGrip.SCALE),hand.origin)
		else:
			var spread := BoardGrip.open_side(player)
			BoardGrip.brace(sk, spread)
			var face: Basis = _supported(sk, BoardGrip.face(spread))
			var hand := _align(sk, "Left", _palm(sk, "Left", grip), face.y)
			offhand.transform = Transform3D(face.scaled_local(BoardGrip.SCALE), hand.origin)
	_fall(sk)


## Поправки переноса на конкретную сетку, в секундах исходной записи.
## Плечо или предплечье поворачиваем вместе с хватом и предметом.
## Корень, размеры костей и фаза удара не меняются.
## Сохраняем записанный хват. Ограничиваем только глубокий проход через цель.
func _contact_limit(sk: Skeleton3D, held: Transform3D) -> Transform3D:
	if not aiming or not is_instance_valid(clearance.target) or weapon in ["spear","hunter","thrower"] or is_bow():
		return held
	clearance.sample(sk)
	if clearance.ribs.is_empty():
		return held
	var length: float = clearance.LENGTH.get(weapon, .238)
	var tip := held * (Vector3.UP * length * item_scale)
	var excess := clearance.depth(held.origin,tip,.015,.018) - .075
	if excess <= 0.:
		return held
	# Вблизи контакта учитываем поправку, уже внесённую в запись движения.
	var margin := .035
	if player != null and not player.current_animation.is_empty():
		var clip := player.get_animation(player.current_animation)
		if clip.has_marker(&"contact"):
			var gap := absf(player.current_animation_position - clip.get_marker_time(&"contact"))
			margin *= smoothstep(.055,.185,gap)
	if margin <= .0001:
		return held
	return clearance.shift(sk, "Right", held, Vector3.FORWARD * minf(excess,margin))


func _fit_grip(sk: Skeleton3D, held: Transform3D) -> Transform3D:
	if player == null:
		return held
	var key := player.assigned_animation
	if not (key.begins_with("draw/") or key.begins_with("fight/")):
		_last_fit = ""
		return held
	var id: String = player.get_meta(&"cast_style", "noah")
	var profile: Dictionary = _clearance.get(id,{})
	var t := player.current_animation_position
	var blend := 1.
	if key.begins_with("draw/") or (profile.has(key) and key != player.get_meta(&"guard_key","") and player.get_animation(key).length < float(profile[key][-1][4])):
		_last_fit = key
		_guard_time = 0.
	elif _last_fit != "" and not profile.has(key) and key == player.get_meta(&"guard_key","") and t < .32 and t >= _guard_time:
		# Поправка предыдущей позы затухает вместе с переходом в стойку.
		_guard_time = t
		blend = 1.-smoothstep(.07,.31,t)
		key = _last_fit
		t = player.get_animation(key).length
	else:
		_last_fit = ""
	var shape := Transform3D.IDENTITY
	for row: Array in profile.get(key,[]):
		var weight := smoothstep(row[1],row[2],t)*(1.-smoothstep(row[3],row[4],t))*blend
		if weight <= 0.:
			continue
		var pivot := Pose.point(sk,row[0])
		var v := Vector3(row[5],row[6],row[7])
		var turn := Quaternion(v.normalized(),v.length()*weight)
		Pose.turn(sk,sk.find_bone(row[0]),turn)
		shape = Transform3D(Basis(turn),pivot-turn*pivot) * shape
	if is_bow():
		for cord: MeshInstance3D in strings:
			cord.transform = shape * cord.transform
	return shape * held


## Корректируем направление от плеча, сохраняя углы локтя и запястья.
func _aim_edge(sk: Skeleton3D, hand: Transform3D, edge: Vector3, weight: float, travel := Vector3.ZERO) -> Transform3D:
	if weight <= .0:
		return hand
	var pivot := Pose.point(sk, "RightUpperArm")
	var correction := Quaternion(pivot.direction_to(hand * edge), pivot.direction_to(sk.to_local(aim_world) + travel))
	Pose.turn(sk, sk.find_bone("RightUpperArm"), correction, weight)
	var delta := Basis(Quaternion.IDENTITY.slerp(correction, weight))
	return Transform3D(delta * hand.basis, pivot + delta * (hand.origin - pivot))


## В быстром переходе с замаха на хват кратчайшее вращение кисти
## иногда меняет сторону. Ограничиваем скорость до привязки оружия.
## При перемотке, смене клипа и повторном вызове за кадр нет инерции.
func _smooth_hands(sk: Skeleton3D) -> void:
	var key := player.current_animation
	var t := player.current_animation_position
	var elapsed := (t-_last_at) / maxf(.001, absf(player.get_playing_speed()))
	var continuous := key == _last_move and elapsed > .00001 and elapsed < .1
	_last_move = key
	_last_at = t
	for side: String in ["Right","Left"]:
		if side == "Left" and offhand != null:
			continue
		var joint := sk.find_bone(side+"Hand")
		Pose.support(sk,side,"grip")
		var q := sk.get_bone_global_pose(joint).basis.get_rotation_quaternion()
		if continuous and _wrists.has(side):
			var last := _wrists[side]
			var angle := last.angle_to(q)
			var limit := deg_to_rad(1180. if offhand != null else 1440.)*elapsed
			if angle > limit:
				var goal := last.slerp(q,limit/angle)
				Pose.turn(sk, joint, goal*q.inverse())
				Pose.support(sk,side,"grip")
		_wrists[side] = sk.get_bone_global_pose(joint).basis.get_rotation_quaternion()


func _fall(sk: Skeleton3D) -> void:
	if preserve_free_pose or player == null or not Fall.SECONDS.has(player.assigned_animation):
		return
	var rag: Drop.Ragdoll = sk.get_node_or_null("FallRagdoll") as Drop.Ragdoll
	if rag == null or not rag.active or rag.clip != player.assigned_animation:
		return
	if _drop == null:
		_drop = Drop.new()
	_drop.place(main, rag, 1 if is_bow() else -1, strings)
	if is_bow():
		_drop.place(quiver, rag, 0)
	if offhand != null:
		_drop.place(offhand, rag, 1)
	if rag.frame > 6:
		for side: String in ["Right", "Left"]:
			Pose.fingers(sk, side, Pose.axes(sk, side), "open", smoothstep(6.0, 19.0, rag.frame) * 0.68)


## Две точки на древке сняты с handProp.R/L в исходном FBX.
## Все координаты относительно таза, поэтому шаг не дублируется.
func _polearm(sk: Skeleton3D, motion: Animation, phase: float, point: Vector3) -> Transform3D:
	if motion.has_meta(&"strike_samples"):
		var samples: PackedFloat32Array = motion.get_meta(&"strike_samples")
		var pos := clampf(phase, 0., 1.) * (samples.size()-1)
		phase = lerpf(samples[floori(pos)], samples[ceili(pos)], fmod(pos, 1.))
	var hip := Pose.point(sk, "Hips")
	var back := hip + _handle(motion, &"rear", phase)
	var front := hip + _handle(motion, &"front", phase)
	var shaft := back.direction_to(front)
	var span := back.distance_to(front)
	var weight := 0.0
	if motion.has_marker(&"contact"):
		var draw := smoothstep(.015,.12,phase) * (1.-smoothstep(.24,.32,phase))
		var extend := smoothstep(.21,.32,phase) * (1.-smoothstep(.62,.86,phase))
		var shoulder := Pose.point(sk, "RightUpperArm")
		var reach := back - shoulder
		reach.x -= draw * .068
		reach.y = lerpf(reach.y, -.205, draw)
		reach.y += extend * .108
		reach.z = lerpf(reach.z, clampf(reach.z, -.20, .228), maxf(draw, extend))
		back = shoulder + reach
		if aiming:
			var peak := motion.get_marker_time(&"contact") / motion.length
			weight = smoothstep(peak - .135, peak - .011, phase) * (1.0 - smoothstep(peak + .059, peak + .304, phase))
			shaft = shaft.slerp(back.direction_to(point), weight).normalized()
	# При наклоне корпуса уводим заднюю руку и древко за край кирасы.
	# Упор остриём пересчитывается от нового хвата.
	var chest := Pose.point(sk,"UpperChest")
	var line := Geometry3D.get_closest_point_to_segment(chest,back-shaft*.7,back+shaft*.38)
	var excess := clampf(.285 - (chest.x-line.x),0.,.21)
	if motion.has_marker(&"contact"):
		back.x -= excess * smoothstep(.0,.13,phase) * (1.-smoothstep(.42,.66,phase))
		if aiming:
			shaft = shaft.slerp(back.direction_to(point),weight).normalized()
	if player != null and player.assigned_animation.ends_with("react_large_gut"):
		back.z += .14 * sin(PI*player.current_animation_position/player.current_animation_length)
	# Оба хвата меняют положение одновременно с плечами.
	if motion.has_marker(&"contact") and phase < .265 and POLEARMS.has_animation(POLE_IDLE):
		var rest := POLEARMS.get_animation(POLE_IDLE)
		var at: float = player.get_meta(&"spear_start",0.)
		var rear_idle := _handle(rest, &"rear", at)
		var lead_idle := _handle(rest, &"front", at)
		var move := smoothstep(0., .265, phase)
		back = (hip + rear_idle).lerp(back, move)
		shaft = rear_idle.direction_to(lead_idle).slerp(shaft, move).normalized()
		span = lerpf(rear_idle.distance_to(lead_idle), span, move)
	var rear := _pole_hand(sk, "Right", back, shaft)
	var lead := _pole_hand(sk, "Left", rear.origin + shaft * span, shaft)
	var axis := rear.origin.direction_to(lead.origin)
	var center := rear.origin + axis * .16
	var tip := 1.382 * item_scale
	if aiming and motion.has_marker(&"contact"):
		var error := (point-center).dot(axis) - tip
		var slide := clampf(error,-.88,.22) * weight
		# Вблизи цели древко ещё направлено в неё, когда плечи начинают
		# возвращаться. Не выпускаем остриё за спину противника.
		if error < slide:
			var gap := (point-center).slide(axis).length()
			var near := 1. - smoothstep(.19,.46,gap)
			var retract := smoothstep(.42,.60,phase) * (1.-smoothstep(.72,.93,phase))
			var travel := maxf(error-.09*retract,(lead.origin-center).dot(axis)+.14-tip)
			slide = lerpf(slide,minf(slide,travel),near)
		center += axis * slide
	return Transform3D(Basis(Quaternion(shaft, axis)) * rear.basis, center)


func _handle(motion: Animation, key: StringName, phase: float) -> Vector3:
	var path: PackedVector3Array = motion.get_meta(key)
	var frame := clampf(phase, 0.0, 1.0) * (path.size() - 1)
	return path[floori(frame)].lerp(path[ceili(frame)], fmod(frame, 1.0))


func _pole_hand(sk: Skeleton3D, side: String, center: Vector3, shaft: Vector3) -> Transform3D:
	var raw := _palm(sk, side, grip, false)
	var wrist := sk.find_bone(side + "Hand")
	var offset := raw.basis.inverse() * (raw.origin - Pose.point(sk, side + "Hand"))
	var shoulder := Pose.point(sk, side + "UpperArm")
	var pole := Vector3(-1, .10, .05) if side == "Right" else Vector3(.94, -.70, .1)
	var reach := center - shoulder
	var axial := reach.dot(shaft)
	pole = (pole.slide(shaft) + shaft * clampf(axial * 4.5, -1.05, 1.35)).normalized()
	var palm := (reach - pole * .24).slide(shaft).normalized()
	var goal := Basis.IDENTITY
	for i: int in 5:
		goal = Basis(shaft.cross(palm), shaft, palm)
		Handling.arm(sk, side, center - goal * offset, pole, 1.0)
		var lower := Pose.point(sk, side + "LowerArm")
		var arm := lower.direction_to(Pose.point(sk, side + "Hand"))
		palm = palm.lerp(arm.slide(shaft).normalized(), .6).normalized()
	var held := _palm(sk, side, grip, false)
	Pose.turn(sk, wrist, (goal * held.basis.inverse()).get_rotation_quaternion())
	return Transform3D(goal, Pose.point(sk, side + "Hand") + goal * offset)


## Наклоняем щит и лук вместе с рукой, если для вертикального хвата
## пришлось бы заломить запястье. Отсчёт ведём от предплечья.
## В реакции на удар предплечье лучника почти параллельно рукояти.
## Используем одну опору для лука и ладони, чтобы хват не переворачивался.
func _bow_support(arm: Vector3) -> Vector3:
	var correction := .85
	if is_instance_valid(player) and player.assigned_animation.begins_with("fight/"):
		correction = .18
	return (arm + Vector3.BACK * correction).normalized()


func _supported(sk: Skeleton3D, frame: Basis) -> Basis:
	return Basis(Quaternion(frame.y, _supported_by_arm(sk,"Left",frame.y))) * frame


func _supported_by_arm(sk: Skeleton3D, side: String, along: Vector3) -> Vector3:
	var arm: Vector3 = Pose.point(sk, side+"LowerArm").direction_to(Pose.point(sk, side+"Hand"))
	if side == "Left" and weapon == "shortbow":
		arm = _bow_support(arm)
	var angle: float = arm.angle_to(along)
	var limit: float = deg_to_rad(38.0)
	var delta: float = clampf(angle, PI * 0.5 - limit, PI * 0.5 + limit) - angle
	if is_zero_approx(delta):
		return along
	var normal: Vector3 = arm.cross(along)
	if normal.length_squared() < 0.00001:
		normal = arm.cross(Vector3.UP if absf(arm.y) < .9 else Vector3.RIGHT)
	return Basis(normal.normalized(), delta) * along


func _align(sk: Skeleton3D, side: String, hand: Transform3D, line: Vector3) -> Transform3D:
	# При смерти ориентацию кисти уже рассчитал рэгдолл. Древко и лук
	# отпускаются независимо и больше не тянут за собой сустав.
	if player != null and Fall.SECONDS.has(player.assigned_animation):
		return hand
	var wrist: int = sk.find_bone(side + "Hand")
	var pivot: Vector3 = sk.get_bone_global_pose(wrist).origin
	# Прежний выбор ближайшего конца рукояти менял хват на обратный,
	# когда угол между кистью и древком проходил через 90 градусов.
	var forearm: Vector3 = Pose.point(sk, side + "LowerArm").direction_to(pivot)
	var guide: Vector3 = Vector3.BACK
	if weapon == "spear":
		guide = Vector3(0.72, 0.70, 0.0) if side == "Right" else Vector3(-0.74, 0.68, 0.0)
	var support := _bow_support(forearm) if weapon == "shortbow" else forearm + guide * 0.06
	var palm: Vector3 = support.slide(line).normalized()
	if palm.is_zero_approx():
		palm = guide.slide(line).normalized()
	var goal: Basis = Basis(line.cross(palm), line, palm)
	var turn: Quaternion = (goal * hand.basis.inverse()).get_rotation_quaternion()
	Pose.turn(sk, wrist, turn)
	return Transform3D(Basis(turn) * hand.basis, pivot + turn * (hand.origin - pivot))


## Повороты в локальных осях каждой фаланги подобраны по сетке рукояти.
## Порядок в файле — от указательного к мизинцу, затем большой палец.
func _prepare_grips() -> void:
	_targets.clear()
	var sk: Skeleton3D = get_skeleton()
	var model: Node = sk
	while model != null and model.scene_file_path.is_empty():
		model = model.get_parent()
	_poses = profiles.get(model.scene_file_path.get_base_dir().get_file(), {}) if model != null else {}
	var right: Dictionary = _poses.get("Right", {})
	item_scale = float(right.get("scale", 1.0)) if right.get("item") == weapon else 1.0
	for side: String in _poses:
		var rotations: Array = _poses[side]["rotations"]
		var joints: Dictionary[int, Quaternion] = {}
		for digit: String in Pose.DIGITS + ["Thumb"]:
			var names: Array = ["Metacarpal", "Proximal", "Distal"] if digit == "Thumb" else ["Proximal", "Intermediate", "Distal"]
			for suffix: String in names:
				var q: Array = rotations[joints.size()]
				var id: int = sk.find_bone(side + digit + suffix)
				joints[id] = Quaternion(q[0], q[1], q[2], q[3]).normalized()
		_targets[side] = joints


## Не переворачиваем сталь внутри кулака в начале и конце Stabbing.
## Для варианта с обратным хватом берём запястье из прямого укола Mixamo.
func _knife_wrist(sk: Skeleton3D) -> void:
	if not player.current_animation.begins_with("fight/"):
		return
	var take := player.get_animation(player.current_animation)
	if take.resource_name != "rear_reverse":
		return
	var t := player.current_animation_position
	var guard := preload("res://assets/anim/mixamo_weapons.res").get_animation("rear_forward")
	var track := guard.find_track(^"%GeneralSkeleton:RightHand", Animation.TYPE_ROTATION_3D)
	var wrist := sk.find_bone("RightHand")
	var amount := smoothstep(.0,.56,t)*(1.-smoothstep(1.38,2.1,t))
	var forward := guard.rotation_track_interpolate(track,guard.get_marker_time(&"contact")).normalized()
	sk.set_bone_pose_rotation(wrist,sk.get_bone_pose_rotation(wrist).slerp(forward,amount))


func _palm(sk: Skeleton3D, side: String, amount: float, limit_bend: bool = true) -> Transform3D:
	if limit_bend:
		Pose.support(sk, side, "grip")
	var frame: Basis = Pose.axes(sk, side)
	var base: Vector3 = Pose.point(sk, side + "MiddleProximal").lerp(Pose.point(sk, side + "RingProximal"), 0.5)
	var item: String = "shield" if side == "Left" and offhand != null else weapon
	var radius: float = Pose.config["handle_radius_m"][item]
	var center: Vector3 = base + frame.z * (radius + 0.009) + frame.y * 0.004
	if _poses.has(side) and _poses[side]["item"] == item:
		var offset: Array = _poses[side]["center_mm"]
		center = base + frame * Vector3(offset[0], offset[1], offset[2]) * 0.001 * palm_factor
		var joints: Dictionary = _targets[side]
		if amount >= 1.0:
			for id: int in joints:
				sk.set_bone_pose_rotation(id, joints[id])
		else:
			_close_fingers(sk, side, frame, joints, amount)
	else:
		Pose.fingers(sk, side, frame, "closed", amount, radius)
	return Transform3D(Basis(frame.x.cross(frame.y), frame.x, frame.y).orthonormalized(), center)


## Мизинец и безымянный начинают обхват. Большой обходит рукоять снаружи.
func _close_fingers(sk: Skeleton3D, side: String, frame: Basis, joints: Dictionary, amount: float) -> void:
	Pose.fingers(sk, side, frame, "open", 1.0)
	var step: int = 0
	for id: int in joints:
		var finger: int = step / 3
		var delay: float = (3 - finger) * 0.035 + (step % 3) * 0.045
		var t: float = smoothstep(delay, 0.80 + delay, amount) if finger < 4 else 1.0
		sk.set_bone_pose_rotation(id, sk.get_bone_pose_rotation(id).slerp(joints[id], t))
		step += 1
	var axis: Vector3 = frame.x if side == "Right" else -frame.x
	var open: float = 1.0 - smoothstep(0.24, 1.0, amount)
	Pose.turn(sk, sk.find_bone(side + "ThumbMetacarpal"), Quaternion(axis, 0.56 * open))


## У короткого лука кисть при натяжении проходит снаружи широкого капюшона.
## Сохраняем плоскость сгиба локтя и обе длины костей.
func _draw_clear(sk: Skeleton3D, t: float) -> void:
	var amount: float = smoothstep(1.78, 2.39, t) * (1.0 - smoothstep(3.85, 4.54, t))
	if amount <= 0.0:
		return
	var head: int = sk.find_bone("Head")
	var pose: Transform3D = sk.get_bone_global_pose(head)
	var facing: Basis = pose.basis * sk.get_bone_global_rest(head).basis.inverse()
	var offset: Array = Pose.config["shortbow_wrist_m"]
	var target: Vector3 = pose.origin + facing * Vector3(offset[0], offset[1], offset[2])
	var shoulder: Vector3 = Pose.point(sk, "RightUpperArm")
	var arm: Vector3 = Pose.point(sk, "RightLowerArm") - shoulder
	var hand: Vector3 = Pose.point(sk, "RightHand") - shoulder
	var reach: Vector3 = hand.lerp(target - shoulder, amount)
	var a: float = arm.length()
	var b: float = hand.distance_to(arm)
	var length: float = clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.001)
	var axis: Vector3 = reach.normalized()
	var along: float = (a * a - b * b + length * length) / (2.0 * length)
	var pole: Vector3 = arm.slide(hand.normalized()).slide(axis).normalized()
	var elbow: Vector3 = axis * along + pole * sqrt(maxf(0.0, a * a - along * along))
	Pose.turn(sk, sk.find_bone("RightUpperArm"), Quaternion(arm.normalized(), elbow.normalized()))
	var current: Vector3 = Pose.point(sk, "RightHand") - Pose.point(sk, "RightLowerArm")
	Pose.turn(sk, sk.find_bone("RightLowerArm"), Quaternion(current.normalized(), (axis * length - elbow).normalized()))


## Точка выстрела зафиксирована в мире, пока лучник опускает лук.
var _shot_time: float = 0.0
var _shot_target: Vector3
var _shot_origin: Vector3
var _released: bool = false


func aim_shot(target: Vector3, flight: float) -> void:
	_shot_target = target
	_shot_time = flight
	_released = false


func clear_shot() -> void:
	_shot_time = 0.0
	_released = false
	arrow.hide()


## При переноске выводим лук за силуэт головы и колена. К полному натяжению поправка уходит.
func _carry_clear(sk:Skeleton3D,t:float)->void:
	var weight:=1.-smoothstep(1.95,2.51,t)+smoothstep(3.79,4.52,t)
	if weight<=0.:return
	var shoulder:=Pose.point(sk,"LeftUpperArm")
	var hand:=Pose.point(sk,"LeftHand")
	var arm:=hand-shoulder
	var x:=maxf(Pose.point(sk,"Head").x+.39,Pose.point(sk,"Chest").x+.36)
	var reach:=clampf(x-hand.x,0.,.29)
	var turn:=Quaternion(arm.normalized(),(arm+Vector3.RIGHT*reach).normalized())
	Pose.turn(sk,sk.find_bone("LeftUpperArm"),turn,weight)


func _archery(sk: Skeleton3D) -> void:
	var t: float = 0.0
	# Стрела и натяжение принадлежат только выстрелу. При отмене или
	# переходе в стойку предыдущая фаза не переносится в следующий ход.
	var shooting := is_instance_valid(player) and player.current_animation.get_file().trim_prefix("alt_") == ARROW_CLIP
	if shooting:
		t = player.current_animation_position
	if weapon == "shortbow" and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
		_draw_clear(sk, t)
		_carry_clear(sk, t)
	var carry := 0.
	if is_instance_valid(player) and not preserve_free_pose:
		var action := player.assigned_animation
		if action == "draw/bow":
			var at := player.current_animation_position
			carry = smoothstep(.02,.26,at) * (1.-smoothstep(.48,.82,at))
	if carry > 0.:
		var pivot := Pose.point(sk,"LeftUpperArm")
		var wrist := Pose.point(sk,"LeftHand")
		var outer := Vector3(maxf(.34,wrist.x),wrist.y,maxf(.39,wrist.z))
		Pose.turn(sk,sk.find_bone("LeftUpperArm"),Quaternion(pivot.direction_to(wrist),pivot.direction_to(outer)),carry)
	var hand: Transform3D = _palm(sk, "Left", grip)
	Pose.support(sk, "Right", "draw")
	var frame: Basis = Pose.axes(sk, "Right")
	var hook: float = smoothstep(0.55, 1.6, t) * (1.0 - smoothstep(RELEASE, RELEASE + 0.13, t))
	Pose.fingers(sk, "Right", frame, "open", 0.65)
	Pose.fingers(sk, "Right", frame, "closed", hook * 0.72, 0.012)
	var draw: Vector3 = Pose.point(sk, "RightMiddleIntermediate").lerp(Pose.point(sk, "RightIndexIntermediate"), 0.5) + frame.z * 0.008
	var chest: int = sk.find_bone("UpperChest")
	var back: Basis = sk.get_bone_global_pose(chest).basis * sk.get_bone_global_rest(chest).basis.inverse()
	var short_bow: bool = weapon == "shortbow"
	var tilt: float = 0.49 if short_bow else 0.41
	var offset: Vector3 = Vector3(-0.102, 0.018, -0.194) if short_bow else Vector3(-0.09, 0.0, -0.22)
	quiver.transform = Transform3D(back * Basis(Vector3.BACK, tilt), sk.get_bone_global_pose(chest).origin + back * offset)
	var pulling: float = smoothstep(.95, 1.96, t) * (1.0 - smoothstep(3.76, 4.85, t))
	var loose: float = smoothstep(RELEASE, RELEASE + 0.058, t)
	var forward: Vector3 = Vector3.BACK.slerp((hand.origin - draw).normalized(), pulling * (1.0 - smoothstep(3.76, 4.5, t)))
	var tilt_carry: float = 0.93 * (1.0 - smoothstep(1.85, 2.45, t)) + 0.89 * smoothstep(4.0, 4.8, t)
	if short_bow:
		# Более вертикальная переноска, без разворота кисти при реакции на удар.
		tilt_carry *= .4
		forward=forward.rotated(Vector3.UP,-.72*(1.-smoothstep(1.47,2.39,t)+smoothstep(3.83,4.62,t)))
	var up: Vector3 = Vector3.UP.rotated(Vector3.BACK, tilt_carry * (1. - carry))
	var lateral: Vector3 = up.cross(forward).normalized()
	var bow: Basis = Basis(lateral, forward.cross(lateral), forward)
	if not preserve_free_pose and (player == null or not Fall.SECONDS.has(player.assigned_animation)):
		bow = _supported(sk, bow)
	hand = _align(sk, "Left", hand, bow.y)
	var brace: float = -0.121 if short_bow else -0.21
	var half_span: float = 0.574 if short_bow else 0.754
	var rest: Vector3 = hand.origin + bow * Vector3(0.0, 0.052, brace)
	var notch: Vector3 = rest.lerp(draw, pulling * (1.0 - loose))
	var stretch: float = smoothstep(0.21, 0.82, notch.distance_to(hand.origin))
	# При натяжении сближаем концы плеч, сохраняя толщину рукояти.
	var bent: Basis = bow.scaled_local(Vector3(1.0, 1.0 - stretch * 0.14, 1.0))
	main.transform = Transform3D(bent, hand.origin)
	for i: int in 2:
		var tip: Vector3 = main.transform * Vector3(0.0, half_span if i == 0 else -half_span, brace)
		var span: Vector3 = tip - notch
		var b: Basis = Basis(Quaternion(Vector3.UP, span.normalized()))
		b.y *= span.length()
		strings[i].transform = Transform3D(b, notch.lerp(tip, 0.5))
	arrow.visible = shooting and t > 1.05 and t < RELEASE + 0.27
	var origin: Vector3 = draw.lerp(notch, smoothstep(1.35, 1.6, t)) + forward * maxf(0.0, t - RELEASE) * 24.0
	var aim: Vector3 = (main.transform * Vector3(0.022, 0.058, 0.0) - draw).normalized()
	if _shot_time > 0.0 and t >= RELEASE:
		if not _released:
			_shot_origin = sk.to_global(draw)
			_released = true
		var u: float = clampf((t - RELEASE) / _shot_time, 0.0, 1.0)
		arrow.visible = u < 1.0
		# Начало модели у оперения, до цели должен долететь наконечник.
		var tangent: Vector3 = _shot_target - _shot_origin + Vector3.UP * (0.36 - 0.72 * u)
		aim = (sk.global_basis.inverse() * tangent).normalized()
		# Длина arrow.glb от паза до острия в локальных координатах скелета.
		var tip: Vector3 = _shot_origin.lerp(_shot_target, u) + Vector3.UP * (0.36 * u * (1.0 - u))
		origin = sk.to_local(tip) - aim * (0.875 * 1.17 * u)
	arrow.transform = Transform3D(Basis(Quaternion(Vector3.BACK, aim)).scaled_local(Vector3(1.0, 1.0, 1.17)), origin)
	if not shooting:
		main.transform = _fit_grip(sk, main.transform)
