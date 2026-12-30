extends Node3D
## Предмет лагеря из Blender (tools/art/props/build.py): рисунок и тушь в текстуре.
## Содержимое — узел Fill: предмет пуст — его нет. Начало координат у земли.
const INK := preload("res://assets/props/prop_ink.gdshader")
const MODELS: Dictionary[String, PackedScene] = {
	"wine_cask": preload("res://assets/props/wine_cask.glb"),
	"water_butt": preload("res://assets/props/water_butt.glb"),
	"stew_cauldron": preload("res://assets/props/stew_cauldron.glb"),
}
const SHEETS: Dictionary[String, Texture2D] = {
	"wine_cask": preload("res://assets/props/wine_cask.png"),
	"water_butt": preload("res://assets/props/water_butt.png"),
	"stew_cauldron": preload("res://assets/props/stew_cauldron.png"),
}
## Угли светят и ночью, когда вся роспись темнеет.
const EMBER_GLOW := 1.7
## Насколько ниже стоит вода, когда её мало, и насколько у́же там бочка.
const LOW_DROP := .40
const LOW_WIDTH := .93
## Котёл на боку: лежит на камнях очага, горлом к −X.
const TIPPED := Transform3D(Basis(Vector3.BACK, 1.28), Vector3(.10, .27, 0))
## Бочка высотой .94 м, радиус посередине .395 м (tools/art/props/build.py).
## Поворачиваем только клёпки вокруг середины. Мишень мыши и клетка не сдвигаются.
const ON_SIDE := Transform3D(Basis(Vector3.FORWARD, PI / 2.), Vector3(-.47, .395, 0.))
const TAR := Color("0b090a")
const WINE := Color("76162a")
const OIL := Color("916324")
var fill: MeshInstance3D
var _cask: MeshInstance3D
var _parts: Dictionary[StringName, MeshInstance3D] = {}


## Предметы перепривязываются к State. Снимаем материалы лишь при удалении,
## пока части модели и их поверхности ещё существуют.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for part: MeshInstance3D in _parts.values():
			if is_instance_valid(part):
				for i: int in part.get_surface_override_material_count():
					part.set_surface_override_material(i,null)


func setup(kind: String) -> void:
	var model: Node3D = MODELS[kind].instantiate()
	add_child(model)
	var outline := StandardMaterial3D.new()
	outline.albedo_color = Color(.012, .008, .006)
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_parts[part.name] = part
		if part.name == &"Fill":
			fill = part
		var paint := ShaderMaterial.new()
		paint.shader = INK
		paint.set_shader_parameter("paint", SHEETS[kind])
		paint.set_shader_parameter("glow", EMBER_GLOW if part.name == &"Ember" else 1.0)
		for i: int in part.mesh.get_surface_count():
			var coat: Material = paint
			if part.mesh.surface_get_material(i).resource_name == "ink":
				coat = outline
			part.set_surface_override_material(i, coat)
	if kind == "wine_cask":
		_cask = _parts[&"Body"]


## У бочки для раздачи вина и бочки масла одна модель. Примесь в вине не выдаём.
static func liquid(item: Dictionary) -> Color:
	if item.get("visual") == "tar":
		return TAR
	return WINE if item.get("kind") == "common" else OIL


## Полон или пуст — единственное, что видно глазу. Отравленное от полного не отличить.
func show_full(full: bool) -> void:
	if fill != null:
		fill.visible = full
	if _cask != null:
		fill.transform = Transform3D.IDENTITY
		_cask.transform = Transform3D.IDENTITY if full else ON_SIDE


func pose_cask(pose: Transform3D, pouring: bool) -> void:
	_cask.transform = pose
	fill.visible = pouring
	fill.transform = pose if pouring else Transform3D.IDENTITY


## Воды на донышке: гладь уходит вниз, к сужению клёпок.
func show_low(low: bool) -> void:
	fill.position.y = -LOW_DROP if low else 0.0
	fill.scale = Vector3(LOW_WIDTH, 1.0, LOW_WIDTH) if low else Vector3.ONE


## Опрокинут: пуст, очаг под ним залит.
func tip() -> void:
	_parts[&"Body"].transform = TIPPED
	_parts[&"Ember"].hide()
	fill.hide()
