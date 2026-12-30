extends RefCounted
## Контакт подошв с жидкостью. Опора считывается и в неподвижной позе.
const Stride := preload("res://wash/stride.gd")
const Mark := preload("res://wash/mark.gd")
const Line := preload("res://wash/waterline.gdshader")
enum { RAIN, OIL, STEW, BLOOD }
var marks: Array[Node3D] = []
var sheets: Array[MeshInstance3D] = []
var used := 0
var active := false
## Бочка подменяет опорные квадраты цельным слоем. Впадины от подошв
## рисуются прямо в том же материале, что и жидкость, вместе с её кромкой.
const LIMIT := 12
var surfaces:Dictionary={}
var pressed:=PackedVector4Array()
var time:=0.
var left:=Vector4.ZERO
var right:=Vector4.ZERO


func _publish() -> void:
	if surfaces.is_empty(): return
	var count:=pressed.size()
	pressed.resize(LIMIT)
	var l:=left
	var r:=right
	l.z=(time-left.z)/.66
	r.z=(time-right.z)/.66
	if l.z>=1.: l=Vector4.ZERO
	if r.z>=1.: r=Vector4.ZERO
	for surface:ShaderMaterial in surfaces:
		surface.set_shader_parameter("soles",pressed)
		surface.set_shader_parameter("feet_count",count)
		surface.set_shader_parameter("wake_left",l)
		surface.set_shader_parameter("wake_right",r)

var plane: PlaneMesh


static func support(height: float) -> float:
	return 1.-smoothstep(.081,.142,height)


## Соседство меняется при разливе и выгорании, вычислять его на каждом шаге не нужно.
func join_oil(areas: Dictionary, side: float) -> void:
	var cells: Dictionary={}
	for key: String in areas:
		if not key.begins_with("oil/"): continue
		var pool: Variant=areas[key]
		if not pool is Mark or not is_instance_valid(pool) or pool.coat==null: continue
		var parts:=key.split("/")
		cells[Vector2i(int(parts[1]),int(parts[2]))]=pool
	for cell: Vector2i in cells:
		var pool: Mark=cells[cell]
		var offsets:=PackedVector2Array()
		for i: int in 9:
			var next:=cell+Vector2i(i%3-1,floori(i/3.)-1)
			if next==cell or not cells.has(next): continue
			var rel: Vector3=(cells[next].global_position-pool.global_position)/side
			offsets.append(Vector2(rel.x,rel.z))
		pool.coat.set_shader_parameter("count",offsets.size())
		offsets.resize(8)
		pool.coat.set_shader_parameter("nearby",offsets)
		pool.coat.set_shader_parameter("spacing",side)
		pool.coat.set_shader_parameter("scale_paint",side*2.18/pool.impression._decal.size.x)


func begin(parent: Variant, outside: bool) -> void:
	used = 0
	active = false
	marks.clear()
	surfaces.clear()
	pressed.clear()
	if not outside or not InkFx.can_show(): return
	for key: String in parent.areas:
		var pool: Variant = parent.areas[key]
		if is_instance_valid(pool) and pool is Mark and is_instance_valid(pool.impression):
			marks.append(pool)
		elif pool is MeshInstance3D and pool.has_meta(&"spill_face"):
			marks.append(pool)
			for surface:ShaderMaterial in pool.get_meta(&"oil_skins",[pool.material_override]):
				surfaces[surface]=true
	time=parent.age
	for spot: Node in parent.get_tree().get_nodes_in_group(&"spilled_stew"):
		if spot.is_visible_in_tree() and spot.get_viewport()==parent.get_viewport():
			marks.append(spot)
	for pool: Mark in parent.pools:
		if is_instance_valid(pool) and pool.spread_seconds>0. and is_instance_valid(pool.impression):
			marks.append(pool)
	active = not marks.is_empty() or (parent.basins!=null and parent.basins.wet>.12)


func finish() -> void:
	_publish()
	for i: int in range(used,sheets.size()):
		sheets[i].hide()
	marks.clear()


func reset() -> void:
	for surface:ShaderMaterial in surfaces:
		surface.set_shader_parameter("feet_count",0)
		surface.set_shader_parameter("wake_left",Vector4.ZERO)
		surface.set_shader_parameter("wake_right",Vector4.ZERO)
	left=Vector4.ZERO
	right=Vector4.ZERO
	surfaces.clear()
	pressed.clear()
	for face: MeshInstance3D in sheets:
		if is_instance_valid(face): face.queue_free()
	sheets.clear()
	marks.clear()
	used=0
	active=false


