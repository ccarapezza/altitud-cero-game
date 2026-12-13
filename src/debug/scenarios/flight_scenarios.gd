class_name FlightScenarios
extends RefCounted
## Biblioteca de escenarios de vuelo. Cada uno protege (traza dorada) y reproduce (panel de debug) un
## comportamiento que se validó por sensación. Para sumar uno: agregalo acá y corré `tools/check.sh --record`.


static func all() -> Array[FlightScenario]:
	var list: Array[FlightScenario] = []

	list.append(FlightScenario.make(&"nivelado", "Nivelado manos libres",
		"Estabilidad: altura y velocidad sin deriva ni fugoide.", 25.0)
		.start(320.0, 40.0))

	list.append(FlightScenario.make(&"acelerador_a_fondo", "Acelerador a fondo",
		"Acelerar no trepa: el trim sigue a la velocidad.", 20.0)
		.start(320.0, 40.0)
		.input(0.0, 3.0, 0.0, 0.0, 1.0))

	list.append(FlightScenario.make(&"banco_80_tiron", "Banco 80° + tirón",
		"La veleta: con banco fuerte y palanca atrás el avión no vuelca solo.", 14.0)
		.start(2400.0, 50.0, 0.0, 80.0)
		.input(0.0, 8.0, 1.0))

	list.append(FlightScenario.make(&"picada_60", "Picada a -60°",
		"Picada comprometida: recupera lento, cruza Vne, Mach tuck.", 14.0)
		.start(6000.0, 40.0, -60.0))

	list.append(FlightScenario.make(&"perdida", "Pérdida sostenida",
		"Pérdida: cae la sustentación, el morro baja, se recupera soltando.", 18.0)
		.start(3000.0, 26.0, 0.0, 0.0, 0.0)
		.input(0.0, 10.0, 1.0))

	list.append(FlightScenario.make(&"tirabuzon", "Tirabuzón",
		"Tirabuzón: entra con asimetría, se sostiene tirando, sale empujando.", 17.0)
		.start(2400.0, 24.0, 0.0, 0.0, 0.0)
		.input(0.0, 3.0, 1.0)
		.input(3.0, 11.0, 1.0, 0.5)
		.input(11.0, 12.0, -0.5))

	list.append(FlightScenario.make(&"flameout", "Sin combustible",
		"Planeo dead-stick: velocidad de mejor planeo y relación de planeo.", 30.0)
		.start(3000.0, 50.0, 0.0, 0.0, 0.5, 0.0))

	list.append(FlightScenario.make(&"rasante_manos_libres", "Rasante manos libres",
		"Pata Agua: al ras, sin piloto, el mar tira.", 8.0)
		.start(20.0, 40.0))

	list.append(FlightScenario.make(&"overdrive", "Overdrive",
		"Wave Skimmer: carga al ras, engancha, dura su ventana al salir, suelta.", 18.0)
		.start(24.0, 40.0)
		.hold_alt(0.0, 6.0, 24.0)
		.input(6.0, 7.0, 0.5))

	return list


static func find(id: StringName) -> FlightScenario:
	for s in all():
		if s.id == id:
			return s
	return null
