extends "res://scenes/levels/mill/building_cutaway.gd"
## Дерево и отдельный подвес. В локальных осях X идёт вдоль ветки, Z к зрителю.
const Kit = preload("res://scenes/levels/mill/kit.gd")
const HOOK := Vector3(-1.85,3.76,.04)
const AXES := Basis(Vector3.UP,PI*.25)
const LIFT := 1.94
const SHIFT := -.76
const FIGURE := 3.18
const BEGGAR := preload("res://assets/characters/beggar/beggar_rigged.glb")
var figure: Node3D
var tips: Node3D
var pivot := Node3D.new()
var k: Kit


func build() -> void:
	basis = AXES
	extent = Vector2(2.6,.72)
	peak = 6.55
	k = Kit.new(self)
	_branch([Vector3(.06,-.12,0),Vector3(-.06,.36,0),Vector3(-.23,.99,.02),
		Vector3(-.24,1.56,0),Vector3(-.12,2.14,.02),Vector3(.13,2.75,.04),
		Vector3(.08,3.54,.12),Vector3(.34,4.14,.1),Vector3(.23,4.79,-.08),
		Vector3(-.13,5.25,-.34),Vector3(-.25,5.98,-.38),Vector3(-.56,6.52,-.30)],
		[.72,.59,.48,.51,.46,.445,.414,.36,.25,.19,.127,.067])
	for i: int in 6:
		var ray := Vector3(cos(i*1.047+.24),0,sin(i*1.047+.24))
		var turn := ray.cross(Vector3.UP)*sin(i*4.3)
		var end := ray*(1.07+.19*cos(i*7.))
		_branch([Vector3(-.14,.80,.02),ray*.48+Vector3.UP*.38,ray*.76+turn*.12+Vector3.UP*.11,
			end+turn*.18-Vector3.UP*.06,end*1.17-Vector3.UP*.15],[.29,.257,.16,.09,.04])
	_branch([Vector3(.06,3.45,.12),Vector3(-.88,3.84,.12),HOOK,Vector3(-2.39,3.86,.02),
		Vector3(-2.72,4.24,-.08),Vector3(-3.13,4.35,-.18)],[.33,.205,.137,.106,.064,.022])
	_branch([Vector3(-.84,3.81,.12),Vector3(-1.27,4.29,-.03),Vector3(-1.35,4.91,-.26),
		Vector3(-1.79,5.55,-.33),Vector3(-2.21,6.14,-.24)],[.21,.152,.091,.052,.016])
	_branch([Vector3(-1.35,4.91,-.26),Vector3(-1.84,5.02,-.16),Vector3(-2.51,5.06,-.23),
		Vector3(-2.93,5.29,-.21)],[.114,.086,.049,.015])
	_branch([Vector3(.07,2.74,.06),Vector3(.79,3.17,.29),Vector3(1.13,3.34,.49),
		Vector3(1.72,3.32,.68),Vector3(2.19,3.58,.72)],[.235,.156,.095,.054,.019])
	_branch([Vector3(.22,3.90,.1),Vector3(.87,4.37,-.15),Vector3(1.57,4.62,-.51),
		Vector3(1.97,5.1,-.53),Vector3(2.48,5.38,-.46)],[.241,.181,.116,.061,.015])
	_branch([Vector3(.92,4.38,-.19),Vector3(1.07,5.12,-.38),Vector3(.94,5.75,-.53),
		Vector3(1.14,6.15,-.48)],[.131,.081,.049,.017])
	_branch([Vector3(.24,4.69,.06),Vector3(.06,5.14,.44),Vector3(.17,5.44,.68)],[.154,.128,.071])
	_branch([Vector3(-.28,1.53,.1),Vector3(-.74,2.,.34),Vector3(-.81,2.32,.16)],[.24,.148,.085])
	_branch([Vector3(-1.79,5.55,-.33),Vector3(-1.75,5.9,-.3),Vector3(-1.93,6.43,-.34)],[.057,.042,.013])
	_branch([Vector3(1.13,3.34,.49),Vector3(1.39,3.95,.49),Vector3(1.79,4.14,.36)],[.099,.054,.015])
	k.flush()
	tips = Node3D.new()
	tips.name = "Crown"
	add_child(tips)
	k.parent = tips
	var rng := RandomNumberGenerator.new()
	rng.seed = 399
	for row: Array in [
		[Vector3(-2.21,6.14,-.24),Vector3(-.32,.31,.06),3],
		[Vector3(-1.93,6.43,-.34),Vector3(-.09,.48,.08),0],
		[Vector3(-2.93,5.29,-.21),Vector3(-.4,.15,.13),1],
		[Vector3(-2.51,5.06,-.23),Vector3(-.09,.39,-.06),2],
		[Vector3(1.14,6.15,-.48),Vector3(.39,.32,.1),1],
		[Vector3(1.07,5.12,-.38),Vector3(-.42,.51,-.08),0],
		[Vector3(2.48,5.38,-.46),Vector3(.31,.28,.05),3],
		[Vector3(1.97,5.1,-.53),Vector3(-.02,.52,-.13),2],
		[Vector3(1.57,4.62,-.51),Vector3(.61,-.08,.12),0],
		[Vector3(1.79,4.14,.36),Vector3(.08,.47,.12),1],
		[Vector3(2.19,3.58,.72),Vector3(.35,.15,-.06),0],
		[Vector3(-3.13,4.35,-.18),Vector3(-.39,.17,-.08),0]]:
		_sprig(row[0],row[1],row[2],rng)
	k.flush()
	pivot.name = "Suspension"
	add_child(pivot)
	pivot.position = HOOK
	k.parent = pivot
	_figure()
	k.flush()
	k = null


