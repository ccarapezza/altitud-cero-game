class_name MissionDef
extends Resource
## Una salida de campaña o de práctica. Las distancias se expresan en metros.

@export var id: StringName
@export var title: String
@export var callsign: StringName
@export var date: String
@export var station: String
@export var unit: String
@export_multiline var brief: String
@export var airframe: Airframe
@export var loadout: StringName
@export var configuration: String
## Texto de la ficha previo al despegue. El desenlace se reserva para el archivo.
@export var briefing_note_title: String
@export_multiline var briefing_note: String
## La consigna de la misión es independiente del equipo montado.
enum ContactRule { FORBIDDEN, EXERCISE, LIVE, HISTORICAL }
@export var contact_rule := ContactRule.FORBIDDEN
@export var inert_bombs := false
@export var weapons_practice := false
## Ensayo individual sin contactos, reloj de misión, objetivos ni combate.
@export var free_flight := false
@export var vessel_offset_m := 218.
@export var vessel: PackedScene
@export var dialogue: DialogueBank
@export var roster: CrewRoster
@export var briefing: FilmSequence
@export var handbook: BriefingBook
@export var refuel: RefuelProfile
@export var passage: FilmSequence
@export var strike: StrikeRoute
@export var naval: NavalRoute
@export var exercise: StringName
@export var lessons: Array[FlightLesson] = []
@export_multiline var record: String
@export_multiline var testimony: String
@export var source: String
@export var archive_title: String
@export_multiline var historical_note: String
@export var memories: Array[AircrewMemory] = []
@export_group("Recorrido")
@export var start_height := 300.0
@export var descent_at := 3660.0
## Altura sobre el nivel del mar para el aviso del numeral en el rasante.
## Cero desactiva el bloque opcional aviso_bajo.
@export var low_warning_m := 0.
@export var report_at := 8600.0
@export var vessel_at := 12100.0
@export var observation_height := 135.0
@export var return_height := 180.0
@export var home_leg := Vector2(4740, 1350)
@export var wait_seconds := 5.0
@export var timeout_s := 155.
@export var fuel_multiplier := 1.
@export var observe_seconds := 0.
@export var observe_distance_m := 2900.
@export_range(1.,90.,1.) var observe_angle_deg := 32.
@export var contact_lead_m := 0.
@export var passage_at := 0.
@export_range(.1,10.,.1) var passage_stable_s := 1.

func valid_naval() -> bool:
	if free_flight or strike or weapons_practice or not naval or not naval.valid():
		return false
	if observation_height<=0. or observation_height>=naval.search_band_m.x:
		return false
	if not roster or not roster.aircraft(0) or not roster.aircraft(1) or not dialogue:
		return false
	if not airframe or airframe.wheels_m.size()<3 or airframe.probe_m.is_zero_approx():
		return false
	var kit := weapons()
	return refuel and refuel.valid() and kit and kit.valid() and kit.missiles==1 and not kit.missile_mesh.is_empty()

func cast_dialogue() -> DialogueBank:
	return roster.bind(dialogue) if roster else dialogue

func weapons() -> WeaponLoadout:
	return airframe.loadout(loadout) if airframe else null
