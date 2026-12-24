extends Node3D
## Serie con cámara ortográfica en metros. La primera pose nunca recibe
## movimiento de respiración ni voz. El análisis de rasgos se hace fuera del juego.
const STUDIO := preload("res://tests/personal/vestuario.gd")
const MISSION := preload("res://data/campaign/trueno.tres")
const FACE := preload("res://src/world/hangar_face.gd")
const HEIGHT := .32
var room := STUDIO.new()
var folder := ""

func _ready() -> void:
	add_child(room)
	var args := OS.get_cmdline_user_args()
	if args.has("--curvas"):
		_curves.call_deferred()
		return
	if args.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Pasá la carpeta de salida después de -- y usá una ventana gráfica.")
		get_tree().quit(1)
		return
	folder = ProjectSettings.globalize_path(args[0])
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		push_error("No se pudo crear "+folder)
		get_tree().quit(1)
		return
	_run.call_deferred()

func _curves() -> void:
	# Mismo reloj que la comparación de video. Reiniciar entre tomas para
	# que el montaje de una a otra no cuente como salto de la mandíbula.
	var bank := MISSION.cast_dialogue()
	var changes: Array[float] = []
	var peak := 0.
	var lines := 0
	for shot in MISSION.briefing.shots:
		if shot.track.is_empty():
			continue
		for entry in bank.schedule(shot.track):
			var cue: RadioCue = entry.cue
			room.display(MISSION.roster.at(cue.role.id))
			var teeth := room.figure.rig.get_node("Dientes") as MeshInstance3D
			var jaw := teeth.find_blend_shape_by_name("Mandibula")
			var previous := 0.
			var velocity := 0.
			lines += 1
			for i in ceili(cue.duration()*30.):
				var seconds := i/30.
				room.figure.expression._speak(cue,seconds/cue.duration(),cue.level(seconds),1./30.)
				var amount := teeth.get_blend_shape_value(jaw)
				changes.append(absf(amount-previous-velocity))
				velocity = amount-previous
				previous = amount
				peak = maxf(peak,amount)
	changes.sort()
	if changes.is_empty():
		get_tree().quit(1)
		return
	print("%d tomas · %d cuadros · apertura máxima %.4f · segunda diferencia absoluta p95 %.4f" % [
			lines,changes.size(),peak,changes[floori(changes.size()*.95)]])
	get_tree().quit()

func _run() -> void:
	var frames := {}
	for id: StringName in [&"uno",&"dos",&"jefe"]:
		room.display(MISSION.roster.at(id))
		var rig := room.figure.rig
		var eyes := rig.get_node("Ojos") as MeshInstance3D
		var center := Vector3.UP*(eyes.get_aabb().get_center().y-.013)
		var camera := room.camera
		room.scale = Vector3.ONE/HEIGHT
		camera.set_orthogonal(1.,.05,9.)
		var angles := {"reposo":0.,"giro":32.,"perfil":-63.,"cerrado":0.}
		for key: String in FACE.JAW:
			angles[key] = 0.
		# Una segunda toma sin pelo evita medir el bigote como labio superior.
		var moustache := rig.get_node_or_null("Bigote") as MeshInstance3D
		if moustache:
			for key: String in angles.keys():
				if angles[key] == 0.:
					angles[key+"-sin"] = 0.
		for shot: String in angles:
			var pose := shot.trim_suffix("-sin")
			if moustache:
				moustache.visible = pose == shot
			var orbit := Basis(Vector3.UP,deg_to_rad(angles[shot]))
			camera.transform = Transform3D(orbit,center+orbit.z)
			for piece in rig.get_children():
				if not piece is MeshInstance3D:
					continue
				for i in piece.get_blend_shape_count():
					var name := String(piece.mesh.get_blend_shape_name(i))
					var value := 0.
					if name == "Boca_"+pose or (pose=="cerrado" and name=="Parpadeo"):
						value = 1.
					elif name == "Mandibula":
						value = FACE.JAW.get(pose,0.)
					piece.set_blend_shape_value(i,value)
			var closure := 1. if pose == "cerrado" else 0.
			room.figure.face.material_override.set_shader_parameter(&"cierre",closure)
			eyes.material_override.set_shader_parameter(&"cierre",closure)
			for j in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			if image.get_width() != image.get_height():
				push_error("El estudio necesita una ventana cuadrada. Usá --resolution 960x960.")
				get_tree().quit(1)
				return
			if image.save_png(folder.path_join(id+"-"+shot+".png")) != OK:
				get_tree().quit(1)
				return
			frames[id] = {"center_y":center.y,"height_m":HEIGHT,"width":image.get_width(),
				"height":image.get_height(),"sin_bigote":moustache!=null}
		print(id," ",frames[id])
	var file := FileAccess.open(folder.path_join("camara.json"),FileAccess.WRITE)
	if not file:
		push_error("No se pudo escribir camara.json")
		get_tree().quit(1)
		return
	file.store_string(JSON.stringify(frames,"  ",true,true)+"\n")
	file.close()
	get_tree().quit()
