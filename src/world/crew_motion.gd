class_name CrewMotion
extends RefCounted
## Acotaciones independientes del esqueleto. Los cuatro canales son mano
## derecha, mano izquierda, avance del torso y asentimiento.
const Clip := preload("res://src/world/crew_clips.gd")
# El banco también contiene acciones de locomoción y de taller. Sólo
# estos gestos expresan la posición de las manos relativa al tablero.
const HANDS := preload("res://data/personal/animaciones/manos.tres")
const GESTURES := [&"convocar",&"preguntar",&"indicar",&"recorrer",&"orientar",
		&"asentir",&"recalcar",&"despejar",&"apoyo"]
const RESTRAINED := [&"informar",&"objetar",&"contener",&"tranquilizar"]
var _clips: Dictionary[StringName,Clip] = {}
var digits: Animation
var finger_phase := 0.
var shoulders := Vector3.ZERO
var response := Vector4.ZERO
var fingers := Vector2.ZERO
var release := Vector2.ZERO
## Traslación de la muñeca en metros y orientación de la palma en radianes.
var right_hand := Vector3.ZERO
var left_hand := Vector3.ZERO
var right_palm := Vector3.ZERO
var left_palm := Vector3.ZERO
var pointing := 0.
var weight_shift := 0.
## Respiración al hablar y hombro que acompaña al brazo libre (derecho, izquierdo).
var inhale := 0.
var emphasis := 0.
var shoulder_lift := Vector2.ZERO
var _take: RadioCue
var _entries := PackedFloat32Array()
var subject: StringName
var reading := true
var glancing := false
var answering := false
var progress := 0.
var torso := Vector2.ZERO
var bank := 0.
var turn_blink := 0.
var _retarget := true
var _from := Vector2.ZERO
var _focus := Vector2.ZERO
var _elapsed := 0.
var _duration := 0.
var _blink_on_turn := false
var _weight := Vector4.ZERO
var _carry := 0.

## Preparación, acento y reposo en el tiempo normalizado de la frase.
func _beat(p: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start,peak,p)*(1.-smoothstep(peak,end,p))

func accent(gesture: StringName, p: float) -> Vector4:
	var right := 0.
	var left := 0.
	var reach := 0.
	var nod := 0.
	match gesture:
		&"convocar":
			right = _beat(p,.04,.26,.71)
			nod = .48*_beat(p,.19,.29,.44)
		&"preguntar":
			left = .72*_beat(p,.09,.51,.96)
			nod = -.53*_beat(p,.28,.72,.98)
		&"indicar":
			right = _beat(p,.39,.67,.99)
			reach = _beat(p,.45,.76,1.)
		&"recorrer":
			left = _beat(p,.08,.42,.92)
			reach = .76*_beat(p,.15,.59,.94)
		&"orientar":
			right = _beat(p,.01,.24,.56)
			left = .63*_beat(p,.56,.74,.98)
		&"recalcar":
			right = .87*_beat(p,.17,.35,.67)
			left = .72*_beat(p,.69,.82,.99)
			nod = .79*_beat(p,.68,.84,.98)
		&"asentir":
			right = .65*_beat(p,.12,.49,.95)
			left = .42*_beat(p,.31,.62,.96)
		&"ofrecer":
			right = .42*_beat(p,.08,.34,.82)
			nod = -.32*_beat(p,.35,.76,1.)
		&"acordar":
			nod = .72*_beat(p,.01,.15,.32)-.14*_beat(p,.2,.32,.43)
			reach = .26*_beat(p,.29,.62,.97)
	return Vector4(right,left,reach,nod)

func _during(interval: Vector2, p: float) -> bool:
	return interval.y>interval.x and p>=interval.x and p<=interval.y

## Leer las pausas una vez por toma. El cuerpo prepara una frase completa,
## sin copiar cada sílaba ni depender del volumen del mezclador.
func _phrases(line: RadioCue, member: CrewMember, dt: float) -> void:
	if line!=_take:
		_take = line
		_entries.clear()
		if line:
			var count := line.levels.length()
			var duration := line.audio.get_length() if line.audio else line.duration()
			var step := duration/maxi(1,count)
			var quiet := .25
			var last := -1.
			for i in count:
				var level := line.levels.unicode_at(i)-48
				if level>=3:
					if quiet>=.20 and i*step-last>.78:
						last = i*step
						_entries.append(last)
					quiet = 0.
				else:
					quiet += step
			if _entries.is_empty():
				_entries.append(minf(.21,.23*duration))
	var air := 0.
	var beat := 0.
	if line:
		var time := progress*line.duration()
		for start in _entries:
			var t := time-start
			air += _beat(t,-.26,-.046,.33)
			beat += _beat(t,-.04,.21,.65)-.24*_beat(t,.36,.61,.82)
	inhale = lerpf(inhale,air*member.emphasis,1.-exp(-dt*12.))
	emphasis = lerpf(emphasis,beat*member.emphasis,1.-exp(-dt*9.))

