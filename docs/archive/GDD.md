# Altitud Cero — GDD de Producción (Full 3D)

> **Documento canónico.** Esta es la fuente de verdad del juego (biblia de texto).
> Acompaña al GDD visual [`GDD-C.html`](GDD-C.html) (dirección, estructura de 3 actos, paleta).
> Definición del juego: **Full 3D, desktop-first.** El material de prototipado previo
> (exploración de perspectivas y GDD visual viejo) está archivado en [`archive/`](archive/).
> Reutiliza la visión madre de **"Sky Strike 82: The Sea-Skimming Shadow"**
> (`old-docs/Sky Strike 82 GDD.pdf`) — ambientación, narrativa, pilares, personajes, arte —
> **pero donde el prototipo jugable decidió otra cosa, manda el prototipo.**
>
> Estado: vivo. Las secciones marcadas **[A VALIDAR]** son decisiones de diseño abiertas.

---

## 1. Visión

**Altitud Cero** es un shmup táctico de combate naval ambientado en la Guerra de Malvinas (1982).
Pilotás aviones de la Fuerza Aérea / Aviación Naval Argentina contra la Task Force británica,
volando **a ras del mar** para esconderte de un enemigo tecnológicamente superior.

> **El Hook:** *el horizonte es una sentencia de muerte.* Para sobrevivir al Goliat electrónico
> tenés que volverte un fantasma sobre el agua — donde lo único entre vos y el lock del misil
> es el rocío salado en tu parabrisas.

### Pilares (del PDF, intactos)

1. **La Tiranía del Horizonte** — el radar británico es un techo invisible y mortal. Subir = morir.
2. **David Industrial vs Goliat Electrónico** — aviones analógicos viejos contra máquinas digitales.
3. **El Protocolo Fantasma** — el silencio de emisiones (EMCON) vale tanto como la munición.
4. **La Frontera Helada** — el Atlántico Sur es un antagonista activo: niebla de mar, agua hambrienta.

---

## 2. La fantasía y el core loop

Heredado del PDF, validado por el prototipo:

1. **Infiltrar** — entrar en EMCON, rasante, fantasma en el radar.
2. **Balancear** — administrar el triángulo de tensión (ver §3) mientras navegás hacia el objetivo.
3. **Golpear** — emerger, primar el seeker en Zero-Alt, lanzar el Exocet / cañón / bombas, impacto.
4. **Exfiltrar y mejorar** — volver a base, cobrar **"Sunken Cash"**, comprar upgrades y desbloquear
   aviones/pilotos/habilidades (ver §9).

---

## 3. La economía central: el triángulo Agua ↔ Fuel ↔ Radar

**Esta es la decisión madre del juego.** Volar bajo te cuesta en **dos monedas a la vez** y
volar alto en una tercera. Toda la tensión momento-a-momento sale de acá.

```
                 ALTO
            (radar te ve → LOCK)
                  ▲
                  │  subir = eficiente en fuel + seguro del agua,
                  │         pero ENCENDÉS en el radar enemigo
                  │
                  │  bajar = invisible (firma mínima),
                  ▼         pero TE HUNDÍS (crash) + fuel 1.5×
              ZERO-ALT
        (invisible · estela de espuma)
```

| Eje | Volar BAJO (Zero-Alt) | Volar ALTO |
| :-- | :-- | :-- |
| **Agua** (motriz) | te hundís de a poco → **crash** si no sostenés | seguro |
| **Fuel** (recurso) | consumo **1.5×** | eficiente |
| **Radar** (sigilo) | firma mínima = **invisible** | la barra sube → **lock enemigo** |

El jugador vive oscilando dentro de la banda baja, peleando el agua y el fuel, **a cambio** de
invisibilidad; y sube solo cuando lo necesita, **aceptando** el riesgo de radar. EMCON (§4.4) es
la válvula de escape que rompe temporalmente la pata "radar".

