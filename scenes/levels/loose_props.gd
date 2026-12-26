extends RefCounted
## Код вещи (items.json) → модель из набора. Чего нет в списке, лежит под своим именем.
const Kit = preload("res://scenes/levels/prop_kit.gd")
const ALIAS: Dictionary[String, String] = {
	"supper_bowl": "bowl", "watch_jug": "wine_jug", "agnes_bundle": "bundle",
	"smoke_pot_out": "smoke_pot"}
## Незнакомая вещь лежит узелком, а не серой коробкой.
const UNKNOWN: String = "bundle"
## Мелочь чуть крупнее настоящей: с высоты камеры монету иначе не увидеть.
const SMALL: Dictionary[String, float] = {
	"coins": 1.3, "note": 1.3, "file": 1.35, "stone": 1.2, "oil": 1.2, "smoke_pot": 1.3, "flask": 1.2,
	"bread": 1.15, "sleep_herbs": 1.2, "wound_herbs": 1.2, "laxative_herbs": 1.2, "shoe": 1.3}


static func model_of(item: String) -> String:
	var id: String = ALIAS.get(item, item)
	return id if Kit.has(id) else UNKNOWN


## Одинаковые вещи на одной клетке ложатся рядом, не выходя за её край.
static func dress(piece: MeshInstance3D, item: String, index: int) -> void:
	var id := model_of(item)
	var model := Kit.make(id)
	piece.mesh = model.mesh
	piece.material_override = null
	for i: int in piece.mesh.get_surface_count():
		piece.set_surface_override_material(i, model.get_surface_override_material(i))
	model.free()
	piece.position.y = 0.
	if index > 0:
		var side := Vector2.from_angle(index * 2.4) * .22
		piece.position += Vector3(side.x, 0., side.y)
	piece.rotation.y = .5 + index * 1.9
	piece.scale = Vector3.ONE * float(SMALL.get(id, 1.))
