extends "res://wash/remains.gd"
## След схватки — часть изображения павшего. Вместе с ним скрывается за
## пределами восприятия и исчезает при откате. Весь сор в одной геометрии.
const Kit = preload("res://scenes/levels/prop_kit.gd")


static func pattern(record: Dictionary) -> int:
	return ("%s:%s:%d:%d" % [record.battle,record.uid,record.x,record.y]).hash()


static func site(point: Vector3, objects: Dictionary) -> String:
	for id: String in ["kitchen","big_fire","small_fire"]:
		var item := objects.get(id) as Node3D
		if item != null:
			var offset := (point-item.global_position).slide(Vector3.UP)
			if offset.length_squared() < 13.:
				return id
	return ""


func place(parent: Node3D, record: Dictionary, hearth: Node3D, resting := Vector3.ZERO) -> void:
	name = "Aftermath"
	parent.add_child(self)
	global_position = parent.global_position.slide(Vector3.UP)
	var salt := pattern(record)
	var spin := float(salt % 313)*.025
	var shaft: bool = record.get("impact","") == "arrow" or record.get("ai","") == "ranged"
	var axis := Vector3.RIGHT.rotated(Vector3.UP,spin)
	if hearth != null:
		var radial := (global_position-hearth.global_position).slide(Vector3.UP).normalized()
		if not radial.is_zero_approx():
			axis = radial.rotated(Vector3.UP,1.18 if salt%2 == 0 else -1.18)
		# Таз и табурет летят вбок от упавшего, оставляя грудь и руки свободными.
		var across := resting.slide(Vector3.UP).normalized()
		if not across.is_zero_approx():
			var side := Vector3.UP.cross(across)
			axis = side if radial.dot(side)>0. else -side
		_tip("stool",axis*1.12,spin)
		_tip("bucket" if salt%3 == 0 else "cook_pot",axis*.84+axis.cross(Vector3.UP)*.72,spin+1.85)
	batch.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
	# Рваные борозды в земле по направлению падения. Не дублируем свежую лужу крови.
	var fall := resting.slide(Vector3.UP).normalized()
	if fall.is_zero_approx():
		fall = axis
	var normal := fall.cross(Vector3.UP)
	for i: int in 9:
		var k := float(i)-4.
		var mid := normal*(k*.126)+fall*(.16+.25*sin(spin+k))+Vector3.UP*.014
		var cut := fall*(.47+.15*cos(spin+k*2.))
		var lip := normal*(.035+.024*sin(k*2.7))
		_face(mid-cut,mid+lip,mid+cut*1.34,Color("28150f"))
		_face(mid-cut,mid+cut*1.34,mid-lip,Color("442c1e"))
		_face(mid-cut,mid+lip,mid+lip*1.43+cut*.45,Color("875836"))
	for i: int in 12:
		var a := float(i)*2.4+spin
		var length := .35+.74*absf(cos(a*1.6))
		var p := axis.rotated(Vector3.UP,a)*length
		var dir := axis.rotated(Vector3.UP,.76*sin(a*2.7))
		var side := Vector3.UP.cross(dir)
		var timber := i < 2 and shaft
		var x := dir*(.19 if timber else .044+.083*absf(sin(a)))
		var z := side*(.012 if timber else .014+.022*absf(cos(a)))
		var foot := p+Vector3.UP*.017
		_face(foot-x*2.,foot+z*1.9,foot+x*1.35,Color("281914"))
		_face(foot-x*2.,foot+x*1.35,foot-z*1.9,Color("32201a"))
		if i < 7:
			_chip(p+Vector3.UP*.031,x,z,timber,i==0)
	batch.surface_end()


func _tip(id: String, at: Vector3, angle: float) -> void:
	var prop := Kit.make(id)
	prop.rotation = Vector3(0.,angle,PI*.5)
	var bounds: AABB = prop.transform * prop.mesh.get_aabb()
	prop.position = at - bounds.get_center().slide(Vector3.UP) - Vector3.UP*bounds.position.y
	add_child(prop)
