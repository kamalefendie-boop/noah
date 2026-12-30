extends Node3D
## Локальный слой для уже одетой модели. Не требует замены окружения и материалов GLB.
const Belt=preload("res://field/belt.gd")
const MEDIUM=2
const Editions=preload("res://engraving/editions.gd")
var body_ink:ShaderMaterial
var last_minute:=-1

static func shade_at(minute:int) -> float:
	var hour:=float(minute)/60.
	return 1.-smoothstep(5.,7.75,hour)+smoothstep(19.2,21.5,hour)

func update_fill() -> void:
	if not body_ink:return
	var minute:=floori(float(WorldState.step%Clock.STEPS_PER_DAY)/Clock.STEPS_PER_MINUTE)
	if minute==last_minute:return
	last_minute=minute
	body_ink.set_shader_parameter("night_fill",shade_at(minute))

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
var gear: Node
var items: Array[Node3D]=[null,null]
var boxes: Array[AABB]=[AABB(),AABB()]
var contact_active:Array[bool]=[false,false]
var low_pose:=false
const FLOOR_OFFSET:=.014
const JOINTS:=["Hips","UpperChest","Head","LeftLowerLeg","RightLowerLeg","LeftHand","RightHand"]
var feet: MeshInstance3D
var mat: ShaderMaterial
var parts: Array[MeshInstance3D]=[]
var bones: Array[int]=[]
var applied: bool=false
var amount:=0
var span:=1.
var last_key:=Vector4.ZERO
var last_hand:=Vector4.ZERO

static var samples77:Texture2DArray
static var ink_trial:=false
static var paper77:Texture2D
static func bind_surface(coat:ShaderMaterial)->void:
	if DisplayServer.get_name()=="headless":return
	if samples77==null:
		if not ResourceLoader.exists("res://foundry/stock.res"):return
		samples77=load("res://foundry/stock.res") as Texture2DArray
	if samples77 and samples77.get_layers()==6:
		coat.set_shader_parameter("swatches",samples77)
		coat.set_shader_parameter("tactile",true)
		if ink_trial and paper77==null and ResourceLoader.exists("res://foundry/paper.res"):
			paper77=load("res://foundry/paper.res") as Texture2D
		coat.set_shader_parameter("proof_ink",ink_trial and paper77!=null)
		if ink_trial and paper77:coat.set_shader_parameter("paper_fibre",paper77)

func setup(model: Node3D,key: String,source: Light3D) -> void:
	assert(Belt.measures.has(key))
	holder=model.get_parent() as Node3D
	rig=model.find_child("GeneralSkeleton",true,false)
	gear=rig.get_node_or_null("Equipment")
	preload("res://armoury/forge.gd").fit(rig,gear,key)

	var dims: Array=Belt.measures[key]
	span=clampf(float(dims[4]),.88,1.22)
	var belt:=Vector4(dims[0],dims[1],dims[2],dims[4]) if rig.has_node("FieldBelt") else Vector4.ZERO
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null: continue
		for slot:int in range(1,part.mesh.get_surface_count()):
			var extra:=part.get_active_material(slot) as ShaderMaterial
			if extra and extra.shader:preload("res://pigment81/maps.gd").bind(extra,key)
			if extra and extra.shader==preload("res://burin/gear.gdshader"):bind_surface(extra)
		var m:=part.get_active_material(0) as ShaderMaterial
		if not m or not m.shader: continue
		if part.has_meta(&"etched") or m.shader==preload("res://burin/gear.gdshader"):
			parts.append(part)
			bind_surface(m)
			if part.has_meta(&"etched"):
				if Editions.apply_to(part,Editions.Mode.WOODCUT):
					body_ink=m
					preload("res://pigment81/maps.gd").bind(m,key)
				part.set_instance_shader_parameter("plate_belt",belt)
				part.set_instance_shader_parameter("plate_offset",float(dims[3]))
	model.add_child(self)
	name="FootContact"
	for side: String in ["Left","Right"]:
		bones.append(rig.find_bone(side+"Foot"))
		bones.append(rig.find_bone(side+"Toes"))
	for joint:String in JOINTS:
		bones.append(rig.find_bone(joint))
	feet=MeshInstance3D.new()
	feet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE
	feet.mesh=plane
	mat=ShaderMaterial.new()
	mat.render_priority=3
	mat.shader=preload("res://mezzotint/sole.gdshader")
	mat.set_shader_parameter("span",span)
	feet.material_override=mat
	feet.visible=false
	add_child(feet)
	feet.top_level=true
	rig.skeleton_updated.connect(sync)
	visibility_changed.connect(sync)
	set_notify_transform(true)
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

