extends SceneTree
## godot --headless --path . --script tools/piel_trueno.gd
## Mapas de datos lineales para la isla de la cabeza hm08.
## Cada téxel cubre media milésima de UV. La cara está girada en el atlas.
const W := 512
const H := 768
const DEST := "res://assets/textures/"

func _spot(x: float, y: float, rx: float, ry: float) -> float:
	return exp(-x*x/(rx*rx) - y*y/(ry*ry))

func _initialize() -> void:
	for name: String in ["uno","dos","jefe"]:
		if not _build(name):
			quit(1)
			return
	quit()

func _build(name: String) -> bool:
	var numeral := name=="dos"
	var mature := name=="jefe"
	var noise := FastNoiseLite.new()
	noise.seed = {"uno":1707,"dos":2843,"jefe":773}[name]
	noise.frequency = 1.
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var matiz := Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
	var relief := Image.create_empty(W,H,false,Image.FORMAT_RGBA8)
	var height := PackedFloat32Array()
	height.resize(W*H)
	for v in H:
		var side := 192.-(v+.5)*.5
		var x := absf(side)
		for u in W:
			var y := 744.+(u+.5)*.5
			# Cambios de temperatura de la piel, manchas y poro fino.
			var broad := noise.get_noise_2d(side*.052,y*.052)
			var fine := noise.get_noise_2d(side*.32,y*.32)
			var grain := noise.get_noise_2d(side*1.1,y*1.1)
			var pore := smoothstep(.23,.89,grain)
			var forehead := _spot(x,y-798.,57.,26.)
			var nose := _spot(x,y-864.,13.,23.)
			var cheek := _spot(x-49.,y-865.,24.,19.)
			var ear := _spot(x-148.,y-857.,21.,30.)
			var eye := _spot(x-34.,y-834.,19.,12.)
			var lid := _spot(x-34.,y-830.,16.,4.)
			var lip := _spot(x,y-908.,22.,12.)
			var curve := y-851.+.011*(x-34.)*(x-34.)-.55*broad
			var tired := _spot(x-33.,curve+3.,16.,5.7)*(.92+.08*signf(side))
			var jaw := maxf(_spot(x-14.,y-942.,46.,27.),_spot(x-55.,y-916.,26.,31.))
			var beard := maxf(jaw,.66*_spot(x,y-890.,26.,7.))*(1.-smoothstep(.1,.42,lip))
			var stubble := beard*smoothstep(.42,.84,grain+.19*fine)
			var wind := (cheek+.85*nose+1.25*ear)*(1.+.31*broad+.13*fine)
			var tint := Vector3.ONE + Vector3(.098,-.036,-.056)*wind
			tint -= Vector3(.21,.28,.32)*eye + Vector3(.22,.25,.16)*tired + Vector3.ONE*.18*lid
			tint -= Vector3(.26,.19,.115)*beard + Vector3.ONE*.29*stubble
			tint += Vector3(-.11,-.02,.045)*lip + Vector3(.035,.045,.057)*broad
			tint += Vector3.ONE*(.042*fine-.055*pore-.09*smoothstep(.52,.84,fine)*cheek)
			if numeral:
				# Sombra del pómulo alto y el arco superciliar más próximo al ojo.
				var hollow := _spot(x-54.,y-887.+.46*(x-54.),25.,14.)
				var brow_bone := _spot(x-29.,y-818.-.07*x,26.,4.)
				tint += Vector3(.057,.046,.024)*cheek - Vector3(.11,.09,.067)*hollow
				tint -= Vector3(.14,.14,.115)*brow_bone + Vector3(.04,.012,.01)*eye
				tint += Vector3(.07,.06,.045)*tired + Vector3(.06,.044,.033)*beard
				tint -= Vector3(.21,.238,.20)*_spot(side+56.,y-858.,1.12,1.25)
			elif mature:
				# Viento en nariz y mejillas, sombra de la sien y pigmentación.
				var sun := smoothstep(.33,.79,fine+.52*broad)*(cheek+.82*forehead)
				var socket := _spot(x-35.,curve+4.,19.,6.)
				var hollow := _spot(x-64.,y-828.,17.,31.)
				var ridge := _spot(x-41.,curve-1.,16.,3.7)
				tint += Vector3(.046,-.009,-.033)*wind + Vector3.ONE*.085*ridge
				tint -= Vector3(.11,.17,.19)*sun+Vector3(.11,.106,.084)*(hollow+socket)
				tint -= Vector3(.12,.096,.067)*_spot(x-24.,y-924.,14.,15.)
				tint -= Vector3(.13,.17,.18)*_spot(side-53.,y-858.,2.8,1.5)
				tint += Vector3(.074,.041,.022)*beard
				# El borde del afeitado deja ver el labio y los surcos de la mejilla.
				tint -= Vector3(.101,.088,.07)*_spot(x-36.,curve-2.,19.,2.4)
				tint += Vector3(.044,.048,.054)*_spot(x-44.,y-862.,22.,8.)
			else:
				# Dos pequeñas marcas de sol bajo el pómulo izquierdo de Uno.
				tint -= Vector3(.31,.40,.36)*(_spot(side-48.,y-873.,1.03,.87)+.64*_spot(side-53.,y-869.,.72,.6))
			var rough := .64-.102*forehead-.16*nose-.18*lip+.10*beard+.045*ear
			rough += .059*fine+.039*broad+.083*pore
			if numeral:
				rough += .037*forehead-.043*cheek+.04*nose
			elif mature:
				rough += .041*cheek+.026*forehead+.028*fine-.04*nose
			matiz.set_pixel(u,v,Color(tint.x*.5,tint.y*.5,tint.z*.5,clampf(rough,.4,.86)))
			# El pliegue bajo el ojo y el surco nasolabial quedan en reposo.
			# Las líneas de frente y sienes se revelan al contraer el músculo.
			var trough := _spot(x-32.,curve,14.,.84)
			var fold := _spot(x-20.-.41*(y-882.)-.65*broad,y-894.,1.4,14.)
			var arch := y+.006*(x-29.)*(x-29.)+.62*broad+.21*fine
			var brow := _spot(side-20.,arch-803.,25.,.74)*(.86+.24*broad)
			brow += .49*_spot(side-9.,arch-797.-.8*broad,27.,.64)
			var temple := _spot(x-56.,y-839.-.31*(x-53.)+broad,6.,.65)
			temple += .63*_spot(x-57.,y-837.+.12*(x-53.)+broad,7.,.59)
			var lines := clampf((brow+temple)*(.84+.29*fine+.16*broad),0.,1.)
			if numeral:
				lines = .68*lines+.22*_spot(x-6.-.2*(812.-y),y-812.,.83,6.7)
				trough *= .72
				fold *= .85
			var inside := 1.-smoothstep(3.8,8.6,absf(y-908.))
			var crease := .15*trough+.085*fold+.58*inside*(1.-smoothstep(17.,30.,x))
			if mature:
				# Frente, entrecejo y patas de gallo. Algunas líneas quedan
				# grabadas en reposo. La tensión se suma en el canal alfa.
				var temple_edge := _spot(x-59.,y-839.-.59*(x-54.)+broad,9.,.98)
				temple_edge += .66*_spot(x-61.,y-839.+.23*(x-54.)+broad,11.,.72)
				var frown := _spot(x-4.-.24*(818.-y)+broad,y-812.,1.03,8.2)
				var horizontal := y+1.26*sin(side*.108)+1.6*broad+.4*fine+.003*x*x
				var furrows := _spot(x,horizontal-792.,47.,1.07)
				furrows += .84*_spot(x,horizontal-799.-1.7*broad,52.,.97)
				furrows += .44*_spot(side+9.,horizontal-785.,39.,.84)
				var bag := _spot(x-38.,curve-3.6,15.,1.22)
				var nasolabial := _spot(x-23.-.41*(y-882.)+.003*(y-894.)*(y-894.)-broad,y-898.,2.05,18.)
				var mouth := _spot(x-30.+.14*(915.-y),y-919.,1.45,9.)
				var wrinkle := frown+.71*furrows+.75*temple_edge
				crease += (.072*trough+.162*bag+.225*nasolabial+.168*mouth+.185*wrinkle)*(.97+.28*fine)
				lines = clampf(.57*lines+.80*wrinkle,0.,1.)
			height[v*W+u] = .021*fine-.052*pore-.034*stubble-.46*crease-.045*lines
			relief.set_pixel(u,v,Color(.5,.5,1.-crease-.036*pore,lines))
	# Derivada respecto de U y de -V para la normal tangente de Godot.
	for v in range(1,H-1):
		for u in range(1,W-1):
			var k := v*W+u
			var n := Vector3(height[k-1]-height[k+1],height[k+W]-height[k-W],1.).normalized()
			var data := relief.get_pixel(u,v)
			relief.set_pixel(u,v,Color(.5+.5*n.x,.5+.5*n.y,data.b,data.a))
	var prefix := DEST+name+"_"
	return matiz.save_png(prefix+"matiz.png")==OK and relief.save_png(prefix+"relieve.png")==OK
