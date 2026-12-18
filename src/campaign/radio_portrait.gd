class_name RadioPortrait
extends Node3D
## Las hojas usan cuatro expresiones. Los retratos 3D opcionales miran a +Z.

@export var sheet: Texture2D
@export var masked := false
var pose := 0
@export var turn := .24
@onready var eyes := get_node_or_null("Ojos") as Node3D
@onready var jaw := get_node_or_null("Mandibula") as Node3D
@onready var mask := get_node_or_null("Mascara") as Node3D

func speak(time: float, strength: float, reduced: bool) -> void:
	if sheet:
		pose = 0
		if not reduced:
			if fposmod(time,3.71) >= 1.48 and fposmod(time,3.71) < 1.59:
				pose = 3
			elif masked:
				pose = 2 if time > .88 and time < 1.23 else int(time > .22)
			else:
				pose = 2 if strength > .7 else int(strength > .18)
		return
	var t := 0. if reduced else time
	var amount := 0. if reduced else strength
	rotation = Vector3(-.052 + sin(t*2.6)*.048 - amount*.041,turn + .067*sin(t*1.8),.023*sin(2.*t))
	position.y = .017*sin(t*3.3)
	if eyes:
		var closing := 1.-smoothstep(.008,.076,absf(fposmod(t,3.49)-1.34))
		eyes.scale.y = 1.-.987*closing
		eyes.position.y = .081*(1.-eyes.scale.y)
	if jaw:
		jaw.position.y = -.103*amount
	if mask:
		mask.position.y = -.036*amount
		mask.position.z = .021*amount
