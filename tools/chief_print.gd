extends SceneTree
## Пересборка пластины после изменения атласа вожака:
## godot --headless --script res://tools/chief_print.gd
## Цвет берём прямо из GLB. Текстуры рендера в headless могут быть заглушками.
const MODEL := "res://assets/characters/goblin_chief/goblin_chief_rigged.glb"
const TARGET := "res://intaglio/goblin_chief.res"
const SIZE := 2048

func _initialize() -> void:
	var src := _pigment()
	if src == null:
		quit(1)
		return
	var root_model: Node = load(MODEL).instantiate()
	var mesh: MeshInstance3D
	for part: MeshInstance3D in root_model.find_children("*", "MeshInstance3D", true, false):
		if part.skin and part.mesh.get_surface_count() == 3:
			mesh = part
			break
	if not mesh:
		root_model.free()
		quit(1)
		return
	var mask := _engrave(src, mesh.mesh.surface_get_arrays(0))
	root_model.free()
	mask.generate_mipmaps()
	var plate := ImageTexture.create_from_image(mask)
	plate.resource_name = "seam_r8"
	var err := ResourceSaver.save(plate, TARGET, ResourceSaver.FLAG_COMPRESS)
	print("Chief plate ", mask.get_size(), " ", error_string(err))
	quit(err)


func _pigment() -> Image:
	var f := FileAccess.open(MODEL, FileAccess.READ)
	f.seek(12)
	var length := f.get_32()
	f.get_32()
	var doc: Dictionary = JSON.parse_string(f.get_buffer(length).get_string_from_utf8())
	var material: int = doc.meshes[0].primitives[0].material
	var index: int = doc.materials[material].pbrMetallicRoughness.baseColorTexture.index
	var source: Dictionary = doc.images[doc.textures[index].source]
	var view: Dictionary = doc.bufferViews[source.bufferView]
	f.seek(f.get_position() + 8 + int(view.get("byteOffset", 0)))
	var src := Image.new()
	if src.load_jpg_from_buffer(f.get_buffer(view.byteLength)) != OK:
		return null
	src.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	src.convert(Image.FORMAT_L8)
	return src


func _blur(src: Image, side: int) -> PackedByteArray:
	var copy := src.duplicate() as Image
	copy.resize(side, side, Image.INTERPOLATE_BILINEAR)
	copy.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	return copy.get_data()


func _engrave(src: Image, data: Array) -> Image:
	var fine := src.get_data()
	var fold := _blur(src, SIZE / 4)
	var shade := _blur(src, SIZE / 12)
	var out := PackedByteArray()
	out.resize(SIZE * SIZE)
	out.fill(255)
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var xyz: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	# Внутри UV-треугольника работаем в координатах привязки. Штрихи
	# одной пряди совпадают и на разных островах развёртки.
	for j: int in range(0, faces.size(), 3):
		var a := faces[j]
		var b := faces[j+1]
		var c := faces[j+2]
		var p := uv[a] * SIZE
		var q := uv[b] * SIZE
		var r := uv[c] * SIZE
		var det := (q-p).cross(r-p)
		if absf(det) < .0001:
			continue
		var lo := p.min(q).min(r).floor().max(Vector2.ZERO)
		var hi := p.max(q).max(r).ceil().min(Vector2.ONE * SIZE)
		for y: int in range(int(lo.y), int(hi.y)):
			for x: int in range(int(lo.x), int(hi.x)):
				var d := Vector2(x+.5,y+.5)-p
				var u := d.cross(r-p)/det
				var v := (q-p).cross(d)/det
				if u < 0. or v < 0. or u+v > 1.:
					continue
				var k := y*SIZE+x
				var pos := xyz[a]*(1.-u-v)+xyz[b]*u+xyz[c]*v
				var groove := smoothstep(2., 32., float(fold[k]-fine[k]))
				var crease := smoothstep(6., 48., float(shade[k]-fine[k]))
				var pen := .52*groove+.25*crease
				if pos.z > .157 and pos.y > 1.29 and pos.y < 1.55 and absf(pos.x) < .145:
					# Губы, складки век и переносица. Оставляем свет на выпуклостях.
					pen = .84*groove+.18*crease
				elif pos.z < .045 and pos.y > .15 and absf(pos.x) < .47:
					var grain := sin(490.*pos.x + 127.*pos.z + 2.8*sin(25.*pos.y+17.*pos.x))
					pen += .48*smoothstep(.44,.95,grain)*smoothstep(-9.,18.,float(shade[k]-fine[k]))
				elif pos.y > .73 and pos.y < 1.27:
					pen += .18*crease
				out[k] = mini(out[k], roundi(255.*(1.-minf(pen,.93))))
	return Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_R8,out)