### Estado de los sistemas
Validado (prototipado previo, a portar): invisibilidad por altitud (firma), crash al tocar el agua, lectura por
**sombra real**. **Falta:** la pata de **fuel 1.5×** y su barra; y portar el combate al juego nuevo
(que hoy tiene el modelo de vuelo avanzado pero todavía no los sistemas de combate).

---

## 4. Mecánicas

### 4.1 Movimiento — vuelo 3D realista (sim-cade)
**Full 3D, 6DOF sin gimbal.** El avión **siempre avanza**; se pilotea con **cabeceo** (morro
arriba/abajo), **alabeo** (roll) y **acelerador**. Vira **bancando** (bank-to-turn), como un avión real.

El modelo de vuelo del juego nuevo es **físico (sim-cade)**: el avión tiene **inercia** (vector
velocidad propio) y el morro genera fuerzas (empuje, sustentación, resistencia, gravedad). De ahí
salen, emergentes:
- **Ángulo de ataque (AoA) y pérdida (stall)** reales — con alarma, entrada gradual y *whip stall*
  (el morro cae hacia adelante al quedarte sin energía). **Limitador de AoA** tipo fly-by-wire.
- **Gestión de energía**: trepar cuesta velocidad, picar la gana, hasta la **velocidad terminal**.
- **Fuerzas G en el piloto**: greyout → blackout → **G-LOC** (viñeteado) + redout con G negativas.
- **Vne + compresibilidad** (Mach tuck, mandos duros en sobrevelocidad) y **límite estructural de G**.
- **Estabilidad aerodinámica** (veleta) + **mantenedor de trayectoria** (trim / altitude-hold): con el
  stick en reposo mantiene el ángulo que pusiste; al maniobrar, mandás vos. Compensación de viraje.
- Curvas **expo** y soporte de **joystick** (ver §6).

> Implicancia de diseño: como no podés pararte ni virar en seco, **rodear un buque y elegir el
> ángulo/distancia de lanzamiento es una decisión real de pilotaje**. El level design debe dar
> espacio para arcos de aproximación.

*Implementado: modelo físico en el juego nuevo (`src/player/aircraft.gd`; tunables en
`data/flight_tuning.tres`). Mecánicas de combate prototipadas en el 3D viejo (`scripts/d3_player.gd`).*

### 4.2 Altitud — sombra real y Zero-Alt
**La señal clave.** En 3D la altitud es el **eje Y real**. Se lee por:
- **La sombra del avión sobre el mar** que proyecta una luz direccional en ángulo: pegada = bajo,
  desplazada = alto (la "señal de altitud" del GDD, ahora física).
- La cercanía del agua y la línea de horizonte; **altímetro + horizonte artificial** en el HUD (§6).
- **Estela de espuma + spray** que solo aparece en Zero-Alt.

**Zero-Alt = modo invisible + peligroso.** A ras del agua: firma de radar mínima, pero **tocar el
agua = crash** (splash + daño). Subir te saca del rasante → perdés la invisibilidad. Ese equilibrio
fino es el corazón motriz.

> **[A VALIDAR — la "pata Agua" en 3D]** En el prototipo iso, volar bajo costaba un **hundimiento
> constante** que te obligaba a corregir hacia arriba todo el tiempo. El modelo físico nuevo no lo
> tiene (mandan gravedad/sustentación). Falta decidir cómo se paga el costo de volar bajo en 3D:
> ¿riesgo de crash puro, turbulencia/inestabilidad a baja altura, o re-agregar un costo activo de fuel?

*Implementado en 3D: altitud real + sombra real (juego nuevo y prototipo `d3_*`).*

