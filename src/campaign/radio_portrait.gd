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

## La misma hoja sirve para varias tomas. Durante un aviso corto el piloto
## mantiene la vista afuera. Los cierres de labios también llegan al recorte.
func perform(cue: RadioCue, time: float, strength: float, reduced: bool) -> void:
	if not sheet or reduced:
		speak(time,strength,reduced)
		return
	var length := cue.audio.get_length() if cue.audio else cue.duration()
	var p := clampf(time/maxf(.01,length),0.,1.)
	var glance := cue.instrument_window
	var blink := 1.28 + float(cue.id.hash() % 101)*.012
	if glance.y>0.:
		blink = maxf(blink,glance.y*length+.23)
	if time>=blink and time<blink+.11 and time<length-.15:
		pose = 3
	elif masked:
		pose = 2 if p>=glance.x and p<glance.y else int(time>.14 and time<length-.14)
	elif not cue.visemes.is_empty():
		var shape := cue.visemes[mini(floori(p*cue.visemes.length()),cue.visemes.length()-1)]
		pose = 0 if shape in ["M","."] else (2 if shape in ["A","O"] else 1)
	else:
		pose = 2 if strength>.7 else int(strength>.18)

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
