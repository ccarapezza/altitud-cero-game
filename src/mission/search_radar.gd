class_name SearchRadar
extends RefCounted
## El sensor guarda observaciones. El vuelo y la mesa deciden cuándo se
## puede explorar. Un ciclo válido congela la lectura y vuelve a espera.
signal cue(id: StringName)
enum Reading { IDLE, PARTIAL, ADJUST, EMPTY, SIGNAL, TRACK, EXPIRED }
const ORIGIN := Vector2(0,.72)
var route: NavalRoute
var emitting := false
var focus := 0
var scale_index := 1
var gain := 5
var sweep := 0.
var exposure := 0.
var age := 0.
var completed := 0
var missed_once := false
var signalled := false
var reading := Reading.IDLE
var cursor := Vector2.ZERO
var traces := PackedVector3Array()
var selected := -1
var selection_age := 0.
var zoom := false
var feedback := ""
var feedback_s := 0.

func _init(data: NavalRoute) -> void:
	route = data

func message(value: String, seconds := 2.) -> void:
	feedback = value
	feedback_s = seconds

func scale_factor() -> float:
	return 1.7 if scale_index == 0 else 1. if scale_index == 1 else .64

func project(point: Vector3) -> Vector2:
	return ORIGIN+(Vector2(point.x,point.y)-ORIGIN)*scale_factor()

func sector_center() -> Vector2:
	return project(Vector3(route.reference.x,route.reference.y,0.))

func remaining(i: int) -> float:
	return maxf(0.,route.stale_s*lerpf(.35,1.,traces[i].z)-age)

func strength(i: int) -> float:
	if i<0 or i>=traces.size():
		return 0.
	var echo := traces[i]
	if project(echo).length()>.94:
		return 0.
	var lifetime := route.stale_s*lerpf(.35,1.,echo.z)
	return echo.z*remaining(i)/lifetime

func nearest(radius := .166) -> int:
	var picked := -1
	for i in traces.size():
		var dist := cursor.distance_to(project(traces[i]))
		if strength(i)>0. and dist<radius:
			radius = dist
			picked = i
	return picked

func adjustment() -> StringName:
	if scale_index==0:
		return &"scale"
	if gain<3 or gain>8:
		return &"gain"
	return &""

func command(action: StringName) -> void:
	match action:
		&"scope_zoom": zoom = not zoom
		&"radar_emit":
			feedback_s = 0.
			emitting = not emitting
			reading = Reading.IDLE if emitting else Reading.PARTIAL
			sweep = 0.
		&"radar_prev",&"radar_next": focus = 1-focus
		&"radar_up",&"radar_down":
			var offset := 1 if action == &"radar_up" else -1
			if focus == 0:
				scale_index = clampi(scale_index+offset,0,2)
			else:
				gain = clampi(gain+offset,0,10)
			if selected>=0 and strength(selected)<=0.:
				selected = -1
		&"erase_echo":
			selected = -1
			message("Marca borrada")
		&"designate":
			var picked := nearest()
			if picked<0:
				message("Acercá el cursor a un eco")
				return
			selected = picked
			selection_age = age
			cue.emit(&"mark")
			message("Eco marcado")

func tick(dt: float, in_sector: bool, new_area: bool, offset := 0.) -> void:
	feedback_s = maxf(0.,feedback_s-dt)
	age += dt
	selection_age += dt
	if not traces.is_empty() and age >= route.stale_s:
		traces.clear()
		reading = Reading.EXPIRED
	if selected >= 0 and (selection_age >= route.stale_s or strength(selected)<=0.):
		selected = -1
		reading = Reading.EXPIRED
	if not emitting:
		return
	exposure += dt
	if not in_sector:
		# Hace falta mantener la maniobra durante toda la lectura.
		emitting = false
		sweep = 0.
		reading = Reading.PARTIAL
		return
	sweep += dt/route.sweep_s
	if sweep < 1.:
		return
	sweep = 0.
	completed += 1
	if adjustment():
		reading = Reading.ADJUST
		return
	if missed_once and (not signalled or not new_area):
		reading = Reading.SIGNAL
		return
	emitting = false
	sweep = 1.
	feedback_s = 0.
	if not missed_once:
		missed_once = true
		reading = Reading.EMPTY
		cue.emit(&"empty")
		return
	age = 0.
	traces.clear()
	for i in route.echoes.size():
		var point := route.echoes[i]
		point.x += offset
		point.z = clampf(point.z+(gain-5)*.115,0.,1.)
		traces.append(point)
	if selected>=0:
		if strength(selected)>0.:
			selection_age = 0.
		else:
			selected = -1
	reading = Reading.TRACK
	cue.emit(&"contacts")

func status() -> String:
	if feedback_s > 0.:
		return feedback
	if reading==Reading.ADJUST and adjustment():
		return "Escala insuficiente" if adjustment()==&"scale" else "Revisá la ganancia"
	if emitting:
		return "Barriendo…   %d %%" % int(sweep*100.)
	match reading:
		Reading.PARTIAL: return "Lectura interrumpida"
		Reading.EMPTY: return "Barrido completo · sin ecos"
		Reading.SIGNAL: return "Esperando nuevo sector"
		Reading.EXPIRED: return "Referencia vencida"
		Reading.TRACK: return "Marca vigente" if selected >= 0 else "Lectura completa"
	return "En espera"