## El orador marca el acento. Los oyentes cargan un brazo o despejan
## la carta en momentos distintos según su ficha. Un gesto sin clip deja
## las manos en sus apoyos.
func _hands(line: RadioCue, speaking: bool, bias: float, dt: float) -> void:
	var r := Vector3.ZERO
	var l := Vector3.ZERO
	var palm_r := Vector3.ZERO
	var palm_l := Vector3.ZERO
	var chest := Vector3.ZERO
	digits = null
	if line:
		var clip_name := line.gesture
		var p := progress
		var scale := 1.
		# En una conversación entre dos, acompañar la pregunta con una
		# sola mano libre. El otro brazo sigue cargado sobre el casco.
		if speaking and clip_name==&"ofrecer":
			clip_name = &"asentir"
			scale = .58
		if not speaking:
			clip_name = &"despejar" if line.gesture==&"recorrer" else &"apoyo"
			if line.gesture in RESTRAINED:
				scale = .23
			p = clampf(p+.13*bias,0.,1.) if clip_name==&"despejar" else p
		if clip_name in GESTURES and Clip.LIBRARY.has_animation(clip_name):
			if not _clips.has(clip_name):
				_clips[clip_name] = Clip.new(clip_name)
			var clip := _clips[clip_name]
			chest = clip.at(&"pecho",p)*scale
			if clip_name==&"apoyo":
				chest *= Vector3(1.,bias,bias)
			else:
				if HANDS.has_animation(clip_name):
					digits = HANDS.get_animation(clip_name)
					finger_phase = maxf(0.,p-.04/maxf(.1,line.duration()))
				r = clip.at(&"mano_r",p)*scale
				l = clip.at(&"mano_l",p)*scale
				palm_r = clip.at(&"palma_r",p)*scale
				palm_l = clip.at(&"palma_l",p)*scale
				# Separar el arco de salida del de vuelta. La muñeca se
				# adelanta al acento y gira al recoger la mano. En la mesa
				# quedan intactos los puntos de apoyo del clip.
				var free_r := smoothstep(.045,.158,r.y)
				var free_l := smoothstep(.045,.158,l.y)
				var offer := .63*emphasis-.39*inhale
				var sweep := sin(TAU*p)
				r += free_r*Vector3(-.029*sweep,.032*offer,.045*offer)
				l += free_l*Vector3(.032*sweep,.036*offer,.052*offer)
				palm_r += free_r*Vector3(.13*offer,.13*sweep,-.105*offer)
				palm_l += free_l*Vector3(.14*offer,-.16*sweep,.16*offer)
	# El peso llega al brazo de apoyo mientras sube la otra mano. La
	# clavícula termina de bajar después de que la muñeca frena.
	var raised := Vector2(smoothstep(.014,.212,r.y),smoothstep(.014,.212,l.y))
	shoulder_lift = shoulder_lift.lerp(raised,1.-exp(-dt*8.))
	var follow := 1.-exp(-dt*24.)
	right_hand = right_hand.lerp(r,follow)
	left_hand = left_hand.lerp(l,follow)
	# La muñeca lidera el arco y la palma termina de girar a continuación.
	var settle := 1.-exp(-dt*16.)
	right_palm = right_palm.lerp(palm_r,settle)
	left_palm = left_palm.lerp(palm_l,settle)
	shoulders = shoulders.lerp(chest,1.-exp(-dt*15.))

## Cada actor conserva su punto de atención durante los silencios.
## El cambio de objetivo mueve los ojos de inmediato y recién después el cuello.
func attend(member: CrewMember, place: CrewPlace, line: RadioCue, speaker: StringName,
		p: float) -> void:
	if subject.is_empty():
		subject = place.listener
	if not line:
		return
	var speaking := place.slot==speaker
	var delay := 0. if speaking else minf(.8,member.reaction/maxf(.1,line.duration()))
	progress = clampf((p-delay)/(1.-delay),0.,1.)
	if p<delay or (not speaking and line.hold_listeners):
		return
	var next := speaker
	var chart := line.focus==RadioCue.Focus.CHART
	glancing = speaking and _during(line.chart_window,p)
	if speaking:
		var second := line.focus==RadioCue.Focus.PARTNER or _during(line.partner_window,p)
		next = place.confidant if second and not place.confidant.is_empty() else place.listener
		chart = chart or glancing
	elif line.gesture==&"convocar":
		chart = progress>.49+member.reaction*.53
	elif line.gesture==&"tranquilizar":
		# El alivio llega después de oír la respuesta, no al abrir la boca
		# el oficial. Queda la vista baja durante el silencio del último plano.
		chart = progress>.56+member.reaction
	if chart!=reading or (not chart and next!=subject):
		_retarget = true
	subject = next
	reading = chart

