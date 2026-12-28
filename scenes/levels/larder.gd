extends Node3D
## Припасы на кухне у котла (#715): то, что видно с высоты камеры из-под навеса. Оси — кухни: +X — к котлу,
## +Z — к реке. Всё стоит на клетках, которые навес уже занимает: проходы не меняются.
const Kit = preload("res://scenes/levels/prop_kit.gd")
## Под краем навеса тень.
const TONE: float = .86
## Вещь, место, поворот в градусах. Связки висят на балке навеса.
const PLACES: Array[Array] = [
	["turnip_crate", Vector3(1.20, 0., 1.00), 86.],
	["cabbage_basket", Vector3(1.16, 0., 1.55), 0.],
	["apple_basket", Vector3(1.34, 0., 2.05), 40.],
	["onion_braid", Vector3(1.58, 2.06, 2.02), 20.],
	["garlic_braid", Vector3(1.58, 2.06, 1.62), 0.],
	["bench", Vector3(1.00, 0., -2.28), 0.],
	["cheese", Vector3(.82, .42, -2.28), 150.],
	["sausage", Vector3(1.065, .42, -2.27), 60.],
	["lard", Vector3(1.25, .42, -2.28), 86.],
]


func furnish() -> void:
	for row: Array in PLACES:
		var part := Kit.make(row[0], TONE)
		add_child(part)
		part.position = row[1]
		part.rotation.y = deg_to_rad(row[2])
