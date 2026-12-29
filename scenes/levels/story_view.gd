extends "res://scenes/levels/camp_world.gd"
## Отдельная видимая модель у каждой сюжетной точки. Мишени мыши и подписи
## остаются у CampWorld, при смене состояния объекта они сохраняют привязку.
const Props = preload("res://scenes/levels/camp_utensils.gd")
const Painted = preload("res://scenes/levels/camp_objects.gd")
const HERO_LIGHT: int = preload("res://scenes/levels/camp_test.gd").HERO_LIGHT
const SPEAR: PackedScene = preload("res://assets/weapons/spear.glb")
## objects.json → visual: какая модель из assets/props.
const PAINTED: Dictionary[String, String] = {
	"cask": "wine_cask", "tar": "wine_cask", "water": "water_butt", "pot": "stew_cauldron"}
## Где в клетке стоят дымокуры.
const SMUDGES: Array[Vector3] = [Vector3(-.24, 0., .12), Vector3(.2, 0., .2), Vector3(.05, 0., -.24)]


## У вина своя роспись. Дёготь и масло в бочке того же цвета, что разлив.
static func _liquid(color: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_color = color
	return surface


func _build_objects() -> void:
	super()
	for item: Dictionary in ArcData.objects():
		var body: MeshInstance3D = _object_bodies[item.id]
		var visual := str(item.get("visual", ""))
		if PAINTED.has(visual):
			var thing := Painted.new()
			thing.name = "Appearance"
			body.add_child(thing)
			thing.setup(PAINTED[visual])
			if PAINTED[visual] == "wine_cask" and Painted.liquid(item) != Painted.WINE:
				var surface := _liquid(Painted.liquid(item))
				for i: int in thing.fill.mesh.get_surface_count():
					thing.fill.set_surface_override_material(i, surface)
			thing.position.y = -.45
			continue
		if FieldProp.VISUALS.has(visual):
			var made := FieldProp.new()
			made.name = "Appearance"
			body.add_child(made)
			made.position.y = -.45
			made.setup(item)
			continue
		var model := Props.new()
		model.name = "Appearance"
		body.add_child(model)
		model.position.y = -.45
		match visual:
			"lance":
				# Настоящее копьё стражи прислонено, древком в землю.
				var spear: Node3D = SPEAR.instantiate()
				model.add_child(spear)
				spear.position.y = .85
				model.rotation.z = .12
				for part: MeshInstance3D in spear.find_children("*", "MeshInstance3D", true, false):
					part.layers |= HERO_LIGHT
			"cup":
				model._put(model, "stump")
				model._put(model, "mug", Vector3(.02, .56, .03), 0., Vector3.ONE * 1.5).rotation.y = -.6
			"smudge":
				# Дымокуры у огня (#637): три горшка, над каждым струйка.
				for i: int in SMUDGES.size():
					model._put(model, "smoke_pot", SMUDGES[i], 0., Vector3.ONE * 1.3).rotation.y = i * 1.9
					PotSmoke.plume(model, SMUDGES[i] + Vector3.UP * .72, i * 3)
			_:
				# Незнакомую модель можно заметить и выбрать, пока она ещё в работе.
				body.layers = 1
