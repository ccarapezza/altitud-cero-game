class_name BriefingCard
extends Resource
## El texto usa las mismas acciones reasignables que el HUD.
enum Illustration { SECTOR, PROFILE, SWEEP, PAIR, ECHO, DIALS }
## Una ilustración propia reemplaza el diagrama, sin programar otra pantalla.
@export var figure: Texture2D
@export var figure_label: String
@export var art: Illustration
@export var heading: String
@export_multiline var caption: String
@export var actions: PackedStringArray
@export var fact: String
@export var credit: String
