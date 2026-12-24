extends GutTest
## Последний взгляд Ноя (#598): люди — тени для камеры глаз, удар о землю, пальцы. Всё — только показ:
## главный вид прежний, после показа слои возвращаются.

const Sight = preload("res://scenes/last_sight.gd")


func _figure(parent: Node3D) -> MeshInstance3D:
	var sk: Skeleton3D = Skeleton3D.new()
	parent.add_child(sk)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	(body.mesh as BoxMesh).material = StandardMaterial3D.new()
	sk.add_child(body)
	return body


func test_people_become_shadows_only_for_the_eyes() -> void:
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	var who: Node3D = Node3D.new()
	root.add_child(who)
	var body: MeshInstance3D = _figure(who)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.mesh = PlaneMesh.new()
	who.add_child(ring)
	var far: Node3D = Node3D.new()
	root.add_child(far)
	far.position = Vector3(Sight.NEAR_PEOPLE + 3.0, 0.0, 0.0)
	var distant: MeshInstance3D = _figure(far)
	var sight: LastSight = Sight.new()
	sight.begin(root, Vector3.ZERO, {}, [who, far])
	var dark: int = 1 << (WorldView.DARK_LAYER - 1)
	assert_eq(body.layers, dark, "обычную модель глаза не видят")
	assert_eq(ring.layers, dark, "и кольцо под ногами")
	assert_eq(distant.layers, 1, "далёких не трогаем: они в тумане")
	assert_eq(body.get_child_count(), 1, "вместо неё — тень")
	assert_eq(ring.get_child_count(), 0, "у кольца тени нет")
	var copy: MeshInstance3D = body.get_child(0)
	assert_eq(copy.layers, 1 << (Sight.EYE_LAYER - 1), "тень — только на слое глаз")
	assert_eq((copy.get_active_material(0) as ShaderMaterial).shader, Sight.SHADE)
	sight.update(Sight.THUD, false)
	sight.clear()
	assert_eq([body.layers, ring.layers], [1, 1], "после показа всё как было")


func test_the_ground_hits_once_and_the_eyes_open_again() -> void:
	assert_eq(Sight.thud(Sight.THUD - 0.01), Vector3.ZERO, "до земли толчка нет")
	assert_lt(Sight.thud(Sight.THUD).x, -5.0, "толчок резкий")
	assert_lt(Sight.thud(Sight.THUD + 0.6).length(), 0.2, "и быстро гаснет")
	assert_eq(Sight.shut(Sight.THUD - 0.1), 0.0)
	assert_eq(Sight.shut(Sight.THUD + Sight.SHUT), 1.0, "глаза закрылись")
	assert_eq(Sight.shut(Sight.THUD + Sight.OPEN), 0.0, "и открылись")
	var eye: Node3D = Node3D.new()
	add_child_autofree(eye)
	eye.position.y = 0.1
	Sight.jolt(eye, Sight.THUD, 0.0)
	assert_gte(eye.position.y, 0.079, "глаза не уходят под землю")


func test_fingers_grip_twitch_and_let_go() -> void:
	var land: float = Sight.THUD
	assert_eq(LastSightHand.clench(land), 0.0, "в падении рука как в анимации")
	assert_almost_eq(LastSightHand.clench(land + 0.15), LastSightHand.GRIP, 0.001, "хватка")
	assert_almost_eq(LastSightHand.clench(land + 0.415), LastSightHand.TWITCH, 0.001, "слабый рывок")
	assert_eq(LastSightHand.clench(land + 0.6), 0.0, "разжались насовсем")


func test_every_blow_in_the_list_exists() -> void:
	for weapon: String in Sight.BLOWS:
		var clip: String = Sight.BLOWS[weapon]
		assert_true(WorldView.Motion.library().has_animation(clip) or clip == WorldView.Motion.PUNCH, weapon)


## Ударив, убийца стоит, где стоял, и без рывка возвращается в стойку: дышит, а не замирает (#617).
func test_the_killer_eases_back_into_his_stance() -> void:
	var root: Node3D = Node3D.new()
	add_child_autofree(root)
	var node: Node3D = Node3D.new()
	root.add_child(node)
	var fighter: PersonFigure = PersonFigure.new()
	assert_true(fighter.build_model(node, "goblin"))
	node.position = Vector3(1.2, 0.0, 0.0)
	var sight: LastSight = Sight.new()
	sight.begin(root, Vector3.ZERO, {"node": node, "figure": fighter}, [node], "blade")
	var mixer: AnimationPlayer = fighter._anim
	assert_eq(sight._blade, mixer, "бьёт")
	var hand: int = fighter.skeleton.find_bone("RightHand")
	var was: Vector3 = Vector3.INF
	var before: String = ""
	for i: int in 90:
		sight.update(0.02 * float(i), false, Vector3.UP, 0.14)
		var at: Vector3 = fighter.skeleton.get_bone_global_pose(hand).origin
		if before != "" and mixer.current_animation != before:
			assert_lt(at.distance_to(was), 0.08, "переход в стойку плавный")
		before = mixer.current_animation
		was = at
	assert_eq(node.position, Vector3(1.2, 0.0, 0.0), "к упавшему не подходит")
	assert_eq(mixer.current_animation, sight._guard, "вернулся в стойку")
	assert_true(mixer.is_playing())
	sight.clear()
	assert_eq(mixer.callback_mode_process, AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE)
