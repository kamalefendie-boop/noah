extends SceneTree
# Координаты в проекции исходной сетки до деформации, 500 px на метр.
# Каналы хранят плотность линий, светлые грани, область лица и материал.
func _initialize() -> void:
	var all: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://engraving/accents.json"))
	for key: String in all:
		var art: Dictionary=all[key]
		var pic:=Image.create(400,1024,false,Image.FORMAT_RGBA8)
		pic.fill(Color(0,0,0,0))
		var e:Array=art.face
		for row:int in range(e[1]-e[3],e[1]+e[3]+1):
			for col:int in range(e[0]-e[2],e[0]+e[2]+1):
				var r:=Vector2((col-e[0])/e[2],(row-e[1])/e[3]).length()
				pic.set_pixel(col,row,Color(0,0,1.-smoothstep(.59,1.,r),0))
		for channel:int in [0,1,3]:
			for stroke:Array in art[["ink","light","face","surface"][channel]]:
				draw_curve(pic,channel,stroke)
		pic.generate_mipmaps()
		var path:="res://engraving/"+key+"_accents.res"
		assert(ResourceSaver.save(ImageTexture.create_from_image(pic),path,ResourceSaver.FLAG_COMPRESS)==OK)
		print(key," ",art.ink.size()+art.light.size())
	quit()

func draw_curve(pic:Image,channel:int,line:Array) -> void:
	var a:=Vector2(line[1],line[2])
	var b:=Vector2(line[3],line[4])
	var c:=Vector2(line[5],line[6])
	var steps:=ceili((a.distance_to(b)+b.distance_to(c))/(4. if channel==3 else .85))
	for j:int in steps+1:
		var t:=float(j)/steps
		var point:=a.lerp(b,t).lerp(b.lerp(c,t),t)
		var radius:float=line[0]*.5*(1. if channel==3 else .08+.92*pow(sin(PI*t),.68))
		var feather:=radius*.64 if channel==3 else .7
		var pad:=ceili(radius+feather)
		for y:int in range(maxi(0,roundi(point.y)-pad),mini(1024,roundi(point.y)+pad+1)):
			for x:int in range(maxi(0,roundi(point.x)-pad),mini(400,roundi(point.x)+pad+1)):
				var d:=point.distance_to(Vector2(x+.5,y+.5))
				if d>=radius+feather:continue
				var color:=pic.get_pixel(x,y)
				color[channel]=maxf(color[channel],1.-smoothstep(radius-feather,radius+feather,d))
				pic.set_pixel(x,y,color)
