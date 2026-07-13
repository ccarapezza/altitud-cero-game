class_name FlightTuning
extends Resource
## Tunables del vuelo y la cámara, expuestos para iterar el FEEL en el inspector.
## Editá el .tres (data/flight_tuning.tres) en vivo. Patrón data-driven (skill game-design-patterns).

@export_group("Velocidad")
@export var speed_min := 22.0          ## velocidad de pérdida
@export var speed_max := 62.0
@export var speed_start := 40.0
@export var throttle_rate := 26.0      ## cuánto cambia la velocidad por segundo

@export_group("Maniobra")
@export var pitch_rate := 2.0          ## rad/s de cabeceo (W/S) — subido para alcanzar G realistas
@export var roll_rate := 3.0           ## rad/s de alabeo (A/D) — permite rulos
@export var turn_from_bank := 1.5      ## vira al bancar (bank-to-turn): rad/s por sin(roll)
@export_range(0.0, 1.0) var pitch_expo := 0.82 ## curva expo del cabeceo: 0=lineal, 1=centro muy blando (extremos sensibles)
@export_range(0.0, 1.0) var roll_expo := 0.5   ## curva expo del alabeo
@export_range(0.0, 1.0) var bank_comp := 1.0   ## mantención de altitud (trim/altitude-hold): 1=mantiene altura sola (recto y viraje), 0=realista
@export var turn_assist := 0.7         ## qué tan rápido vira al bancar (rad/s por sin(banco)) — rotación pura, sin bleed

@export_subgroup("Auto-nivelado")
@export var auto_level := true          ## al soltar el stick, vuelve a vuelo recto y nivelado
@export var roll_center_rate := 2.4     ## qué tan rápido las alas vuelven a nivel
@export var pitch_center_rate := 0.7    ## qué tan rápido el morro vuelve al horizonte (suave)
@export var level_bank_limit := 50.0    ## grados: más allá de este banco el nivelado de alas suelta (permite acrobacia/invertido)
@export var level_pitch_limit := 7.0    ## grados: solo nivela el morro dentro de esta franja chica del horizonte; fuera te deja trepar/picar

@export_group("Aerodinámica (modelo físico)")
@export var physical_lift := true       ## ON = vector velocidad + sustentación + pérdida; OFF = modelo viejo "sobre rieles"
@export var gravity := 24.0             ## fuerza de gravedad (unidades/s²) — tirón hacia abajo
@export var thrust_max := 40.0          ## empuje a acelerador full (A-4: T/W ~1.6, algo gamey vs real ~0.5)
@export var max_load := 7.33            ## G máx estructural del A-4 Skyhawk → la picada compromete (salida ancha)
@export var throttle_cruise := 0.5      ## acelerador inicial (0..1)
@export var throttle_change := 0.5      ## qué tan rápido cambia el acelerador (por segundo)
@export var lift_k := 0.04              ## ganancia de sustentación (L = lift_k · CL · v²)
@export var cl_slope := 5.0             ## pendiente de sustentación por radián de AoA
@export var aoa_crit_deg := 18.0        ## AoA crítico: pasado esto entra en PÉRDIDA (real ~15-16°, +margen de juego)
@export var aoa_warn_deg := 14.0        ## AoA de alarma: suena la bocina unos grados antes del crítico
@export var stall_cl_frac := 0.45       ## a cuánto cae la sustentación en pérdida profunda (fracción del máx)
@export var drag_k := 0.007             ## resistencia parásita (sube con v²) — ajustada para tope ~1080 km/h (A-4)
@export var induced_k := 0.016          ## resistencia inducida (sube con la sustentación²) — baja: conserva energía al trepar/virar
@export var aoa_limit_margin := 5.0     ## fly-by-wire: dentro de estos grados del crítico cuesta más tirar (no te pasás de pérdida solo). 0 = sin límite
@export var aoa_limit_v_lo := 20.0      ## bajo esta velocidad (u) el limitador se apaga → podés entrar en pérdida (habilita el tirabuzón)
@export var aoa_limit_v_hi := 36.0      ## sobre esta velocidad el limitador va full (protege el stall acelerado en combate)
@export var stall_aoa_max_deg := 12.0   ## grados sobre el crítico donde el AoA se topa (ala totalmente despegada) → evita tumbling a 90°
@export var stall_drag := 0.045         ## resistencia EXTRA en pérdida (ala despegada frena → se desangra la velocidad)
@export var weathervane := 0.8          ## estabilidad tipo veleta: qué tan rápido el morro se alinea con la trayectoria (CG/cola). ∝ velocidad. SIEMPRE < autoridad del stick