func _borrow(parent: Node3D) -> MeshInstance3D:
	if plane==null:
		plane=PlaneMesh.new()
		plane.size=Vector2(1.12,1.12)
	if used==sheets.size():
		var piece:=MeshInstance3D.new()
		piece.name="Contact"+str(used) if used else "Contact"
		piece.mesh=plane
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var coat:=ShaderMaterial.new()
		coat.shader=Line
		coat.render_priority=10
		piece.material_override=coat
		parent.add_child(piece)
		sheets.append(piece)
	var face:=sheets[used]
	used+=1
	face.show()
	return face


func _nearest(at: Vector3) -> Node3D:
	var found: Node3D
	var best:=1.
	for pool: Node3D in marks:
		var d2:=at.distance_squared_to(pool.global_position)
		if d2>1.2: continue
		var score: float
		if pool is MeshInstance3D and pool.has_meta(&"spill_face"):
			var span:float=pool.mesh.size.x
			score=d2/maxf(.001,.62*span*span)
		elif pool is Mark:
			var radius:float=pool.impression._decal.size.x*.42
			if pool.spread_seconds>0.:
				radius*=.11+.89*smoothstep(0.,pool.spread_seconds,pool.age)
			else:
				radius=.79*float(pool.coat.get_shader_parameter("spacing"))
			if radius<.001: continue
			score=d2/(radius*radius)
		else:
			var local:=pool.to_local(at)
			score=Vector2(local.x/.46,local.z/.36).length_squared()
		if score<best:
			found=pool
			best=score
	return found


## Одна и та же волна идёт через границы соседних полей масла.
func stir(at: Vector3, side: int, power: float) -> void:
	if not surfaces.is_empty():
		var pulse:=Vector4(at.x,at.z,time,power)
		if side==0: left=pulse
		else: right=pulse
	for tile: Node3D in marks:
		if tile is Mark and tile.spread_seconds==0. and tile.coat!=null:
			var span:=float(tile.coat.get_shader_parameter("spacing"))
			if span>0. and at.distance_squared_to(tile.global_position)<pow(1.16*span+.45,2.):
				tile.stir(at,side,power)


func follow(parent: Variant, actor: Node3D, rig: Skeleton3D, step: Stride) -> void:
	if not active or step.feet.size()<2: return
	for i: int in 2:
		if step.feet[i]<0: continue
		var point:=step._place(rig,i,actor.global_position,step.forward)
		var pressure:=support(point.y-actor.global_position.y)
		if pressure<.01: continue
		point.y=actor.global_position.y
		var pool:=_nearest(point)
		var kind:=RAIN
		var depth:=1.
		if pool is Mark:
			kind=BLOOD if pool.spread_seconds>0. else OIL
		elif pool!=null:
			kind=STEW
		elif parent.basins!=null:
			depth=parent.basins.level(point)
			if depth<.045: continue
		else: continue
		var forward:=step.forward
		if step.toes[i]>=0:
			var heel:=rig.to_global(rig.get_bone_global_pose(step.feet[i]).origin)
			var toe:=rig.to_global(rig.get_bone_global_pose(step.toes[i]).origin)
			if (toe-heel).slide(Vector3.UP).length_squared()>.0001: forward=toe-heel
		if pool is MeshInstance3D and pool.has_meta(&"spill_face"):
			if pressed.size()<LIMIT:
				pressed.append(Vector4(point.x,point.z,atan2(forward.z,forward.x),pressure))
			continue
		var face:=_borrow(parent)
		face.global_position=point+Vector3.UP*(.026+.026*depth*pressure)
		var material:=face.material_override as ShaderMaterial
		material.set_shader_parameter("foot",Vector2(forward.x,forward.z).normalized())
		material.set_shader_parameter("contact",Vector4(pressure*depth,float(kind),parent.age,float(parent.night)))
		if kind==RAIN:
			material.set_shader_parameter("basin",parent.basins.relief)
			material.set_shader_parameter("land_size",parent.basins.size)
			material.set_shader_parameter("margin",.94-.39*parent.basins.wet)
		elif kind==OIL:
			material.set_shader_parameter("source",Vector2(pool.global_position.x,pool.global_position.z))
			for param: StringName in [&"count",&"spacing",&"nearby"]:
				material.set_shader_parameter(param,pool.coat.get_shader_parameter(param))
		elif kind==STEW:
			material.set_shader_parameter("local_spill",pool.global_transform.affine_inverse())
		else:
			material.set_shader_parameter("local_spill",pool.impression.global_transform.affine_inverse())
			material.set_shader_parameter("width",pool.impression._decal.size.x)
			material.set_shader_parameter("stamp",pool.impression._decal.texture_albedo)
			if kind==BLOOD:
				material.set_shader_parameter("front",.04+.35*minf(1.,pool.age/pool.spread_seconds))
