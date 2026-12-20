extends RefCounted
## Отдельный полог на стойках. Вход, габариты, постель и срез заданы прежней палаткой.
const Shell = preload("res://scenes/levels/tent/shell.gd")
const Kit = preload("res://scenes/levels/mill/kit.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const COLOR := {"oak":"583824","flax":"a68460","mat":"926940","olive":"615336",
	"slate":"414058","iron":"382f2a","pine":"b48446","madder":"843d25"}
var original: Array[Node3D] = []
var shell := Node3D.new()
var k := Kit.new(null)


func build(tent: Shell) -> void:
	for child: Node in tent.get_children():
		if child is MeshInstance3D or child==tent.interior:
			original.append(child)
	shell.name = "Sivy"
	tent.add_child(shell)
	var x := tent.half_length
	var z := tent.half_width
	for side: float in [-1.,1.]:
		for i: int in 2:
			var start := X*x*(i-1)+Z*z*side
			_span(start,start+X*x)
		for p: float in [-x,0.,x]:
			_post(X*p+Z*z*side,2.12)
		for s: float in [-1.,1.]:
			var foot := X*x*side+Z*z*s
			var edge := X*x*side+Z*s*(.61 if side==tent.door else 0.)
			_span(foot,edge)
			k.panel(X*x*side+U*tent.peak,foot+U*1.98,foot+U*1.78,X*x*side+U*1.78,"flax")
			if side==tent.door:
				_post(edge,2.02)
		if side!=tent.door:
			_post(X*x*side,tent.peak+.14)
		_flush("Fold" if side>0. else "Wall")
	for side: float in [-1.,1.]:
		for i: int in 24:
			var a := x*(i/12.-1.)
			var b := a+x/12.
			k.panel(X*a+U*tent.peak,X*b+U*tent.peak,_edge(b,z*side,x),_edge(a,z*side,x),"flax")
	k.round_bar(-X*(x+.13)+U*tent.peak,X*(x+.13)+U*tent.peak,.062)
	_flush("Roof")
	# За дальним торцом дорожка огибает угол по направлению к площади.
	k.box(Vector3(tent.door*(x+.54),.022,.78),Vector3(1.2,.027,2.69),"mat")
	_flush("Mat")
	_room(tent.door)
	_flush("Room")
	show_paint(true)


func show_paint(value: bool) -> void:
	for part: Node3D in original:
		part.visible = !value
	shell.visible = value


func _edge(x: float,z: float,span: float) -> Vector3:
	return Vector3(x,1.98-.14*absf(sin(PI*x/span)),z)


func _span(a: Vector3,b: Vector3) -> void:
	for i: int in 12:
		var p := a.lerp(b,i/12.)
		var q := a.lerp(b,(i+1)/12.)
		k.panel(p,q,q+U*(1.98-.14*sin(PI*(i+1)/12.)),p+U*(1.98-.14*sin(PI*i/12.)),"flax")


func _post(p: Vector3,h: float) -> void:
	k.round_bar(p,p+U*h,.093,"oak",1.,.078)
	for y: float in [.21,1.82,1.89]:
		k.round_bar(p+U*y,p+U*(y+.047),.111,"mat")


func _room(door: float) -> void:
	var bed := Vector3(-.91*door,.48,-1.23)
	k.box(bed,Vector3(2.07,.27,1.25),"mat")
	k.box(bed+U*.17,Vector3(1.96,.21,1.18),"oak")
	k.box(bed+U*.32,Vector3(1.2,.09,.96),"slate")
	k.beam(bed+Vector3(1.14,-.47,.85),bed+Vector3(1.1,.78,.06),.078)
	k.box(bed+Vector3(1.1,.76,.06),Vector3(.32,.23,.09),"iron")
	for side: float in [-1.,1.]:
		for end: float in [-1.,1.]:
			_post_short(bed+Vector3(side,-.48,end*.57),.88)
		k.round_bar(Vector3(.5+side*.126,0,-.18),Vector3(.5+side*.126,.39,-.18),.109)
	var p := Vector3(-1.6,.65,1.16)
	k.box(p,Vector3(1.14,.11,1.36),"oak")
	for side: float in [-1.,1.]:
		for end: float in [-1.,1.]:
			_post_short(p+Vector3(side*.47,-.65,end*.51),.64)
		var jug := p+Vector3(-.11,.07,.37*side)
		k.round_bar(jug,jug+U*.25,.135,"madder",1.,.08)
	k.round_bar(p+Vector3(.71,-.37,0),p+Vector3(.81,-.37,0),.28)
	for i: int in 3:
		var leg := p+Vector3(.81,-.37+.19*sin(i*TAU/3.),.19*cos(i*TAU/3.))
		k.round_bar(leg,leg+X*.42-U*.08,.031)
	p = Vector3(-.94,0,-1.57)
	_post_short(p,1.78)
	k.box(p+U*1.39,Vector3(.81,.106,.12))
	k.box(p+U*.95,Vector3(.68,1.01,.35),"olive")
	k.box(p+Vector3(.19,1.,.16),Vector3(.32,.92,.16),"iron")
	k.box(Vector3(-1.97,1.26,-1.85),Vector3(.13,1.11,.06))


func _post_short(p: Vector3,h: float) -> void:
	k.round_bar(p,p+U*h,.054)


func _flush(group: String) -> void:
	for key: String in k.batches:
		var part := MeshInstance3D.new()
		part.name = group+"_"+key
		part.mesh = k.batches[key].commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(COLOR[key])
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		part.material_override = mat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.add_child(part)
		if group in ["Wall","Fold","Roof"]:
			var shadow := MeshInstance3D.new()
			shadow.mesh = part.mesh
			shadow.material_override = mat
			shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			part.add_child(shadow)
	k.batches.clear()
