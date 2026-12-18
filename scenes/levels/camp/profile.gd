extends RefCounted
const Shell = preload("res://scenes/levels/tent/shell.gd")
## Координаты и размеры задаёт только camp_layout.json.
const STYLES: String = "res://scenes/levels/camp/tent_styles.json"
var styles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(STYLES))


func apply(tent: Shell, row: Dictionary, fire: Vector3, layer: int) -> String:
	var key: String = row.id
	var door: float = 1. if tent.to_local(fire).x >= 0. else -1.
	var style: Dictionary = styles.get(key,{})
	var color: Array = style.get("tint",[1.,1.,1.])
	tent.configure(Vector3(row["size"][0],row.height,row["size"][1]),door,layer,
		key,int(style.get("beds",5)),Vector3(color[0],color[1],color[2]),style.get("clean",false))
	if key.begins_with("squad_tent_"):
		return "Отряд " + key.get_slice("_",2)
	return style.get("label",row.name)
