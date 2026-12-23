extends FilmStage
## Dos dobles para el plano en tránsito. El avión jugable queda en pausa.
var pair: Array[Node3D] = []

func prepare(mission: MissionDef, _camera: Camera3D) -> void:
	for i in 2:
		var plane := mission.airframe.exterior.instantiate() as JetExterior
		plane.reduce_motion = true
		plane.power = .54
		add_child(plane)
		if mission.roster:
			plane.assign(mission.roster.aircraft(i))
		elif i==1:
			plane.set_numeral()
		pair.append(plane)

func sample(t: float) -> void:
	pair[0].position = Vector3(0.,74.+.4*sin(t),0.)
	pair[1].position = Vector3(10.+t*.62,77.+.3*cos(t),-17.)
	pair[1].rotation.x = -.05*sin(t*.68)