### 4.3 Wave Skimmer Overdrive (la recompensa del riesgo) **[A VALIDAR]**
Del PDF: mantener Zero-Alt N segundos activa un "efecto suelo" que premia el alto riesgo.
- Propuesta: tras ~5 s en Zero-Alt → **+30% velocidad y cadencia/daño aumentado**; glow + spray intenso.
- Cualquier ganancia de altitud lo cancela y reinicia el timer (feedback perfecto con la sombra).
- Cierra el triángulo: el riesgo (agua+fuel) tiene un **premio ofensivo** explícito.

> Abierto: confirmar si entra ya o en una fase posterior. Recomendado entra — completa el loop.

### 4.4 EMCON / Modo Pasivo
Toggle. Apaga emisiones para desaparecer del radar británico.
- **Del PDF:** firma se limpia rápido; los **misiles guiados pierden el lock** y siguen recto
  (se ve cómo se desvían en 3D); HUD verde fósforo atenuado, glow del motor baja.
- **Agregado del prototipo:** EMCON **apaga tu propio radar** (el minimapa pierde los blips;
  queda solo la brújula). Es el costo del sigilo: te escondés pero quedás "ciego" tácticamente.
- **Surprise Strike [A VALIDAR]:** el primer disparo al salir de EMCON hace daño bonus
  (emboscada). Del PDF; refuerza el ritmo "sigilo → golpe".

*Implementado: pérdida de lock + radar off. Falta: Surprise Strike.*

### 4.5 Exocet Precision Strike
La fantasía icónica. Lanzamiento dirigido a un buque elegido.
- **Primar el seeker:** mantener Zero-Alt ~4 s para inicializar la guía interna.
- **Ghost the Picket:** usar EMCON para colarse entre los Type 42 del piquete.
- **Launch Window:** llegar a la "Red Zone" sin disparar un lock terminal, lanzar desde el ángulo
  y distancia correctos.
- Stock limitado (típicamente 1 por Étendard). El posicionamiento es la decisión táctica.

*Prototipado en el 3D viejo: lock-on (Tab / Ⓧ) + lanzamiento guiado (R / RB). Falta: fase de "primado" del seeker.*

### 4.6 Radar / Brújula / Waypoint (agregado del prototipo)
Minimapa norte-arriba en HUD: blips de buques relativos al avión, flecha de rumbo, anillo de
alcance. **Brújula** (N/E/S/O) alrededor + **marcador de waypoint** de misión con distancia.
Se **apaga en EMCON** (sin blips; la brújula sigue, no depende de emitir).

*Prototipado en el 3D viejo (`scripts/d3_hud.gd`). A reconstruir en el juego nuevo.*

### 4.7 AA enemigo y posicionamiento 360°
Los buques baten desde su posición con una **envolvente circular** (anillo visible). Se los puede
**rodear, usar el ángulo muerto, o bajar/EMCON para salir de su radar**. Posicionamiento espacial
real alrededor de los blancos.

*Prototipado en el 3D viejo (`scripts/d3_ship.gd`): AA homing, anillo, detección por firma.*

### 4.8 Fuel y reabastecimiento en vuelo (de M2)
- **Fuel** como recurso: 1.5× en Zero-Alt, gestión entre objetivos.
- **Reabastecimiento en vuelo (minijuego):** en misiones largas (M2), acoplar a un KC-130 Hércules
  con un minijuego rápido de precisión (mantener la canasta en zona). Falla = perdés tiempo/fuel.

*No implementado. Sistema nuevo.*

---

## 5. Sistema de aviones (cada uno se siente distinto)

**Decisión: manejo propio por avión.** Stats de pilotaje, no solo cosmético.

| Avión | Rol | Velocidad | Giro | Fuel | HP | Armamento | Misiones |
| :-- | :-- | :-- | :-- | :-- | :-- | :-- | :-- |
| **A-4 Skyhawk (B/Q)** | equilibrado | media | medio | medio | medio | cañón 20mm + bombas | M1, M6 |
| **Super Étendard** | strike rápido | **alta** | medio | **baja** | bajo | cañón + **1 Exocet** | M2, M5 |
| **Aermacchi MB-339A** | jet ligero ágil | media-alta | **muy cerrado** | media | **bajo** | cañón 30mm + cohetes | M3 |
| **IA-58 Pucará** | ataque a tierra | **baja** (hélice) | **cerrado** | alta | **alto** | 2 cañones + rockets/napalm | M4 |

