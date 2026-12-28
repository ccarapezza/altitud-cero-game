class_name NavalPanel
extends Control
## Instrumento compartido por la mesa y las vistas de vuelo. El panel
## sólo presenta muestras del sensor y envía órdenes discretas al director.
signal skip_practice
const TEXT := CampaignMenu.TEXT
const MONO := CampaignMenu.MONO
const PAPER := CampaignMenu.PAPER
const ICE := CampaignMenu.ICE
const GOLD := CampaignMenu.AMBER
const INK := Color("0c171cf2")
const SCOPE := Vector2(220,254)
const RADIUS := 167.
const BUTTONS := [&"radar_emit",&"designate",&"erase_echo",&"scope_zoom"]
var mission: NavalSortie
var instrument: SearchRadar
var assist := true
var practice := false
var cockpit := false
var reduced := false
var graduated := false
var effect: AudioStreamPlayer
var _second_click := 0.
var drag := -1
var last_y := 0.
var _panel := Transform2D.IDENTITY
var _inverted := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	if practice:
		effect = AudioStreamPlayer.new()
		effect.volume_db = -11.
		add_child(effect)
		instrument.cue.connect(_sound)

func _sound(id: StringName) -> void:
	effect.stream = preload("res://assets/audio/acople.wav") if id==&"mark" else preload("res://assets/audio/llave.wav")
	effect.pitch_scale = .77 if id==&"empty" else 1. if id==&"signal" else 1.53
	effect.play()
	if id==&"mark" and instrument.selected==instrument.route.focus:
		graduated = true

func reset_input() -> void:
	drag = -1

func _process(dt: float) -> void:
	if practice:
		if _second_click>0.:
			_second_click -= dt
			if _second_click<=0.:
				_sound(&"signal")
		instrument.tick(dt,true,true)
		poll(dt)
	queue_redraw()

func poll(dt: float) -> void:
	if mission:
		mission.player.landing.braking = Input.is_action_pressed(&"brake") and mission.player.landing.ground
	if practice or mission.leg == Sortie.Leg.SEARCH:
		var motion := Input.get_vector(&"cursor_left",&"cursor_right",&"cursor_up",&"cursor_down")
		instrument.cursor = (instrument.cursor+motion*dt*.84).limit_length(.96)

func _send(id: StringName) -> void:
	if practice:
		if id == &"go_home":
			skip_practice.emit()
		elif id == &"section_call":
			if not instrument.missed_once:
				instrument.message("Primero completá un barrido")
				return
			instrument.signalled = true
			instrument.message("Clic · clic")
			_sound(&"signal")
			_second_click = .19
		elif id == &"radar_emit" and instrument.missed_once and not instrument.signalled:
			instrument.message("Primero avisale al Dos")
		elif id == &"missile_order":
			instrument.message("Ensayo · carga asegurada")
		else:
			instrument.command(id)
	else:
		mission.command(id)

func _key_rect(i: int) -> Rect2:
	return Rect2(23+i*142,458,134,52)

func _knob(i: int) -> Vector2:
	return Vector2(495,164+i*158)

func _call_rect(i: int) -> Rect2:
	return Rect2(_guide_at()+Vector2(24+i*266,340 if practice else 244),Vector2(252,46))

func _guide_at() -> Vector2:
	return Vector2(48 if cockpit else size.x-614,125 if practice else 54)

func _skip_rect() -> Rect2:
	return Rect2(_guide_at()+Vector2(24,406),Vector2(518,50))

