extends RefCounted
## Actuación de un rostro hm08. Los ejes y los contornos de los párpados
## corresponden a la pose de reposo del modelo. Los tiempos pertenecen a la toma.

const JAW := { "A":.53, "E":.29, "I":.17, "O":.39, "U":.16, "M":0., "S":.11, "F":.15, "L":.24 }
# Segundos del reloj de actuación. El patrón se puede repetir o pausar
# sin depender del número de cuadros ni del reloj de la máquina.
const BLINKS := [1.23,5.36,7.49,12.63,16.86,19.51,23.08,28.72,31.56]
var _head: int
var _rig: Skeleton3D
var _center: Vector3
var _look := Vector2.ZERO
var _cheeks := 0.
var _doubt := 0.
var _attention := 0.
var _squint := 0.
var _press := 0.
var _waiting := 0.
var _held_reaction := 0.
var _expressiveness := 1.
var _tilt_scale := 1.
var tilt_angle := 0.
var reading := false
var _fixation := Vector2.ZERO
var _channels := {}
var _values: Dictionary[String, float] = {}
var _mix: Dictionary[String, float] = {}
var _skin: ShaderMaterial
var _eyes: ShaderMaterial

func blink_at(time: float) -> float:
	var t := fposmod(time,35.)
	for instant: float in BLINKS:
		var d := t-instant
		if d < -.08:
			break
		if d < .17:
			return smoothstep(-.076,0.,d)*(1.-smoothstep(.026,.157,d))
	return 0.

func _init(rig: Skeleton3D, member: CrewMember) -> void:
	_rig = rig
	for letter: String in JAW:
		_mix[letter] = 0.
	_expressiveness = member.emphasis
	_tilt_scale = member.nod_scale
	_head = rig.find_bone("head")
	for part in ["Piel","Ojos","Cejas","Dientes","Lengua","Bigote"]:
		var mesh := rig.get_node_or_null(part) as MeshInstance3D
		if not mesh:
			continue
		for i in mesh.get_blend_shape_count():
			var key := String(mesh.mesh.get_blend_shape_name(i))
			if not _channels.has(key):
				_channels[key] = []
			_channels[key].append([mesh,i])
			_values[key] = 0.
	var eyes := rig.get_node("Ojos") as MeshInstance3D
	_skin = (rig.get_node("Piel") as MeshInstance3D).material_override
	_skin.set_shader_parameter(&"matiz",member.skin_detail)
	_skin.set_shader_parameter(&"relieve",member.skin_relief)
	_skin.set_shader_parameter(&"con_detalle",member.skin_detail!=null and member.skin_relief!=null)
	_skin.set_shader_parameter(&"tono_pelo",member.hair_tint)
	_skin.set_shader_parameter(&"canas",member.grey_temples)
	_center = eyes.get_aabb().get_center() - rig.get_bone_global_rest(_head).origin
	for part in ["Ojos", "Cejas", "Cabello", "Mechones", "Bigote"]:
		var mesh := rig.get_node_or_null(part) as MeshInstance3D
		if not mesh:
			continue
		if part in ["Cabello","Bigote"] and not rig.has_node("Mechones"):
			continue
		var material := ShaderMaterial.new()
		match part:
			"Ojos":
				material.shader = preload("res://shaders/ojos_hangar.gdshader")
				material.set_shader_parameter(&"pigmento",member.iris_tint)
				_eyes = material
			"Cejas":
				material.shader = preload("res://shaders/cejas.gdshader")
				material.set_shader_parameter(&"pelo",mesh.get_active_material(0).albedo_texture)
				material.set_shader_parameter(&"tono_pelo",member.hair_tint)
			"Cabello":
				material.shader = preload("res://shaders/pelo_corto.gdshader")
				material.set_shader_parameter(&"canas",member.grey_temples)
				material.set_shader_parameter(&"tono_pelo",member.hair_tint)
			"Bigote":
				material.shader = preload("res://shaders/bigote.gdshader")
			"Mechones":
				material.shader = preload("res://shaders/mechones.gdshader")
		mesh.material_override = material

func eye_position() -> Vector3:
	return _rig.get_bone_global_pose(_head)*_center

