extends Node3D
## Локальная примерка костюмов и оружия. Запускается отдельно от симуляции мира.

const Equipment = preload("res://scenes/cast_equipment.gd")
const BeltKnives = preload("res://scenes/cast_knives.gd")
const Cloth = preload("res://scenes/cast_cloth.gd")
const Pose = preload("res://scenes/cast_pose.gd")
const Scavenger = preload("res://scenes/cast_scavenger.gd")
const DIRECTORY: String = "res://assets/characters/"
const LOADOUTS: Dictionary = {
	"archer": ["bow", "shooting_arrow"],
	"goblin_archer": ["shortbow", "shooting_arrow"],
	"goblin": ["", "walk"],
	"goblin_chief": ["falchion", "pro_melee_axe_pack_standing_melee_attack_horizontal"],
	"goblin_scavenger": ["", "skill/crawl"],
	"knight": ["sword", "lite_sword_and_shield_pack_sword_and_shield_attack_4"],
	"horst": ["sword", "pro_melee_axe_pack_standing_melee_attack_horizontal"],
	"sivy": ["heavy_axe", "pro_melee_axe_pack_standing_melee_attack_downward"],
	"beggar": ["axe", "pro_melee_axe_pack_standing_melee_attack_horizontal"],
	"noah": ["thrower", "idle"],
	"spearman": ["spear", "bayonet_stab"],
	"yon": ["hunter", "pro_melee_axe_pack_standing_idle"],
	"shchuka": ["thrower", "pro_melee_axe_pack_standing_idle"],
	"matilda": ["", "pro_melee_axe_pack_crouch_to_standing_idle"],
}
var catalog: Array = []
var slot: int = 0
var actor: Node3D
var skeleton: Skeleton3D
var mixer: AnimationPlayer
var equipment: Equipment
var scavenger: Scavenger
var inspect_left: bool = false
var camera: Camera3D = Camera3D.new()
var title: Label = Label.new()
var close_up: bool = false
var clock: float = 0.0
var paused: bool = false
var yaw: float = 0.8
var stock: AnimationLibrary


func _ready() -> void:
	catalog = JSON.parse_string(FileAccess.get_file_as_string(DIRECTORY + "models.json"))
	stock = load("res://assets/anim/reserve/mixamo.res") as AnimationLibrary
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("28231e")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("e2d5cb")
	camera.environment.ambient_light_energy = 0.64
	add_child(camera)
	camera.make_current()
	for x: float in [-40.0, 130.0]:
		var lamp: DirectionalLight3D = DirectionalLight3D.new()
		lamp.rotation_degrees = Vector3(-37.0, x, 0.0)
		lamp.light_color = Color("ffdeaf") if x < 0 else Color("deeaff")
		lamp.light_energy = 1.5 if x < 0 else 0.85
		add_child(lamp)
	var canvas: CanvasLayer = CanvasLayer.new()
	add_child(canvas)
	canvas.add_child(title)
	title.position = Vector2(26.0, 18.0)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color("ffe6be"))
	for i: int in catalog.size():
		if str(catalog[i]["file"]).get_base_dir() == "archer":
			show_model(i)
			break


func show_model(index: int) -> void:
	if actor != null:
		actor.free()
	slot = posmod(index, catalog.size())
	var path: String = catalog[slot]["file"]
	var key: String = path.get_base_dir()
	var outfit: Array = LOADOUTS.get(key, ["", ""])
	actor = (load(DIRECTORY + path) as PackedScene).instantiate() as Node3D
	add_child(actor)
	skeleton = actor.get_node("%GeneralSkeleton") as Skeleton3D
	skeleton.add_child(Cloth.new())
	mixer = AnimationPlayer.new()
	actor.add_child(mixer)
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	mixer.add_animation_library(&"", load("res://assets/anim/humanoid/humanoid.tres") as AnimationLibrary)
	mixer.add_animation_library(&"stock", stock)
	equipment = null
	scavenger = null
	inspect_left = false
	if key == "goblin_scavenger":
		scavenger = Scavenger.new()
		skeleton.add_child(scavenger)
		scavenger.setup(skeleton, mixer)
	elif outfit[0] != "":
		equipment = Equipment.new()
		skeleton.add_child(equipment)
		equipment.equip(mixer, outfit[0], key == "knight")
		inspect_left = equipment.is_bow()
	else:
		skeleton.add_child(Pose.new())
	if key == "noah":
		var belt: BeltKnives = BeltKnives.new()
		skeleton.add_child(belt)
		belt.display(2)
	var motion: String = "walk" if outfit[1] == "" else str(outfit[1])
	mixer.play(motion if mixer.has_animation(motion) else "stock/" + motion)
	title.text = "%s   ·   %d / %d\n← →   модель      ↑ ↓   поворот      Tab   кисть      Пробел   пауза" % [catalog[slot]["name"], slot + 1, catalog.size()]
	title.text += "      F   сменить руку"
	if scavenger != null:
		title.text += "\n1   ползание      2   бросок камня      3   наскок"
	clock = 0.0
	_process(0.0)


func _process(delta: float) -> void:
	if not is_instance_valid(mixer):
		return
	if not paused:
		clock += delta
	var length: float = mixer.current_animation_length
	var t: float = fposmod(clock, length)
	if mixer.current_animation.ends_with("crouch_to_standing_idle"):
		t = pingpong(clock, length)
	if scavenger != null:
		scavenger.sample(t)
	elif mixer.current_animation.contains("_attack_") or mixer.current_animation.ends_with("bayonet_stab"):
		Equipment.combat_pose(mixer, skeleton, clock)
	else:
		mixer.seek(t, true)
	actor.rotation.y = yaw
	var focus: Vector3 = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin)
	focus.y = 0.9
	if mixer.current_animation == Scavenger.CLIPS[0]:
		focus.y = 0.45
	if close_up:
		var hand: String = "Left" if inspect_left else "Right"
		focus = skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(hand + "MiddleProximal")).origin)
	camera.size = 0.65 if close_up else 3.2
	camera.rotation_degrees.x = -20.0 if close_up else -40.0
	camera.position = focus + camera.basis.z * 6.0


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_LEFT: show_model(slot - 1)
			KEY_RIGHT: show_model(slot + 1)
			KEY_UP: yaw += 0.2
			KEY_DOWN: yaw -= 0.2
			KEY_TAB: close_up = not close_up
			KEY_F: inspect_left = not inspect_left
			KEY_1, KEY_2, KEY_3:
				if scavenger != null:
					mixer.play(Scavenger.CLIPS[event.keycode - KEY_1])
					clock = 0.0
			KEY_SPACE: paused = not paused

