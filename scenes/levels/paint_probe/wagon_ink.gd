extends RefCounted
## Роспись обозной линии. На составной пластине #399 телега и рогатка имеют общий ноль.
const Prop = preload("res://scenes/levels/camp/prop.gd")
const INK := preload("res://shaders/paint_probe/ink.gdshader")
const PLATE := Vector3(97.45,0.,95.35)
const DIR := "res://assets/paint_probe/"
const FILES := {
	"cart_1":"cart_1.png","cart_2":"convoy/cart_2.jpg","cart_3":"cart_3.png",
	"cart_4":"convoy/cart_4.jpg","cart_5":"convoy/cart_5.jpg",
	"cheval_1":"cheval_2.png","cheval_2":"cheval_2.png"}
var frames: Dictionary[MeshInstance3D,Material] = {}
var ink: Dictionary[MeshInstance3D,ShaderMaterial] = {}
var wagons: Dictionary[Prop,ShaderMaterial] = {}
var enabled: bool = false


func setup(objects: Dictionary) -> void:
	for key: String in FILES:
		var obj := objects[key] as Prop
		var art := load(DIR+FILES[key]) as Texture2D
		var mat := ShaderMaterial.new()
		mat.shader = INK
		var shared := key=="cart_3" or key.begins_with("cheval")
		var anchor := PLATE if shared else obj.global_position
		if key=="cheval_1":
			anchor += obj.global_position-objects.cheval_2.global_position
		mat.set_shader_parameter("artwork",art)
		mat.set_shader_parameter("anchor",anchor)
		mat.set_shader_parameter("sheet_size",art.get_size())
		mat.set_shader_parameter("lift",0. if shared else .24)
		mat.set_shader_parameter("wagon",obj.cart)
		if obj.cart:
			wagons[obj] = mat
		for part: MeshInstance3D in obj.find_children("*","MeshInstance3D",true,false):
			if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
				continue
			frames[part] = part.material_override
			ink[part] = mat


func set_painted(value: bool) -> void:
	enabled = value
	for part: MeshInstance3D in frames:
		part.material_override = ink[part] if value else frames[part]


func sync(actor: Vector3) -> void:
	if not enabled:
		return
	for obj: Prop in wagons:
		var mat := wagons[obj]
		mat.set_shader_parameter("actor",actor+Vector3.UP*.85)
		mat.set_shader_parameter("outside",obj.screen_cut)
