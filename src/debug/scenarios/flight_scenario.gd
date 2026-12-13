class_name FlightScenario
extends RefCounted
## Un ESTADO INICIAL conocido + (opcional) un GUION de mandos. Lo usan dos clientes:
##  - las trazas doradas (`tests/flight/`): estado inicial + guion → serie temporal reproducible;
##  - el panel de debug (F1): sólo el estado inicial, como teletransporte.
##
## Convención de mandos (la misma de PilotIntent): pitch + = tirar (morro arriba) · roll + = alabeo a la
## derecha · throttle + = más acelerador. Todo en -1..1.

## Los mandos del guion se cuantizan a 1/64: son exactos en float32, así que la traza es reproducible
## bit a bit venga el mando por `Input` o por un `PilotIntent`.
const STICK_STEP := 1.0 / 64.0
## Control de altitud (para los tramos `hold_alt`): proporcional al error + amortiguado por la vertical.
const HOLD_KP := 0.15    ## mando por metro de error
const HOLD_KD := 0.06    ## mando por m/s de velocidad vertical


class Segment extends RefCounted:
	var t0 := 0.0
	var t1 := 0.0
	var pitch := 0.0
	var roll := 0.0
	var throttle := 0.0
	var hold_alt_m := NAN    ## si no es NAN, el cabeceo lo decide el control de altitud (ignora `pitch`)


var id: StringName = &""
var title := ""
var protects := ""           ## qué comportamiento protege (sale en el reporte de las trazas)
var duration := 10.0         ## segundos de traza

# --- Estado inicial ---
var alt_m := 320.0
var speed := 40.0            ## unidades/s
var pitch_deg := 0.0         ## + = morro arriba
var bank_deg := 0.0          ## + = ala derecha abajo
var throttle := 0.5
var fuel := 1.0

var segments: Array[Segment] = []


static func make(p_id: StringName, p_title: String, p_protects: String, p_duration: float) -> FlightScenario:
	var s := FlightScenario.new()
	s.id = p_id
	s.title = p_title
	s.protects = p_protects
	s.duration = p_duration
	return s


## Estado inicial (encadenable).
func start(p_alt_m: float, p_speed: float, p_pitch_deg: float = 0.0, p_bank_deg: float = 0.0,
		p_throttle: float = 0.5, p_fuel: float = 1.0) -> FlightScenario:
	alt_m = p_alt_m
	speed = p_speed
	pitch_deg = p_pitch_deg
	bank_deg = p_bank_deg
	throttle = p_throttle
	fuel = p_fuel
	return self


## Tramo de mandos fijos entre t0 y t1 (encadenable). Fuera de todo tramo = manos libres.
func input(t0: float, t1: float, p_pitch: float = 0.0, p_roll: float = 0.0, p_throttle: float = 0.0) -> FlightScenario:
	var s := Segment.new()
	s.t0 = t0
	s.t1 = t1
	s.pitch = p_pitch
	s.roll = p_roll
	s.throttle = p_throttle
	segments.append(s)
	return self


## Tramo en que un control simple sostiene una altitud (para volar dentro de la banda Agua sin piloto).
func hold_alt(t0: float, t1: float, target_alt_m: float, p_throttle: float = 0.0) -> FlightScenario:
	var s := Segment.new()
	s.t0 = t0
	s.t1 = t1
	s.throttle = p_throttle
	s.hold_alt_m = target_alt_m
	segments.append(s)
	return self


## Mandos del guion en el instante `t`: Vector3(pitch, roll, throttle), cuantizados.
func stick_at(t: float, alt_now_m: float, vy_ms: float) -> Vector3:
	for s in segments:
		if t >= s.t0 and t < s.t1:
			var p: float = s.pitch
			if not is_nan(s.hold_alt_m):
				p = clampf(HOLD_KP * (s.hold_alt_m - alt_now_m) - HOLD_KD * vy_ms, -1.0, 1.0)
			return Vector3(snappedf(p, STICK_STEP), snappedf(s.roll, STICK_STEP), snappedf(s.throttle, STICK_STEP))
	return Vector3.ZERO


## Actitud inicial como Basis (X adelante · Y arriba · Z derecha, igual que `Aircraft.orient`).
func initial_basis() -> Basis:
	var b := Basis()
	b = b.rotated(b.z.normalized(), deg_to_rad(pitch_deg))
	b = b.rotated(b.x.normalized(), deg_to_rad(bank_deg))
	return b.orthonormalized()
