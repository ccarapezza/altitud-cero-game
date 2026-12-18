class_name RadioCue
extends Resource
## Tiempos en segundos desde el disparo del bloque. -1 encadena sin solapar.
enum Side { LEFT, RIGHT }
@export var id: StringName
@export var track: StringName
@export var at := -1.
@export var role: RadioRole
## Indicación opcional para el actor en una conversación presencial.
@export var gesture: StringName
@export var side := Side.LEFT
@export_multiline var text: String
@export var audio: AudioStream
@export var levels: String
@export_range(0.,60.,.05) var minimum := 0.

func duration() -> float:
	var length := audio.get_length() if audio else maxf(2.,text.length()/16.)
	return maxf(minimum,length)

func level(seconds: float) -> float:
	if levels.is_empty() or not audio or seconds >= audio.get_length():
		return 0.
	var p := clampf(seconds*levels.length()/maxf(.001,audio.get_length()),0.,levels.length()-1.)
	var next := mini(floori(p)+1,levels.length()-1)
	return clampf((lerpf(levels.unicode_at(floori(p)),levels.unicode_at(next),fposmod(p,1.))-48.)/9.,0.,1.)
