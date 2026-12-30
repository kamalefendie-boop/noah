extends SkeletonModifier3D
## Пинок жаровни при поджоге разлива.
const Pose = preload("res://scenes/cast_pose.gd")
const IK = preload("res://scenes/levels/camp_motion.gd")
var body: Node3D
var travel: Vector3
var age := 0.


func attach(sk: Skeleton3D, actor: Node3D, dir: Vector3) -> void:
	name = "OilKick"
	body = actor
	travel = dir.normalized()
	sk.add_child(self)


func stop() -> void:
	active = false
	queue_free()


func _process_modification_with_delta(delta: float) -> void:
	if not is_instance_valid(body):
		stop()
		return
	age += delta
	_strike(get_skeleton())


func _strike(sk: Skeleton3D) -> void:
	if age > .56:
		stop()
		return
	var w := smoothstep(0.,.15,age)*(1.-smoothstep(.21,.55,age))
	var f := (sk.global_basis.inverse()*travel).normalized()
	var axis := Vector3.UP.cross(f)
	var foot := Pose.point(sk,"RightFoot")
	var rear := Pose.point(sk,"LeftFoot")
	var hips := sk.find_bone("Hips")
	var p := sk.get_bone_global_pose(hips)
	p.origin += (.12*f-.10*Vector3.UP+.065*axis)*w
	sk.set_bone_global_pose(hips,p)
	Pose.turn(sk,sk.find_bone("Spine"),Quaternion(axis,-.34),w)
	IK._limb(sk,"Left","Leg",rear,f+.18*axis)
	var aim := sk.to_local(body.global_position+travel*.70+Vector3.UP*.45)
	IK._limb(sk,"Right","Leg",foot.lerp(aim,w),Vector3.UP+.25*f)
	Pose.turn(sk,sk.find_bone("LeftUpperArm"),Quaternion(f,.61),w)