@export_subgroup("Planeo dead-stick (stats del avión)")
## Sin motor el avión trima a estos dos valores (de acá se derivan el AoA de trim y el factor de drag,
## ver aircraft.gd _compute_glide_params). Cambiás el perfil de planeo del avión tocando sólo estos números.
@export var glide_speed_kn := 200.0     ## velocidad de MEJOR PLANEO (kn). A-4 ~200. (200 km/h sería pérdida)
@export var glide_ratio := 7.5          ## RELACIÓN DE PLANEO (L/D): km adelante por km de caída. A-4 ~7-8; planeador ~40
@export var glide_wv_boost := 1.5       ## dead-stick: veleta ×esto para seguir la senda (más alto = sale de picadas más solo/rápido)
@export var glide_drag_v0 := 45.0       ## dead-stick: sobre esta velocidad (u) el drag vuelve a full (rampa +15) → la picada muerta conserva su terminal
## Nota: el AoA objetivo de la veleta ya NO es fijo — se calcula para dar sustentación = peso
## a la velocidad actual (vuelo nivelado a cualquier velocidad; acelerar no trepa). Ver aircraft.gd.
@export var stall_pitch_auth := 0.4     ## autoridad de cabeceo en pérdida — más alta: recuperás más fácil
@export var stall_drop := 2.5           ## el morro cae en pérdida (rad/s) — más suave
@export var stall_break_deg := 6.0      ## en cuántos grados pasado el crítico la pérdida llega a full (rampa larga = entrada gradual)
@export var speed_cap := 160.0          ## tope de seguridad DURO (no debería tocarse; los límites reales mandan)

@export_subgroup("Picada (dive boost)")
## Con drag puro la terminal de picada = √(gravity/drag_k) ≈ 840 km/h, por debajo del tope nivelado
## (empuje 40 > peso 24). Para que una picada EMPINADA —aún sin motor— pueda cruzar Vne (el clásico
## "graveyard dive"), sumamos un "peso" extra hacia abajo, activo SÓLO con el morro empinado y rápido.
## En nivel/trepada o a velocidad de combate = 0 (no toca el feel).
@export var dive_boost := 23.0          ## tirón extra hacia abajo en picada vertical (u/s²). 0 = física pura (terminal ~840)
@export var dive_boost_v0 := 55.0       ## velocidad (u) donde empieza a sentirse; rampa suave hasta Vne. Debajo, picadas normales sin cambios

@export_subgroup("Tirabuzón (spin)")
## En pérdida con asimetría de alabeo, un ala se pierde más → autorrotación que se auto-sostiene mientras
## mantengas la palanca atrás (el instinto). Salís soltando/empujando (contraintuitivo). Subir spin_rate/hold
## o bajar spin_recover = más difícil salir. Buscá que NO sea forzado: que pida asimetría real para arrancar.
@export var spin_stall_min := 0.15      ## qué tan metido en pérdida (stall_t 0..1) para que arranque
@export var spin_rate_max := 2.5        ## rotación máxima del tirabuzón (rad/s)
@export var spin_build := 1.4           ## qué tan rápido acelera (rad/s²)
@export var spin_recover := 2.0         ## qué tan rápido frena al soltar/empujar (rad/s²) — bajo = más difícil salir
@export var spin_hold := 1.6            ## sostén: cuánto re-carga la nariz mientras gira (rad/s) → se auto-sostiene

@export_group("Límites: piloto y estructura")
@export var vne := 75.0                 ## velocidad a no exceder (unidades ≈ 1080 km/h): sobre esto, compresibilidad
@export var compress_auth_min := 0.45   ## autoridad de control mínima en sobrevelocidad (más alto = menos "duro")
@export var compress_tuck := 0.6        ## tendencia a picar por compresibilidad (Mach tuck), rad/s
@export var g_grey_start := 4.0         ## G donde empieza el greyout (visión de túnel) — realista
@export var g_black := 5.5              ## G de blackout (pantalla negra, aún consciente)
@export var gloc_stress_limit := 4.5    ## "reserva": G·segundos acumulados antes del G-LOC (desmayo)
@export var gloc_recover := 4.0         ## segundos de G-LOC sin control
@export var g_neg_redout := 2.0         ## G negativas donde empieza el redout