func handle(event: InputEvent) -> bool:
	var reading := practice or mission.leg==Sortie.Leg.SEARCH
	if event is InputEventMouse and reading:
		var point: Vector2 = _panel.affine_inverse()*event.position
		if event is InputEventMouseMotion:
			if drag>=0 and absf(point.y-last_y)>12.:
				_send(&"radar_up" if point.y<last_y else &"radar_down")
				last_y = point.y
			return drag>=0
		if event is InputEventMouseButton:
			if not event.pressed:
				drag = -1
				return false
			if event.button_index == MOUSE_BUTTON_LEFT:
				if practice and _skip_rect().has_point(event.position):
					skip_practice.emit()
					return true
				for i in 2:
					if _call_rect(i).has_point(event.position):
						_send(&"section_call" if i==0 else &"missile_order")
						return true
			if not Rect2(0,0,610,540).has_point(point):
				return false
			for i in 2:
				if point.distance_to(_knob(i))<62.:
					instrument.focus = i
					if event.button_index == MOUSE_BUTTON_LEFT:
						drag = i
						last_y = point.y
					else:
						_send(&"radar_up" if event.button_index==MOUSE_BUTTON_WHEEL_UP else &"radar_down")
					return true
			if event.button_index == MOUSE_BUTTON_LEFT:
				if point.distance_to(SCOPE) < RADIUS:
					instrument.cursor = (point-SCOPE)/RADIUS
					if instrument.nearest(.12)>=0:
						_send(&"designate")
				for i in BUTTONS.size():
					if _key_rect(i).has_point(point):
						_send(BUTTONS[i])
			return true
	if not event.is_pressed() or event.is_echo() or event is InputEventJoypadMotion:
		return false
	var actions := Bindings.SEARCH+[&"scope_zoom"] if reading else []
	if not reading and mission.leg in [Sortie.Leg.RUNWAY,Sortie.Leg.CLIMB,Sortie.Leg.FINAL]:
		actions = Bindings.FIELD
	if practice or mission.leg in [Sortie.Leg.CLIMB,Sortie.Leg.DESCENT,Sortie.Leg.REFUEL,Sortie.Leg.SEARCH]:
		actions = actions+[&"go_home"]
	for id: StringName in actions:
		if event.is_action_pressed(id):
			_send(id)
			return true
	return false

func _text(at: Vector2, value: String, color := ICE, px := 22, span := 530) -> void:
	ControlGlyphs.line(self,TEXT,at,value,px,color,span)

func _plate(rect: Rect2) -> void:
	draw_rect(rect,INK)
	draw_rect(rect,Color("72848b"),false,2)
	for x in [rect.position.x+9,rect.end.x-9]:
		for y in [rect.position.y+9,rect.end.y-9]:
			draw_circle(Vector2(x,y),3.,Color("75848a"))