func _weight(key: String, value: float) -> void:
	if not _values.has(key) or absf(_values[key]-value)<.0001:
		return
	_values[key] = value
	for channel: Array in _channels[key]:
		channel[0].set_blend_shape_value(channel[1],value)

func _pulse(x: float, onset: float, peak: float, end: float) -> float:
	return smoothstep(onset,peak,x)*(1.-smoothstep(peak,end,x))

# La mirada cambia de punto antes que la cabeza. El gesto sale del guion
# y de la fase de la frase, incluso si se silencia la voz.
func direct(line: RadioCue, speaking: bool, p: float, delta: float, answering := false) -> void:
	var tilt := 0.
	var doubt := 0.
	var press := 0.
	var squint := .33 if reading else .09
	var attention := .43 if reading else .16
	var offset := Vector2.ZERO
	if line:
		_held_reaction = 0.
		_waiting = 0.
		if speaking and line.gesture in [&"preguntar",&"contener"]:
			_waiting = .82 if line.gesture==&"contener" else .36
		if line.gesture in [&"informar",&"objetar",&"contener"]:
			_held_reaction = .9
	else:
		_waiting = maxf(0.,_waiting-delta)
		_held_reaction = maxf(0.,_held_reaction-delta)
	if speaking:
		match line.gesture:
			&"ofrecer":
				doubt = .48*_pulse(p,.22,.65,.98)
				tilt = .041*_pulse(p,.19,.62,1.)
				attention += .33*smoothstep(.28,.7,p)
			&"acordar":
				tilt = -.035*_pulse(p,.05,.25,.46)
				squint += .36*_pulse(p,.31,.68,.95)
			&"informar":
				attention = .37+.3*smoothstep(.41,.66,p)
				squint = .25+.26*_pulse(p,.42,.68,1.)
				tilt = -.027*_pulse(p,.07,.23,.48)
				press = .52*smoothstep(.89,.98,p)
			&"objetar":
				doubt = .54+.34*_pulse(p,.08,.37,.79)
				squint += .38*_pulse(p,.31,.54,.92)
				tilt = .047*_pulse(p,.08,.49,.99)
			&"contener":
				doubt = .49+.33*_pulse(p,.21,.51,.92)
				squint += .31*smoothstep(.32,.72,p)
				attention = .58
				tilt = -.037*smoothstep(.03,.52,p)
				press = .46*smoothstep(.79,.91,p)
			&"tranquilizar":
				attention = .5-.28*smoothstep(.25,.65,p)
				tilt = .025*_pulse(p,.02,.31,.63)
			&"preguntar":
				var start := _pulse(p,.0,.175,.38)
				var emphasis := _pulse(p,.32,.55,.81)
				var wait := smoothstep(.61,.82,p)
				doubt = .68*start+.94*emphasis+.65*wait
				tilt = -.053*emphasis-.044*wait
				squint = .16+.51*emphasis+.35*wait
				attention = .14+.23*_pulse(p,.19,.32,.44)
				press = .32*smoothstep(.87,.99,p)
				offset.x = -.027*smoothstep(.52,.57,p)
			&"convocar", &"indicar", &"recorrer", &"recalcar":
				var cue := _pulse(p,.04,.19,.43)
				var final := _pulse(p,.51,.76,.98)
				attention += .31*cue+.37*final
				tilt = .035*cue-.032*final
				doubt = .45*cue if line.gesture==&"indicar" else .16*final
				squint += .27*final
				offset.x = .036*cue-.022*final
			&"orientar":
				tilt = .036*_pulse(p,.02,.26,.49)
				attention = .34+.33*_pulse(p,.58,.77,.96)
				squint = .21+.44*_pulse(p,.74,.83,1.)
			&"asentir":
				squint = .18+.39*_pulse(p,.09,.23,.52)
				tilt = -.031*_pulse(p,.3,.47,.7)
	elif answering:
		# Al aceptar la tarea, consulta la carta y vuelve a mirar al guía.
		attention = .36+.32*smoothstep(.4,.71,p)
		squint += .25*_pulse(p,.49,.74,.98)
		tilt = -.023*_pulse(p,.3,.59,.9)
		offset.y = .108*_pulse(p,.37,.445,.64)
		press = .31*_pulse(p,.57,.82,1.)
	elif line and line.gesture in CrewMotion.RESTRAINED:
		# Primero se fija la mirada, después se tensa el labio.
		var tension := 1.
		if line.gesture==&"informar":
			tension = smoothstep(.54,.71,p)
		elif line.gesture==&"tranquilizar":
			tension = 1.-smoothstep(.27,.65,p)
		attention = .24+.43*tension
		doubt = .56*tension
		press = .14+.62*tension
		squint += .26*tension
		tilt = -.023*tension
		offset.y = .029*_pulse(p,.43,.5,.58)
	elif line:
		# Al escuchar, primero acusa recibo y después coteja la carta.
		var reaction := _pulse(p,.13,.31,.56)
		var consider := _pulse(p,.53,.76,.97)
		if line.gesture==&"preguntar":
			reaction = _pulse(p,.17,.44,.87)
			consider *= .36
		elif line.gesture==&"recalcar":
			reaction *= .46
			consider = _pulse(p,.49,.84,1.)
		attention += .32*consider
		doubt = .34*reaction
		press = .52*reaction+.68*consider
		squint += .38*consider
		tilt = .027*reaction-.021*consider
		offset = Vector2(-.024*reaction+.036*consider,.012*reaction)
		if not reading:
			# De un ojo a la boca del interlocutor y de vuelta a su mirada.
			# Dos fijaciones breves, con distinto tiempo de reacción por actor.
			var seconds := p*line.duration()
			var glance := _pulse(seconds,.34,.43,.96)-.7*_pulse(seconds,1.34,1.45,2.1)
			offset += Vector2(.017*glance,.027*maxf(0.,glance))
	else:
		# El silencio que separa las voces todavía forma parte de la reacción.
		var residual := smoothstep(0.,.48,_held_reaction)
		press = .2+.43*residual
		var hold := smoothstep(0.,.24,_waiting)
		doubt = maxf(.65*hold,.48*residual)
		attention += .37*residual
		tilt = -.044*hold
		squint += .35*hold
		offset.x = -.027*hold
	if reading:
		# Recorrer dos puntos de la carta con los ojos mientras el cuello
		# mantiene el mismo apoyo, también en el silencio previo al corte.
		offset.y += .074
		offset.x += lerpf(-.038,.034,smoothstep(.73,.75,p) if line else 1.)
	# Mezclar en segundos para que el gesto sobreviva al final del audio
	# y vuelva al reposo sin un salto de un cuadro.
	var ease := 1.-exp(-delta*12.)
	_doubt = lerpf(_doubt,clampf(doubt*_expressiveness,0.,1.),1.-exp(-delta*(19. if line else 3.6)))
	_attention = lerpf(_attention,attention,ease)
	_squint = lerpf(_squint,squint,ease)
	_press = lerpf(_press,press,ease)
	tilt_angle = lerpf(tilt_angle,tilt*_tilt_scale,1.-exp(-delta*7.))
	_fixation = offset

