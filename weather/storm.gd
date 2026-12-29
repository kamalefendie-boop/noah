extends RefCounted
## Время фронта берётся из мира. Ускоренная перемотка не даёт серии вспышек.
const SCALE := 6
const HEIGHT := 8.
const Shell := preload("res://scenes/levels/tent/shell.gd")
const Building := preload("res://scenes/levels/mill/building_cutaway.gd")


static func pulse(t: float, sky: Vector4, speed: int, calm: bool) -> Vector4:
	var storm := smoothstep(.60,.90,sky.y)*smoothstep(.57,.84,sky.x)
	if storm <= 0.:
		return Vector4.ZERO
	var n := floorf(t/16.)
	var u := fposmod(t,16.) - (6.5+3.1*sin(n*4.19))
	var gust := smoothstep(-2.2,-.32,u)*(1.-smoothstep(.13,2.42,u))
	var flash := smoothstep(-.099,.038,u)*(1.-smoothstep(.048,.64,u))
	if speed != 1 or calm:
		flash = 0.
	return Vector4(storm,storm*gust,storm*flash,sin(n*1.89))


## R — высота кровли, G — высота, с которой срывается вода за краем.
## В проломе мельницы не рисуем сплошной скат.
static func profile(id: String, p: Vector2, half_size: Vector2, peak: float) -> Vector2:
	var d := p.abs()-half_size
	var drop := 0.
	var height := 0.
	match id:
		"captain_pavilion":
			var r := p.length()
			if r <= 3.53:
				height = lerpf(4.42,2.35,r/3.53)
			elif r < 3.84:
				drop = 2.35
		"cart_1","cart_4":
			if absf(p.x) <= 1.79:
				if absf(p.y) <= .64:
					height = 1.092+.61*sqrt(maxf(0.,1.-pow(p.y/.64,2.)))
				elif absf(p.y) < .91:
					drop = 1.092
		"kitchen":
			if d.y < .16:
				if d.x < .12:
					height = peak+.09-.13*p.x
				elif p.x > 0. and d.x < .45:
					drop = peak-.18
		"mill":
			var across := p.x+half_size.x
			var roof := p.y < 0. and across < 10.4 and across > -.2
			var reach := half_size.y+.4
			if roof:
				reach *= clampf(1.03-maxf(0.,across-4.5)*.096,.35,1.)
			elif across > -.2 and across < 2.8:
				reach *= .5-.124*across
			else:
				return Vector2.ZERO
			var rim := peak-.034*across-.64*minf(reach,absf(p.y))
			if absf(p.y) < reach:
				height = rim
			elif absf(p.y) < reach+.28:
				drop = rim
		_:
			if d.x <= 0.:
				if d.y <= 0.:
					height = lerpf(peak,Shell.LOW,absf(p.y)/half_size.y)
				elif d.y < .31:
					drop = Shell.LOW
	return Vector2(height,drop)


static func roofs(objects: Dictionary, extent: Vector2i) -> Image:
	var img := Image.create_empty(extent.x*SCALE,extent.y*SCALE,false,Image.FORMAT_RG8)
	for id: String in objects:
		var node: Node3D = objects[id]
		if not node.visible:
			continue
		var size: Vector2
		var top: float
		if node is Shell:
			size = Vector2(node.half_length,node.half_width)
			top = node.peak
		elif node is Building and id in ["mill","kitchen","captain_pavilion","cart_1","cart_4"]:
			size = node.extent
			top = node.peak
		else:
			continue
		var mid := Vector2(node.position.x,node.position.z)
		var rad := size.length()+.64
		var corner := Vector2i((mid-Vector2.ONE*rad)*SCALE)
		var end := Vector2i((mid+Vector2.ONE*rad)*SCALE)
		var angle := node.rotation.y
		for y: int in range(maxi(corner.y,0),mini(end.y,img.get_height())):
			for x: int in range(maxi(corner.x,0),mini(end.x,img.get_width())):
				var p := ((Vector2(x,y)+Vector2(.5,.5))/SCALE-mid).rotated(angle)
				var h := profile(id,p,size,top)/HEIGHT
				var old := img.get_pixel(x,y)
				if h.x > old.r or (old.r == 0. and h.y > old.g):
					img.set_pixel(x,y,Color(h.x,h.y,0.))
	return img
