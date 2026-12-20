extends RefCounted
## Размеры в метрах на плоскости камеры. Начало каждого прямоугольника сверху слева.
const VIEW := Vector3(-50,45,0)
const PPM := 160
const SHEETS := ["spruce","birch","sapling","floor"]
const SIZES := [Vector2(19.2,17.6),Vector2(12.,10.),Vector2(9.6,7.2),Vector2(9.6,6.4)]
const KINDS := ["spruce","birch","sapling","bush","fern","stump","log","boulder"]
const HEIGHTS := [17.6,20.6,9.,11.1,4.1,5.5,1.28,1.73,.54,.74,.62,.86,.54,.72,1.02,1.31]
const BARE := [1.32,1.9,1.5,2.1,.0,.34]
const RADII := [.28,.33,.13,.16,.076,.093,.028,.034,.01,.01,.30,.34,.23,.27,.68,.85]


static func sheet(id: int) -> int:
	return mini(3,id/2) if id<6 else (2 if id<8 else 3)


static func box(id: int) -> Rect2:
	var v: int = id%2
	if id<4:
		var size: Vector2 = SIZES[sheet(id)]
		return Rect2(size.x*.5*v,0.,size.x*.5,size.y)
	if id<8:
		return Rect2(4.8*v,0. if id<6 else 4.65,4.8,4.65 if id<6 else 2.55)
	if id<12:
		return Rect2((id-8)*2.4,0.,2.4,2.)
	return Rect2(4.8*v,2. if id<14 else 4.1,4.8,2.1 if id<14 else 2.3)


static func anchor(id: int) -> Vector2:
	var r: Rect2 = box(id)
	var baseline: float = [14.55,8.35,3.98,1.65,1.18,1.21,1.3,1.54][id/2]
	return r.position+Vector2(r.size.x*.5,baseline)
