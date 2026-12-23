class_name FlightKit
extends Resource
## Los tonos son multiplicadores lineales del tejido de origen.
enum Garment { FLIGHT_SUIT, IMMERSION, JACKET, GROUND }
@export var garment := Garment.FLIGHT_SUIT
@export var cloth := Vector3.ONE
@export_range(0.,1.) var wear := .32
@export var harness := false
@export var scarf := false
@export var scarf_color := Color("#a88638")
@export var vest := false
@export var gloves := false
@export var helmet := false
@export var mask := false
@export var shell := Color.WHITE
@export_group("Distintivos")
@export var right_arm: Texture2D
@export var left_arm: Texture2D
@export var left_chest: Texture2D
@export var shoulder_boards: Texture2D
@export_multiline var evidence: String

func parts() -> Dictionary:
	return {&"Correaje":harness, &"Hebillas":harness, &"Panuelo":scarf,
		&"Proteccion":garment==Garment.IMMERSION, &"Chaleco":vest,
		&"Guantes":gloves, &"Casco":helmet, &"Mascara":mask,
		&"MangaDerecha":right_arm, &"MangaIzquierda":left_arm, &"Pecho":left_chest,
		&"Hombreras":shoulder_boards}
