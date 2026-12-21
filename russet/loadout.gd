extends "res://field/belt.gd"
## Всё привязано к узлам показа. Мировой размер клетки, досягаемость и инвентарь не меняются.
const TYPES=["spearman","archer","knight","beggar","goblin","goblin_archer","goblin_scavenger"]
const SHAPE=[Vector3.ONE,Vector3(1.075,.978,1.05),Vector3(.932,1.036,.949),Vector3(1.012,.936,.996)]
static var pieces: Dictionary={}
static var scars: Dictionary={}

static func dress(model: Node3D,key: String,kit: int) -> void:
	var mat: ShaderMaterial=model.get_meta(&"field_material")
	if not model.has_meta(&"russet_rest"): model.set_meta(&"russet_rest",model.scale)
	var base: Vector3=model.get_meta(&"russet_rest")
	model.scale=base*SHAPE[kit] if key in TYPES else base
	var hunter: bool=key in ["archer","goblin_archer","goblin_scavenger"]
	mat.set_shader_parameter("baldric",float(hunter))
	mat.set_shader_parameter("hem_wear",.86 if key in TYPES or key=="goblin_chief" else .51)
	var equipment: Node=model.find_child("Equipment",true,false)
	if not equipment: return
	var variant: int=kit if key in TYPES else 0
	var code: String=equipment.weapon
	if is_instance_valid(equipment.offhand):
		score(equipment.offhand,1,variant)
	if is_instance_valid(equipment.quiver):
		hardware(equipment.quiver,code)
		score(equipment.quiver,4,variant)
	if not is_instance_valid(equipment.main): return
	if code in ["sword","falchion","hunter","thrower"]:
		score(equipment.main,2,variant)
	if code in ["heavy_axe","war_hammer","war_pick","axe"]:
		score(equipment.main,3,variant)
		hardware(equipment.main,code)
	if code=="spear": hardware(equipment.main,code)

static func score(root: Node3D,kind: int,kit: int) -> void:
	var id:=kind*10+kit
	if not scars.has(id):
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://russet/scores.gdshader")
		mat.set_shader_parameter("piece",kind)
		mat.set_shader_parameter("kit",kit)
		mat.set_shader_parameter("degree",[.78,.91,.76,.98][kit])
		scars[id]=mat
	for piece: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if piece.has_meta(&"straps"): continue
		# У ножа Ноя свой материал для блика, полёта и метки видимой стали.
		# Засечки добавляем поверх него, общий материал засечек не меняем.
		var steel: ShaderMaterial = piece.material_overlay as ShaderMaterial
		if steel != null and steel.shader == preload("res://shaders/knife_steel.gdshader"):
			steel.next_pass = scars[id]
		else:
			piece.material_overlay = scars[id]

static func hardware(root: Node3D,code: String) -> void:
	if root.has_node("Russet"): return
	var binding:=MeshInstance3D.new()
	binding.name="Russet"
	binding.set_meta(&"straps",true)
	root.add_child(binding)
	if not pieces.has(code): pieces[code]=load("res://russet/loadout.gd").new().build_fittings(code)
	binding.mesh=pieces[code]

func build_fittings(code: String) -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t:=Transform3D.IDENTITY
	if code in ["shortbow","bow"]:
		var short: bool=code=="shortbow"
		for j: int in 2:
			var y: float=-.126 if j==0 else .111
			var w: float=(.057 if j==0 else .076) if short else (.051 if j==0 else .066)
			ring(t,w,w*.91,y-.022,y+.022,BLACK,18)
			ring(t,w+.001,w*.91+.001,y-.016,y+.016,HIDE,18)
			ring(t,w+.002,w*.91+.002,y+.009,y+.014,TAN,18)
			for k: int in 6:
				var stud:=t.rotated_local(Vector3.UP,k*TAU/6.)
				bar(stud,Vector3(0,y-.004,w*.94),Vector3(.009,.011,.014),BRASS)
			bar(t,Vector3(0,y,.072),Vector3(.047,.031,.048),HIDE)
		bar(t,Vector3(0,-.013,.064),Vector3(.036,.246,.024),BLACK)
		bar(t,Vector3(0,-.013,.078),Vector3(.029,.232,.014),TAN)
	else:
		var spear: bool=code=="spear"
		var w: float=.024 if spear else .022
		var level: float=.273 if spear else .181
		ring(t,w,w,level,level+.099,BLACK)
		for j: int in 6:
			var y:=level+j*.016
			ring(t,w+.001,w+.001,y,y+.013,BRASS if j in [0,5] else HIDE if j%2==0 else TAN)
		if code in ["war_pick","war_hammer","heavy_axe"]:
			for i: int in 20:
				var a: float=TAU*i/20.
				var loc:=Vector3(.024*sin(a),-.179+.055*cos(a),0)
				var arc:=Transform3D(Basis(Vector3.BACK,-a),loc)
				bar(arc,Vector3.ZERO,Vector3(.021,.007,.008),HIDE)
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://field/leather.gdshader")
	st.set_material(mat)
	st.index()
	return st.commit()
