extends Node3D
## Локальный слой для уже одетой модели. Не требует замены окружения и материалов GLB.
const Belt=preload("res://field/belt.gd")
const MEDIUM=2

## Для уже одетых моделей. В headless у WorldView нет материалов для печати.
static func enable(model: Node3D,key: String,source: Light3D) -> void:
	if not Belt.measures.has(key) or not model.has_meta(&"field_material"): return
	var layer: Variant=model.get_node_or_null("FootContact")
	if layer==null:
		layer=load("res://mezzotint/proof.gd").new()
		layer.setup(model,key,source)
	layer.set_mode(MEDIUM,true,source)

var rig: Skeleton3D
var holder: Node3D
var lamp: Light3D
var weapon: Node3D
var feet: MeshInstance3D
var mat: ShaderMaterial
var parts: Array[MeshInstance3D]=[]
var bones: Array[int]=[]
var applied: bool=false
var amount:=0
var span:=1.
var last_key:=Vector4.ZERO
var last_hand:=Vector4.ZERO

func setup(model: Node3D,key: String,source: Light3D) -> void:
	assert(Belt.measures.has(key))
	holder=model.get_parent() as Node3D
	rig=model.find_child("GeneralSkeleton",true,false)
	var gear: Node=rig.get_node_or_null("Equipment")
	if gear!=null and "main" in gear: weapon=gear.get("main")
	var dims: Array=Belt.measures[key]
	span=clampf(float(dims[4]),.88,1.22)
	var belt:=Vector4(dims[0],dims[1],dims[2],dims[4]) if rig.has_node("FieldBelt") else Vector4.ZERO
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null: continue
		var m:=part.get_active_material(0) as ShaderMaterial
		if not m or not m.shader: continue
		if part.has_meta(&"etched") or m.shader==preload("res://burin/gear.gdshader"):
			parts.append(part)
			if part.has_meta(&"etched"):
				part.set_instance_shader_parameter("plate_belt",belt)
				part.set_instance_shader_parameter("plate_offset",float(dims[3]))
	model.add_child(self)
	name="FootContact"
	for side: String in ["Left","Right"]:
		bones.append(rig.find_bone(side+"Foot"))
		bones.append(rig.find_bone(side+"Toes"))
	feet=MeshInstance3D.new()
	feet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane:=PlaneMesh.new()
	plane.size=Vector2(2.5,2.5)
	feet.mesh=plane
	mat=ShaderMaterial.new()
	mat.shader=preload("res://mezzotint/sole.gdshader")
	mat.set_shader_parameter("span",span)
	feet.material_override=mat
	feet.visible=false
	add_child(feet)
	feet.top_level=true
	rig.skeleton_updated.connect(sync)
	visibility_changed.connect(sync)
	set_mode(0,false,source)

func set_mode(density: int,contact: bool,source: Light3D) -> void:
	amount=clampi(density,0,3)
	applied=contact
	feet.visible=contact
	lamp=source
	for part: MeshInstance3D in parts:
		if not is_instance_valid(part): continue
		part.set_instance_shader_parameter("plate_level",float(amount))
		part.set_instance_shader_parameter("plate_contact",float(contact))
	sync()

func sync() -> void:
	if not is_visible_in_tree() or not is_instance_valid(rig) or not is_instance_valid(holder): return
	if not is_instance_valid(lamp) and last_key==Vector4.ZERO:
		# Направление по умолчанию воспроизводит Main без дополнительного источника.
		var dir:=Basis.from_euler(Vector3(deg_to_rad(-55.),deg_to_rad(-30.),0.)).z
		last_key=Vector4(dir.x,dir.y,dir.z,0.)
		for part: MeshInstance3D in parts:
			if is_instance_valid(part): part.set_instance_shader_parameter("plate_key",last_key)
	if is_instance_valid(lamp):
		var sunlit:=lamp is DirectionalLight3D
		var a:=lamp.global_basis.z.normalized() if sunlit else lamp.global_position
		var k:=Vector4(a.x,a.y,a.z,0. if sunlit else 1.)
		if k!=last_key:
			for part: MeshInstance3D in parts:
				if is_instance_valid(part): part.set_instance_shader_parameter("plate_key",k)
			last_key=k
	if not applied: return
	var hand:=Vector4.ZERO
	if is_instance_valid(weapon) and weapon.is_visible_in_tree():
		var origin:=weapon.global_position
		hand=Vector4(origin.x,origin.y,origin.z,1.)
	if hand!=last_hand:
		for part: MeshInstance3D in parts:
			if is_instance_valid(part): part.set_instance_shader_parameter("plate_palm",hand)
		last_hand=hand
	var base:=holder.global_position
	feet.global_transform=Transform3D(Basis.IDENTITY,base+Vector3.UP*.003)
	var load_pair:=Vector2.ZERO
	for i: int in 2:
		var j:=bones[2*i]
		if j<0: continue
		var toe:=bones[2*i+1]
		var ankle:=rig.to_global(rig.get_bone_global_pose(j).origin)
		var front:=rig.to_global(rig.get_bone_global_pose(toe).origin) if toe>=0 else ankle+holder.global_basis.z*.131
		var axis:=(front-ankle).slide(Vector3.UP).normalized()
		var heel:=ankle-.018*axis*span
		front+=axis*.022*span
		var gap:=minf(front.y-.039*span,ankle.y-.092*span)-base.y
		load_pair[i]=1.-smoothstep(.008,.127,gap)
		mat.set_shader_parameter("left_foot" if i==0 else "right_foot",Vector4(heel.x,heel.z,front.x,front.z))
	mat.set_shader_parameter("pressure",load_pair)
