extends "res://src/world/silent_pass.gd"
## El guía recupera altura al oír la advertencia de Dos. Sólo mueve los dobles.
var _camera: Camera3D
var _stores: Array[Node3D] = []
var _speed: float

func prepare(mission: MissionDef, camera: Camera3D) -> void:
	super.prepare(mission,camera)
	_camera = camera
	_speed = mission.passage.speed_mps
	var store := mission.weapons().store.resource_path
	for plane in pair:
		for part in plane.get_children():
			if part.scene_file_path == store:
				_stores.append(part)

func _height(t: float) -> float:
	return 31. - 22.*smoothstep(-1.,3.45,t) + 37.*smoothstep(3.45,7.8,t)

func sample(_t: float) -> void:
	# Cada plano arranca con Dos a la misma distancia del guía.
	super.sample(action_time)
	var low := action == &"rasante"
	for store in _stores:
		store.visible = low
	if not low:
		return
	var offset := _height(action_time)-74.
	_camera.position.y += offset
	var climb := (_height(action_time+.04)-_height(action_time-.04))/.08
	for i in pair.size():
		var plane := pair[i]
		plane.position.y += offset
		if i > 0:
			plane.position.y += 1.8*(1.-smoothstep(9.,31.,_height(action_time)))
		plane.rotate_z(atan2(climb,_speed))