func _draw() -> void:
	if not instrument:
		return
	if practice:
		_draw_scope()
		_draw_lesson()
		return
	if mission.leg in [Sortie.Leg.DONE,Sortie.Leg.REFUEL]:
		if mission.leg==Sortie.Leg.REFUEL:
			_text(Vector2(size.x-361,349),"{go_home}  Cancelar cita",PAPER,23,315)
		return
	var p := mission.player
	var wheels := p.landing
	var left := size.x-560.
	var box := Vector2(left,48)
	var gas := int(p.throttle*100.)
	var course := wrapf(rad_to_deg(atan2(p.orient.x.z,p.orient.x.x)),0.,360.)
	var line1 := ""
	var line2 := ""
	var line3 := ""
	var tag := ""
	var speed := p.speed_kn()
	var h := p.altitude_m()
	var pull := "{pitch_up}" if _inverted else "{pitch_down}"
	var push := "{pitch_down}" if _inverted else "{pitch_up}"
	match mission.leg:
		Sortie.Leg.RUNWAY:
			tag = "RÍO GRANDE    /    CABECERA"
			line1 = "{flaps_more}  Flaps 1     {throttle_up}  Gas a fondo"
			if speed > 100.:
				line1 = pull+"  Levantá el morro" if speed>=168. else "Mantené el eje hasta 170 kt"
			if assist and wheels.flap==0 and speed > 55.:
				line1 = "{flaps_more}  Flaps 1 para despegar"
			line2 = "{roll_left} {roll_right}  Corregir eje     {brake}  Freno"
			line3 = "Pista restante   %d m" % (mission.route.field.length_m-p.position.x*p.tuning.meters_per_unit)
		Sortie.Leg.CLIMB:
			tag = "SALIDA    /    SECCIÓN"
			line1 = "{gear}  Subí el tren    {flaps_less}  Flaps a 0"
			if h<40.:
				line1 = "Seguí subiendo antes de limpiar"
			if wheels.gear<.01 and wheels.extension<.01:
				line1 = "Circuito libre · volvé a la pista" if mission.definition.exercise==&"pista" else "Superá %d m y nivelá al 000°" % mission.route.climb_m
			line2 = "Altura %d m    Vertical %+.1f m/s" % [h,p.velocity.y*p.tuning.meters_per_unit]
			line3 = "{go_home}  Iniciar regreso"
		Sortie.Leg.DESCENT:
			tag = "NEPTUNE    /    10.35"
			line1 = "Rumbo 000°    ·    %d m al sector" % mission.distance_m
			line2 = push+"  Bajá de %d m" % mission.definition.observation_height
			if h<=mission.definition.observation_height:
				line2 = "Nivelá y sostené el rasante"
			if p.velocity.y < -3. and h<105.+p.jet.pullout_margin_m(p,.88):
				line2 = pull+"  Recuperá ahora"
			line3 = "{go_home}  Volver sin buscar"
		Sortie.Leg.SEARCH:
			_draw_scope()
			_draw_search(pull,push,course)
			return
		Sortie.Leg.RETURN:
			tag = "REGRESO    /    RÍO GRANDE"
			line1 = "Virá al 180° y nivelá las alas"
			line2 = "Tramo de reunión    %d m" % mission.distance_m
			line3 = "Dos vuelve por su cuenta" if mission.wing.separated else "Vigilá al Dos y la reserva"
			if mission.last_dip:
				line1 = push+"  Bajá de %d m" % mission.definition.observation_height
				line2 = "Volvé al rasante y virá al 180°"
		Sortie.Leg.FINAL:
			tag = "FINAL    /    RÍO GRANDE"
			line1 = "{gear}  Tren abajo     {flaps_more}  Flaps 2"
			line2 = "Eje 180°    ·    %d m al umbral" % maxi(0,int(mission.distance_m))
			line3 = "Altura %d m    Vertical %+.1f m/s" % [h-mission.route.field.elevation_m,p.velocity.y*p.tuning.meters_per_unit]
			if wheels.down and wheels.flap==2:
				line1 = "Gas 22 %  ·  corregí el descenso" if assist else "Mantené el eje y suavizá el toque"
			if mission.distance_m < -mission.route.field.length_m or absf(course-180.)>45.:
				line1 = "Circuito libre · buscá el eje a 180°"
			elif assist and h-mission.route.field.elevation_m<70. and (not wheels.down or wheels.flap<2):
				line1 = "¡Revisá el tren y los flaps!"
			elif h-mission.route.field.elevation_m<30.:
				line1 = "Suavizá el toque · nivelá las alas"
			if wheels.ground:
				line1 = "{throttle_down}  Gas a cero     {brake}  Frená"
				line2 = "Mantené la dirección hasta detenerte"
				line3 = "Pista restante   %d m" % (p.position.x*p.tuning.meters_per_unit)
	_plate(Rect2(box,Vector2(518,270)))
	_text(box+Vector2(23,43),tag,GOLD,24,472)
	_text(box+Vector2(23,85),line1,PAPER,24,475)
	_text(box+Vector2(23,126),line2,ICE,22,475)
	_text(box+Vector2(23,165),mission.hint if mission.hint_time>0. else line3,ICE,22,475)
	draw_line(box+Vector2(23,183),box+Vector2(495,183),Color("52636b"),1.)
	var flaps := str(wheels.flap) if is_equal_approx(wheels.extension,wheels.flap*.5) else "…"
	var gear := "BAJO" if wheels.gear>.99 else "ARRIBA" if wheels.gear<.01 else "MOV."
	draw_string(MONO,box+Vector2(23,214),"%03d°    %03d KT    GAS %d %%    %04d m" % [int(course)%360,speed,gas,h],HORIZONTAL_ALIGNMENT_LEFT,480,21,PAPER)
	draw_string(MONO,box+Vector2(23,248),"TREN %s   FLAPS %s   AM39 × %d" % [gear,flaps,p.armament.missiles],HORIZONTAL_ALIGNMENT_LEFT,480,21,GOLD)
	if h<31. and not wheels.ground and not wheels.strip.land(p.position*p.tuning.meters_per_unit):
		_text(Vector2(size.x*.5-116,208),"¡ALTURA!",GOLD,39)