- El **Pucará** vuela lento y cerrado (puede casi "flotar" a baja velocidad sin frenar del todo),
  resistente, pero techo de velocidad bajo → otra sensación de pilotaje (nap-of-the-earth terrestre).
- El **Étendard** es rápido y frágil: castiga el error, premia el sigilo y el golpe limpio.
- El **MB-339** es la "navaja": ágil y rápido pero frágil → premia volar limpio y evadir. Es
  literalmente la fantasía de la pasada solitaria de Crippa (M3).
- Desbloqueables vía Sunken Cash (futuro): variantes A-4, Mirage III / Dagger.

*El modelo físico se **parametriza por avión** vía el recurso `FlightTuning` (`.tres`): velocidad,
sustentación, empuje, G máx, Vne, AoA crítico, etc. Ya está el perfil del **A-4 Skyhawk** (M1):
Vne ≈ 1080 km/h, G estructural +7,33, AoA crítico ~16-18°, empuje algo "gamey" vs el real (T/W ~0,5).*

---

## 6. HUD y controles

### HUD
Instrumentos redondos estilo cabina (dibujados), ya implementados en el juego nuevo:
- **Horizonte artificial (ADI):** cielo/tierra con línea de horizonte que se inclina con el banco
  y se desplaza con el cabeceo; escalera de pitch, escala de banco y avioncito fijo.
- **Altímetro** redondo (dial 0-9, aguja + ventanilla digital en metros).
- Lectura de **velocidad (km/h + nudos), G, AoA, acelerador**; alarmas de **PÉRDIDA / G-LOC / OVERSPEED**.

A reconstruir en el juego nuevo (existen en el prototipo 3D):
- **Barra de radar/firma** (sube con altitud; roja = riesgo de lock).
- **Radar / brújula / waypoint** (esquina inferior derecha).
- Estado: stock de Exocet, lock, buques restantes. **Barra de fuel** *(a implementar)*.
- EMCON: todo el HUD a verde fósforo atenuado.

### Controles (desktop-first: teclado + joystick)
**Teclado:** `W/S` cabeceo · `A/D` alabeo/vira · `E/Q` acelerador · `Espacio` cañón ·
`F` EMCON · `Tab` lock · `R` Exocet · `B` bomba · `C` cámara.

**Joystick (Xbox):** **stick izquierdo** cabeceo + roll/vira (con curva expo) · **gatillos RT/LT**
acelerador · **Ⓐ** cañón · **Ⓑ** bomba · **Ⓧ** lock · **Ⓨ** EMCON · **RB** Exocet · **LB** cámara.

**Mobile (futuro lejano):** joystick/drag de dirección, gesto de altitud, botones de disparo/EMCON/Exocet.

---

## 7. Estructura de campaña

Curva de enseñanza (6 misiones, **en orden cronológico real**): **enseñar (1/5) → sigilo (4/5) → evasión
(lobo solitario, 21/5) → tierra (28-29/5) → clímax Exocet/portaaviones (30/5) → maestría táctica y cierre
(8/6).**

### M1 · Bombardeo del 1 de Mayo (Estrecho de San Carlos) — *Tutorial / Vertical Slice*
- **Avión:** A-4B Skyhawk · **Piloto:** Cap. Pablo Carballo (sección **"Trueno"**: Carballo, Rinke, Cachón, Carmona).
- **Objetivo:** atacar fragatas en San Carlos volando a ras de agua.
- **Enseña el triángulo central:** bajo = invisible pero te hundís + fuel; subir = radar + misiles;
  esquivar AA pesado, hundir fragatas.
