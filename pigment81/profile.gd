extends Node
const Maps = preload("res://pigment81/maps.gd")
func _enter_tree() -> void:
	Maps.users+=1
func _exit_tree() -> void:
	Maps.release()