## El ojo ya cambió de objetivo. El cráneo empieza y termina el giro
## sin velocidad ni aceleración. Las correcciones del interlocutor se
## filtran aparte para que su respiración no vuelva a iniciar el giro.
func turn(member: CrewMember, current: Vector2, target: Vector2, delta: float) -> Vector2:
	if _retarget:
		_from = current
		_focus = target
		_elapsed = -member.eyes_lead
		var arc := _from.distance_to(target)
		_duration = .265+.397*arc+.23*member.reaction
		_blink_on_turn = arc>.67 and member.reaction>.16 and not reading
		_retarget = false
	else:
		_focus = _focus.lerp(target,1.-exp(-delta*7.))
	_elapsed += delta
	var t := clampf(_elapsed/_duration,0.,1.)
	var travel := t*t*t*(10.-15.*t+6.*t*t)
	var sweep := 16.*t*t*(1.-t)*(1.-t)
	var angle := _focus.x-_from.x
	var aim := _from.lerp(_focus,travel)
	# Bajar apenas la barbilla al cruzar la línea media. El torso sigue
	# más despacio que la cabeza y termina de asentarse después del giro.
	aim.y += .046*absf(angle)*sweep
	bank = -.048*angle*sweep
	turn_blink = _beat(_elapsed,.012,.086,.213) if _blink_on_turn else 0.
	torso = torso.lerp(aim,1.-exp(-delta*6.8))
	return aim

