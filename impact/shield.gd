extends RefCounted
## Профиль лицевой стороны shield.glb в метрах (высота, полуширина).
## Только для показа уже подтверждённого блока.
const PROFILE=[
	Vector2(-.49,.011),Vector2(-.437,.079),Vector2(-.365,.15),
	Vector2(-.262,.224),Vector2(-.145,.282),Vector2(-.034,.317),
	Vector2(.104,.335),Vector2(.21,.337),Vector2(.321,.332),
	Vector2(.345,.318),Vector2(.355,.249),Vector2(.363,.135)]
const RIM=.024

static func shield_of(receiver: Node3D) -> Node3D:
	if not is_instance_valid(receiver): return null
	var gear:=receiver.find_child("Equipment",true,false)
	if gear==null: return null
	var shield: Node3D=gear.get("offhand")
	return shield if is_instance_valid(shield) and shield.is_visible_in_tree() else null

static func face(q: Vector3) -> Dictionary:
	if q.y<-.49 or q.y>.363 or absf(q.x)>.339 or absf(q.z-.12)>.056: return {}
	for i: int in range(1,PROFILE.size()):
		var hi: Vector2=PROFILE[i]
		if q.y>hi.x: continue
		var lo: Vector2=PROFILE[i-1]
		var margin:=lerpf(lo.y,hi.y,inverse_lerp(lo.x,hi.x,q.y))-absf(q.x)
		if margin<0.: return {}
		margin*= (hi.x-lo.x)/lo.distance_to(hi)
		var z:=.148-.051*pow(q.x/.339,2.)
		if absf(q.z-z)>.018: return {}
		return {"point":Vector3(q.x,q.y,z),"surface":"rim" if minf(.363-q.y,margin)<RIM else "wood"}
	return {}

static func segment(a: Vector3,b: Vector3) -> Dictionary:
	if minf(a.z,b.z)>.17 or maxf(a.z,b.z)<.075: return {}
	var n:=clampi(ceili(a.distance_to(b)/.013),1,160)
	for i: int in range(n+1):
		var hit:=face(a.lerp(b,float(i)/n))
		if not hit.is_empty(): return hit
	return {}

static func sweep(receiver: Node3D,prev: PackedVector3Array,edge: PackedVector3Array) -> Dictionary:
	var shield:=shield_of(receiver)
	if shield==null: return {}
	var inv:=shield.global_transform.affine_inverse()
	var a:=inv*edge[0]
	var b:=inv*edge[1]
	var c:=inv*prev[0] if prev.size()==2 else a
	var d:=inv*prev[1] if prev.size()==2 else b
	var n:=clampi(ceili(maxf(a.distance_to(c),b.distance_to(d))/.014),1,80)
	for i: int in range(n+1):
		var u:=float(i)/n
		var hit:=segment(c.lerp(a,u),d.lerp(b,u))
		if not hit.is_empty():
			hit.point=shield.global_transform*hit.point
			return hit
	return {}

static func line(receiver: Node3D,src: Vector3,aim: Vector3) -> Dictionary:
	var shield:=shield_of(receiver)
	if shield==null: return {}
	var inv:=shield.global_transform.affine_inverse()
	var a:=inv*aim
	var b:=inv*src
	if b.z<=a.z: return {}
	var hit:=segment(a.move_toward(b,1.35),a)
	if not hit.is_empty(): hit.point=shield.global_transform*hit.point
	return hit