func _draw_section() -> void:
	for i in 2:
		var area := _call_rect(i)
		var focus := (i==0 and _signal_ready()) or (i==1 and not practice and instrument.selected>=0)
		draw_rect(area,Color("303e45"))
		draw_rect(area,GOLD if assist and focus else Color("61747a"),false,1.6)
		var label := "{section_call}  Señal al Dos" if i==0 else "{missile_order}  Lanzar"
		if i==1 and practice:
			label = "{missile_order}  Inhibido"
		_text(area.position+Vector2(15,area.size.y*.5+7),label,PAPER,21,int(area.size.x)-26)

func _draw_scope() -> void:
	var r := instrument
	var s := 1.23 if r.zoom else .91
	if practice:
		s = 1.07 if r.zoom else .9
	var origin := Vector2(size.x-54-610*s if cockpit else 54,125 if practice else 54)
	_panel = Transform2D(0.,Vector2.ONE*s,0.,origin)
	draw_set_transform_matrix(_panel)
	_plate(Rect2(0,0,610,540))
	_text(Vector2(32,44),"AGAVE    /    ENSAYO" if practice else "AGAVE    /    SUPER ÉTENDARD",PAPER,23)
	draw_circle(Vector2(486,35),7.,GOLD if r.emitting else Color("555e51"))
	_text(Vector2(507,43),"EMI" if r.emitting else "ESP",ICE,19)
	AgavePlot.tube(self,SCOPE,RADIUS,r.sweep,r.gain,r.sector_center(),
		assist and r.missed_once and r.signalled and r.scale_index>0,r.emitting,reduced)
	for i in r.traces.size():
		if r.strength(i)>0.:
			var pos := SCOPE+r.project(r.traces[i])*RADIUS
			AgavePlot.echo(self,pos,10.,r.strength(i),i==r.selected)
	AgavePlot.cross(self,SCOPE+r.cursor*RADIUS,14.,r.nearest()>=0)
	for i in 2:
		var center := _knob(i)
		var selected := r.focus==i
		if assist and r.adjustment()==(&"scale" if i==0 else &"gain"):
			draw_arc(center,58.,0.,TAU,52,GOLD,4.)
		_text(center+Vector2(-61,-62),"ESCALA" if not i else "GANANCIA",GOLD if selected else ICE,19)
		draw_circle(center,48.,Color("030908"))
		draw_arc(center,52.,PI*.75,PI*2.25,42,GOLD if selected else ICE,2.)
		draw_circle(center,40.,Color("34454a"))
		draw_line(center+Vector2.UP*44.,center+Vector2.UP*54.,GOLD,3.)
		var level := r.scale_index*.5 if not i else r.gain*.1
		var mark := Vector2.from_angle(PI*(.75+1.5*level))
		draw_line(center+mark*22,center+mark*39,PAPER,5.)
		draw_string(MONO,center+Vector2(-35,8),str([1,2,4][r.scale_index] if not i else r.gain),HORIZONTAL_ALIGNMENT_CENTER,70,23,PAPER)
	_text(Vector2(411,411),"{radar_prev} {radar_next}  Elegir",ICE,18,175)
	_text(Vector2(411,440),"{radar_down} {radar_up}  Ajustar",ICE,18,175)
	for i in 4:
		var rect := _key_rect(i)
		draw_rect(rect,Color("34434a"))
		if assist and ((i==0 and _prompt_scan()) or (i==1 and r.nearest()>=0 and r.selected<0)):
			draw_rect(rect,GOLD,false,2.)
		var title := ["Cortar" if r.emitting else "Emitir","Marcar","Borrar","Zoom"][i] as String
		_text(rect.position+Vector2(9,34),"{"+str(BUTTONS[i])+"} "+title,PAPER,20,118)
	draw_rect(Rect2(23,521,560,5),Color("405452"))
	draw_rect(Rect2(23,521,560*r.sweep,5),AgavePlot.MINT)
	draw_set_transform(Vector2.ZERO)
	var top := origin+Vector2(0,540*s+8)
	_plate(Rect2(top,Vector2(610*s,78)))
	_text(top+Vector2(20,32),"{cursor_left} {cursor_up} {cursor_down} {cursor_right}   Cursor   ·   Clic para marcar",PAPER,20,int(570*s))
	var warning := r.exposure>r.route.exposure_s*.7 and not practice
	var guide := "Poca emisión disponible" if warning else r.status()
	if r.selected>=0 and not warning:
		guide += "    /    %d s" % ceili(r.remaining(r.selected))
	elif not practice and not assist and not warning:
		guide += "  ·  Parte al frente y a la derecha"
	_text(top+Vector2(20,64),guide,GOLD,21,int(570*s))