# Единая лента коры вдоль кривой, без торцов между секциями.
func _branch(path: Array[Vector3],radii: Array[float]) -> void:
	var previous := PackedVector3Array()
	var axis := Vector3.BACK
	var steps := 5
	var sides := 18
	var length := 0.
	var centre: Vector3
	for j: int in (path.size()-1)*steps+1:
		var i := mini(floori(float(j)/steps),path.size()-2)
		var t := float(j-i*steps)/steps
		var point := path[i].cubic_interpolate(path[i+1],path[maxi(i-1,0)],path[mini(i+2,path.size()-1)],t)
		var dir := (path[i+1]-path[i]).normalized()
		if j>0:
			dir = (point-centre).normalized()
			length += point.distance_to(centre)
		axis = axis.slide(dir).normalized()
		var ring := PackedVector3Array()
		var rad := lerpf(radii[i],radii[i+1],t)
		for n: int in sides:
			var a := TAU*n/sides
			var r := rad*(1.+.066*sin(a*5.+length*2.)+.045*cos(a*8.-length*2.7))
			var split := 0.
			if j==(path.size()-1)*steps and point.y>1. and rad>.06:
				split = rad*(.83*sin(n*3.5)+.57*cos(n*2.7))
			ring.append(point+axis.rotated(dir,a)*r+dir*split)
		if j>0:
			for n: int in sides:
				var m := (n+1)%sides
				k.panel(ring[n],ring[m],previous[m],previous[n],"bark",.87,Vector2(n*.1,length))
		previous = ring
		centre = point
	for n: int in sides:
		var cap := k.batch("bark")
		for p: Vector3 in [centre,previous[n],previous[(n+1)%sides]]:
			cap.set_normal((path[-1]-path[-2]).normalized())
			cap.set_uv2(Vector2(.56,0.))
			cap.set_uv(Vector2(p.x,p.z))
			cap.add_vertex(p)


