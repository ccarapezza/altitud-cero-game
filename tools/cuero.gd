extends SceneTree
## godot --headless --path . --script tools/cuero.gd
## Grano periódico del cuero. RG contiene normales, B rugosidad y A oclusión.

const SIZE := 256
const CELLS := 34

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1982
	var seeds := PackedVector2Array()
	for i in CELLS*CELLS:
		seeds.append(Vector2(rng.randf(),rng.randf())*.84+Vector2.ONE*.08)
	var height := PackedFloat32Array()
	height.resize(SIZE*SIZE)
	for y in SIZE:
		for x in SIZE:
			var uv := Vector2(x,y)/SIZE
			var p := uv*CELLS+Vector2(sin(uv.y*TAU*3.),cos(uv.x*TAU*4.))*.34
			var first := 10.
			var second := 10.
			for j in range(-1,2):
				for i in range(-1,2):
					var tile := p.floor()+Vector2(i,j)
					var seed_point := seeds[posmod(int(tile.y),CELLS)*CELLS+posmod(int(tile.x),CELLS)]
					var dist := p.distance_squared_to(tile+seed_point)
					second = minf(second,maxf(dist,first))
					first = minf(first,dist)
			height[y*SIZE+x] = .82*smoothstep(.0,.38,sqrt(second)-sqrt(first))+.18*rng.randf()
	var image := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var du := height[y*SIZE+posmod(x-1,SIZE)]-height[y*SIZE+(x+1)%SIZE]
			var dv := height[((y+1)%SIZE)*SIZE+x]-height[posmod(y-1,SIZE)*SIZE+x]
			var n := Vector3(du,dv,2.2).normalized()
			var h := height[y*SIZE+x]
			image.set_pixel(x,y,Color(.5+.5*n.x,.5+.5*n.y,.66-.19*h,.8+.2*h))
	quit(0 if image.save_png("res://assets/textures/cuero.png")==OK else 1)
