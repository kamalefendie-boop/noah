extends Node3D
## Рабочее место Хильды в её палатке по концепту env_48: травы на верёвке, козлы со склянками и
## инструментом, стол для раненых. Оси — палатки: вход на +X, лежанки у дальней длинной стены (−Z).
## Пол, где можно стоять, не занят; под закрытым скатом всё ниже ткани.
const Kit = preload("res://scenes/levels/prop_kit.gd")
const TONE: float = .68
## Вещь, место у опоры, поворот в градусах.
const PLACES: Array[Array] = [
	["healer_shelf", Vector3(-1.75, 0., -.20), 90.],
	["herb_line", Vector3(-1.90, 1.55, .0), 90.],
	["healer_table", Vector3(-.22, 0., 1.26), 180.],
	["basin", Vector3(-.40, 0., 1.27), 0.],
	["bucket", Vector3(.02, 0., 1.29), 35.],
	["stool", Vector3(.62, 0., 1.22), 20.],
]


func furnish(layer: int) -> void:
	for row: Array in PLACES:
		var part := Kit.make(row[0], TONE)
		add_child(part)
		part.position = row[1]
		part.rotation.y = deg_to_rad(row[2])
		part.layers = layer
