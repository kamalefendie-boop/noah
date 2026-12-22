extends RefCounted
## Метровые проходы внутри построек. Остальная часть стен остаётся сплошной.
## Свободные клетки мельницы по рядам Z, обе границы X включены.
const MILL_FLOOR := {
	93: Vector2i(54,54), # Северная дверь
	94: Vector2i(53,55), # Между завалом и мешками
	95: Vector2i(53,56),
	96: Vector2i(53,60),
	97: Vector2i(50,60),
	98: Vector2i(51,56), # К западу от жернова и лотка
	99: Vector2i(51,56),
	100: Vector2i(54,56),
	101: Vector2i(54,57), # Проход за колесом
}

## Свободные клетки шатра капитана: внутри столб, занавес, ложе и стол. Палатки строит
## CampGrid._pitch по рисунку.
const AISLES := {
	"captain_pavilion": [[58,83],[57,83],[56,83],[56,82],[56,81],[55,81],[54,81],[53,81]],
}
## По номеру места на стоянке находим палатку, номер подстилки и клетку для сна.
const BEDS := {
	"captain_tent": {0:["captain_pavilion",0,53,81]},
	"mercs_tent": {0:["squad_tent_2",1,64,79]},
	"yard": {4:["squad_tent_2",2,62,79]},
	"kitchen_tent": {3:["squad_tent_8",3,70,95]},
	"sivy_tent": {0:["sivy_tent",0,83,84], 2:["squad_tent_7",3,79,90]},
	"laska_tent": {0:["convoy_tent_1",0,93,88]},
	"whores_tent": {0:["convoy_tent_2",3,88,96], 1:["convoy_tent_2",1,89,94],
			2:["convoy_tent_2",0,90,94], 4:["convoy_tent_2",2,90,96]},
	"healer_tent": {1:["healer_tent",1,48,86]}
}
const HEARTH = preload("res://scenes/levels/paint_probe/hearth.gd")
# Индекс колоды и смещение вдоль неё. Свободный сектор у котла оставляем повару.
const SEATS := {
	1:[2,-.755], 2:[2,0.], 12:[2,.755], 8:[0,-.755], 13:[0,0.], 4:[0,.755],
	5:[1,-.755], 14:[1,0.], 6:[1,.755]
}


static func open_floor(id: String, x: int, y: int) -> bool:
	if id == "mill":
		if not MILL_FLOOR.has(y):
			return false
		var span: Vector2i = MILL_FLOOR[y]
		return x >= span.x and x <= span.y
	return AISLES.has(id) and [x,y] in AISLES[id]


## Клетки пола, где Ной внутри. Крыльцо и двор — не пол.
static func floor_of(id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell: Array in AISLES.get(id, []):
		out.append(Vector2i(cell[0], cell[1]))
	return out


## Клетки лежанок этой палатки: по ним людей укладывают спать, поэтому они всегда свободны.
static func beds_of(id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for slots: Dictionary in BEDS.values():
		for bed: Array in slots.values():
			if bed[0] == id:
				out.append(Vector2i(bed[2], bed[3]))
	return out


static func bedrooms(zones: Dictionary, routines: Dictionary) -> void:
	for code: String in ArcData.npc_codes():
		for row: Dictionary in routines.get(code, []):
			if row["do"] != "sleep":
				continue
			var bed: Array = BEDS.get(row.at, {}).get(row.spot, [])
			if bed.is_empty():
				World.data_errors.append("Для сна не назначена лежанка")
				continue
			var room: String = "bunk_" + str(bed[0])
			if not zones.has(room):
				zones[room] = {"label": "в палатке", "access": "allowed", "spots": [],
						"rect": [bed[2],bed[3],1,1]}
			var zone: Dictionary = zones[room]
			var rect := Rect2i(zone.rect[0], zone.rect[1], zone.rect[2], zone.rect[3])
			rect = rect.merge(Rect2i(bed[2],bed[3],1,1))
			zone.rect = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
			var spot := [bed[2],bed[3]]
			if spot not in zone.spots:
				zone.spots.append(spot)
			row.at = room
			row.spot = zone.spots.find(spot)
			row.erase("face")


static func bedding(stage: Node3D) -> Dictionary:
	var result := {}
	for slots: Dictionary in BEDS.values():
		for data: Array in slots.values():
			var tent: Node3D = stage.objects[data[0]]
			var anchor: Transform3D
			if data[0] == "captain_pavilion":
				anchor = tent.global_transform * Transform3D(Basis.IDENTITY, Vector3(-2,.53,-.84))
			else:
				var beds: Array[Node] = tent.interior.find_children("bed*", "MeshInstance3D", false, false)
				anchor = (beds[data[1]] as Node3D).global_transform
			result[Vector2i(data[2],data[3])] = anchor
	return result


static func seat(center: Vector2, spot: int) -> Transform3D:
	var slot: Array = SEATS[spot]
	var radial := Vector2.from_angle(HEARTH.BENCH_ANGLES[slot[0]])
	var p := center + radial * HEARTH.BENCH_DISTANCE + radial.orthogonal() * float(slot[1])
	return Transform3D(Basis(Vector3.UP, atan2(-radial.x, -radial.y)), Vector3(p.x,.52,p.y))
