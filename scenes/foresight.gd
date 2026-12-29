extends Node3D
## Подсказка во время уже предложенного уворота и короткий акцент на главной дорожке.
## Состояние боя, скорость показа и момент ответа игрока остаются прежними.
const Gear = preload("res://scenes/cast_equipment.gd")
const Motion = preload("res://scenes/combat_motion.gd")
const Tint = preload("res://scenes/foreseen.gdshader")
const Focus = preload("res://scenes/duel_focus.gdshader")
const Impression = preload("res://scenes/strike_print.gd")
var _paper: ColorRect
var _shade: ShaderMaterial
var _print: Impression
var _fill: OmniLight3D
var _asked: Dictionary = {}
var _shadow: Node3D
var _copy: PersonFigure
var _take: Motion
var _wash: ShaderMaterial
var _gold: ShaderMaterial
var _source: Node3D
var _target: Node3D
var _weight := 0.0
var _memory := 0.0
var _shock := 0.0


## Это не прогноз ИИ. Смотрим только открытый игроку удар до ответа и до learn().
static func remembered(c: Dictionary, uid: String) -> bool:
	if c.is_empty() or c.get("phase") != CombatDodge.PHASE or uid.is_empty():
		return false
	if c.get("blow", {}).get("by") != uid or not c.get("units", {}).has(uid):
		return false
	if c.units[uid].ai == "ranged" or not Combat.active(c, uid) or not Combat.active(c, Combat.NOAH):
		return false
	return CombatDodge.known(c, uid) and not CombatSmoke.inside(c, uid)


static func in_focus(lane: Motion) -> bool:
	if lane.event.get("k") != "hit" or lane.event.get("at_hit", false) or lane.contact <= 0.0:
		return false
	if lane.event.get("fx") == "push" or (lane.event.get("who") != Combat.NOAH and lane.event.get("target") != Combat.NOAH):
		return false
	return _seen(lane.attacker) and _seen(lane.victim)


static func _seen(body: Variant) -> bool:
	# После выхода из боя фигура могла освободиться до окончания затухания.
	if not is_instance_valid(body) or not body is Node3D:
		return false
	return (body as Node3D).is_visible_in_tree() and not (body as Node3D).is_queued_for_deletion()


func _canvas() -> void:
	if _paper != null:
		return
	_paper = ColorRect.new()
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade = ShaderMaterial.new()
	_shade.shader = Focus
	_paper.material = _shade
	_paper.z_index = -8
	add_child(_paper)
	_print = Impression.new()
	_print.z_index = -7
	add_child(_print)
	# Отблеск на короткой дистанции. Тени и окружающий свет не перестраиваются.
	_fill = OmniLight3D.new()
	_fill.hide()
	_fill.shadow_enabled = false
	_fill.omni_range = 2.7
	_fill.light_specular = .12
	add_child(_fill)


func _drop() -> void:
	if is_instance_valid(_shadow):
		_shadow.hide()
		_shadow.queue_free()
	_shadow = null
	_take = null
	_copy = null
	_wash = null
	_gold = null


func clear() -> void:
	_drop()
	_asked = {}
	_source = null
	_target = null
	_shock = 0.0
	_memory = 0.0
	_weight = 0.0
	if _paper != null:
		_paper.hide()
		_print.clear()
		_fill.hide()


