extends RefCounted
## Ограничитель показа удара. Координаты в системе скелета нападающего.
const Pose = preload("res://scenes/cast_pose.gd")
const Handling = preload("res://duel/handling.gd")
var target: Skeleton3D
var radius := .14
var scale := 1.
var ribs: PackedVector3Array
var nearest_z: float
const JOINTS := ["Hips","UpperChest","Head","LeftUpperLeg","LeftLowerLeg",
	"RightUpperLeg","RightLowerLeg","LeftFoot","RightFoot","LeftUpperArm",
	"LeftLowerArm","LeftHand","RightUpperArm","RightLowerArm","RightHand"]
var indices := PackedInt32Array()

func bind(opponent: Skeleton3D) -> void:
	target = opponent
	ribs.clear()
	indices.clear()
	if not is_instance_valid(target):
		return
	for bone: String in JOINTS:
		var index := target.find_bone(bone)
		if index < 0:
			target = null
			indices.clear()
			return
		indices.append(index)
	var width := Pose.point(target,"LeftUpperArm").distance_to(Pose.point(target,"RightUpperArm"))
	radius = clampf(width*.35,.114,.19)
	scale = clampf(target.get_bone_global_rest(target.find_bone("Head")).origin.y/1.53,.76,1.3)

func sample(sk: Skeleton3D) -> void:
	ribs.clear()
	if not is_instance_valid(target) or not target.is_visible_in_tree():
		return
	var xf := sk.global_transform.affine_inverse() * target.global_transform
	nearest_z = INF
	ribs.resize(indices.size())
	for i: int in indices.size():
		var p := xf * target.get_bone_global_pose(indices[i]).origin
		ribs[i] = p
		nearest_z = minf(nearest_z, p.z)

## Ищем выход к ближней поверхности, даже если оружие уже прошло середину.
static func retreat(a: Vector3,b: Vector3,p: Vector3,q: Vector3,r: float,direction: Vector3) -> float:
	var pair := Geometry3D.get_closest_points_between_segments(a,b,p,q)
	var delta := pair[0]-pair[1]
	if delta.length_squared() >= r*r:
		return 0.
	var move := 0.
	for i: int in 4:
		var s := delta.dot(direction)
		move += maxf(.001,sqrt(maxf(0.,r*r-delta.length_squared()+s*s))-s)
		var offset := direction*move
		pair = Geometry3D.get_closest_points_between_segments(a+offset,b+offset,p,q)
		delta = pair[0]-pair[1]
		if delta.length_squared() >= r*r-.00004:break
	return move

func depth(a: Vector3,b: Vector3,thickness: float,bite: float) -> float:
	# Перед самым ближним суставом даже самая крупная капсула имеет радиус до 19 см.
	if ribs.is_empty() or maxf(a.z,b.z)+thickness+.19 < nearest_z:
		return 0.
	var margin := thickness-bite
	var distance := retreat(a,b,ribs[0],ribs[1],radius+margin,Vector3.FORWARD)
	distance=maxf(distance,retreat(a,b,ribs[1],ribs[2],.085*scale+margin,Vector3.FORWARD))
	distance=maxf(distance,retreat(a,b,ribs[2],ribs[2]+Vector3.UP*.09*scale,.109*scale+margin,Vector3.FORWARD))
	for i:int in [3,5]:
		distance=maxf(distance,retreat(a,b,ribs[i],ribs[i+1],.078*scale+margin,Vector3.FORWARD))
		distance=maxf(distance,retreat(a,b,ribs[i+1],ribs[7 if i==3 else 8],.057*scale+margin,Vector3.FORWARD))
	for i:int in [9,12]:
		distance=maxf(distance,retreat(a,b,ribs[i],ribs[i+1],.058*scale+margin,Vector3.FORWARD))
		distance=maxf(distance,retreat(a,b,ribs[i+1],ribs[i+2],.045*scale+margin,Vector3.FORWARD))
	return distance

## Перенос всей кисти через сгиб локтя. Рукоять следует за кулаком.
static func shift(sk: Skeleton3D,side: String,held: Transform3D,offset: Vector3) -> Transform3D:
	if offset.length_squared()<.000001:return held
	var index := sk.find_bone(side+"Hand")
	var wrist := sk.get_bone_global_pose(index)
	var pole := Pose.point(sk,side+"LowerArm")-Pose.point(sk,side+"UpperArm")
	Handling.arm(sk,side,wrist.origin+offset,pole,1.)
	var after := sk.get_bone_global_pose(index)
	Pose.turn(sk,index,(wrist.basis*after.basis.inverse()).orthonormalized().get_rotation_quaternion())
	return Transform3D(held.basis,held.origin+after.origin-wrist.origin)

