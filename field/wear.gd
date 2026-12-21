extends RefCounted

## Значения приходят из мира, следы от падения и брызги живут только до пересборки вида.
static func attach(model: Node3D, mat: ShaderMaterial, hip: Vector3, skull: Vector3) -> void:
	model.set_meta(&"field_material",mat)
	mat.set_shader_parameter("fit",Vector3(hip.y,skull.y,hip.z))
	mat.set_shader_parameter("stamp",preload("res://assets/fx/fx_ink_death_a_stain.png"))

static func sync(model: Node3D,wounds: int,down: bool=false,dressed: bool=false,spray: bool=false) -> void:
	if model==null or not model.has_meta(&"field_material"): return
	var old: Vector4=model.get_meta(&"wear",Vector4.ZERO)
	var next:=Vector4(minf(1.,.5*wounds),maxf(old.y,float(down)),float(dressed and wounds>0),maxf(old.w,float(spray)))
	if next.x==0. and old.x>0. and model.has_meta(&"sable_cuts"):
		preload("res://sable/needle.gd").write(model,[])
		model.remove_meta(&"sable_last")
		model.remove_meta(&"sable_blood")
	if next==old: return
	model.set_meta(&"wear",next)
	var mat: ShaderMaterial=model.get_meta(&"field_material")
	mat.set_shader_parameter("condition",next)

static func splash(model: Node3D) -> void:
	if model==null: return
	var old: Vector4=model.get_meta(&"wear",Vector4.ZERO)
	sync(model,roundi(old.x*2.),false,old.z>0.,true)

## Только исходная модель. Гравировка и раны не меняют комплект вещей.
static func dye(_key: String,_identity: String) -> int:
	return 0

static func dress(model: Node3D,_key: String,_variant: int) -> void:
	if not model.has_meta(&"field_material"): return
	var mat: ShaderMaterial=model.get_meta(&"field_material")
	mat.set_shader_parameter("kit",0)
	model.set_meta(&"kit",0)