## Для полупрозрачного отпечатка нужны только готовая геометрия и движение.
## Отдельный скелет читает те же меши и записи. Ткани, раны, падение, материалы
## и повторное чтение GLB на каждое появление ему не нужны.
func _borrow(original: PersonFigure) -> bool:
	var live := original.skeleton
	if not is_instance_valid(live) or original._anim == null:
		return false
	_copy.model = _shadow
	_copy._node = _shadow
	_copy._key = original._key
	_copy._style = original._style
	var rig := Skeleton3D.new()
	rig.name = "GeneralSkeleton"
	rig.transform = original._node.global_transform.affine_inverse() * live.global_transform
	_shadow.add_child(rig)
	rig.owner = _shadow
	rig.unique_name_in_owner = true
	rig.motion_scale = live.motion_scale
	_copy.skeleton = rig
	for i: int in live.get_bone_count():
		rig.add_bone(live.get_bone_name(i))
	for i: int in live.get_bone_count():
		rig.set_bone_parent(i, live.get_bone_parent(i))
		rig.set_bone_rest(i, live.get_bone_rest(i))
		rig.set_bone_pose_position(i, live.get_bone_pose_position(i))
		rig.set_bone_pose_rotation(i, live.get_bone_pose_rotation(i))
		rig.set_bone_pose_scale(i, live.get_bone_pose_scale(i))
	var count := 0
	for part: MeshInstance3D in original.model.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.skin == null or not part.is_visible_in_tree() or part.get_node_or_null(part.skeleton) != live:
			continue
		var surface := MeshInstance3D.new()
		surface.mesh = part.mesh
		surface.skin = part.skin
		surface.transform = live.global_transform.affine_inverse() * part.global_transform
		surface.skeleton = ^".."
		rig.add_child(surface)
		count += 1
	if count == 0:
		return false
	var mixer := AnimationPlayer.new()
	_shadow.add_child(mixer)
	_copy._anim = mixer
	mixer.set_meta(&"cast_style", original._anim.get_meta(&"cast_style", original._style))
	for lib: StringName in [&"", &"fight", &"arms"]:
		if original._anim.has_animation_library(lib):
			mixer.add_animation_library(lib, original._anim.get_animation_library(lib))
	var worn := original.equipment
	if worn == null:
		return true
	var gear := Gear.new()
	_copy.equipment = gear
	gear.name = "Equipment"
	gear.player = mixer
	gear.weapon = worn.weapon
	gear.palm_factor = worn.palm_factor
	gear.item_scale = worn.item_scale
	gear.grip = worn.grip
	gear._poses = worn._poses
	gear._targets = worn._targets
	rig.add_child(gear)
	gear.main = _copy_item(gear, worn.main)
	if worn.offhand != null:
		gear.offhand = _copy_item(gear, worn.offhand)
	return true


static func _copy_item(holder: Gear, item: Node3D) -> Node3D:
	var part := Node3D.new()
	holder.add_child(part)
	var parts := item.find_children("*", "MeshInstance3D", true, false)
	if item is MeshInstance3D:
		parts.append(item)
	for mesh: MeshInstance3D in parts:
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.transform = item.global_transform.affine_inverse() * mesh.global_transform
		part.add_child(copy)
	return part


func _project(view: WorldView, uid: String, target: String) -> void:
	var data := Motion.entry(view, uid)
	var original := data.get("figure") as PersonFigure
	var body := data.get("node") as Node3D
	var other := Motion.entry(view, target).get("node") as Node3D
	if original == null or original.civilian or not _seen(body) or not _seen(other):
		return
	if not Combat.noah_sees(uid) or (target != Combat.NOAH and not Combat.noah_sees(target)):
		return
	if original.equipment != null and (original.equipment.is_bow() or not is_instance_valid(original.equipment.main)):
		return
	if data.has("sight_fade") or body.global_position.is_equal_approx(other.global_position):
		return
	_shadow = Node3D.new()
	_shadow.name = "ForeseenStrike"
	add_child(_shadow)
	_shadow.global_transform = body.global_transform
	_shadow.look_at(other.global_position, Vector3.UP, true)
	_copy = PersonFigure.new()
	if not _borrow(original):
		_drop()
		return
	var armed := _copy.equipment != null
	Motion.ready(_copy._anim, false, _copy.equipment.weapon if armed else "")
	_copy._anim.advance(.26)
	if original._anim.current_animation == _copy._anim.current_animation:
		_copy._anim.seek(original._anim.current_animation_position, true)
	_copy._anim.set_meta(&"last_attack", original._anim.get_meta(&"last_attack", ""))
	_wash = ShaderMaterial.new()
	_wash.shader = Tint
	_wash.render_priority = 7
	_gold = _wash.duplicate() as ShaderMaterial
	_gold.set_shader_parameter("steel", true)
	_gold.render_priority = 8
	for mesh: MeshInstance3D in _shadow.find_children("*", "MeshInstance3D", true, false):
		var blade := armed and (_copy.equipment.main == mesh or _copy.equipment.main.is_ancestor_of(mesh))
		mesh.material_override = _gold if blade else _wash
		mesh.material_overlay = null
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.layers = 1 << (WorldView.DARK_LAYER - 1)
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_source = body
	_target = other
	_take = Motion.new()
	_take.attacker = _shadow
	_take.victim = other
	_take.start = body.position
	_take.finish = body.position
	_take.yaw = _shadow.rotation.y
	_take.event = {"k":"hit", "who":uid, "target":target, "fx":""}
	_take.start_strike(view, _take.event, uid, {"node":_shadow, "figure":_copy})
	if _take.contact <= 0.0:
		_drop()