- **Sin sistemas nuevos** — es el core puro. **Este es el primer entregable jugable.**
- *Nota histórica: Carballo **sí voló el 1/5** (primer combate del Grupo 5); ese día su sección atacó por
  error al mercante propio ELMA Formosa. El desembarco de San Carlos fue el 21/5: M1 mezcla la fecha del
  1/5 con el lugar de San Carlos (licencia aceptada). Detalle verificado en `docs/misiones-operativas.md`.*

### M2 · Hundimiento del HMS Sheffield — *Pilar de sigilo*
- **Avión:** Super Étendard · **Pilotos:** Bedacarratz (3-A-202, líder) y Mayora (3-A-203). *El Sheffield
  fue alcanzado el 4/5 y se hundió el 10/5 al ser remolcado.*
- **Objetivo:** reabastecer en vuelo (minijuego) → aproximación sin ser detectado (EMCON) →
  lanzar Exocet justo antes de que se activen los Sea Dart.
- **Agrega:** reabastecimiento en vuelo, primado del seeker, showcase EMCON+Exocet.

### M3 · El Halcón Solitario de San Carlos (Crippa vs HMS Argonaut) — *Lobo solitario / evasión pura*
- **Avión:** Aermacchi MB-339A (4-A-115) · **Piloto:** Tte. de Navío Guillermo Owen Crippa (**Aviación Naval / Armada**, no FAA).
- **Contexto (21 May 1982):** Crippa despegó **solo** (los otros aviones quedaron en tierra por fallas),
  salió de las nubes sobre toda la flota anfibia británica en San Carlos y, en vez de huir, hizo una
  pasada de ataque contra la fragata **clase Leander HMS Argonaut** (cañón 30 mm + cohetes Zuni)
  atravesando una cortina de misiles. Cruz al Heroico Valor en Combate.
- **Verbo único:** estás **solo, sin escolta y sin EMCON**. Dos fases:
  1. **Reconocimiento:** sobrevolar el estrecho para *revelar* la flota (usa el radar/recon).
  2. **La pasada:** una aproximación audaz al Argonaut con cañón + cohetes, **evadiendo** Sea Cat /
     Sea Wolf y AA en pleno vuelo, y escapar.
- **Enseña:** evasión y posicionamiento 360° en estado puro (sin la red de seguridad del EMCON);
  premia el avión ágil. Cambio de ritmo respecto al sigilo de M2.
- **Agrega:** misiles enemigos evasibles a corta distancia (Sea Cat/Sea Wolf), fase de recon.

### M4 · El Día de los Pucará (Pradera del Ganso / Goose Green) — *Cambio de ritmo, NIVEL TERRESTRE COMPLETO*
- **Avión:** IA-58 Pucará.
- **Objetivo:** ametrallar tropas, blindados ligeros y helicópteros en tierra; evadir MANPADS Blowpipe.
- **Reframe del core sobre tierra:** "rasante" pasa a ser **nap-of-the-earth** (volar pegado al
  terreno para enmascararte de los MANPADS IR/ópticos); el crash = chocar el terreno; el radar
  importa menos, la amenaza es IR + fuego de tierra.
- **Agrega (mayor costo):** set de arte terrestre, blancos de tierra, MANPADS con lock IR,
  manejo del Pucará. *El más caro de los seis — planificar como hito propio.*

### M5 · El Raid al HMS Invincible (30 May 1982) — *Pico de sigilo + Exocet*
- **Avión:** Super Étendard · **Pilotos:** Cap. de Corbeta Alejandro Francisco (3-A-202, lanzó el
  **último Exocet AM39**) y Tte. de Navío Luis Collavino (3-A-205), + escolta de 4 A-4C "Zonda" del Grupo 4
  (2 derribados por Sea Dart). *(Ojo: Curilovic NO voló este raid — fue el del Atlantic Conveyor, 25/5.)*
