# Altitud Cero — proyecto del juego (Full 3D)

Shmup táctico de combate naval, **Guerra de Malvinas 1982**. Pilotás aviones argentinos contra la
Task Force británica, volando **a ras del mar** para esconderte del radar. Godot **4.8**, **Forward+**,
**desktop-first**. Este es el **proyecto real**; los prototipos viejos viven en `/home/ccarapezza/altitud-cero`.

## GDD (fuente de verdad)
Documentación **HTML-first**, unificada y navegable. Hub: **[`docs/index.html`](docs/index.html)**.
- **`docs/direccion.html`** — maqueta HTML con arte conceptual y audio de prueba. `docs/.gdignore` mantiene las referencias fuera del importador de Godot.
- **`docs/gdd.html`** — GDD v0.4 de preproducción. El apartado `#godot` muestra la primera salida implementada. Incluye visión, pilares, **triángulo Agua↔Fuel↔Radar**, mecánicas, HUD, aviones, campaña, roadmap.
- **`docs/arquitectura.html`** — documento de diseño técnico (**v0.2: fases A y B implementadas; C–F son
  propuesta**): auditoría del prototipo, 5 capas, árbol de clases, patrones, panel de tuning, performance,
  integridad histórica y plan de migración por fases A–F. El GDD define el *qué*; éste, el *cómo*.
- **`docs/misiones.html`** — campaña de 6 misiones en **orden cronológico real**: M1 Trueno / A-4 (1 may),
  M2 Sheffield / Étendard (4 may), M3 San Carlos / Crippa / MB-339 (21 may), M4 Pucará / Goose Green (28-29 may),
  **M5 Invincible / Étendard (30 may)**, **M6 Bahía Agradable / A-4 (8 jun)**. Fichas de trabajo con fuentes pendientes de revisión.
- **`docs/aviones.html` · `armamento.html` · `pilotos.html` · `guiones.html`** (borrador de M1);
  **`docs/moodboard/Moodboard.html`** = referencias. Estilo compartido: `docs/assets/altitud.css`.
- Las versiones viejas (`GDD.md`, `misiones-operativas.md`, `GDD-C.html`) están en **`docs/archive/`**.

## Estado actual
La escena de inicio es `scenes/Campaign.tscn`. Incluye portada, Trueno, radio y archivo. El combate arcade se abre desde el menú mediante `scenes/Training.tscn`. Ver [guía de campaña](docs/campana.md) para modelos, recursos y pruebas.

Campaña y polígono comparten `JetDynamics` y `data/campaign/a4b_flight.tres`. La prueba de respuesta es `tests/FlightHandling.tscn`. El registro y las trazas del POC corresponden al laboratorio `scenes/Main.tscn`.

