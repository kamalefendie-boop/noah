extends RefCounted
## Для щелчка и подписи используем один и тот же луч WorldView.
## Участник затихшего боя может отсутствовать в списке мирных персонажей.


static func figure(view: WorldView, id: String) -> MeshInstance3D:
	var p: Dictionary = view._people.get(id, view._units.get(id, {}))
	return p.get("body")


static func person(view: WorldView, hit: FigurePick) -> String:
	if hit.person != "" or hit.body == null:
		return hit.person
	for group: Dictionary in [view._units, view._people]:
		for id: String in group:
			if group[id]["body"] == hit.body:
				return id
	return ""
