class_name CrewRoster
extends Resource
@export var assignments: Array[CrewAssignment] = []

func at(slot: StringName) -> CrewAssignment:
	for post in assignments:
		if post and post.slot==slot:
			return post
	return null

func aircraft(index: int) -> CrewAssignment:
	for post in assignments:
		if post and post.aircraft==index and index>=0:
			return post
	return null

func bind(source: DialogueBank) -> DialogueBank:
	if not source:
		return null
	var result := DialogueBank.new()
	result.gap = source.gap
	var speakers := {}
	for line in source.cues:
		var post := at(line.role.id) if line and line.role else null
		if not post or not post.member:
			result.cues.append(line)
			continue
		if not speakers.has(post.slot):
			speakers[post.slot] = post.speaker()
		var copy := line.duplicate() as RadioCue
		copy.role = speakers[post.slot]
		var take := post.member.take_for(line)
		if take!=line:
			# Una prueba de casting sin toma propia conserva el tiempo y los
			# subtítulos. Nunca prestar la voz del ocupante anterior.
			copy.audio = take.audio if take else null
			copy.levels = take.levels if take else ""
			copy.visemes = take.visemes if take else ""
			if not take:
				copy.silent_duration = line.duration()
		result.cues.append(copy)
	return result

func issues(source: DialogueBank) -> PackedStringArray:
	var errors := PackedStringArray()
	var registrations := {}
	var seats := {}
	var slots := {}
	for post in assignments:
		if not post or not post.member or post.slot.is_empty():
			errors.append("Puesto sin identificar o sin personaje")
			continue
		if post.member.identity.is_empty():
			errors.append("%s sin identidad" % post.slot)
		if slots.has(post.slot):
			errors.append("Puesto repetido %s" % post.slot)
		slots[post.slot] = true
		if post.aircraft>=0:
			if seats.has(post.aircraft) or not post.flight or post.registration.is_empty() \
					or registrations.has(post.registration):
				errors.append("%s sin avión o equipo de vuelo propio" % post.slot)
			seats[post.aircraft] = true
			registrations[post.registration] = true
		if post.ground and not ResourceLoader.exists(post.member.body):
			errors.append("%s sin modelo de tierra" % post.slot)
		for kit: FlightKit in [post.ground,post.flight]:
			if kit and kit.mask and not kit.helmet:
				errors.append("%s lleva máscara sin casco" % post.slot)
	if source:
		for line in source.cues:
			if not line or not line.role:
				continue
			var post := at(line.role.id)
			if not post or not post.member:
				errors.append("Falta el puesto %s" % line.role.id)
			elif not post.member.take_for(line):
				errors.append("%s sin toma de %s" % [post.slot,line.id])
	return errors
