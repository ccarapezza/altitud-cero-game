class_name HudState
extends RefCounted
var naval := false
## LA COSTURA DEL HUD. Foto de datos plana y read-only del estado del juego.
##
## Contrato: `hud.gd` es el ÚNICO archivo que conoce Aircraft/CombatSystem/Camera y llena esto
## una vez por frame. TODOS los widgets del HUD leen SOLO de acá — nunca tocan el juego.
##
## Para un dev de HUD: si necesitás un dato nuevo, agregá el campo acá y pedí que `hud.gd::_sample()`
## lo llene. No abras `aircraft.gd` ni `combat_system.gd`.

# --- Vuelo ---
var alt_m := 0.0            ## altitud (metros)
var speed_kmh := 0.0
var speed_kn := 0.0
var throttle_pct := 0.0     ## 0..100
var engine_pct := 0.0
var aircraft_id: StringName
var fuel_pct := 0.0         ## 0..100
var aoa_deg := 0.0
var g_load := 1.0
var pitch_deg := 0.0        ## + = morro arriba
var bank_deg := 0.0         ## rotación del horizonte, negativa al inclinar a la derecha
var slip := 0.0             ## bolita, -1..1. Positiva hacia la derecha del tablero
var bank := 0.0             ## alabeo normalizado -1..1
var heading_rad := 0.0      ## rumbo (para la brújula del radar)

# --- Piloto / daño (efectos de pantalla) ---
var blackout := 0.0         ## 0..1 velo por G+ (greyout→blackout)
var redout := 0.0           ## 0..1 tinte rojo por G−
var hit_flash := 0.0        ## 0..1 flash de daño recibido
var buffet := 0.0           ## 0..1 vibración (sobrevelocidad / pre-pérdida)

# --- Estado de combate del avión ---
var signature := 0.0        ## firma de radar 0..1 (alto = visible)
var skim_charge := 0.0      ## Wave Skimmer Overdrive: carga 0..1 (sube volando al ras)
var overdrive := false      ## overdrive enganchado (+empuje, +daño)
var emcon := false
var hp := 0
var max_hp := 0
var store_capacity := 0
var store_label := ""
var gun_rounds := 0
var watching_load := false
var practice_left := 0.
var bombs := 0              ## bombas restantes en los pilones
var exocets := 0

# --- Avisos (el widget decide cómo mostrarlos y con qué prioridad) ---
var is_gloc := false
var stall_warning := false  ## pre-pérdida o pérdida
var is_stalled := false     ## pérdida real
var is_spinning := false    ## tirabuzón
var is_overspeed := false
var at_g_limit := false
var is_flameout := false
var is_fuel_low := false

# --- Lock (blanco enganchado) ---
var lock_valid := false
var lock_dist_m := 0.0
var lock_screen := Vector2.ZERO   ## posición en PANTALLA del blanco (ya proyectada) — para los brackets
var lock_on_screen := false       ## false si está detrás de la cámara / fuera de vista

# --- Contactos para el radar-scope ---
## Cada contacto: { "pos": Vector2, "locked": bool }
## `pos` ya viene en el marco del radar: +Y = adelante del avión, +X = derecha, en unidades de mundo.
## El widget solo escala al radio del scope y dibuja. No necesita saber de rumbos ni mundo.
var contacts: Array[Dictionary] = []

# --- Cabina (vista interna) ---
var in_cockpit := false           ## true = cámara de cabina → se dibuja el glass + el panel
## Símbolos del HUD de combate, YA proyectados a pantalla por hud.gd (el widget es 2D puro):
var fpm_screen := Vector2.ZERO    ## vector velocidad (flight path marker): hacia dónde vas DE VERDAD
var fpm_on_screen := false
var boresight_screen := Vector2.ZERO   ## a dónde apunta el MORRO (cruz de puntería del cañón)
var boresight_on_screen := false

# --- Misión (estructura en 3 actos) ---
var act: StringName = &"ingreso"   ## ingreso / picada / rasante (lo setea hud.gd al oír act_changed)

# --- Misión: objetivo y guía (los llena hud.gd desde el MissionDirector) ---
var mission_on := false             ## hay una misión corriendo; si no, los widgets de misión no dibujan
var mission_complete := false
var mission_cue: StringName = &""   ## qué te pide el juego AHORA (id; `objective_panel` lo pasa a texto)
var mission_notice: StringName = &""    ## aviso grande: derribado / estrellado / reinicio / hundido / cumplida
var mission_notice_left := 0.0      ## segundos que le quedan al aviso (para desvanecerlo)
var mission_time_s := 0.0           ## segundos de vuelo del intento
var ships_alive := 0
var ships_total := 0
# Buque de referencia (el enganchado o, si no, el más cercano a flote): el rombo que guía hasta la flota.
var target_valid := false
var target_dist_m := 0.0
var target_bearing_deg := 0.0       ## hacia dónde queda respecto de tu morro (+ = a tu derecha)
var target_screen := Vector2.ZERO   ## posición en PANTALLA (ya proyectada)
var target_on_screen := false       ## false si está detrás de la cámara
var help_open := false              ## tarjeta de ayuda abierta

# --- Contexto ---
var cam_name := "—"

# Campaña. Las lecturas siguen en unidades de simulación hasta llegar al instrumento.
var sortie_leg := 0
var strike := false
var lesson: FlightLesson
var lesson_progress := 0.
var banked := false
var sight := 0.
var observing := false
var can_look := false
var can_identify := false
var observe_ft := 0
var home_ft := 0
var large_panel := false
var use_pad := false
var inverted := false
var assisted := false
var vertical_mps := 0.0
var release_pitch := false
var refuel_phase := 0
var refuel_error := Vector3.ZERO
var closure_mps := 0.
var refuel_fraction := 0.
var refuel_call := ""
var basket_radius := 0.
var tanker_ahead := false

## La proyección horizontal cambia de sentido al pasar por la vertical.
func off_horizon() -> bool:
	return absf(pitch_deg) > 60.0 or absf(bank_deg) > 100.0