func _advance_memory(view: WorldView, dt: float) -> float:
	var c := WorldState.combat
	if not CombatDodge.is_asking() or view.is_playing():
		if not _asked.is_empty():
			_asked = {}
			_drop()
		return 0.0
	var uid := CombatDodge.striker()
	if not is_same(_asked, c.blow):
		_drop()
		_asked = c.blow
		if remembered(c, uid):
			_project(view, uid, CombatDodge.target_of(c))
	if _take == null:
		return 0.0
	var target := CombatDodge.target_of(c)
	if not _seen(_source) or not _seen(_target) or not remembered(c, uid) or not Combat.noah_sees(uid) \
			or (target != Combat.NOAH and not Combat.noah_sees(target)):
		_drop()
		return 0.0
	_take.elapsed += dt
	var t := _take.elapsed
	var dissolve := smoothstep(_take.contact + .045, _take.contact + .36, t)
	if dissolve >= 1.0:
		_drop()
		return 0.0
	var opacity := smoothstep(0.0, .145, t) * (1.0 - dissolve)
	for color: ShaderMaterial in [_wash, _gold]:
		color.set_shader_parameter("density", opacity)
		color.set_shader_parameter("release", dissolve)
	return opacity


func impact(lane: Motion, point: Vector3, metal: bool) -> void:
	if not in_focus(lane) or Settings.calm_flashback_on():
		return
	_canvas()
	_shock = 1.0
	_print.begin(point, lane.attacker.global_position, metal)


func advance(view: WorldView, dt: float) -> void:
	if _weight <= 0.0 and _shock <= 0.0 and _asked.is_empty() and view.motion.event.is_empty() and not CombatDodge.is_asking():
		return
	if view.held or view.history_open or Clock.menu_open or Replay.active:
		clear()
		return
	var recollection := _advance_memory(view, dt)
	var lane: Motion = view.motion
	var strength := recollection * .39
	if in_focus(lane):
		_source = lane.attacker
		_target = lane.victim
		var relative := lane.elapsed - lane.contact
		var before := minf(.52, lane.contact)
		var onset := smoothstep(-before, -.06*before, relative)
		strength = .52 * onset * (1.0 - smoothstep(.045, .42, relative))
	if strength <= 0.0 and _weight <= 0.0 and _shock <= 0.0:
		return
	var cam := get_viewport().get_camera_3d()
	if not _seen(_source) or not _seen(_target) or cam == null or not cam.is_inside_tree():
		clear()
		return
	_canvas()
	var calm := Settings.calm_flashback_on()
	_weight = move_toward(_weight, strength * (.56 if calm else 1.0), dt * 3.4)
	_memory = move_toward(_memory, 1.0 if recollection > 0.0 else 0.0, dt * 6.0)
	var area := get_viewport().get_visible_rect().size
	_fill.visible = _weight > .002 and not calm
	if _fill.visible:
		var between := _source.global_position.lerp(_target.global_position, .54)
		_fill.global_position = between + Vector3.UP*1.19 + cam.global_basis.z*.85
		_fill.light_color = Color("ffddad").lerp(Color("99d7c9"), _memory)
		_fill.light_energy = _weight * (.48 if Clock.is_daylight(WorldState.step) else 1.04) + .16 * _shock
	_paper.visible = _weight > .001
	if _paper.visible:
		_shade.set_shader_parameter("first", cam.unproject_position(_source.global_position + Vector3.UP*.87)/area)
		_shade.set_shader_parameter("second", cam.unproject_position(_target.global_position + Vector3.UP*.87)/area)
		_shade.set_shader_parameter("span", cam.size)
		_shade.set_shader_parameter("weight", _weight)
		_shade.set_shader_parameter("memory", _memory)
		_shade.set_shader_parameter("shock", _shock)
	if _shock > 0.0:
		_shock = maxf(0.0, _shock - dt / .24)
		_print.advance(cam, _shock)
