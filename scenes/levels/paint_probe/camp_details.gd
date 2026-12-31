extends RefCounted
## Мелкие вещи привязаны к месту, а не к порядку обхода укрытий.
const PROPS := {
	"healer_tent":["mortar","vial"],
	"drivers_tent":["bucket_full","flask"],
	"convoy_tent_1":["bucket","flask"],
	"convoy_tent_2":["bundle","mug"],
	"sivy_tent":["wine_jug","mug_empty"],
	"squad_tent_1":["bowl","mug"],
	"squad_tent_2":["bucket","mug_empty"],
	"squad_tent_3":["wine_jug","bowl_empty"],
	"squad_tent_4":["shoe","flask"],
	"squad_tent_5":["bowl_empty","bucket_full"],
	"squad_tent_6":["mug","shoe"],
	"squad_tent_7":["mug_empty","mug"],
	"squad_tent_8":["bowl_empty","flask"],
}
const LANTERNS := ["healer_tent","drivers_tent","sivy_tent","squad_tent_2","squad_tent_5","convoy_tent_1"]
# Центр свечи в модели lantern_post, отсчитан от основания.
const FLAME := Vector3(.24,1.29,0)


static func dress(lit: Node3D, off: Node3D, door: float, key: String) -> void:
	# На двух узких тропах кронштейн идёт вдоль полога к углу,
	# на остальных наружу. Обе модели опираются на одну и ту же точку.
	var along := key in ["squad_tent_4","convoy_tent_1"]
	lit.rotation.y = PI*.5 if along else (PI if door < 0. else 0.)
	off.rotation.y = lit.rotation.y
	if key not in LANTERNS:
		return
	# Верх закрыт жестяным колпаком. Пятно идёт наружу и вниз,
	# ткань со стороны фонаря получает отдельный рассеянный отсвет.
	var light := SpotLight3D.new()
	light.rotation_degrees = Vector3(-90.,0.,0.)
	light.name = "WickLight"
	light.position = FLAME
	light.light_color = Color("ffc47b")
	light.light_specular = 0.
	light.light_energy = 3.65
	light.spot_range = 2.45
	light.spot_angle = 38.
	light.spot_angle_attenuation = 1.8
	light.light_cull_mask = 1
	lit.add_child(light)


static func reflect_on_canvas(materials: Array, wick: Node3D, on: bool) -> void:
	if not is_instance_valid(wick):
		return
	var pos := wick.global_position
	var light := Vector4(pos.x,pos.y,pos.z,1. if on else 0.)
	for layer: ShaderMaterial in materials:
		layer.set_shader_parameter("porch_light",light)
