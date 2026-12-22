extends "res://scenes/levels/camp_world.gd"
## Отдельная видимая модель у каждой сюжетной точки. Мишени мыши и подписи
## остаются у CampWorld, при смене состояния объекта они сохраняют привязку.
const Props = preload("res://scenes/levels/camp_utensils.gd")
const Painted = preload("res://scenes/levels/camp_objects.gd")
## objects.json → visual: какая модель из assets/props.
const PAINTED: Dictionary[String, String] = {
	"cask": "wine_cask", "water": "water_butt", "pot": "stew_cauldron"}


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
			thing.position.y = -.45
			continue
		var model := Props.new()
		model.name = "Appearance"
		body.add_child(model)
		model.position.y = -.45
		match visual:
			"lance":
				model._vessel(model, Vector3.UP * .88, .036, .032, 1.76, Props.OAK)
				model._vessel(model, Vector3.UP * 1.75, .052, .052, .19, Props.IRON)
				model._vessel(model, Vector3.UP * 1.93, .092, .002, .32, "b0a18a")
				model._box(Vector3(.07,1.56,0), Vector3(.18,.115,.03), "813420")
				model.rotation.z = .12
			"cup":
				model._vessel(model, Vector3.UP*.28, .31, .26, .56, Props.OAK)
				model._vessel(model, Vector3.UP*.56, .28, .28, .035, Props.RIM)
				model._vessel(model, Vector3.UP*.71, .10, .125, .27, "ae8051")
				model._vessel(model, Vector3.UP*.85, .105, .105, .01, "3a2418")
			_:
				# Незнакомую модель можно заметить и выбрать, пока она ещё в работе.
				body.layers = 1