### Registro inicial del POC
Hecho: **modelo de vuelo físico** + mundo (océano/cielo/sombras) + **instrumentos** + sandbox de feel
+ **triángulo completo** (patas Agua, Fuel y **Radar/firma**, validadas por sensación)
+ **combate Fase 1** (firma/EMCON + un buque con AA + cañón)
+ **combate Fase 2** portado (lock `Tab` + bomba balística + **Exocet 2 fases**, en `src/combat/`).
El HUD de combate y la primera salida de campaña se incorporaron después de este registro.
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
por `fuel_burn`. HUD muestra `FUEL %` + avisos. La campaña admite reabastecimiento con KC-130 mediante `MissionDef.refuel`. Ver [configuración y pruebas](docs/campana.md#reabastecimiento-en-vuelo).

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

**[HECHO] Arquitectura · fases A y B** (verificadas con `tools/check.sh`; **falta validar por feel** que el
vuelo se siente igual tras pasar a tick fijo): **(A)** el avión ya no lee el teclado — lo maneja un `Controller`
que escribe un `PilotIntent`; la simulación corre a **tick fijo de 120 Hz** (`_physics_process`) con
interpolación; 9 **trazas doradas** protegen la matemática del vuelo. **(B)** autoload `Tuning` (tunables en
vivo, A/B, guardar, recarga en caliente) + autoload `Debug` (panel `F1`, telemetría `F2`, pausa/tick,
escenarios). **Sigue la fase C** (partir `aircraft.gd` en modelo de vuelo + componentes).

**[HECHO] Escenario de prueba + guía en pantalla** (verificado con `tools/check.sh`; **falta validar por
feel**): `Main` ya no es un sandbox mudo. Arrancás a **1000 m** (`alt_start`=250 u, dentro del Acto I) con una
**flota de prueba** de 3 buques a ~9,6 km (principal + 2 escoltas). `MissionDirector` pone la flota, sabe si
la misión está en curso o **cumplida** (flota hundida), **reinicia el intento** al punto de partida si te
derriban o tocás el agua (o con `Enter`) y decide **qué te pide el juego ahora** (`cue()`); el HUD lo muestra
arriba al centro (`objective_panel`), con un **rombo** sobre el buque de referencia y avisos grandes.
`H` abre la tarjeta de ayuda. Tunables en `data/mission_tuning.tres` (pestaña **Misión** del panel F1). El
panel suma **puntos de partida** (Laboratorio → Misión de prueba: inicio · picada · rasante · ataque) para
probar un tramo suelto. **No es una misión de campaña**: es el polígono para probar el loop entero.
Hoy el Acto I no tiene amenaza (faltan Harriers; la AA alcanza 360 m) y **EMCON no tiene costo**.

## Estructura
- `scenes/Main.tscn` → `src/sandbox.gd` — laboratorio de regresión (feel sandbox): arma ambiente + océano +
  avión + cámara + referencias + HUD.
- `src/player/aircraft.gd` (~790 líneas) — **EL modelo de vuelo físico** (lo más importante). No lee `Input`:
  ejecuta `intent` (lo escribe su `controller`). `step(dt)` = un tick; `reset_state(...)` = teletransporte limpio;
  `view_transform()` = pose interpolada para cámara/HUD.
- `src/sim/flight/pilot_intent.gd`, `src/sim/control/` (`controller.gd` @abstract, `player_controller.gd` =
  ÚNICO lugar con `Input` de vuelo + curva expo).
- `src/core/autoload/tuning.gd` — autoload **`Tuning`**: `Tuning.add(key, título, path)` carga y registra un
  Resource de tunables (lo hace `sandbox.gd`); cualquier Resource registrado aparece solo en el panel.
- `src/debug/` — autoload **`Debug`** (`debug.gd`) + `ui/` (panel F1) + `telemetry/` + `scenarios/`
  (`FlightScenarios` = los 9 escenarios; `ScenarioController` vuela el guion). El juego NO conoce a `Debug`
  (encuentra al avión por el grupo `"player"`); sólo existe en builds de debug.
- `tests/` — `GoldenRunner.tscn` (trazas doradas, `tests/golden/*.csv` + tuning congelado `.json`),
  `SmoothnessProbe.tscn` (interpolación), `ToolsTest.tscn` (Tuning/Debug/panel), `CombatSmoke.tscn` (cadena de
  combate sobre la escena real), `MissionSmoke.tscn` (actos, guía, reinicio y misión cumplida sobre la escena
  real). `tools/check.sh` corre todo.
- `src/mission/` — `mission_director.gd` (los 3 actos + escenario de prueba: flota, estado, reinicio, guía
  `cue()`, puntos de partida) + `mission_tuning.gd` / `data/mission_tuning.tres`. No lee `Input`: `Enter` lo
  atiende `sandbox.gd` y llama a `director.restart()`.
- `src/player/flight_tuning.gd` + `data/flight_tuning.tres` — **todos los tunables** (Resource editable
  en inspector): velocidad, sustentación, empuje, G, Vne, AoA, veleta, expo, etc. **Perfil A-4 Skyhawk.**
- `src/world/flight_camera.gd` — cámara **chase** (After Burner) + **3·4 táctica**, toggle `[C]`.
- `src/world/ocean.gd` (shader de agua), `reference_field.gd` (boyas en un MultiMesh a lo largo
  del corredor hasta la flota; los buques los pone la misión vía `CombatSystem.spawn_ship`).
- `src/combat/` — **combate Fase 1+2** (desacoplado): `combat_system.gd` (orquesta + lock + input de armas,
  lo instancia `sandbox.gd`), `enemy_ship.gd` (buque con AA), `projectile.gd` (cañón/AA/bomba/Exocet),
  `combat_tuning.gd` + `data/combat_tuning.tres`.
- `shaders/sky.gdshader` (nubes procedurales), `shaders/vignette.gdshader` (overlay de G).
- `src/ui/debug_hud.gd` + `artificial_horizon.gd` (ADI) + `altimeter.gd` — HUD con instrumentos.
- `src/autoload/game_state.gd`, `event_bus.gd` — autoloads (singletons + bus de señales). Autoloads en total:
  `GameState`, `EventBus`, `Tuning`, `Debug`.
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
**Teclado:** `W/S` cabeceo · `A/D` alabeo/vira · `,`/`.` timón (campaña y polígono) · `E/Q` acelerador · `Espacio` cañón · `B` bomba ·
`Tab` lock · `R` Exocet · `F` EMCON · `C` cámara · `Enter` reiniciar el intento · `H` ayuda.
**Joystick (Xbox):** stick izq cabeceo+roll (expo) · stick der timón (en la búsqueda del Agave, cursor) · gatillos RT/LT acelerador · Ⓐ cañón · Ⓑ bomba ·
LB lock · RB Exocet · Ⓧ EMCON · Ⓨ cámara · Start reiniciar · Back ayuda.
**Desarrollo (sólo builds de debug):** `F1` panel de tuning + laboratorio · `F2` telemetría · `F3` alterna tus
cambios de tuning ↔ el archivo (A/B) · `F4` pausa · `F6` +1 tick. El panel se maneja sólo con el mouse.

## Cómo correr / verificar (IMPORTANTE)
- **Binario Godot:** `/home/ccarapezza/Downloads/godot/Godot_v4.8-stable_linux.x86_64` (no está en PATH).
- **Chequeo headless de compilación:**
  `"$BIN" --headless --path . --quit-after 3 2>&1 | grep -iE "error|parse|invalid|inferred"`
- **Batería completa (correla antes de dar por bueno un cambio):** `tools/check.sh` — compila + reglas de capas
  + trazas doradas + suavidad + herramientas + humo de combate + humo de misión (~15 s). `--no-rescan` saltea el rescan de `class_name`.
- **Trazas doradas:** si fallan, cambió la *matemática* del vuelo (tunear el `.tres` no las rompe: usan un
  tuning congelado). Regrabar SÓLO tras un cambio de feel hecho a propósito y validado por el usuario:
  `"$BIN" --headless --path . res://tests/GoldenRunner.tscn -- --record`.
- **Screenshot** — tomalo desde ADENTRO del juego (anda aunque la pantalla esté bloqueada; hay display en `:1`):
  `DISPLAY=:1 "$BIN" --path . res://scenes/Main.tscn -- --debug-shot=/abs/x.png --debug-shot-at=5`
  Combinable con `--debug-panel[=flight|combat|lab]` · `--debug-telemetry` · `--debug-scenario=<id>` ·
  `--debug-camera=<chase|cockpit|tactical>` · `--debug-set=flight.gravity=30` · `--debug-speed=0.25` ·
  `--debug-start=<inicio|picada|rasante|ataque>` (punto de partida de la misión) · `--debug-press=<acción>`.
  La captura imprime además fps / ms de simulación / draw calls. (El viejo `import -window root` sólo sirve
  con la sesión desbloqueada.)
- **Verificación de física por serie temporal:** preferí un escenario guionado antes que un `print`:
  `"$BIN" --headless --path . res://tests/GoldenRunner.tscn -- --out=/abs/carpeta [--only=<id>] [--hz=N]`
  vuelca CSVs con el tuning ACTUAL sin tocar las doradas; o grabá telemetría en vivo (Laboratorio → Grabar CSV).
  Si igual metés un `print(...)` temporal, sacalo (`tools/check.sh` falla si queda un `DEBUG`/`DBG`).

### Gotchas (este proyecto)
- **La inferencia desde Variant se trata como ERROR.** Tipá explícito (`var x: Vector3 = ...`), usá
  `absi() % n` (no `absf()`), evitá `:=` cuando el valor es Variant. Si compila falla por esto, tipá.
- **`class_name` nuevos** no se ven en headless hasta un rescan: `"$BIN" --headless --editor --quit --path .`
- No uses `Date.now()`/`Math.random()` — irrelevante (es GDScript), pero ojo con `randf()` solo en runtime.
- **Tick fijo (120 Hz) + interpolación.** La lógica de simulación va en `_physics_process` (nunca `_process`:
  lo verifica `check.sh`). Lo que se DIBUJA siguiendo al avión (cámara, proyecciones del HUD) usa
  `aircraft.view_transform()`, no `position`/`orient`. Un nodo que se teletransporta o nace lejos del origen
  llama a `reset_physics_interpolation()`; uno animado por frame (tween) lleva `physics_interpolation_mode = OFF`.
- **HUD: no redibujes por cuadro.** Un `queue_redraw()` en `_process` vuelve a triangular círculos, arcos y textos
  (el panel del Agave costaba 7 ms de CPU). Usá `DrawLayer` (`src/ui/draw_layer.gd`): la función de dibujo recibe sus
  datos por `present([...])` y sólo corre si cambian; lo que gira o se mueve transforma la capa.
- **Efecto nuevo que nace en vuelo → sumalo a `src/world/effect_warmup.gd`.** Si no, su sombreador se compila en el
  primer uso y congela la imagen 50-200 ms.
- **Sombreador nuevo en el hangar → sumalo a `LOOKS` en `src/world/hangar.gd`.** `StageWarmup` compila el decorado
  mientras se lee la ficha; lo que no conoce puede frenar la imagen. El armado va en `steps()`, en tramos cortos.
- **Medir rendimiento:** `res://tests/PerfProbe.tscn` con ventana (opciones en `tests/perf/perf_probe.gd`). Medí con
  `--fps=60`: sin tope, la notebook de desarrollo corta por alimentación (CPU a 400 MHz, GPU a 210 MHz) y los números
  no sirven. Para comparar, `--off=<Nodo>` alterna bloques dentro de la misma corrida.
- **Herramientas de debug: medí su costo.** Con el monitor del panel (Laboratorio → Rendimiento) o el fps que
  imprime `--debug-shot`. La primera versión del panel bajaba el juego de 165 a 46 fps.

## Notas de proceso
- Loop de feel: editar tunable → headless print/serie temporal → screenshot → ajustar. Confirmá con el
  usuario por feel (no se juzga solo por captura).
- El usuario validó muchas decisiones de vuelo iterando; el `flight_tuning.tres` tiene los valores finales.
- Skills útiles: `tune-mechanic` (loop de feel), `game-design-patterns`, `godot-dev`.
