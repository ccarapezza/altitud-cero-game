class_name CombatTuning
extends Resource
## Tunables del combate (data-driven, editable en el inspector). Análogo a FlightTuning.
## Valores de arranque = los del prototipo viejo validado; tunear por sensación.

@export_group("Firma / detección")
@export_range(0.0, 1.0) var firma_umbral := 0.05  ## el buque te detecta si tu firma supera esto
@export var detect_alt_m := 40.0        ## por encima de esta altura te ven aunque estés lejos

@export_group("Buque enemigo")
@export var ship_hp := 5.0
@export var aa_range := 90.0            ## rango de detección/disparo AA (unidades)
@export var fire_interval := 1.7        ## seg entre disparos AA

@export_group("Cañón (jugador)")
@export var cannon_cd := 0.16           ## cadencia (seg)
@export var cannon_speed := 120.0       ## velocidad del proyectil (u/s)
@export var cannon_damage := 1.0

@export_group("Misil AA (enemigo)")
@export var aa_speed := 56.0
@export var aa_turn := 2.6              ## factor de guiado (peso del lerp)
@export var aa_damage := 1.0

@export_group("Ataque (bomba / Exocet)")
@export var lock_range := 460.0         ## alcance del lock de blancos (unidades)
@export var bomb_gravity := 26.0        ## gravedad de la caída balística (u/s²)
@export var bomb_damage := 4.0
@export var bomb_stock := 4             ## bombas cargadas bajo el avión (se sueltan de a una)
@export var exocet_stock := 3           ## misiles Exocet por vida
@export var exocet_ignite := 0.45       ## seg de caída balística antes de encender el motor
@export var exocet_cruise := 80.0       ## velocidad de crucero tras ignición (u/s)
@export var exocet_turn := 2.6          ## factor de guiado del Exocet
@export var exocet_damage := 6.0

@export_group("General")
@export var hit_radius := 12.0          ## radio de impacto de proyectiles
@export var proj_life := 9.0            ## vida máx del proyectil (seg)
@export var player_hp := 4              ## HP del avión del jugador