const LENGTH := {"heavy_axe":.702,"axe":.509,"sword":.859,"hunter":.274,"thrower":.238,"falchion":.662}

func _axe_depth(g:Transform3D, heavy:bool) -> float:
	var length:=.702 if heavy else .509
	var z:=.198 if heavy else .254
	var c:=g*Vector3(0.,length-.09,-.069 if heavy else -.101)
	var d:=g*Vector3(0.,length-.09,z)
	var edge:=d-g.basis.z*.012
	var pull:=depth(c,d,.041,.016)
	pull=maxf(pull,depth(edge-g.basis.y*.074,edge+g.basis.y*.09,.019,.016))
	return maxf(pull,depth(g*(Vector3.UP*.09),g*(Vector3.UP*length),.015,.017))

func melee(sk: Skeleton3D,g: Transform3D,item: String,factor: float) -> Transform3D:
	var length:float=LENGTH.get(item,.238)
	var a:=g*(Vector3.UP*.09*factor)
	var b:=g*(Vector3.UP*length*factor)
	var knife:=item=="thrower" or item=="hunter"
	var pull:=_axe_depth(g,item=="heavy_axe") if item.ends_with("axe") else depth(a,b,.015,.018 if knife else .017)
	var held:=shift(sk,"Right",g,Vector3.FORWARD*minf(pull,.60))
	if item=="heavy_axe":
		# У нижней точки дуги локоть почти распрямлён. Оставшийся ход
		# берём поворотом кисти с топором, не вытягивая предплечье.
		var rest:=pull-(g.origin.z-held.origin.z)
		if rest>.003:
			var joint:=sk.find_bone("RightHand")
			var pivot:=sk.get_bone_global_pose(joint).origin
			var edge:=held*Vector3(0.,.61,.18)
			var q:=Quaternion(pivot.direction_to(edge),pivot.direction_to(edge-Vector3.BACK*minf(rest+.01,.23)))
			Pose.turn(sk,joint,q)
			held=Transform3D(Basis(q)*held.basis,pivot+q*(held.origin-pivot))
		if pull>.002:
			for pass_id:int in 2:
				var extra:=_axe_depth(held,true)
				if extra<.007:break
				held=shift(sk,"Right",held,Vector3.FORWARD*minf(extra+.005,.20))
		return held
	if pull>.003 or item=="axe":
		var extra:=_axe_depth(held,false) if item=="axe" else depth(held*(Vector3.UP*.09*factor),held*(Vector3.UP*length*factor),.015,.018)
		if extra>.004:
			held=shift(sk,"Right",held,Vector3.FORWARD*minf(extra+.005,.20))
	var start:=held*(Vector3.DOWN*(.102 if knife else .16)*factor)
	var end:=held*(Vector3.UP*length*factor)
	var size:=clampf(Pose.point(sk,"LeftUpperArm").distance_to(Pose.point(sk,"RightUpperArm"))*.35,.114,.19)
	var hips:=Pose.point(sk,"Hips")
	var chest:=Pose.point(sk,"UpperChest")
	var away:=outward(start,end,hips,chest,size+.021)
	var neck:=outward(start,end,chest,Pose.point(sk,"Head"),.108)
	if neck.length_squared()>away.length_squared():away=neck
	if knife and away.z>0.:
		away=Vector3.LEFT*(away.length()*1.7+.012)
	var fore:=outward(start,end,Pose.point(sk,"LeftLowerArm"),Pose.point(sk,"LeftHand"),.068)
	if fore.length_squared()>away.length_squared():away=fore
	held=shift(sk,"Right",held,away)
	# В тесной схватке навершие тоже может задеть чужое предплечье.
	var hilt:=held*(Vector3.DOWN*(.102 if knife else .16)*factor)
	var more:=depth(hilt,held.origin,.018,.02)
	if more>.004:
		held=shift(sk,"Right",held,Vector3.FORWARD*minf(more+.002,.105))
	if more>.004 or away.length_squared()>.0001:
		var repeat:=depth(held*(Vector3.UP*.09*factor),held*(Vector3.UP*length*factor),.015,.018)
		if repeat>.004:
			held=shift(sk,"Right",held,Vector3.FORWARD*minf(repeat+.004,.115))
	return held

static func outward(a:Vector3,b:Vector3,p:Vector3,q:Vector3,r:float)->Vector3:
	var pair:=Geometry3D.get_closest_points_between_segments(a,b,p,q)
	var delta:=pair[0]-pair[1]
	return delta.normalized()*maxf(0.,r-delta.length())
