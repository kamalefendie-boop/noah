class_name FigurePick
extends RefCounted
## Курсор в координатах того же viewport, в котором рисуется камера.
## Видимая поверхность выбирается на текущем кадре, без физики и записи в мир.

var cell: Vector2i = Vector2i(-1, -1)
var body: MeshInstance3D
var person: String = ""
var fallen: int = -1


func _init(camera: Camera3D, screen: Vector2, bodies: Array[MeshInstance3D]) -> void:
	var origin: Vector3 = camera.project_ray_origin(screen)
	var ray: Vector3 = camera.project_ray_normal(screen)
	var ground: Variant = Plane(Vector3.UP).intersects_ray(origin, ray)
	var nearest: float = INF
	if ground != null:
		var floor_hit: Vector3 = ground
		cell = Vector2i(floori(floor_hit.x), floori(floor_hit.z))
		nearest = origin.distance_squared_to(floor_hit)
	for candidate: MeshInstance3D in bodies:
		if not candidate.is_visible_in_tree():
			continue
		# Коробка только отсекает далёкие фигуры. Углы коробки и просветы
		# между людьми должны пропускать щелчок до земли.
		var local: Transform3D = candidate.global_transform.affine_inverse()
		var start: Vector3 = local * origin
		var dir: Vector3 = local.basis * ray
		if candidate.get_aabb().intersects_ray(start, dir) == null:
			continue
		var shape: TriangleMesh = candidate.mesh.generate_triangle_mesh()
		if shape == null:
			continue
		var hit: Dictionary = shape.intersect_ray(start, dir.normalized())
		if hit.is_empty():
			continue
		var point: Vector3 = candidate.global_transform * (hit["position"] as Vector3)
		var distance: float = origin.distance_squared_to(point)
		if distance < nearest:
			nearest = distance
			body = candidate