func _notification(what:int) -> void:
	if what==NOTIFICATION_TRANSFORM_CHANGED and applied:
		sync()

func sync() -> void:
	# Последний сигнал скелета возможен во время выхода других узлов из дерева.
	if not is_inside_tree() or not is_visible_in_tree(): return
	if not is_instance_valid(rig) or not rig.is_inside_tree(): return
	if not is_instance_valid(holder) or not holder.is_inside_tree(): return
	if not is_instance_valid(feet) or not feet.is_inside_tree(): return
	update_fill()
	if not is_instance_valid(lamp) and last_key==Vector4.ZERO:
		# Направление по умолчанию воспроизводит Main без дополнительного источника.
		var dir:=Basis.from_euler(Vector3(deg_to_rad(-55.),deg_to_rad(-30.),0.)).z
		last_key=Vector4(dir.x,dir.y,dir.z,0.)
		for part: MeshInstance3D in parts:
			if is_instance_valid(part): part.set_instance_shader_parameter("plate_key",last_key)
	if is_instance_valid(lamp) and lamp.is_inside_tree():
		var sunlit:=lamp is DirectionalLight3D
		var a:=lamp.global_basis.z.normalized() if sunlit else lamp.global_position
		var k:=Vector4(a.x,a.y,a.z,0. if sunlit else 1.)
		if k!=last_key:
			for part: MeshInstance3D in parts:
				if is_instance_valid(part): part.set_instance_shader_parameter("plate_key",k)
			last_key=k
	if not applied: return
	var weapon:=gear.get("main") as Node3D if is_instance_valid(gear) and "main" in gear else null
	var board:=gear.get("offhand") as Node3D if is_instance_valid(gear) and "offhand" in gear else null
	var hand:=Vector4.ZERO
	if is_instance_valid(weapon) and weapon.is_inside_tree() and weapon.is_visible_in_tree():
		var origin:=weapon.global_position
		hand=Vector4(origin.x,origin.y,origin.z,1.)
	if hand!=last_hand:
		for part: MeshInstance3D in parts:
			if is_instance_valid(part): part.set_instance_shader_parameter("plate_palm",hand)
		last_hand=hand
	var base:=holder.global_position
	var ankles: Array[Vector3]=[]
	var load_pair:=Vector2.ZERO
	for i: int in 2:
		var j:=bones[2*i]
		if j<0: return
		var toe:=bones[2*i+1]
		var ankle:=rig.to_global(rig.get_bone_global_pose(j).origin)
		ankles.append(ankle)
		var front:=rig.to_global(rig.get_bone_global_pose(toe).origin) if toe>=0 else ankle+holder.global_basis.z*.131
		var axis:=(front-ankle).slide(Vector3.UP).normalized()
		var heel:=ankle-.018*axis*span
		front+=axis*.022*span
		var gap:=minf(front.y-.039*span,ankle.y-.092*span)-base.y
		load_pair[i]=1.-smoothstep(.008,.127,gap)
		mat.set_shader_parameter("left_foot" if i==0 else "right_foot",Vector4(heel.x,heel.z,front.x,front.z))
	mat.set_shader_parameter("pressure",load_pair)

	# Координаты в метрах. Плоскость выше рисованной земли лагеря (4 мм).
	var hip:=joint_point(4)
	var low:=hip.y-base.y<.56*span
	if low!=low_pose:
		mat.set_shader_parameter("down",low)
		low_pose=low
	if low:
		var chest:=joint_point(5)
		mat.set_shader_parameter("pelvis",contact_point(hip,base.y,.18*span))
		mat.set_shader_parameter("chest",contact_point(chest,base.y,.21*span))
		mat.set_shader_parameter("head",contact_point(joint_point(6),base.y,.132*span))
		for i:int in 2:
			mat.set_shader_parameter("knee_l" if i==0 else "knee_r",contact_point(joint_point(7+i),base.y,.094*span))
			mat.set_shader_parameter("heel_l" if i==0 else "heel_r",contact_point(ankles[i],base.y,.087*span))
			mat.set_shader_parameter("palm_l" if i==0 else "palm_r",contact_point(joint_point(9+i),base.y,.05*span))
	var on_floor:=project_item(weapon,0,base.y)
	var shield_down:=project_item(board,1,base.y)
	var middle:Vector3=hip if low else (ankles[0]+ankles[1])*.5
	middle.y=base.y+FLOOR_OFFSET
	var width:float=(4.8 if on_floor or shield_down else (3.85 if low else 1.94))*span
	feet.global_transform=Transform3D(Basis.from_scale(Vector3(width,1.,width)),middle)

