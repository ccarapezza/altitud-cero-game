class_name EffectWarmup
extends Node3D
## Prepara los efectos que aparecen de golpe en vuelo. Godot compila cada sombreador la primera
## vez que una malla lo usa: sin este paso, la primera bomba detenía la imagen 140 ms y la caída
## al mar 200. Las piezas quedan ocultas y vivas durante la salida. Al liberarlas se perdería la
## compilación de los materiales estándar. Un efecto nuevo que nazca en vuelo se agrega acá.

func prepare(definition: MissionDef, meters: float) -> void:
	name = &"Preparacion"
	hide()
	process_mode = PROCESS_MODE_DISABLED
	physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF
	var crash := WaterImpact.new()
	crash.rehearse()
	add_child(crash)
	var kit := definition.weapons()
	if kit and not definition.free_flight and not definition.naval:
		add_child(Projectile.tracer(meters))
		for bomb: bool in [false,true]:
			add_child(WeaponImpact.make(Vector3.ZERO,1./meters,false,bomb,false))
		if kit.store:
			var body := kit.store.instantiate() as Node3D
			add_child(body)
			if kit.parachute:
				var chute := BrakeChute.new()
				chute.show()
				body.add_child(chute)
		add_child(DamageableShip.smoke(Vector3.ZERO,false))
	if definition.refuel:
		RefuelStage.rehearse(self,definition.refuel.tanker)