func _sample(keys: String, j: int, amount: float) -> void:
	if j<0 or j>=keys.length():
		return
	var letter := keys[j]
	if _mix.has(letter):
		if letter!="M":
			_mix[letter] += amount
		return
	# Una marca vacía aislada en mitad de una sílaba no es reposo.
	# Dejar intactas las pausas más largas y el contacto de M/P/B.
	if letter=="." and j>0 and j+1<keys.length():
		var a := keys[j-1]
		var b := keys[j+1]
		if _mix.has(a) and _mix.has(b) and a!="M" and b!="M":
			_mix[a] += .35*amount
			_mix[b] += .31*amount

func _articulate(keys: String, pos: float) -> void:
	# Curva cuadrática en el reloj de la toma. La boca prepara la vocal
	# siguiente y suelta la anterior sin guardar estado entre fotogramas.
	for letter: String in JAW:
		_mix[letter] = 0.
	var contact := 0.
	for j in range(roundi(pos)-1,roundi(pos)+2):
		if j<0 or j>=keys.length():
			continue
		var d := absf(pos-j)
		var amount := .75-d*d if d<.5 else .5*(1.5-d)*(1.5-d)
		if keys[j]=="M":
			contact += amount
		else:
			_sample(keys,j-1,.13*amount)
			_sample(keys,j,.69*amount)
			_sample(keys,j+1,.18*amount)
	# Incluso una sola muestra de contacto tiene que poder sellar la boca.
	_mix["M"] = smoothstep(.06,.73,contact)