func _signal_ready() -> bool:
	return instrument.missed_once and not instrument.signalled and (practice or mission.low())

func _prompt_scan() -> bool:
	var r := instrument
	if r.emitting or r.adjustment() or not r.traces.is_empty():
		return false
	return (not r.missed_once or r.signalled) if practice else mission.ready_to_scan()

func _adjust_hint() -> String:
	var scale := instrument.adjustment()==&"scale"
	var knob := "Escala" if scale else "Ganancia"
	if instrument.focus!=(0 if scale else 1):
		return "{radar_next}  Elegí la perilla de "+knob
	var up := scale or instrument.gain<3
	return ("{radar_up}" if up else "{radar_down}")+"  "+knob+(" a 2" if scale else " a 5")

func _draw_lesson() -> void:
	var box := _guide_at()
	var r := instrument
	var title := "01    /    Primer barrido"
	var action := "{radar_emit}   Emití una vez"
	var why := "El Neptune nos pasó una zona."
	var detail := "Ahora la revisamos con nuestro radar."
	var step := 1.4
	if r.missed_once:
		step = 3.
		title = "02    /    Sin ecos"
		action = "{section_call}   Un toque, dos clics al Dos"
		why = "Bien. El barrido terminó en blanco."
		detail = "En vuelo, primero bajá. Acá ya estás abajo."
	if r.signalled:
		step = 5.4
		title = "03    /    Segunda búsqueda"
		action = "{radar_emit}   Volvé a emitir"
		why = "En vuelo, recorré el tramo bajo y subí."
		detail = "Acá ya estás en el segundo sector."
		if r.reading==SearchRadar.Reading.EXPIRED:
			why = "Se apagaron los ecos."
			detail = "Podés volver a barrer el mismo sector."
	if r.emitting:
		action = "Dejá que termine el barrido"
		why = "La barra de abajo muestra el avance."
		detail = "Si volvés a tocar Emitir, lo cortás."
	elif r.reading==SearchRadar.Reading.PARTIAL:
		why = "Se cortó el barrido. Probá otra vez."
		detail = "Tocá una sola vez y esperá."
	if not r.traces.is_empty():
		step = 6.
		title = "04    /    Compará los ecos"
		why = "El contorno celeste es la zona del parte."
		detail = "Mové la cruz al eco de adentro o hacé clic."
		action = "{designate}   Marcá el eco de la zona"
		if r.selected>=0:
			why = "Esa marca queda fuera de la zona."
			detail = "Probá con el eco de arriba a la derecha."
	if r.adjustment():
		action = _adjust_hint()
		why = "La escala cambia cuánto mar ves."
		detail = "La ganancia cambia el brillo de los ecos."
	if graduated:
		step = 7.
		title = "04    /    Práctica completa"
		action = "Ahí está. Marca confirmada."
		why = "El círculo ámbar señala tu elección."
		detail = "En vuelo, vos decidís si lanzás o volvés."
	_plate(Rect2(box,Vector2(566,480)))
	_text(box+Vector2(24,48),title,GOLD,29)
	AgavePlot.profile(self,Rect2(box+Vector2(34,70),Vector2(498,66)),step)
	_text(box+Vector2(24,187),why,PAPER,23)
	_text(box+Vector2(24,224),detail,ICE,22)
	draw_rect(Rect2(box+Vector2(24,255),Vector2(518,60)),Color("293e43"))
	_text(box+Vector2(40,294),action,PAPER,25,486)
	_draw_section()
	var skip := _skip_rect()
	draw_rect(skip,Color("6b8085"),false,1.5)
	_text(skip.position+Vector2(18,33),"{go_home}   "+("Seguir" if graduated else "Omitir práctica y seguir el plan"),ICE,22)

