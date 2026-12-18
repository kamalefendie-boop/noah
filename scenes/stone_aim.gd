class_name StoneAim
extends Node3D
## Прицел камня (#357; решение автора 18.12) — только показ: всё, кроме клеток, куда долетит камень,
## темнеет (одна плоскость над землёй с маской клеток), метка — куда камень упадёт при щелчке.

const SHADE: float = 0.55
const HEIGHT: float = 0.04
const MARK_COLOR: Color = Color(0.95, 0.78, 0.4, 0.9)

var _plane: MeshInstance3D
var _mark: MeshInstance3D
var _mat: ShaderMaterial
## Куда сейчас стоит метка (для тестов); нет — DeathMark.NO_CELL.
var landing: Vector2i = DeathMark.NO_CELL

const SHADER: String = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D mask : filter_nearest;
uniform vec2 map_size;
uniform float shade;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float open = texture(mask, world_pos.xz / map_size).r;
	ALBEDO = vec3(0.02, 0.02, 0.025);
	ALPHA = shade * (1.0 - open);
}
"""


func _init() -> void:
	visible = false
	var shader: Shader = Shader.new()
	shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	_plane = MeshInstance3D.new()
	_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plane.material_override = _mat
	add_child(_plane)
	_mark = MeshInstance3D.new()
	var ring: TorusMesh = TorusMesh.new()
	ring.inner_radius = 0.3
	ring.outer_radius = 0.42
	_mark.mesh = ring
	_mark.scale = Vector3(1.0, 0.15, 1.0)
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var gold: StandardMaterial3D = StandardMaterial3D.new()
	gold.albedo_color = MARK_COLOR
	gold.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark.material_override = gold
	add_child(_mark)


## Затемнить всё, кроме cells.
func show_cells(cells: Array[Vector2i]) -> void:
	var size: Vector2i = ArcData.map_size()
	var img: Image = Image.create(maxi(1, size.x), maxi(1, size.y), false, Image.FORMAT_R8)
	img.fill(Color.BLACK)
	for c: Vector2i in cells:
		if c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y:
			img.set_pixel(c.x, c.y, Color.WHITE)
	_mat.set_shader_parameter("mask", ImageTexture.create_from_image(img))
	_mat.set_shader_parameter("map_size", Vector2(size))
	_mat.set_shader_parameter("shade", SHADE)
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(size) + Vector2(40, 40)  # с запасом за краем карты
	_plane.mesh = plane
	_plane.position = Vector3(size.x * 0.5, HEIGHT, size.y * 0.5)
	show_landing(DeathMark.NO_CELL)
	visible = true


func show_landing(cell: Vector2i) -> void:
	landing = cell
	_mark.visible = cell != DeathMark.NO_CELL
	if _mark.visible:
		_mark.position = WorldView.cell_center(cell) + Vector3.UP * (HEIGHT + 0.02)


func hide_aim() -> void:
	visible = false
	landing = DeathMark.NO_CELL
