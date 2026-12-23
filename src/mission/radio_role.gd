class_name RadioRole
extends Resource
## Una identidad puede compartir modelo con otra o no tener rostro.
@export var id: StringName
@export var voice: StringName
@export var badge: String
@export var location: String
@export var avatar: PackedScene
## Hoja de 2 × 2 con fondo transparente para los diálogos en tierra.
@export var cutout: Texture2D
