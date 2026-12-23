extends SceneTree
## godot --headless --path . --script tools/trama.gd
## Baldosa periódica de sarga para la tripulación. R y G son el relieve en
## espacio tangente, B la rugosidad y A la luz que alcanza el fondo del hilo.

const SIZE := 256

func _initialize() -> void:
	var height := PackedFloat32Array()
	height.resize(SIZE*SIZE)
	# Dos hilos por encima, uno por debajo. 24 repeticiones cierran la trama.
	for y in SIZE:
		for x in SIZE:
			var uv := Vector2(x,y)*TAU/SIZE
			var u := uv.x*24.+.46*sin(uv.y*4.+uv.x)
			var v := uv.y*24.+.32*sin(uv.x*3.-uv.y)
			var top := smoothstep(-.82,.2,cos((u+v)/3.))
			height[y*SIZE+x] = lerpf(cos(u),cos(v),top)*.35+.46*top
	var image := Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var du := height[y*SIZE+posmod(x-1,SIZE)]-height[y*SIZE+(x+1)%SIZE]
			var dv := height[((y+1)%SIZE)*SIZE+x]-height[posmod(y-1,SIZE)*SIZE+x]
			var n := Vector3(du,dv,1.16).normalized()
			var thread := clampf((height[y*SIZE+x]+.35)/1.16,0.,1.)
			image.set_pixel(x,y,Color(.5+.5*n.x,.5+.5*n.y,.95-.23*thread,.74+.26*thread))
	var err := image.save_png("res://assets/textures/sarga.png")
	quit(0 if err==OK else 1)