func sample(member: CrewMember, line: RadioCue, speaking: bool, voice: float, delta: float) -> void:
	_phrases(line if speaking else null,member,delta)
	_hands(line,speaking,member.hand_bias,delta)
	var target := Vector4.ZERO
	var touch := Vector2.ZERO
	var lift := Vector2.ZERO
	var point := 0.
	var bias := member.hand_bias
	var side := Vector2(.5+.5*bias,.5-.5*bias)
	var p := progress
	var shift := 0.
	if speaking:
		target = accent(line.gesture,p)
		# Tomar aire y dejar que la mano prepare el acento antes del torso.
		_carry = lerpf(_carry,voice,1.-exp(-delta*7.))
		var seconds := p*line.duration()
		target.w += .26*emphasis-.17*inhale
		target.z += .16*_beat(p,.0,.13,.56)+.08*_carry
		var ahead := minf(1.,p+.11/maxf(.1,line.duration()))
		var prep := accent(line.gesture,ahead)
		touch = Vector2(prep.x,prep.y)
		shift = (prep.y-prep.x)*.7+.32*bias*(inhale-emphasis)
		match line.gesture:
			&"convocar":
				lift.x = .74*_beat(p,.06,.15,.24)
			&"asentir":
				# Acentuar la confirmación y volver a escuchar en el mismo compás.
				target.w = _beat(seconds,.09,.34,.68)-.15*_beat(seconds,.48,.73,.98)
				target.w += .26*_beat(seconds,.72,.9,1.21)
				# El numeral cierra los dedos sobre el casco al confirmar.
				touch += side*.54*_beat(p,.26,.45,.73)
				target.z -= .16*_beat(p,.28,.64,.98)
				lift.x = .38*_beat(p,.14,.32,.42)
			&"preguntar":
				touch += side*.49*_beat(p,.1,.28,.57)
				target.z += .29*_beat(p,.21,.51,.98)
				lift.y = .6*_beat(p,.24,.48,.64)
			&"ofrecer":
				touch.y = .65*_beat(p,.11,.44,.85)
				target.z += .19*_beat(p,.23,.62,1.)
			&"acordar":
				target.w += .28*_beat(p,.52,.73,.92)
				touch = side*.44*_beat(p,.36,.62,.84)
			&"informar":
				# Peso en las palmas. No rematar la noticia con un ademán de orden.
				target.w = .16*_beat(p,.08,.22,.38)-.19*_beat(p,.54,.68,.92)
				target.z = -.29*_beat(p,.38,.74,1.)
				touch = side*.69*_beat(p,.24,.6,.96)
			&"objetar":
				shift = -.31*bias*_beat(p,.07,.33,.87)
				target.w = -.37*_beat(p,.1,.39,.85)
				touch.y = .77*_beat(p,.31,.63,.95)
			&"contener":
				target.w = -.38*_beat(p,.08,.58,.98)
				target.z = .47*_beat(p,.02,.51,1.)
				touch = side*.62*_beat(p,.01,.26,.95)
			&"tranquilizar":
				target.w = .46*_beat(seconds,.12,.46,.93)
				target.z = .18*_beat(p,.02,.27,.69)
			&"orientar":
				target.w += .4*_beat(p,.48,.58,.7)
				point = .58*_beat(p,.04,.26,.57)
				lift.x = .82*_beat(p,.04,.14,.22)
				lift.y = .5*_beat(p,.58,.71,.82)
			&"recalcar":
				target.z += .52*_beat(p,.48,.79,.99)
				touch.x += .67*_beat(p,.61,.72,.9)
				lift.x = .95*_beat(p,.19,.27,.35)
				lift.y = .59*_beat(p,.54,.65,.74)
			&"indicar", &"recorrer":
				touch += side*.55*_beat(p,.17,.27,.41)
				point = _beat(p,.27,.54,.95)
				lift.x = .82*_beat(p,.36,.49,.62)
	elif line:
		_carry = 0.
		# Al escuchar se cambia el apoyo una vez. Cada gesto tiene un
		# momento de respuesta y la ficha decide la mano y la amplitud.
		var attend_map := _beat(p,.27,.49,.86)
		var after := (p-.63)*line.duration()-member.reaction
		var respond := _beat(after,.0,.24,.56)-.13*_beat(after,.34,.57,.77)
		var hand := .28*attend_map
		target.z = .24*attend_map
		target.w = .21*respond
		match line.gesture:
			&"convocar", &"indicar", &"recorrer":
				hand = .46*_beat(p,.34,.63,.93)
				target.z += .23*_beat(p,.41,.72,1.)
				target.w = .18*_beat(p,.46,.61,.88)
			&"preguntar":
				target.w = -.25*_beat(p,.31,.61,.95)
				target.z = -.17*attend_map
			&"orientar", &"recalcar":
				target.w = (.48+.19*bias)*respond
				touch = side*.52*_beat(p,.53,.68,.9)
			&"asentir":
				target.w = .31*_beat(p,.19,.33,.53)
				hand *= .4
			&"acordar":
				if answering:
					# Un solo asentimiento al terminar de escuchar la indicación.
					target.w = .54*_beat(p,.69,.79,.91)-.09*_beat(p,.91,.95,1.)
					target.z = .13*_beat(p,.36,.51,.67)
					touch = side*.3*_beat(p,.59,.79,.98)
			&"informar", &"objetar", &"contener", &"tranquilizar":
				# Ante la noticia, interrumpir el cambio de apoyo habitual.
				# Los dedos se cierran primero y el pecho retrocede después.
				var relief := line.gesture==&"tranquilizar"
				var start := .29 if relief else (.52 if line.gesture==&"informar" else .09)
				var react := _beat(p,start,start+.22,1.)
				target = Vector4(0.,0.,-.42*react,(.38 if relief else -.26)*react)
				touch = side*(.19 if relief else .83)*react
				hand = .14*react
		target.x = hand*side.x
		target.y = hand*side.y
		if line.gesture not in RESTRAINED:
			touch += side*.38*_beat(p,.24,.43,.66)
		if reading:
			lift = side*.27*_beat(p,.52,.66,.75)
		# Al escuchar, corregir el apoyo una vez según la lateralidad del
		# actor. Los dos oyentes no vuelven juntos a la pose de reposo.
		var transfer := _beat(p,.08,.36+.13*bias,.96)
		if line.gesture in RESTRAINED:
			transfer *= .18
			attend_map *= .18
		shift = -bias*(attend_map*.38+.47*transfer)
		target.z += (.14-.15*bias)*transfer
	else:
		_carry = 0.
	# Amortiguar el relevo de voz y dejar volver los hombros con más lentitud.
	target.w *= member.nod_scale
	pointing = lerpf(pointing,point,1.-exp(-delta*9.))
	release = release.lerp(lift,1.-exp(-delta*18.))
	fingers = fingers.lerp(touch.clamp(Vector2.ZERO,Vector2.ONE),1.-exp(-delta*16.))
	weight_shift = lerpf(weight_shift,shift,1.-exp(-delta*5.5))
	_weight = _weight.lerp(target*member.emphasis,1.-exp(-delta*25.))
	response = response.lerp(_weight,1.-exp(-delta*27.))
