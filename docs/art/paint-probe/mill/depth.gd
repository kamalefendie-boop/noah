extends "res://docs/art/paint-probe/plaza/plaza_capture.gd"
## Глубина исходной проекции при нулевой фазе. Ей отличаем оборот лопасти
## от соседней спицы, даже если на листе они попали в один пиксель.
const Plates = preload("res://docs/art/paint-probe/mill/plates.gd")
var depth: Image = Image.create(1536,1024,false,Image.FORMAT_L8)

func _capture() -> void:
	var camp: Node3D = _setup()
	camp.call("set_phase",0.)
	var mill: Node3D = camp.get("mill")
	var wheel: Node3D = camp.get("wheel")
	var parts: Array[Node3D] = [wheel.get("rotor"),mill.get("gear"),mill.get("pinion"),mill.get("runner")]
	for i: int in parts.size():
		for obj: Node in parts[i].get_children():
			if obj is MeshInstance3D:
				var vertices: PackedVector3Array = obj.mesh.get_faces()
				for j: int in range(0,vertices.size(),3):
					_triangle(Plates.AXES[i],vertices[j],vertices[j+1],vertices[j+2])
	if depth.save_png(out.path_join("mill_depth.png"))!=OK:
		quit(1)
		return
	quit()

func _triangle(origin: Vector2, a: Vector3, b: Vector3, c: Vector3) -> void:
	var basis: Basis = cam.basis.inverse()
	var p: Vector3 = basis*a
	var q: Vector3 = basis*b
	var r: Vector3 = basis*c
	var start: Vector2 = origin+Vector2(p.x,-p.y)*160.-Vector2(.5,.5)
	var u: Vector2 = Vector2(q.x-p.x,p.y-q.y)*160.
	var v: Vector2 = Vector2(r.x-p.x,p.y-r.y)*160.
	var area: float = u.cross(v)
	if absf(area)<.00001:
		return
	var lo: Vector2i = Vector2i((start+u.min(v).min(Vector2.ZERO)).ceil()).max(Vector2i.ZERO)
	var hi: Vector2i = Vector2i((start+u.max(v).max(Vector2.ZERO)).floor()).min(depth.get_size()-Vector2i.ONE)
	for y: int in range(lo.y,hi.y+1):
		for x: int in range(lo.x,hi.x+1):
			var delta: Vector2 = Vector2(x,y)-start
			var s: float = delta.cross(v)/area
			var t: float = u.cross(delta)/area
			if s<0. or t<0. or s+t>1.:
				continue
			var z: float = .5+(p.z+s*(q.z-p.z)+t*(r.z-p.z))/6.
			if z>depth.get_pixel(x,y).r:
				depth.set_pixel(x,y,Color(z,z,z))