- **Objetivo:** penetrar el piquete de máxima densidad (Type 42 superpuestos) en EMCON, primar el
  seeker en Zero-Alt bajo presión, llegar a la Red Zone y lanzar el Exocet al portaaviones.
- **Clímax de sistemas:** todo el triángulo + sigilo + Exocet llevado al máximo. Medalla "Damaged Goal".

### M6 · Bombardeo a Sir Galahad y Sir Tristram (Bahía Agradable, 8 Jun 1982) — *Final de campaña / maestría táctica*
- **Avión:** A-4B Skyhawk (Grupo 5) · **Líder real:** 1er Tte. Carlos Cachón (Carballo abortó por fuel y
  le cedió el mando). Secciones **"Mastín"** y **"Dogo"**: 8 despegan, 3 abortan, 5 atacan (Dogo→Galahad, Mastín→Tristram).
- **Objetivo:** convoy de transporte escoltado por fragatas Type 21. **Priorizar:** neutralizar
  escoltas (o suprimir su AA) antes de poder hundir los transportes con seguridad.
- **Agrega:** lógica de objetivos por prioridad + UI de objetivos.
- **Cierre histórico:** es la última gran acción de la campaña (8/6, días antes de la rendición del 14/6);
  tono sombrío del "día más negro de la flota británica".
- *Nota histórica: en la realidad los buques estaban **sin escolta** (de ahí el desastre: 48 muertos en
  el Sir Galahad). La escolta Type 21 es licencia de gameplay — ver `[A VALIDAR]` §11.*

---

## 8. El mundo / Arte

**Full 3D estilizado — "Cold Steel" en 3D** (el espíritu del PDF, llevado a 3D):
- **Low-poly 3D estilizado:** siluetas nítidas, materiales limpios (avión mate vs mar reflectante),
  lectura clara a la distancia. *(El pixel-art 16-bit del PDF queda como referencia de paleta y mood,
  no de técnica — la decisión final fue Full 3D, no 2D.)*
- **Paleta Atlántico Frígido:** azules profundos, grises pizarra, hielo; contraste con **UI verde
  fósforo** y **glow naranja** del motor.
- **Mar:** plano con **shader procedural** (olas por normal + destellos de sol), **sombra real** del
  avión que se desplaza con la altitud, espuma/spray en Zero-Alt.
- **Cielo:** shader procedural con **nubes** y disco de sol; **niebla de mar** ("sea smoke") que
  difumina la distancia y premia el vuelo bajo memorizado.
- **FX:** explosiones, pulsos de radar, estela; profundidad real por la cámara 3D (chase / 3·4 táctica).

*El juego nuevo usa placeholders procedurales 3D con esta paleta (océano, cielo, sombras, avión-caja);
el arte final (modelos de aviones y buques) los reemplaza manteniendo la dirección.*

---

## 9. Meta-juego (del PDF)

