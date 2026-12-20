extends "res://scenes/levels/mill/building_cutaway.gd"
## Дерево и отдельный подвес. В локальных осях X идёт вдоль ветки, Z к зрителю.
const Kit = preload("res://scenes/levels/mill/kit.gd")
const HOOK := Vector3(-1.85,3.76,.04)
const AXES := Basis(Vector3.UP,PI*.25)
const LIFT := 1.94
const SHIFT := -.76
const FIGURE := 3.18
var pivot := Node3D.new()
var k: Kit


func build() -> void:
	basis = AXES
	extent = Vector2(2.6,.72)
	peak = 6.55
	k = Kit.new(self)
	_branch([Vector3(0,0,0),Vector3(-.25,.78,.04),Vector3(-.32,1.66,0),
		Vector3(.12,2.54,.1),Vector3(.06,3.61,.12),Vector3(.42,4.14,.08),
		Vector3(.27,5.08,-.28),Vector3(-.1,5.52,-.4),Vector3(.05,6.17,-.37)],
		[.56,.405,.355,.34,.28,.218,.14,.088,.04])
	for i: int in 8:
		var ray := Vector3(cos(i*.785),0,sin(i*.785))
		var knot := ray*(.55+.18*cos(i*7.)) + Vector3.UP*.1
		var end := ray*(.95+.28*sin(i*3.))+ray.cross(Vector3.UP)*.29
		_branch([Vector3(-.15,.59,.04),knot,end,1.24*end+ray.cross(Vector3.UP)*.19],[.24,.15,.067,.014])
	_branch([Vector3(.06,3.45,.12),Vector3(-.88,3.84,.12),HOOK,Vector3(-2.39,3.86,.02),
		Vector3(-2.72,4.24,-.08),Vector3(-3.13,4.35,-.18)],[.24,.172,.137,.106,.064,.017])
	_branch([Vector3(-.88,3.84,.12),Vector3(-1.38,4.57,-.03),Vector3(-1.3,5.12,-.36),
		Vector3(-1.63,5.85,-.38),Vector3(-2.24,6.16,-.19)],[.135,.098,.072,.044,.014])
	_branch([Vector3(-1.36,4.69,-.1),Vector3(-2.1,4.92,-.16),Vector3(-2.44,5.4,-.17)],[.074,.042,.009])
	_branch([Vector3(.13,2.73,.1),Vector3(.86,3.08,.41),Vector3(1.15,3.6,.7),
		Vector3(1.78,3.83,.76),Vector3(2.13,4.36,.74)],[.192,.134,.09,.062,.015])
	_branch([Vector3(.42,4.14,.08),Vector3(1.15,4.46,-.25),Vector3(1.92,4.54,-.48),
		Vector3(2.28,5.15,-.49),Vector3(2.69,5.23,-.52)],[.171,.116,.072,.035,.01])
	_branch([Vector3(1.17,4.46,-.25),Vector3(1.03,5.26,-.46),Vector3(1.55,5.96,-.41),
		Vector3(1.48,6.38,-.58)],[.101,.075,.047,.016])
	_branch([Vector3(.27,5.08,-.28),Vector3(.11,5.45,.55),Vector3(.64,5.97,.91)],[.117,.067,.014])
	_branch([Vector3(-.21,1.46,0),Vector3(-.65,1.87,.22),Vector3(-.75,2.22,.21)],[.13,.089,.056])
	var rng := RandomNumberGenerator.new()
	rng.seed = 399
	for tip: Vector3 in [Vector3(-2.2,6.13,-.19),Vector3(-1.5,5.62,-.38),
			Vector3(.05,6.17,-.37),Vector3(1.48,6.19,-.53),Vector3(2.41,5.21,-.51),
			Vector3(2.13,4.36,.74),Vector3(-2.38,5.35,-.17),Vector3(.64,5.97,.91)]:
		for i: int in 4:
			var end := tip+Vector3(rng.randf_range(-.53,.5),rng.randf_range(-.06,.42),rng.randf_range(-.26,.28))
			k.round_bar(tip,end,.026,"bark",.66,.009,6)
			if i==0 or rng.randf()<.44:
				_leaves(end,rng)
	k.flush()
	pivot.name = "Suspension"
	add_child(pivot)
	pivot.position = HOOK
	k.parent = pivot
	_figure()
	k.flush()
	k = null


func _branch(path: Array[Vector3],radii: Array[float]) -> void:
	for i: int in range(1,path.size()):
		var dir := (path[i]-path[i-1]).normalized()
		k.round_bar(path[i-1]-dir*radii[i-1]*.27,path[i]+dir*radii[i]*.32,radii[i-1],"bark",.9,radii[i],14)


func _leaves(at: Vector3,rng: RandomNumberGenerator) -> void:
	for i: int in 19:
		var p := at+Vector3(rng.randf_range(-.18,.18),rng.randf_range(-.12,.15),rng.randf_range(-.14,.14))
		var axis := Vector3(rng.randf_range(-.07,.07),.13,rng.randf_range(-.09,.09))
		k.round_bar(p-axis*.5,p+axis*.5,.108,"olive",rng.randf_range(.52,.96),.066,6)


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