func _draw_search(pull: String, push: String, course: float) -> void:
	var box := _guide_at()
	var r := instrument
	var p := mission.player
	var h := p.altitude_m()
	var vz := p.velocity.y*p.tuning.meters_per_unit
	var band := r.route.search_band_m
	var low := mission.definition.observation_height
	var pass_two := r.signalled and mission.transit_left<=0.
	var tag := "SEGUNDA BÚSQUEDA" if pass_two else "PRIMERA BÚSQUEDA"
	var band_text := "%d–%d m" % [band.x,band.y]
	var prompt := "{radar_emit}  Emití una vez y esperá"
	var detail := "Mantené %s  ·  rumbo 000°" % band_text
	var rise := clampf(inverse_lerp(low,band.x,h),0.,1.)
	var step := (4. if pass_two else 0.)+rise
	if r.emitting:
		step += r.sweep*rise
	if not r.traces.is_empty():
		step = 6.
		var count := 0
		for i in r.traces.size():
			if r.strength(i)>0.:
				count += 1
		tag = "LECTURA    /    %d %s" % [count,"ECO" if count==1 else "ECOS"]
		prompt = "{designate}  Marcá el eco del sector celeste"
		detail = "Mové la cruz o hacé clic sobre el eco"
		if r.selected>=0:
			prompt = "{missile_order}  Lanzar    {go_home}  Volver"
			detail = "{erase_echo}  Borrar la marca y elegir otro"
		if mission.strike.committed:
			prompt = "Orden enviada"
			detail = "Esperá la separación de la carga"
	elif r.missed_once and not pass_two:
		tag = "SIN ECOS    /    RASANTE"
		step = 3.-rise
		detail = "Lectura completa. Volvé al rasante."
		prompt = push+"  Bajá de %d m" % low
		if mission.low():
			prompt = "{section_call}  Avisale al Dos"
			detail = "Una pulsación manda los dos clics"
		if r.signalled:
			step = 4.-mission.transit_left/r.route.gap_m
			tag = "TRAMO BAJO    /    %d m" % ceili(mission.transit_left)
			detail = "Hasta el nuevo sector    %d m" % ceili(mission.transit_left)
			if mission.low():
				prompt = "Seguí al 000° por debajo de %d m" % low
			if not mission.on_course():
				prompt = "Retomá el rumbo 000° y nivelá"
	elif not mission.in_band():
		prompt = (pull+"  Subí a " if h<band.x else push+"  Bajá a ")+band_text
		detail = "Nivelá las alas antes de emitir"
	elif not mission.on_course():
		prompt = "Nivelá y retomá el 000°"
	elif r.emitting:
		prompt = "Dejá que termine    ·    %d %%" % int(100.*r.sweep)
	elif r.reading==SearchRadar.Reading.EXPIRED:
		prompt = "{radar_emit}  Eco vencido · volvé a barrer"
	if r.adjustment() and (mission.ready_to_scan() or not r.traces.is_empty()):
		prompt = _adjust_hint()
		detail = "Escala 2   ·   Ganancia 5"
	if not assist:
		prompt = r.status()
		detail = "Lectura %s   /   Rasante ≤ %d m" % [band_text,low]
	if h<31. or (vz< -5. and h<50.+p.jet.pullout_margin_m(p,.88)):
		prompt = pull+"   ¡Recuperá altura!"
	_plate(Rect2(box,Vector2(566,357)))
	_text(box+Vector2(24,41),tag,GOLD,23)
	draw_string(MONO,box+Vector2(24,81),"%03d°    %03d kt    %03d m    %+.0f m/s" % [int(course)%360,p.speed_kn(),h,vz],HORIZONTAL_ALIGNMENT_LEFT,520,22,PAPER)
	AgavePlot.profile(self,Rect2(box+Vector2(32,93),Vector2(502,46)),step,2.5)
	_text(box+Vector2(24,182),prompt,PAPER,25,518)
	_text(box+Vector2(24,219),detail,ICE,22,518)
	_draw_section()
	_text(box+Vector2(24,331),"{go_home}  Regresar       {toggle_help}  Ayuda",ICE,21)
