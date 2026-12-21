extends RefCounted
## Отпечатки живут на экземпляре GLB. Оружие другого бойца и исходный ресурс не меняются.
const INK = preload("res://impact/patina.gdshader")
const Shield = preload("res://impact/shield.gd")
const META := &"combat_print"
const BLADES := {
	"knife":Vector3(.080,.238,0.), "thrower":Vector3(.080,.238,0.),
	"hunter":Vector3(.093,.274,0.), "sword":Vector3(.145,.853,0.),
	"falchion":Vector3(.126,.66,0.), "spear":Vector3(1.084,1.382,0.),
	"heavy_axe":Vector3(.49,.672,.183), "axe":Vector3(.34,.51,.253)
}
const CUTS := 5

static func _layer(part: MeshInstance3D, local: Transform3D) -> ShaderMaterial:
	if part.has_meta(META): return part.get_meta(META)
	var ink := ShaderMaterial.new()
	ink.shader = INK
	ink.render_priority = 2
	ink.set_shader_parameter("item_space", local)
	for i: int in part.mesh.get_surface_count():
		var base := part.get_active_material(i)
		if base == null: continue
		# Сохраняем контур, выбор мышью, трафарет и отблеск метательного ножа.
		var copy := base.duplicate() as Material
		var tail := copy
		while tail.next_pass != null:
			tail.next_pass = tail.next_pass.duplicate() as Material
			tail = tail.next_pass
		tail.next_pass = ink
		part.set_surface_override_material(i,copy)
	part.set_meta(META,ink)
	return ink

static func _pieces(item: Node3D) -> Array[MeshInstance3D]:
	var results: Array[MeshInstance3D] = []
	if item is MeshInstance3D: results.append(item)
	for node: MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
		if node.mesh != null: results.append(node)
	return results

static func stain(item: Node3D, weapon: String) -> void:
	if not is_instance_valid(item) or not BLADES.has(weapon): return
	var strikes := mini(3,int(item.get_meta(&"red_hits",0))+1)
	item.set_meta(&"red_hits",strikes)
	for part: MeshInstance3D in _pieces(item):
		var ink := _layer(part,item.global_transform.affine_inverse()*part.global_transform)
		ink.set_shader_parameter("blade",BLADES[weapon])
		ink.set_shader_parameter("hits",float(strikes))

static func clean(item: Node3D) -> void:
	if not is_instance_valid(item) or not item.has_meta(&"red_hits"): return
	item.remove_meta(&"red_hits")
	for part: MeshInstance3D in _pieces(item):
		if part.has_meta(META):
			var ink: ShaderMaterial = part.get_meta(META)
			ink.set_shader_parameter("hits",0.)

static func scar(board: Node3D, point: Vector3, direction: Vector3, rim: bool, key: String) -> void:
	if not is_instance_valid(board): return
	var p := board.to_local(point)
	var axis := board.global_basis.inverse()*direction
	var n := int(board.get_meta(&"chip_count",0))
	var angle := atan2(axis.y,axis.x) if Vector2(axis.x,axis.y).length() > .12 else .86
	angle += (float(key.hash()%17)-8.)*.047 + float(n%3)*.51
	var cut := Vector4(p.x,p.y,angle,(-1. if rim else 1.)*(.126 + .014*float(n%3)))
	board.set_meta(&"chip_count",n+1)
	for part: MeshInstance3D in _pieces(board):
		var ink := _layer(part,board.global_transform.affine_inverse()*part.global_transform)
		ink.set_shader_parameter("board",true)
		ink.set_shader_parameter("cut"+str(n%CUTS),cut)

static func strike(gear: Node, victim: Node3D, weapon: String, hit: Dictionary, key: String) -> void:
	if hit.surface == "blood" and is_instance_valid(gear):
		stain(gear.get("main"),weapon)
	elif hit.surface in ["wood","rim"]:
		var tangent: Vector3 = hit.stroke
		scar(Shield.shield_of(victim),hit.point,tangent,hit.surface=="rim",key)
