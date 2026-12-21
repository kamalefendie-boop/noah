extends "res://scenes/levels/camp_world.gd"
## Отдельная видимая модель у каждой сюжетной точки. Мишени мыши и подписи
## остаются у CampWorld, при смене состояния объекта они сохраняют привязку.
const Props = preload("res://scenes/levels/camp_utensils.gd")


func _build_objects() -> void:
	super()
	for item: Dictionary in ArcData.objects():
		var model := Props.new()
		model.name = "Appearance"
		var body: MeshInstance3D = _object_bodies[item.id]
		body.add_child(model)
		model.position.y = -.45
		match str(item.get("visual", "")):
			"cask":
				model._vessel(model, Vector3.UP * .25, .32, .39, .50, "704328")
				model._vessel(model, Vector3.UP * .73, .39, .32, .46, "815437")
				for h: float in [.09, .43, .83]:
					var radius := .39 - absf(.5 - h) * .14
					model._vessel(model, Vector3.UP * h, radius+.014, radius+.014, .06, Props.IRON)
				for n: int in range(-2,3):
					model._box(Vector3(n*.118,.966,0), Vector3(.112,.02,.61-.054*n*n), Props.RIM)
			"lance":
				model._vessel(model, Vector3.UP * .88, .036, .032, 1.76, Props.OAK)
				model._vessel(model, Vector3.UP * 1.75, .052, .052, .19, Props.IRON)
				model._vessel(model, Vector3.UP * 1.93, .092, .002, .32, "b0a18a")
				model._box(Vector3(.07,1.56,0), Vector3(.18,.115,.03), "813420")
				model.rotation.z = .12
			"pot":
				model._vessel(model, Vector3.UP*.14, .38, .32, .28, "463933")
				var pot := Node3D.new()
				model.add_child(pot)
				pot.position.y = .49
				model._dish(pot, .42, .42, true)
				for side: float in [-1.,1.]:
					model._box(Vector3(.44*side,.62,0),Vector3(.17,.05,.08),Props.IRON)
			"cup":
				model._vessel(model, Vector3.UP*.28, .31, .26, .56, Props.OAK)
				model._vessel(model, Vector3.UP*.56, .28, .28, .035, Props.RIM)
				model._vessel(model, Vector3.UP*.71, .10, .125, .27, "ae8051")
				model._vessel(model, Vector3.UP*.85, .105, .105, .01, "3a2418")
			_:
				# Незнакомую модель можно заметить и выбрать, пока она ещё в работе.
				body.layers = 1
