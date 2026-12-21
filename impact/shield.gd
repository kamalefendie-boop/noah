extends RefCounted
## Щит должен быть в руке и виден.
static func shield_of(receiver: Node3D) -> Node3D:
	if not is_instance_valid(receiver): return null
	var gear:=receiver.find_child("Equipment",true,false)
	if gear==null: return null
	var shield: Node3D=gear.get("offhand")
	return shield if is_instance_valid(shield) and shield.is_visible_in_tree() else null