@export_group("Altitud")
@export var alt_start := 30.0          ## altura inicial (unidades)
@export var crash_y := 0.6             ## tocar el agua = impacto

@export_subgroup("Pata Agua (rasante)")
## La "pata Agua" del triángulo: cerca del mar el mantenedor de trayectoria se desvanece → volar bajo
## exige pilotear a pulso (la física sola te castiga). Arriba sigue relajado. Ver aircraft.gd `_fly_physical`.
@export var agua_band_alt := 40.0      ## metros: por debajo de esto empieza a apagarse la mantención de altitud
@export_range(0.0, 1.0) var agua_hold_floor := 0.0  ## fracción de mantención que queda al ras (0 = física pura, sin red)
@export var agua_sink := 0.0           ## empuje extra hacia abajo (u/s²) al ras, ∝ cercanía. 0 = solo hold-fade; >0 = el mar "tira"
@export_range(0.05, 1.0) var agua_ctrl_floor := 0.5 ## autoridad de mando al ras (1=normal): más bajo = menos sensible, "se mueve poco"
@export var agua_smooth := 5.0         ## amortiguación del mando al ras (rate del filtro; más bajo = más amortiguado/lento)

@export_subgroup("Wave Skimmer Overdrive")
## LA RECOMPENSA del riesgo (cierra el triángulo): volar al ras CASTIGA (te hunde, ×1.5 fuel, mandos
## amortiguados). Esto es el PREMIO: aguantá el rasante `skim_arm_time` seg → OVERDRIVE = +empuje y
## +daño. Y te dura `skim_hold_time` al salir de la banda → esa es tu VENTANA DE ATAQUE al asomarte.
@export var skim_arm_time := 4.0       ## seg al ras (dentro de la banda Agua) para cargar el overdrive
@export var skim_hold_time := 5.0      ## seg que aguanta al salir de la banda (la ventana para atacar)
@export var skim_thrust_mult := 1.35   ## ×empuje en overdrive (la "+velocidad")
@export var skim_damage_mult := 1.5    ## ×daño de tus armas en overdrive
## El empuje base ya te deja JUSTO en Vne, así que el +empuje del overdrive te metería en
## sobrevelocidad (buffet + mandos duros + Mach tuck) → el premio castigaría. Por eso el overdrive
## también SUBE el Vne: por ese rato el avión aguanta más. La velocidad extra es premio puro.
@export var skim_vne_mult := 1.25      ## ×Vne mientras el overdrive está activo (sobremarcha)

@export_group("Fuel (pata del triángulo)")
@export_range(0.0, 1.0) var fuel_start := 1.0  ## combustible inicial / al respawnear (1=lleno; bajalo para testear)
@export var fuel_burn := 0.010         ## consumo base (fracción/seg) a acelerador full y gran altura
@export_range(0.0, 1.0) var fuel_idle := 0.4  ## fracción del consumo a acelerador cero (ralentí)
@export var fuel_low_mult := 1.5       ## ×consumo en la banda Agua (rasante): la "pata Fuel" del triángulo
@export_range(0.0, 1.0) var fuel_warn := 0.20 ## fracción para la alarma de poco combustible

@export_group("Radar (firma / pata del triángulo)")
@export var radar_full_alt := 150.0    ## metros: a esta altura la firma de radar llega al 100% (alto = visible). EMCON la fuerza a 0.

@export_group("Cámara chase")
@export var chase_dist := 17.0
@export var chase_h := 5.5
@export var chase_look := 34.0
@export var chase_lerp := 5.5
@export var cam_up_blend := 0.25       ## cuánto sigue el alabeo (bajo = se ven los rulos)
@export var fov_base := 50.0
@export var fov_boost := 18.0          ## FOV extra a velocidad máxima

@export_group("Cámara 3·4 táctica")
@export var tac_height := 48.0         ## altura relativa sobre el avión
@export var tac_back := 42.0
@export var tac_lerp := 6.0

@export_group("Mundo")
@export var meters_per_unit := 4.0     ## escala para mostrar altitud en metros