func _sprig(at: Vector3, dir: Vector3, density: int, rng: RandomNumberGenerator) -> void:
	var base := at
	for j: int in 4:
		var end := base+dir*.32+Vector3(rng.randf_range(-.075,.075),.02,rng.randf_range(-.064,.061))
		k.round_bar(base,end,.024-.005*j,"bark",.54,.022-.006*j,8)
		var side := Vector3(.26 if j%2==0 else -.26,.14,rng.randf_range(-.14,.15))
		var twig := base+dir*.28+side
		k.round_bar(base,twig,.017,"bark",.6,.006,6)
		for i: int in 3:
			var p := twig.lerp(base,i*.26)
			var q := p+side*.37+Vector3(rng.randf_range(-.12,.12),rng.randf_range(.04,.2),rng.randf_range(-.1,.09))
			k.round_bar(p,q,.009,"bark",.52,.004,5)
			if density>0 and rng.randf()<.17*density+.14:
				for leaf: int in rng.randi_range(3,8+density*3):
					var mid := q+Vector3(rng.randf_range(-.14,.14),rng.randf_range(-.11,.12),rng.randf_range(-.08,.08))
					var v := Vector3(rng.randf_range(-.062,.062),rng.randf_range(-.067,.057),-.024)
					var w := Vector3(.025,.01,.024)
					var hue := rng.randf_range(.24,1.)
					k.panel(mid+v,mid+w*.79+v*.31,mid+w,mid,"olive",hue)
					k.panel(mid,mid+w,mid+w*.72-v*.58,mid-v,"olive",hue*.82)
					k.panel(mid+v,mid,mid-w,mid-w*.6+v*.63,"olive",hue*.73)
					k.panel(mid,mid-v,mid-w*.85-v*.32,mid-w,"olive",hue*.65)
		base = end


func _figure() -> void:
	# Один статичный экземпляр без логики бойца, оружия и проигрывателя анимаций.
	k.round_bar(Vector3.UP*.13,Vector3(0,-1.84,0),.021,"mat",.83)
	for i: int in 4:
		k.round_bar(Vector3(-.07+i*.04,.03,0),Vector3(-.035+i*.04,.03,0),.161,"mat",.82)
	figure = BEGGAR.instantiate() as Node3D
	figure.name = "Beggar"
	pivot.add_child(figure)
	for part: MeshInstance3D in figure.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var rig := figure.find_child("GeneralSkeleton",true,false) as Skeleton3D
	# Повороты в осях модели. Исходная поза и ресурсы общие с живыми жителями.
	_turn(rig,"Chest",Vector3(6,0,-2))
	_turn(rig,"UpperChest",Vector3(11,0,-3))
	_turn(rig,"Neck",Vector3(39,-7,-9))
	_turn(rig,"Head",Vector3(61,-11,-13))
	for side: String in ["Left","Right"]:
		var s := 1. if side=="Left" else -1.
		_turn(rig,side+"Shoulder",Vector3(0,0,-6*s))
		_turn(rig,side+"UpperArm",Vector3(16,0,-84*s))
		_turn(rig,side+"LowerArm",Vector3(27,0,-139*s))
		_turn(rig,side+"Hand",Vector3(21,0,-117*s))
		_turn(rig,side+"UpperLeg",Vector3(-5-2*s,0,-2*s))
		_turn(rig,side+"LowerLeg",Vector3(8+4*s,0,-3*s))
		_turn(rig,side+"Foot",Vector3(40+6*s,9*s,0))
	figure.rotation.y = -.31
	var neck := rig.get_bone_global_pose(rig.find_bone("Neck")).origin
	figure.position = Vector3(0,-1.78,.075)-figure.basis*neck


func _turn(rig: Skeleton3D, bone: String, degrees: Vector3) -> void:
	var index := rig.find_bone(bone)
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(index)).basis
	var target := Basis.from_euler(degrees*(PI/180.))*rig.get_bone_global_rest(index).basis
	rig.set_bone_pose_rotation(index,(parent.inverse()*target).get_rotation_quaternion())
