# Altitud Cero — proyecto del juego (Full 3D)

Shmup táctico de combate naval, **Guerra de Malvinas 1982**. Pilotás aviones argentinos contra la
Task Force británica, volando **a ras del mar** para esconderte del radar. Godot **4.6**, **Forward+**,
**desktop-first**. Este es el **proyecto real**; los prototipos viejos viven en `/home/ccarapezza/altitud-cero`.

## GDD (fuente de verdad)
Documentación **HTML-first**, unificada y navegable. Hub: **[`docs/index.html`](docs/index.html)**.
- **`docs/gdd.html`** — GDD: visión, pilares, **triángulo Agua↔Fuel↔Radar**, mecánicas, HUD, aviones, campaña, roadmap.
- **`docs/misiones.html`** — campaña de 6 misiones en **orden cronológico real**: M1 San Carlos / A-4 (1 may),
  M2 Sheffield / Étendard (4 may), M3 Crippa / MB-339 (21 may), M4 Pucará / Goose Green (28-29 may),
  **M5 Invincible / Étendard (30 may)**, **M6 Bahía Agradable / A-4 (8 jun)**. Fichas operativas verificadas.
- **`docs/aviones.html` · `armamento.html` · `pilotos.html` · `guiones.html`** (placeholder de guiones);
  **`docs/moodboard/Moodboard.html`** = referencias. Estilo compartido: `docs/assets/altitud.css`.
- Las versiones viejas (`GDD.md`, `misiones-operativas.md`, `GDD-C.html`) están en **`docs/archive/`**.

## Estado actual
Hecho: **modelo de vuelo físico** + mundo (océano/cielo/sombras) + **instrumentos** + sandbox de feel
+ **triángulo completo** (patas Agua, Fuel y **Radar/firma**, validadas por sensación)
+ **combate Fase 1** (firma/EMCON + un buque con AA + cañón)
+ **combate Fase 2** portado (lock `Tab` + bomba balística + **Exocet 2 fases**, en `src/combat/`).
**Falta portar** (del proto viejo `/home/ccarapezza/altitud-cero`, `scripts/d3_*`, `scenes/Main3D.tscn`):
**Fase 3** = HUD de combate completo (radar-scope, brackets de lock, stock de armas visual);
luego misiones. Próximo gran hito: **vertical slice = M1 jugable**.
Plan del port: `~/.claude/plans/si-armemos-el-plan-jolly-forest.md`.

**[RESUELTO] Pata Agua del triángulo** (validada por sensación): a baja cota (banda `agua_band_alt`=40 m)
el modelo cobra volar bajo con 3 efectos combinados, todos en `aircraft.gd` `_fly_physical` y tuneables
en `flight_tuning.tres` (subgrupo *Pata Agua*): **(1)** el mantenedor de trayectoria se **desvanece**
(`agua_hold_floor`=0); **(2)** un **tirón hacia abajo localizado** (`agua_sink`=8, ∝ cercanía al agua) que
actúa aunque estés con el stick; **(3)** mandos **poco sensibles y amortiguados** al ras
(`agua_ctrl_floor`=0.5, `agua_smooth`=5) para poder sostener el nivel con inputs finos. Arriba de la banda
todo queda relajado/instantáneo como antes. Resultado: rasante = "calmo pero tenso, sostenido a pulso".

**[RESUELTO] Pata Fuel del triángulo** (validada por sensación): combustible 0..1 en `aircraft.gd` que se
quema ∝ acelerador y **×1.5 en la banda Agua** (`fuel_low_mult`), con alarma de bajo nivel y **flameout**
(sin empuje) al vaciarse; respawn = tanque lleno. Tunables en `flight_tuning.tres` (grupo *Fuel*): duración
por `fuel_burn`. HUD muestra `FUEL %` + avisos. **Falta:** reabastecimiento en vuelo (KC-130), es de misión.

