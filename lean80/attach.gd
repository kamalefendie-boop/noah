extends Node
## Уровни детализации в основном прохождении и на полигоне.
const Detail = preload("res://lean80/budget.gd")
var adjusted := false

func _enter_tree() -> void:
	if DisplayServer.get_name()!="headless":
		get_tree().node_added.connect(_added)

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_added):
		get_tree().node_added.disconnect(_added)

func _added(node:Node) -> void:
	if node.get_script() == preload("res://mezzotint/proof.gd") and get_parent().is_ancestor_of(node):
		_attach.call_deferred(node)

func _attach(layer:Node) -> void:
	if not is_instance_valid(layer) or not layer.is_inside_tree():return
	var model:=layer.get_parent() as Node3D
	var actor:=model.get_parent() as Node3D
	if actor==null or actor.has_node("CameraDetail"):return
	var lens:Camera3D=get_parent().call("camera")
	if not is_instance_valid(lens):return
	var view:Variant=layer
	for part:MeshInstance3D in view.parts:
		var key:=str(part.get_meta(&"etched",""))
		if key not in Detail.KEYS or not part.mesh.has_meta(&"woodcut_ready"):continue
		var mixer:=model.get_node_or_null("NoahAnim" if key=="noah" else "PersonAnim") as AnimationPlayer
		if mixer==null:continue
		var driver:=Detail.new()
		driver.name="CameraDetail"
		driver.setup(actor,part,key,mixer,lens)
		if not adjusted:
			for sun:DirectionalLight3D in get_parent().find_children("*","DirectionalLight3D",true,false):
				Detail.light(sun,lens)
			adjusted=true
		return