- **Sunken Cash:** moneda que se gana por kills/objetivos. Se cobra al exfiltrar.
- **Tienda/Upgrades:** mejoras de avión (fuel, blindaje, armas, ECM), desbloqueo de aviones.
- **Pilotos jugables** con habilidades (del PDF): Rossi (*Screaming Turbine*, *Static Burst*),
  Carballo (evasión/*Iron Fuselage*), Bedacarratz (*Seeker Optimization*, *Ghost Lock*),
  Curilovic (*Phantom Emissions*, *Silent Strike*), Crippa (*Low Wall Overdrive*, reflejo San Carlos).
- Las habilidades de piloto modulan el triángulo central (ej.: optimizan EMCON, Overdrive, lock).

---

## 10. Roadmap de producción

| Fase | Entregable | Estado |
| :-- | :-- | :-- |
| **0** | Prototipos A/B/C + **decisión Full 3D** + **modelo de vuelo 3D realista** (juego nuevo) | ✅ hecho |
| **1** | **Vertical slice = M1 jugable**: portar el combate al juego nuevo + triángulo completo (fuel, Overdrive) | ◻ próximo |
| **2** | Sistemas de meta (Sunken Cash, upgrades, selección de piloto/avión) | ◻ |
| **3** | M2 + M5 (sigilo/Exocet: refuel, primado seeker, Surprise Strike) | ◻ |
| **4** | M3 (lobo solitario: MB-339, recon, misiles evasibles) + M6 (prioridad de objetivos) | ◻ |
| **5** | M4 (nivel terrestre completo — hito de arte/sistemas propio) | ◻ |
| **6** | Arte final, audio, pulido mobile, balance | ◻ |

### Lo que ya existe en código
**Juego nuevo (`altitud-cero-game`):** modelo de vuelo **físico completo** (AoA/stall/G-LOC/Vne/veleta/
trim/limitador AoA/whip stall), **océano + cielo** con shaders, **sombras reales**, **instrumentos**
(horizonte + altímetro), perfil **A-4**, sandbox de feel. *Falta portar el combate.*

**Prototipo 3D viejo (`scripts/d3_*`, `scenes/Main3D.tscn`):** combate **validado** — radar/brújula,
lock, EMCON, Exocet, bomba, buques con **AA 360°**, triángulo altitud/firma. (Joystick Xbox agregado.)

---

## 11. Decisiones abiertas **[A VALIDAR]**

1. **Fuel:** confirmar curva de consumo (1.5× Zero-Alt), capacidad por avión, y si el crash también
   penaliza fuel.
2. **Wave Skimmer Overdrive:** ¿entra en la fase 1 (recomendado) o después? Parámetros del premio.
3. **Surprise Strike** (bonus de daño al salir de EMCON): ¿entra? ¿cuánto?
4. **Fidelidad histórica vs licencia** (ej. fecha de San Carlos en M1): tono general del juego.
5. **Reabastecimiento en vuelo:** ¿minijuego dedicado o abstracción simple?

---

## 12. Apéndice — fidelidad histórica

Hechos reales que anclan cada misión (para narrativa/cartelería). **Fichas operativas detalladas y
verificadas (formaciones, indicativos, horarios, tanqueros) en [`docs/misiones-operativas.md`](misiones-operativas.md).**
- **1 May 1982** (M1) — primeros combates aéreos sobre Malvinas; la sección "Trueno" de Carballo ataca
  por error al mercante propio ELMA Formosa.
- **4 May 1982** (M2) — Bedacarratz y Mayora (Super Étendard) atacan el **HMS Sheffield** con Exocet
  (se hunde el 10/5).
- **21 May 1982** (M3) — **Owen Crippa** (Aermacchi MB-339A, **Aviación Naval**) ataca solo a la flota
  anfibia en San Carlos y daña la fragata **clase Leander HMS Argonaut**; Cruz al Heroico Valor en Combate.
- **25 May 1982** (*Atlantic Conveyor*) — **Curilovic** y Barraza (Super Étendard) lanzan Exocet; hunden el carguero.
- **28-29 May 1982** (M4) — Batalla de **Pradera del Ganso (Goose Green)**; Pucará y MB-339 navales en
  acción. El 28/5 un Pucará (Tte. Giménez) derriba el helicóptero Scout del Tte. Richard Nunn —
  *único derribo aire-aire del Pucará en la guerra*.
- **30 May 1982** (M5) — **Francisco y Collavino** (Super Étendard) lanzan el **último Exocet** contra el
  **HMS Invincible** (reclamo disputado); escolta de 4 A-4C "Zonda", 2 derribados por Sea Dart del HMS Exeter.
- **8 Jun 1982** (M6) — Skyhawk del Grupo 5 (líder Cachón) atacan **Sir Galahad / Sir Tristram** en Bahía
  Agradable (48 muertos en el Galahad).