**[RESUELTO] Pata Radar (firma) + combate Fase 1** (se siente bien, tune fino pendiente): `aircraft.gd`
`signature()` = 0 con EMCON, si no ∝ altitud (`radar_full_alt`=150 m, *inversa* de la banda Agua). Combate
**desacoplado** en `src/combat/` (`combat_system` orquesta · `enemy_ship` con AA que te detecta por firma ·
`projectile` cañón/AA; la AA pierde el lock con EMCON), data-driven en `data/combat_tuning.tres`, señales por
**EventBus** (`player_hit`/`ship_destroyed`/`weapon_fired`/…). HP en `aircraft.gd` (respawn a 0). Controles
nuevos: **Espacio** cañón, **F** EMCON. HUD muestra `FIRMA % · EMCON · HP`.

**[RESUELTO] Combate Fase 2 — armas de ataque** (portado, verificado headless; tune fino pendiente): todo
vive en `src/combat/combat_system.gd` (lock + input de armas) y `projectile.gd` (nuevos *kinds*), sin tocar
`aircraft.gd` (sigue enfocado en vuelo). **(1) Lock** (`Tab` / joy LB): cicla al buque vivo más cercano
**adelante** del avión, dentro de `lock_range` (emite `EventBus.lock_changed`; se suelta solo si el buque
muere). **(2) Bomba** (`B` / joy Ⓑ): sólo fase balística (gravedad `bomb_gravity`), explota en agua o buque;
sin lock ni stock. **(3) Exocet** (`R` / joy RB): necesita **lock + stock** (`exocet_stock`=3); sale con el
impulso real del avión (`velocity`), **cae como bomba** `exocet_ignite`=0.45 s, luego **enciende** el motor
(`exocet_cruise`, estela de partículas) y **guía** al buque lockeado (`exocet_turn`). Tunables en
`combat_tuning.tres` (grupo *Ataque*). HUD muestra `LOCK <dist> · EXOCET x<n>`.

**[RESUELTO] Planeo en flameout + velocidad terminal de picada** (verificado headless): dos ajustes en
`aircraft.gd` `_fly_physical`. **(1) Planeo:** al vaciarse el tanque el **mantenedor de trayectoria**
(`fp_hold`) se **suelta** (factor `powered`=0 con `fuel<=0`) → un motor muerto ya no sostiene altura, la
física te lleva a un **planeo real** (picás y sostenés velocidad) en vez de mantener nivel, desangrar y caer
en pérdida (era el conflicto pérdida↔planeo). **(2) Dive boost:** con drag puro la terminal de picada
`√(gravity/drag_k)`≈840 km/h queda *debajo* del tope nivelado (empuje 40 > peso 24) y una picada muerta
nunca cruzaba Vne. Se agrega un **"peso" extra hacia abajo** (`dive_boost`=23) activo **sólo** con el morro
empinado **y** rápido (rampa `dive_boost_v0`=55 u → `vne`): en nivel/trepada o a velocidad de combate = **0**
(no toca tope nivelado, punch, G, pérdida ni rasante). Verificado: tope nivelado sigue ~1074 km/h; picada
vertical muerta ahora llega a **~1179 km/h** cruzando Vne a zona Mach tuck (el "graveyard dive"). Tunables en
`flight_tuning.tres` (*Aerodinámica → Picada*).

## Estructura
- `scenes/Main.tscn` → `src/sandbox.gd` — escena principal (feel sandbox): arma ambiente + océano +
  avión + cámara + referencias + HUD.
- `src/player/aircraft.gd` (~450 líneas) — **EL modelo de vuelo físico** (lo más importante).
- `src/player/flight_tuning.gd` + `data/flight_tuning.tres` — **todos los tunables** (Resource editable
  en inspector): velocidad, sustentación, empuje, G, Vne, AoA, veleta, expo, etc. **Perfil A-4 Skyhawk.**
