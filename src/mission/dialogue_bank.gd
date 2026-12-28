class_name DialogueBank
extends Resource
## Un evento de juego o un plano dispara un bloque. La pausa entre tomas
## también se conserva cuando sólo hay subtítulos.
@export var cues: Array[RadioCue] = []
@export_range(0.,5.,.05) var gap := .32

class Entry:
	var cue: RadioCue
	var start: float
	var end: float

func schedule(track: StringName) -> Array[Entry]:
	var entries: Array[Entry] = []
	var available := 0.
	for cue in cues:
		if not cue or cue.track != track:
			continue
		var entry := Entry.new()
		entry.cue = cue
		entry.start = maxf(available,cue.at)
		entry.end = entry.start + cue.duration()
		available = entry.end + (cue.gap_after if cue.gap_after >= 0. else gap)
		entries.append(entry)
	return entries

func duration(track: StringName) -> float:
	var timings := schedule(track)
	return 0. if timings.is_empty() else timings[-1].end
