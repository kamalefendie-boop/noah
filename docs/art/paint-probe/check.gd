extends SceneTree

const ROOT: String = "res://docs/art/paint-probe/"
const W: int = 1536
const H: int = 1024


func _read(key: String) -> Image:
	var img: Image = Image.load_from_file(ROOT+key+".png")
	assert(img.get_size()==Vector2i(W,H))
	img.convert(Image.FORMAT_RGBA8)
	return img


func _check(a: PackedByteArray,b: PackedByteArray,label: String) -> void:
	var worst: int = 0
	var at: Vector2i
	var bad: int = 0
	var counts: PackedInt32Array = []
	counts.resize(30)
	for n: int in a.size():
		if not a[n] or b[n]:
			continue
		var x: int = n%W
		var y: int = floori(float(n)/W)
		var best: int = 900
		for r: int in range(1,30):
			if r*r>=best:
				break
			for j: int in range(-r,r+1):
				for off: Vector2i in [Vector2i(j,r),Vector2i(j,-r),Vector2i(r,j),Vector2i(-r,j)]:
					if x+off.x>=0 and x+off.x<W and y+off.y>=0 and y+off.y<H and b[n+off.x+off.y*W]:
						best = mini(best,r*r+j*j)
		counts[mini(29,ceili(sqrt(best)))] += 1
		if best>36:
			bad+=1
		if best>worst:
			worst = best
			at = Vector2i(x,y)
	print(label," max ",sqrt(worst)," at ",at," >6 ",bad," hist ",counts)


func _initialize() -> void:
	var ids: Image = _read("ids")
	var ink: Image = _read("ink-source")
	var ground: Image = _read("ground")
	var mask: PackedByteArray = []
	var drawn: PackedByteArray = []
	mask.resize(W*H)
	drawn.resize(W*H)
	for y: int in H:
		for x: int in W:
			var c: Color = ink.get_pixel(x,y)
			var m: Color = ids.get_pixel(x,y)
			mask[y*W+x] = int(m.r+m.g+m.b>.7)
			drawn[y*W+x] = int(c.g8<91 or c.r8>c.g8+1 or c.b8<86)
	_check(mask,drawn,"3D -> ink")
	_check(drawn,mask,"ink -> 3D")
	var check: Image = ink.duplicate()
	var layer: Image = Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
	var parts: Array[Image] = []
	for index: int in 3:
		parts.append(Image.create_empty(W,H,false,Image.FORMAT_RGBA8))
	for y: int in H:
		for x: int in W:
			var n: int = y*W+x
			var m: Color = ids.get_pixel(x,y).srgb_to_linear()
			var coverage: float = minf(1.,m.r+m.g+m.b)
			if coverage<.01:
				continue
			var edge: bool = false
			for off: int in [-1,1,-W,W]:
				if n+off>=0 and n+off<W*H and mask[n]!=mask[n+off]:
					edge = true
			if edge and mask[n]:
				check.set_pixel(x,y,Color("3dfaf0"))
			if not drawn[n]:
				continue
			var c: Color = ink.get_pixel(x,y)
			if c.g8>c.r8:
				c = Color("221811")
			if edge:
				c = c.lerp(Color("100c09"),.78)
			c.a = coverage
			layer.set_pixel(x,y,c)
			for i: int in 3:
				if m[i]>.01:
					c.a = m[i]
					parts[i].set_pixel(x,y,c)
	for i: int in 3:
		parts[i].save_png(ROOT+["cart_3","cheval_2","cart_2"][i]+".png")
	layer.save_png(ROOT+"objects.png")
	ground.blend_rect(layer,Rect2i(0,0,W,H),Vector2i.ZERO)
	ground.save_png(ROOT+"preview.png")
	check.save_png(ROOT+"check.png")
	quit()