- `src/world/flight_camera.gd` — cámara **chase** (After Burner) + **3·4 táctica**, toggle `[C]`.
- `src/world/ocean.gd` (shader de agua), `reference_field.gd` (solo boyas; los buques los spawnea el combate).
- `src/combat/` — **combate Fase 1+2** (desacoplado): `combat_system.gd` (orquesta + lock + input de armas,
  lo instancia `sandbox.gd`), `enemy_ship.gd` (buque con AA), `projectile.gd` (cañón/AA/bomba/Exocet),
  `combat_tuning.gd` + `data/combat_tuning.tres`.
- `shaders/sky.gdshader` (nubes procedurales), `shaders/vignette.gdshader` (overlay de G).
- `src/ui/debug_hud.gd` + `artificial_horizon.gd` (ADI) + `altimeter.gd` — HUD con instrumentos.
- `src/autoload/game_state.gd`, `event_bus.gd` — autoloads (singletons + bus de señales).
- `scenes/AddonTest.tscn` + `src/addon_test.gd` — experimento con el addon `simplified_flightsim`
  (RigidBody). **Descartado como base de vuelo** (el nuestro es mejor para jet); se deja como referencia.

## Modelo de vuelo (en `aircraft.gd`, modo `physical_lift`)
6DOF sin gimbal, **vector velocidad con inercia**; actitud directa con el stick, vira **bancando**.
Emergente y tunable: **AoA + pérdida** (con whip-stall hacia adelante, **limitador de AoA** fly-by-wire),
**G del piloto** (greyout→G-LOC, viñeteado), **Vne + Mach tuck** (gateado para no invertir), **veleta**
(estabilidad), **mantenedor de trayectoria** (`fp_hold`: con cabeceo en reposo y avión derecho mantiene
el ángulo; se desengancha al maniobrar o invertido), **viraje coordinado** (rotación, gateado a ~nivel),
**compensación de viraje**, **curvas expo**, soporte **joystick**.

## Controles
**Teclado:** `W/S` cabeceo · `A/D` alabeo/vira · `E/Q` acelerador · `Espacio` cañón · `B` bomba ·
`Tab` lock · `R` Exocet · `F` EMCON · `C` cámara.
**Joystick (Xbox):** stick izq cabeceo+roll (expo) · gatillos RT/LT acelerador · Ⓐ cañón · Ⓑ bomba ·
LB lock · RB Exocet · Ⓧ EMCON · Ⓨ cámara.

## Cómo correr / verificar (IMPORTANTE)
- **Binario Godot:** `/home/ccarapezza/Downloads/godot/Godot_v4.6.3-stable_linux.x86_64` (no está en PATH).
- **Chequeo headless de compilación:**
  `"$BIN" --headless --path . --quit-after 3 2>&1 | grep -iE "error|parse|invalid|inferred"`
- **Screenshot** (hay display real en `:1`):
  `DISPLAY=:1 "$BIN" --path . res://scenes/Main.tscn & sleep 6; DISPLAY=:1 import -window root /tmp/x.png`
  (recortá con `convert` para mirar instrumentos/HUD).
- **Verificación de física por serie temporal:** insertá un `print(...)` temporal en `_fly_physical`
  y corré headless con `--quit-after N` para medir comportamiento (subida/picada/viraje/etc.). Sacalo
  siempre después (`grep -n DEBUG`/`DBG`).

### Gotchas (este proyecto)
- **La inferencia desde Variant se trata como ERROR.** Tipá explícito (`var x: Vector3 = ...`), usá
  `absi() % n` (no `absf()`), evitá `:=` cuando el valor es Variant. Si compila falla por esto, tipá.
- **`class_name` nuevos** no se ven en headless hasta un rescan: `"$BIN" --headless --editor --quit --path .`
- No uses `Date.now()`/`Math.random()` — irrelevante (es GDScript), pero ojo con `randf()` solo en runtime.

## Notas de proceso
- Loop de feel: editar tunable → headless print/serie temporal → screenshot → ajustar. Confirmá con el
  usuario por feel (no se juzga solo por captura).
- El usuario validó muchas decisiones de vuelo iterando; el `flight_tuning.tres` tiene los valores finales.
- Skills útiles: `tune-mechanic` (loop de feel), `game-design-patterns`, `godot-dev`.