func joint_point(index:int)->Vector3:
	var j:=bones[index]
	return rig.to_global(rig.get_bone_global_pose(j).origin) if j>=0 else holder.global_position+Vector3.UP

static func contact_point(p:Vector3,floor_y:float,radius:float)->Vector3:
	return Vector3(p.x,p.z,1.-smoothstep(radius,radius+.24,p.y-floor_y))

# У предмета, опирающегося на землю одним концом, тень следует только за этим концом.
static func item_axis(pose:Transform3D,box:AABB,floor_y:float)->Array[Vector3]:
	var i:=box.get_longest_axis_index()
	var j:=(i+1)%3
	var k:=(i+2)%3
	var axis:=pose.basis[i]*box.size[i]*.5
	var cross_a:=pose.basis[j]*box.size[j]*.5
	var cross_b:=pose.basis[k]*box.size[k]*.5
	var center:=pose*box.get_center()
	var lower:=absf(cross_a.y)+absf(cross_b.y)+.015
	var width:=clampf(maxf(cross_a.slide(Vector3.UP).length(),cross_b.slide(Vector3.UP).length()),.043,.31)
	return [contact_point(center-axis,floor_y,lower),contact_point(center+axis,floor_y,lower),Vector3(width,0,0)]

func project_item(item:Node3D,side:int,floor_y:float)->bool:
	var param:StringName=&"weapon" if side==0 else &"shield"
	if not is_instance_valid(item) or not item.is_inside_tree() or not item.is_visible_in_tree():
		if boxes[side].has_surface():
			if contact_active[side]:mat.set_shader_parameter(param,Vector4.ZERO)
			contact_active[side]=false
			boxes[side]=AABB()
			items[side]=null
		return false
	if items[side]!=item:
		items[side]=item
		var shape:=AABB()
		for part:MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
			if not part.mesh: continue
			if not part.is_inside_tree(): continue
			var local_box:AABB=(item.global_transform.affine_inverse()*part.global_transform)*part.get_aabb()
			shape=shape.merge(local_box) if shape.has_surface() else local_box
		boxes[side]=shape
	if not boxes[side].has_surface() or (item.global_transform*boxes[side]).position.y>floor_y+.255:
		if contact_active[side]:
			mat.set_shader_parameter(param,Vector4.ZERO)
			contact_active[side]=false
		return false
	contact_active[side]=true
	var ends:=item_axis(item.global_transform,boxes[side],floor_y)
	mat.set_shader_parameter(param,Vector4(ends[0].x,ends[0].y,ends[1].x,ends[1].y))
	mat.set_shader_parameter("weapon_load" if side==0 else "shield_load",Vector3(ends[0].z,ends[1].z,ends[2].x))
	return true
