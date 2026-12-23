class_name CrewMember
extends Resource
## La identidad sobrevive al cambio de indicativo, unidad y puesto.
@export var identity: StringName
@export var voice: StringName
## La campaña precarga el cuerpo detallado al abrir el parte de una escena presencial.
@export_file("*.glb", "*.tscn") var body: String
@export var portrait: Texture2D
@export var avatar: PackedScene
## Tomas alternativas indexadas por el id de línea. Se sustituyen juntas
## la grabación, la envolvente y las marcas de labios.
@export var takes: DialogueBank
## Detalle sobre la isla de rostro hm08 y ajustes lineales de pigmento.
@export var skin_detail: Texture2D
@export var skin_relief: Texture2D
@export var hair_tint := Vector3.ONE
@export var iris_tint := Vector3.ONE
@export_range(0.,1.) var grey_temples := 0.
@export_range(0.,1.) var beard := .5
@export_range(0.,6.28) var phase := 0.
@export_range(.8,2.5) var breath_rate := 1.5
@export_range(.5,1.5) var emphasis := 1.
@export_range(.0,.5) var reaction := .15
## Sesgo al descargar peso. -1 favorece la izquierda y +1 la derecha.
@export_range(-1.,1.) var hand_bias := 0.
@export_range(.45,1.5) var nod_scale := 1.
## Ventaja de los ojos sobre el giro del cuello, en segundos.
@export_range(.0,.2) var eyes_lead := .075
@export_range(-.004,.004,.0001) var palm_offset := 0.

@export_group("Marcha")
## Amplitud del brazo, transferencia lateral e inclinación adicional en grados.
@export_range(.4,1.1,.01) var arm_swing := 1.
@export_range(.5,1.15,.01) var weight_transfer := 1.
@export_range(-1.,4.,.1) var forward_lean := 0.

func take_for(line: RadioCue) -> RadioCue:
	if line.role.voice==voice or line.role.voice.is_empty():
		return line
	if takes:
		for take in takes.cues:
			if take and take.id==line.id and take.text==line.text and take.audio \
					and not take.levels.is_empty() and (take.visemes.is_empty() or take.visemes.length()==take.levels.length()):
				return take
	return null