func _speak(cue: RadioCue, progress: float, level: float, delta: float) -> void:
	var keys := cue.visemes if cue else ""
	var pos := 0.
	if not keys.is_empty() and cue.audio and cue.audio.get_length()>0.:
		pos = progress * cue.duration() * keys.length() / cue.audio.get_length()
	_articulate(keys,pos)
	var opening := (1.-smoothstep(.25,.8,_mix["M"]))*(.69+.31*level)
	var jaw := 0.
	var spread := 0.
	for letter: String in JAW:
		var amount := _mix[letter] if letter=="M" else _mix[letter]*opening
		# Conservar las comisuras relajadas al pasar por vocales abiertas.
		if letter in ["I","E","S"]:
			amount *= .78
		_weight("Boca_"+letter,amount)
		jaw += amount*JAW[letter]
		if letter in ["E","I","S"]:
			spread += amount
	var fallback := level if keys.is_empty() else 0.
	_weight("Habla",fallback)
	_weight("Mandibula",jaw+.36*fallback)
	var cheeks := minf(1.,.46*spread+.43*level+.24*jaw)
	_cheeks = lerpf(_cheeks,cheeks,1.-exp(-delta*(23. if cheeks>_cheeks else 11.)))
	_weight("Mejillas",_cheeks)
	_weight("Presion",_press*(1.-level))

func perform(target: Vector3, cue: RadioCue, progress: float, level: float, blink: float,
		delta: float) -> void:
	# El objetivo está en coordenadas del actor. Restar el giro efectivo del
	# cráneo evita que ojos y cabeza apliquen la misma rotación dos veces.
	var head := _rig.get_bone_global_pose(_head)
	var dir := head.affine_inverse()*target - _center
	var aim := Vector2(atan2(dir.x,dir.z),-atan2(dir.y,Vector2(dir.x,dir.z).length()))
	_look = _look.lerp((aim+_fixation).limit_length(.35),1.-exp(-delta*33.))
	_weight("OjoIzq",maxf(0.,_look.x)/deg_to_rad(23.))
	_weight("OjoDer",maxf(0.,-_look.x)/deg_to_rad(23.))
	# La tapa superior acompaña al iris al levantar la vista. El resto
	# del recorrido vertical lo completa el cuello.
	var up := clampf(-_look.y/deg_to_rad(13.),0.,1.)
	_weight("OjoArriba",.62*up)
	_weight("Alzar",up*(1.-blink))
	var down := minf(1.,maxf(0.,_look.y)/deg_to_rad(22.))
	_weight("OjoAbajo",down)
	_weight("Leer",down*(1.-blink))
	_weight("Arco",4.*blink*(1.-blink))
	_skin.set_shader_parameter(&"cierre",blink)
	_eyes.set_shader_parameter(&"cierre",blink)
	var accent := 0.
	if cue:
		match cue.gesture:
			&"preguntar":
				accent = .39*_pulse(progress,.0,.15,.37)+.43*_pulse(progress,.34,.51,.94)
			&"convocar", &"indicar", &"recorrer", &"recalcar":
				accent = .43*_pulse(progress,.0,.13,.35)+.31*_pulse(progress,.61,.80,.97)
			&"orientar", &"asentir":
				accent = .35*_pulse(progress,.0,.16,.58)
	_weight("Pregunta",accent)
	_weight("Duda",_doubt)
	_weight("Atencion",_attention*(1.-accent))
	_weight("Entrecerrar",(.09+.24*_squint)*(1.-accent)*(1.-blink))
	_weight("ParpadoInferior",_squint*(1.-blink)*(1.-.65*down))
	_speak(cue,progress,level,delta)
	# Frente y sienes reaccionan a músculos distintos, incluso en silencio.
	var tension := Vector2(.62*_doubt+accent,.76*_squint+.24*_cheeks)
	_skin.set_shader_parameter(&"tension",tension.clamp(Vector2.ZERO,Vector2.ONE))
