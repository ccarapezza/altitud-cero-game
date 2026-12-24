extends SceneTree
## godot --headless --path . --script tools/pavimento.gd
## Baldosa continua para el hormigón y la chapa del hangar. Datos lineales.
const SIZE := 1024

func field(seed_value: int, scale: float, octaves: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1./scale
	noise.fractal_octaves = octaves
	noise.fractal_gain = .55
	return noise.get_seamless_image(SIZE,SIZE,false,false,.23,true)

func _initialize() -> void:
	var fine := field(721,5.3,3)
	var grit := field(1966,31.,5)
	var stain := field(104,164.,7)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5182
	var height := PackedFloat32Array()
	height.resize(SIZE*SIZE)
	var map := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var chip := fine.get_pixel(x,y).r
			var aggregate := grit.get_pixel(x,y).r
			var rough := stain.get_pixel(x,y).r
			var dust := rng.randf()-.5
			var pits := smoothstep(.62,.87,chip+.16*dust)
			height[y*SIZE+x] = .24*chip+.33*aggregate+.068*dust-.41*pits
			map.set_pixel(x,y,Color(0.,0.,rough,clampf(.19+.56*aggregate+.12*chip+.075*dust-.21*pits,.0,1.)))
	for y in SIZE:
		for x in SIZE:
			var c := map.get_pixel(x,y)
			c.r = .5+height[y*SIZE+posmod(x-1,SIZE)]-height[y*SIZE+posmod(x+1,SIZE)]
			c.g = .5+height[posmod(y-1,SIZE)*SIZE+x]-height[posmod(y+1,SIZE)*SIZE+x]
			map.set_pixel(x,y,c)
	quit(0 if map.save_png("res://assets/textures/pavimento.png")==OK else 1)
