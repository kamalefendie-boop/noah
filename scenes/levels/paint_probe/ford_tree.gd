extends "res://scenes/levels/mill/building_cutaway.gd"
## Дерево и отдельный подвес. В локальных осях X идёт вдоль ветки, Z к зрителю.
const Kit = preload("res://scenes/levels/mill/kit.gd")
const HOOK := Vector3(-1.85,3.76,.04)
const AXES := Basis(Vector3.UP,PI*.25)
const LIFT := 1.94
const SHIFT := -.76
const FIGURE := 3.18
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
		Vector3(-1.79,5.55,-.33),Vector3(-2.21,6.14,-.24)],[.21,.163,.119,.078,.025])
	_branch([Vector3(-1.38,4.85,-.23),Vector3(-1.84,5.02,-.16),Vector3(-2.51,5.06,-.23),
		Vector3(-2.93,5.29,-.21)],[.114,.09,.061,.022])
	_branch([Vector3(.07,2.74,.06),Vector3(.79,3.17,.29),Vector3(1.13,3.34,.49),
		Vector3(1.72,3.32,.68),Vector3(2.19,3.58,.72)],[.235,.19,.14,.088,.043])
	_branch([Vector3(.22,3.90,.1),Vector3(.87,4.37,-.15),Vector3(1.57,4.62,-.51),
		Vector3(1.97,5.1,-.53),Vector3(2.48,5.38,-.46)],[.241,.198,.124,.08,.019])
	_branch([Vector3(.92,4.38,-.19),Vector3(1.07,5.12,-.38),Vector3(.94,5.75,-.53),
		Vector3(1.14,6.15,-.48)],[.131,.098,.067,.027])
	_branch([Vector3(.24,4.69,.06),Vector3(.06,5.14,.44),Vector3(.17,5.44,.68)],[.154,.128,.071])
	_branch([Vector3(-.28,1.53,.1),Vector3(-.74,2.,.34),Vector3(-.81,2.32,.16)],[.24,.148,.085])
	k.flush()
	tips = Node3D.new()
	tips.name = "Crown"
	add_child(tips)
	k.parent = tips
	var rng := RandomNumberGenerator.new()
	rng.seed = 399
	for row: Array in [
		[Vector3(-2.21,6.14,-.24),Vector3(-.32,.31,.06),3],
		[Vector3(-1.55,5.31,-.32),Vector3(.43,.58,-.12),0],
		[Vector3(-2.91,5.28,-.21),Vector3(-.4,.15,.13),1],
		[Vector3(-2.45,5.07,-.2),Vector3(-.09,.39,-.06),2],
		[Vector3(-.27,5.94,-.38),Vector3(.39,.54,.12),0],
		[Vector3(1.14,6.15,-.48),Vector3(.39,.32,.1),1],
		[Vector3(1.09,5.07,-.38),Vector3(-.42,.51,-.08),0],
		[Vector3(2.45,5.36,-.46),Vector3(.31,.28,.05),3],
		[Vector3(1.82,4.98,-.5),Vector3(-.02,.52,-.13),2],
		[Vector3(1.59,4.62,-.5),Vector3(.61,-.08,.12),0],
		[Vector3(1.29,3.34,.57),Vector3(.08,.47,.12),1],
		[Vector3(2.15,3.58,.72),Vector3(.34,.18,-.1),0],
		[Vector3(-3.1,4.35,-.18),Vector3(-.36,.27,.15),0]]:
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
			ring.append(point+axis.rotated(dir,a)*r)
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
		k.round_bar(base,end,.033-.007*j,"bark",.5,.025-.006*j,6)
		var side := Vector3(.26 if j%2==0 else -.26,.14,rng.randf_range(-.14,.15))
		var twig := base+dir*.28+side
		k.round_bar(base,twig,.019,"bark",.6,.006,5)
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
	# Фигура в старой одежде служит только силуэтом окружения. Ноги в полуметре над землёй.
	k.round_bar(Vector3.UP*.13,Vector3(0,-1.84,0),.021,"mat",.83)
	for i: int in 4:
		k.round_bar(Vector3(-.07+i*.04,.03,0),Vector3(-.035+i*.04,.03,0),.161,"mat",.82)
	k.round_bar(Vector3(0,-1.77,.01),Vector3(0,-2.36,.04),.2,"flax",.4,.153)
	k.round_bar(Vector3(0,-2.27,.04),Vector3(0,-2.47,.05),.159,"flax",.4,.21)
	k.round_bar(Vector3(0,-1.86,.02),Vector3(.03,-1.71,.19),.084,"oak",.59)
	k.round_bar(Vector3(.03,-1.7,.16),Vector3(.044,-1.79,.325),.131,"bark",.49,.094)
	for s: float in [-1.,1.]:
		var shoulder := Vector3(s*.183,-1.856,0)
		var elbow := Vector3(s*.227,-2.125,-.077)
		k.round_bar(shoulder,elbow,.089,"flax",.4,.066)
		k.round_bar(elbow,Vector3(s*.031,-2.3,-.148),.069,"flax",.32,.048)
		var knee := Vector3(s*.116,-2.787,.048+s*.021)
		var ankle := Vector3(s*.097,-3.124,-.031+s*.024)
		k.round_bar(Vector3(s*.091,-2.38,.05),knee,.111,"bark",.45,.081)
		k.round_bar(knee,ankle,.079,"bark",.51,.049)
		k.round_bar(ankle,ankle+Vector3(s*.035,-.107,.145),.052,"oak",.55,.041)
