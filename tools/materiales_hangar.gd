extends SceneTree
## godot --headless --path . --script tools/materiales_hangar.gd
## Mapas lineales. RG guarda la pendiente, B la rugosidad y A el valor del acabado.
## El tablero cubre una sola mesa. En el casco, los cortes de UV quedan en la nuca.

const DIR := "res://assets/textures/"
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 1.
	noise.fractal_octaves = 3
	noise.seed = 1982
	rng.seed = 51082
	var ok := _wood() and _shell()
	quit(0 if ok else 1)

func _finish(im: Image, h: PackedFloat32Array, name: String) -> bool:
	var w := im.get_width()
	for y in range(1,im.get_height()-1):
		for x in range(1,w-1):
			var k := w*y+x
			var c := im.get_pixel(x,y)
			c.r = .5 + (h[k-1]-h[k+1])*.5
			c.g = .5 + (h[k+w]-h[k-w])*.5
			im.set_pixel(x,y,c)
	return im.save_png(DIR+name+".png")==OK

# Rayas de distinta profundidad. Los extremos del surco se atenúan en los dos ejes.
func _scratches(w: int, h: int, count: int) -> PackedFloat32Array:
	var fine := PackedFloat32Array()
	fine.resize(w*h)
	for i in count:
		var p := Vector2(rng.randf_range(2.,w-3.),rng.randf_range(2.,h-3.))
		var d := Vector2.from_angle(rng.randf_range(-PI,PI))
		var size := int(4.+pow(rng.randf(),4.)*w*.083)
		var depth := rng.randf_range(.25,1.)
		for j in size*2:
			var q := p + d*j*.5
			if q.x<1 or q.x>w-2 or q.y<1 or q.y>h-2:
				break
			var k := int(q.x)+w*int(q.y)
			var a := q-q.floor()
			var t := sin(j*.5*PI/size)*depth*.6
			fine[k] += (1.-a.x)*(1.-a.y)*t
			fine[k+1] += a.x*(1.-a.y)*t
			fine[k+w] += (1.-a.x)*a.y*t
			fine[k+w+1] += a.x*a.y*t
	return fine

func _wood() -> bool:
	const W := 1536
	const H := 920
	var im := Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
	var relief := PackedFloat32Array()
	relief.resize(W*H)
	var cuts := _scratches(W,H,3400)
	# Ocho tablas encoladas, vetas longitudinales que se abren alrededor de los nudos.
	for plank in 8:
		var shift := rng.randf()*410.
		var hue := rng.randf_range(-.052,.052)
		var knot := Vector2(rng.randf_range(46.,W-46.),rng.randf_range(15.,100.))
		for j in 115:
			var y := j+115*plank
			var joint := 1.-smoothstep(.0,1.58,minf(j,114-j))
			for x in W:
				var k := y*W+x
				var p := float(x)+shift
				var z := float(y)+shift
				var d := (Vector2(x,j)-knot)*Vector2(.36,1.)
				var r := d.length()
				var bend := d.y*1.9*exp(-r*.067)
				var warp := z + 16.*noise.get_noise_2d(p*.0022,z*.0038)+bend
				var rings := noise.get_noise_2d(p*.0036,warp*.07)
				var grain := noise.get_noise_2d(p*.018,warp*.62+4.*rings)
				var pores := noise.get_noise_2d(p*.066,warp*1.45)
				var growth := .5+.5*sin(.76*warp+3.9*rings+.58*grain)
				var late := pow(growth,5.)
				var heart := exp(-r*.13)*(.27+.12*sin(r*1.5))
				var mark := minf(cuts[k],1.)
				var stain := noise.get_noise_2d(.018*x,.018*y)
				var fiber := .115*rings+.095*grain+.09*pores-.092*late
				var value := .57+hue+fiber+.053*stain-.15*joint-heart+.18*mark
				var rough := .52+.14*pores+.12*late+.16*mark+.15*stain+.14*joint
				relief[k] = .34*fiber-.11*joint-.092*mark-.19*heart
				im.set_pixel(x,y,Color(.5,.5,rough,clampf(value,.12,.95)))
	return _finish(im,relief,"tablero")

func _shell() -> bool:
	const W := 768
	const H := 384
	var im := Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
	var h := PackedFloat32Array()
	h.resize(W*H)
	var scuff := _scratches(W,H,1330)
	for y in H:
		for x in W:
			var k := y*W+x
			var cloud := noise.get_noise_2d(x*.026,y*.026)
			var dust := noise.get_noise_2d(x*.16,y*.16)
			var fine := rng.randf()-.5
			var scratch := minf(1.,scuff[k])
			var chip := smoothstep(.29,.61,dust+.23*cloud+.28*fine+.32*scratch)
			var grime := smoothstep(.28,.71,cloud+.42*dust+.11*fine)
			var wear := .41*scratch+.54*chip+.22*grime
			h[k] = .008*fine+.007*dust-.106*chip-.049*scratch
			im.set_pixel(x,y,Color(.5,.5,.34+.09*dust+.07*cloud+.44*wear,.9+.03*fine+.06*cloud-wear))
	return _finish(im,h,"esmalte_casco")
