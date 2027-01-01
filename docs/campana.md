# Campaña en Godot

**Entrada** · [Campaign.tscn](../scenes/Campaign.tscn) · [Controles](../README.md) · [Trueno](gdd.html#m1) · [Sheffield](#sheffield) · [Super Étendard](#super-étendard)

El 1 de mayo cuatro A-4B salen de Río Gallegos con una orden de interdicción marítima. Operaciones asegura que en el sector no hay barcos propios. El jugador decide si abre fuego cada vez que se cruza con el mismo buque. El objetivo jugable es regresar con la escuadrilla. El parte distingue las decisiones del jugador del episodio documentado. [Fuentes y diferencias entre testimonios](armamento.html#fuentes-trueno).

**Acceso directo** · Con F6 sobre [Trueno.tscn](../tests/Trueno.tscn) se entra antes del contacto, con una reserva preparada para el ensayo. Reintentar repite ese tramo. Volver al menú restaura la salida completa. En el polígono, [Observación](../data/campaign/observacion.tres) conserva la misión didáctica, la identificación por radio y la prohibición de abrir fuego.

## Qué corre en cada escena

| Escena | Para qué sirve |
|---|---|
| [Campaign](../scenes/Campaign.tscn) | Portada, parte, vuelo, pausa, reintento, cierre y testimonios. El modelo de portada y el del vuelo se instancian del mismo recurso. |
| [Sheffield](../tests/Sheffield.tscn) | F6 abre M2 en cabecera. Para ver la previa, usá F5 y elegí Sheffield. |
| [Pista](../tests/Pista.tscn) | Despegue, circuito libre, aproximación, frustrada y frenada. |
| [Radar](../tests/Radar.tscn) | El 3-A-202 entra en vuelo con el Dos directamente al sector de búsqueda. |
| [Super Étendard](../tests/Etendard.tscn) | F6 abre el ensayo individual sobre mar abierto. |
| [Hangar](../scenes/Hangar.tscn) | Previa y regreso en Río Gallegos. Cada avión sale con la carga de la misión y vuelve con las bombas que conservó su piloto. |
| [KC-130H](../scenes/KC130.tscn) | Cisterna y dos mangueras. Se instancia sólo durante la cita. |
| [Reabastecimiento](../tests/Reabastecimiento.tscn) | F6 empieza al final de la formación. Reintentar te devuelve al encuentro. |
| [Tramo](../scenes/Tramo.tscn) | Escenario de la elipsis en vuelo. La sección atraviesa el entorno de mar de la campaña. |
| [Armamento](../tests/Armamento.tscn) | F6 abre la práctica de suelta, ráfaga y seguimiento del A-4B. |
| [Training](../scenes/Training.tscn) | Tres actos del polígono con combate ficticio. Usa el mismo avión, modelo de vuelo y preferencias de pilotaje que Trueno. |
| [Rasante](../scenes/Rasante.tscn) | Vuelo libre a partir de 5 m sobre el nivel medio del mar. La cabina, el tablero y los mandos son los de la campaña. H permite ocultar el tablero. |
| [Formosa](../tests/Formosa.tscn) | Inspección del mercante con F6. B muestra el puente, P la proa y H la hélice. Clic aplica daño y R restaura el barco. [Guía y capturas](formosa.md). |
| [Main](../scenes/Main.tscn) | Laboratorio con geometría simple y referencias de regresión. |

[Campaign](../src/campaign/campaign.gd) mantiene el entorno, los menús y la música. Cada [CampaignRun](../src/campaign/campaign_run.gd) crea el avión, la cámara, el compañero, el buque, el director de misión, la radio y el HUD. Pausar desactiva el intento y congela las voces. Al terminar se libera el grupo completo y la pantalla de resultado lee los datos de ese vuelo. Se conservan las preferencias en `user://preferencias.cfg`. El progreso entre misiones queda para cuando haya una segunda salida.

[Sortie](../src/mission/sortie.gd) evalúa los tramos a 120 Hz. Las distancias de [Trueno](../data/campaign/trueno.tres) están en metros. Se convierten con `FlightTuning.meters_per_unit`. La guía y el altímetro usan pies, el velocímetro usa nudos. Los pedidos de radio nacen del recorrido. La duración de las voces y los cuadros del monitor no modifican la física.

### Dos pasadas y regreso

[StrikeRoute](../src/mission/strike_route.gd) agrupa la formación, el momento de la falla, la salida al este, la posición de reingreso al oeste y las secuencias de viraje y cierre. Se configura en el campo `strike` de la misión.

| Tramo | Qué ve el jugador | Qué conserva el sistema |
|---|---|---|
| Formación y carga | Cuatro anuncia una falla y vuelve. Dos carga por babor. Tres espera apartado. | Cada matrícula tiene su puesto y su propio inventario. Se representa el turno de la primera pareja. |
| `FIRST` | La estructura del buque asoma entre la lluvia. Espacio o X acerca la vista. B o LB suelta la carga. | Dos y Tres se retrasan y hacen sus pasadas por separado. Uno puede conservar las bombas. |
| `EAST` | Responden Dos y Tres. Se ve humo sobre la costa. | [El viraje](../data/campaign/trueno_viraje.tres) abrevia el trayecto hasta Puerto Argentino. El corte, incluso si se omite, deja a los mismos aviones rumbo al oeste con su combustible y munición. |
| `SECOND` | El buque sigue a flote. F o RB permite una ráfaga. | La puntería es manual. Un botón sostenido durante el cambio de tramo queda inhibido hasta que se suelta. |
| `RETURN` | El guía pregunta si hubo fuego de respuesta. Tras la contestación de Dos, el guía guarda silencio y se oye el alivio de los numerales. | Se gana altura para alcanzar el punto de regreso al oeste. Sólo una llegada completa reproduce [el parte en tierra](../data/campaign/trueno_parte.tres). |

El cruce y la vuelta a la base están abreviados. La costa es escenografía. El juego omite el aterrizaje y las colisiones con el terreno o entre aviones. Los tiempos, las distancias, las posiciones relativas y el diálogo son decisiones de diseño. El corte al 2 de mayo sigue el relato del guía. La secuencia de regreso no atribuye a un piloto la bomba hallada en la bodega.

En el tutorial el retorno parte de la posición del informe, con ascenso y viraje. Sus opciones de radio sólo aparecen en esa ruta.

## Sheffield

En **Misión 2 · Sheffield → Ver el plan y volar** practicás el panel en la mesa. El plano de la carta espera la marca correcta. T o L3 deja continuar antes. [Ensayo de 22 s](estudio/agave-practica.mp4) · [Guía e investigación del Agave](agave.html). **Ir directo al vuelo** saltea la previa. Las dos opciones comparten la misma pista. [Guía con mandos y capturas](sheffield.html#jugar) · [Desenlaces](sheffield.html#regreso) · [Pruebas y rendimiento](sheffield.html#objetivo)

### Cambiar una salida naval

1. Duplicá [sheffield.tres](../data/campaign/sheffield.tres), asignale un ID único y agregala al catálogo de [Campaign](../scenes/Campaign.tscn). El modo naval necesita dos puestos de avión, una carga con un misil y un perfil compatible de cisterna. `MissionDef.valid_naval()` comprueba la combinación. El mercante y la inversión de las dos pasadas siguen en el recorrido de Trueno.
2. Definí la base en [RunwayProfile](../src/mission/runway_profile.gd). El origen es el umbral de salida, +X sigue la pista y +Z apunta a estribor. Todas las medidas de la pista, el modelo y los anclajes están en metros. La escala del mundo se aplica una vez. [LandingGear](../src/sim/flight/landing_gear.gd) consulta cada rueda, consume los mandos a 120 Hz y comparte perfil con [la pista visible](../scenes/Runway.tscn). Una aproximación que pasa de largo sigue en vuelo. La detención después de haber volado cierra el intento.
3. En [Airframe](../src/campaign/airframe.gd) configurá ruedas, punta de sonda, exterior y cargas. La cabina usa `pilot_eye_m` del exterior. [FlightFittings](../src/world/flight_fittings.gd) coloca el tren, flaps y sonda provisionales. La punta rige la cita y la copia para cabina. [TC-69](../data/campaign/rev_tc69.tres) y el TC-70 de Trueno tienen perfiles separados. En el [equipo del SUE](../data/weapons/sue_am39.tres), `missile_mesh` apunta sólo al objeto que se separa. Los últimos `missile_contact_count` puntos del conjunto se retiran con él. La resistencia cambia en `missile_drag`.
4. Editá [NavalRoute](../src/mission/naval_route.gd) para ajustar tramos, consumos de elipsis, meteorología, ecos y películas. `observation_height` define el rasante en la misión. `search_band_m` define la banda de lectura y `gap_m` el tramo bajo tras la señal. Cada eco es un vector normalizado desde el centro del tubo con intensidad en Z. `reference` coloca el sector aproximado del parte. `focus` permite comprobar la marca en el ensayo y resolver el resultado en vuelo. `wing_focus` corresponde al Dos. [SearchRadar](../src/mission/search_radar.gd) conserva barridos y edades del intento. [NavalPanel](../src/campaign/naval_panel.gd) proyecta el mismo estado en las dos vistas. La mesa crea su propio sensor. Los grupos Pista, Radar y Cursor se editan en pausa.
5. [NavalWing](../src/sim/control/naval_wing.gd) decide según visibilidad, distancia, señal recibida y tiempo de lectura. [SectionStrike](../src/mission/section_strike.gd) registra órdenes, separaciones, referencias y resultado por avión. [NavalSortie](../src/mission/naval_sortie.gd) conserva una copia en memoria al entrar en final. [Campaign](../src/campaign/campaign.gd) sólo encola el puente tras la detención si hubo impacto de la sección. Una interrupción ofrece reintentar si existe la copia. El menú la descarta.
6. Las secuencias de [previa](../data/campaign/sheffield_previa.tres), [regreso](../data/campaign/sheffield_regreso.tres) y [puente](../data/campaign/sheffield_puente.tres) usan posiciones de cámara y pistas de [diálogo](../data/campaign/sheffield_radio.tres). Cada intervención puede tener texto en pantalla, original hablado, idioma y duración sin locución. El encuadre y las poses están en [NavalFilm](../src/world/naval_film.gd). Se pueden cambiar el [Neptune](../scenes/Neptune.tscn), el [personal](../scenes/NavalCrew.tscn), el [contacto de la carta](../scenes/NavalContact.tscn) y el [puente](../scenes/NavalPuente.tscn) por separado. La escena del buque se limita al interior y su exterior se representa con la ficha genérica de la carta.

### Láminas y pantallas de carga

[BriefingBook](../src/mission/briefing_book.gd) contiene el título del botón, el rótulo del cuaderno, la duración de página en carga y una lista ordenada de [BriefingCard](../src/mission/briefing_card.gd). Duplicá [agave.tres](../data/campaign/agave.tres), escribí las páginas y asigná el recurso a `MissionDef.handbook`. El menú lo ofrece en la ficha ilustrada y la pausa. Sheffield también lo incluye en Controles. La ficha del avión con llamadas al modelo 3D conserva sus propias vistas.

- Cada lámina tiene un título breve, una explicación de hasta cuatro líneas, tres instrucciones, un hecho histórico y su fuente. Las referencias entre llaves, como `{radar_emit}`, pasan por el mismo mapa de controles que el HUD.
- Elegí un esquema de `art` o asigná una textura propia a `figure` y un epígrafe a `figure_label`. La textura conserva la proporción. Los diagramas del Agave y la práctica usan las mismas primitivas de [AgavePlot](../src/campaign/agave_plot.gd). Los diagramas usan ejemplos fijos, independientes de lo que detectó el jugador.
- En consulta, [BriefingDeck](../src/campaign/briefing_deck.gd) acepta flechas, cruceta, rueda, botones y los números de página. El método `handle(event)` recibe las entradas desde la campaña. Al cerrar se recupera el foco previo.
- En una [carga](estudio/sheffield-carga.webp) montá el visor en una capa 2D a pantalla completa. En este modo rota solo y deja pasar los eventos. El valor inicial de `progress` es −1 para una carga de duración desconocida. Si el cargador informa una fracción entre cero y uno, asignala al actualizar el progreso.

```gdscript
var deck := BriefingDeck.new()
layer.add_child(deck)
deck.setup(mission.handbook, settings.reduced, true, 0)
# En el callback de progreso del cargador
deck.progress = fraction
# Cuando la escena esté lista
deck.queue_free()
```

El ejemplo supone una colección con páginas. La escena que realiza la carga decide cuándo retirar el visor. Evitá retener al jugador si la carga termina antes de que cambie la página. El menú actual permite recorrerlas a voluntad y conserva los tiempos de entrada al vuelo.

### Repetir las pruebas

Con Godot 4.8 y la importación terminada, desde la raíz del repositorio, ejecutá los comandos que quieras verificar. Cambiá `godot` por la ruta al binario si hace falta.

```bash
bash tools/check.sh
ALTITUD_DEFAULT_CONTROLS=1 godot --headless --path . --fixed-fps 30 res://tests/SheffieldSmoke.tscn -- --trace
mkdir -p /tmp/m2/capturas /tmp/m2/asistido /tmp/m2/manual /tmp/m2/mesa
ALTITUD_DEFAULT_CONTROLS=1 godot --path . --resolution 1280x720 --windowed --fixed-fps 30 res://tests/SheffieldTape.tscn -- /tmp/m2/mesa --lesson
ALTITUD_DEFAULT_CONTROLS=1 godot --path . --resolution 1920x1080 --fullscreen --fixed-fps 30 res://tests/SheffieldScreens.tscn -- /tmp/m2/capturas
ALTITUD_DEFAULT_CONTROLS=1 godot --path . --resolution 1280x720 --windowed --fixed-fps 30 res://tests/SheffieldTape.tscn -- /tmp/m2/asistido
ALTITUD_DEFAULT_CONTROLS=1 godot --path . --resolution 1920x1080 --fullscreen --fixed-fps 30 res://tests/SheffieldTape.tscn -- /tmp/m2/manual --manual
ffmpeg -framerate 30 -i /tmp/m2/manual/frame-%04d.jpg -an -c:v libx264 -crf 21 -pix_fmt yuv420p -movflags +faststart /tmp/m2/manual.mp4
```

[SheffieldSmoke](../tests/campaign/sheffield_smoke.gd) integra el vuelo a 120 Hz, fuerza fallos de pista y compara dos restauraciones. Cambia el exterior por una caja y exige igualdad del resultado completo. [SheffieldScreens](../tests/campaign/sheffield_screens.gd) coloca la partida en estados concretos para inspeccionar la interfaz. Sus tiempos y reservas son sintéticos. [SheffieldTape](../tests/campaign/sheffield_tape.gd) usa un piloto automático de prueba, integra varios pasos entre imágenes y abrevia las escenas. El director interactivo no depende de esos scripts. Para revisar la maniobra a velocidad normal usá F6. Al forzar el cierre del motor con el audio de vuelo activo mediante `--quit-after`, Godot puede informar recursos Ogg aún en uso. La prueba de los cuatro accesos libera cada escena, deja terminar el audio y comprueba el cierre. En un escritorio que recorte la ventana, confirmá el tamaño de las capturas en la consola.

## Perfiles de vuelo

El [GDD](gdd.html#aviones) y las [fichas de Aviones](aviones.html#fisica) comparten la [exportación de Godot](assets/vuelo-datos.js). Funciona al abrir los HTML desde disco. Cada fila de **Aeronaves** en [Modelos](modelos.html) enlaza al identificador de la ficha, incluso si el perfil sigue pendiente.

1. Editá el recurso `flight` del [A-4B](../data/campaign/a4b.tres) o del [Super Étendard](../data/campaign/sue.tres). Los campos que el recurso omite se heredan de [FlightTuning](../src/player/flight_tuning.gd) y [JetTuning](../src/sim/flight/jet_tuning.gd). La configuración de cada salida y los [perfiles de cita](#reabastecimiento-en-vuelo) se aplican por separado.
2. Ejecutá [PerfilesVuelo.tscn](../tools/PerfilesVuelo.tscn) con F6 o usá `godot --headless --path . res://tools/PerfilesVuelo.tscn`. El [exportador](../tools/perfiles_vuelo.gd) lee los recursos y registra tres segundos de alabeo por avión con la primera carga de la lista `SORTIES`. La inclinación se toma cada seis pasos. La vuelta se mide integrando la velocidad de alabeo en cada paso, igual que en [EtendardSmoke](../tests/flight/etendard_probe.gd).
3. Para comprobar los datos sin reescribirlos, agregá `-- --check` al comando. También se hace en `bash tools/check.sh`. Las tablas usan unidades de vuelo y conservan los valores originales del inspector junto a las conversiones.

Para incorporar una aeronave, usá el mismo identificador en [inventario.py](../tools/inventario.py), el ancla de [aviones.html](aviones.html) y el recurso `Airframe`. Si ya tiene física, incluí su salida en `SORTIES` y usá `data-jet` y `data-salidas` con ese identificador. Regenerá ambas exportaciones y ejecutá `python3 tools/inventario.py --check` para validar los destinos.

## Super Étendard

En **Vuelo libre · Super Étendard → Ir directo al vuelo** probás el 3-A-202 de Aviación Naval. Para entrar con F6 usá [Etendard.tscn](../tests/Etendard.tscn). Los dos caminos abren [la misma salida de ensayo](../data/campaign/sue_prueba.tres). [Video de 13 s](estudio/sue-vuelo.mp4) · [Sistemas](estudio/sue-sistemas.webp) · [Carga vista de frente](estudio/sue-carga.webp) · [Vista de cabina](estudio/sue-interior.webp).

El avión aparece sobre el mar con 300 m de altura, 400 nudos y 51 % de gas. Volás solo con el Exocet asegurado. El reloj cuenta el vuelo y el combustible se consume. Si tocás el agua podés repetir o volver a la portada. En [la misión](#sheffield) volás en sección.

### Qué cambia al pilotear

En un viraje, anticipá el gas y fijate en la barra del motor. La marca ámbar sigue a la palanca y la barra celeste muestra el régimen. En el Super Étendard el motor tarda más en responder y hace falta más espacio para completar la maniobra. El mando admite alabeo y cabeceo continuos. Los [ensayos a 120 Hz](../tests/flight/etendard_probe.gd) parten de igual velocidad, altura y gas en ambos aviones, con la dotación de cada misión.

| Prueba en Godot | A-4B | Super Étendard |
| --- | ---: | ---: |
| Inclinación tras 0,3 s de alabeo a fondo | 33,0° | 16,1° |
| Alabeo completo desde reposo | 2,09 s | 3,01 s |
| Régimen al segundo de empezar a dar gas | 86,4 % | 68,2 % |
| Velocidad después de 10 s dando gas | 440,9 kt | 433,2 kt |
| Inclinación ascendente de la trayectoria tras 1 s tirando a fondo | 25,4° | 12,7° |
| Rulo asistido con el motor ya al máximo al empezar | 9,67 s | 21,99 s |

Estos tiempos describen el control del juego. El [perfil del Atar](../data/campaign/sue_flight.tres) toma como referencias 49 kN sin poscombustión, 28,4 m² de superficie alar y unos 1.180 km/h a baja cota en configuración limpia. Se adoptó una masa de cálculo fija de 10,5 t y una escala de cuatro metros por unidad. El empuje máximo equivale a 49.000 / 10.500 / 4 unidades por segundo al cuadrado. El factor de sustentación es 0,5 × 1,225 × 28,4 × 4 / 10.500. La densidad cae exponencialmente con la altura y afecta sustentación, resistencia y empuje.

El [conjunto de vuelo](../data/weapons/sue_am39.tres) suma resistencia parásita. A 100 m, tras 210 s a fondo, la prueba llega a 1.180,5 km/h sin esa resistencia adicional y a 1.064,4 km/h con ella. La resistencia de las cargas, el consumo, el régimen transitorio, el mando y los límites de carga son ajustes de juego. El modelo supone vuelo coordinado con la carga compensada. No resuelve la variación de masa, el desequilibrio lateral ni un motor termodinámico. [Fuentes y criterios de reconstrucción](estudio/procedencia.md#super-étendard).

### Reutilizar el avión y la salida

- [SuperEtendard.tscn](../scenes/SuperEtendard.tscn) instancia la célula en metros, con +X hacia la proa y +Z a estribor. Define los ojos del piloto, el vidrio, el escape y doce contactos con el agua. El [perfil del avión](../data/campaign/sue.tres) enlaza ese exterior con la física y las dos láminas interactivas.
- [WeaponLoadout](../src/weapons/weapon_loadout.gd) instala el tanque de 1.100 L a babor y el AM39 a estribor desde un GLB separado. Los seis contactos adicionales siguen esas piezas. La ficha, la portada y el jugador reciben la misma configuración. Las matrículas 3-A-202 y 3-A-203 ocupan filas distintas e incluyen proa, fuselaje, deriva y planos.
- [MissionDef](../src/mission/mission_def.gd) con `free_flight` activa `Sortie.Leg.FREE_FLIGHT`. Para probar otra aeronave, duplicá la salida con un identificador propio, asigná su perfil, carga y matrícula y sumala a `missions` en [Campaign](../scenes/Campaign.tscn).
- Para regenerar la [geometría](../tools/etendard.py) y los [mapas](../tools/etendard_paint.py), ejecutá `python3 -B tools/etendard.py` con NumPy, SciPy y Pillow. Los recursos importables ya están incluidos. Godot aplica [el material de chapa](../assets/models/sue_chapa.tres) al fuselaje, alas y cargas desde los ajustes de importación.
- Para repetir las capturas en una carpeta existente, usá `godot --path . --resolution 1600x900 --fixed-fps 30 res://tests/CampaignScreens.tscn -- /ruta/capturas --sue`. Agregá `--giro` para el recorrido exterior, virajes y cambio a la cabina.

## Armamento por salida

[Práctica de 17 s en Godot](estudio/armamento-godot.mp4) · [Estudio del A-4B](armamento.html#trueno) · [Ejercicio con F6](../tests/Armamento.tscn)

En **Polígono de vuelo → Armamento · A-4B** entrás a 95 m con dos aviones y una réplica del mercante. La práctica dura hasta 75 s. Con **Enter o A** cerrás antes y ves el parte. La suelta conjunta, la separación visual, el frenado y el contador son decisiones de juego.

| Acción en el ejercicio | Teclado | Mando |
|---|---|---|
| Soltar una tanda | B | LB |
| Mantener la ráfaga de los dos cañones | F | RB |
| Ver el soporte y seguir la caída mientras pilotás | Mantener Espacio | Mantener X |
| Cambiar la vista de vuelo | C | Y |
| Consultar la ayuda | H | Back |

### Equipar otra misión

1. Partí de [la carga de Trueno](../data/weapons/trueno.tres) o de [observación](../data/weapons/observacion.tres). Elegí otro `id` y agregá el recurso a `Airframe.loadouts`, como en [a4b.tres](../data/campaign/a4b.tres). En [WeaponLoadout](../src/weapons/weapon_loadout.gd) las posiciones se expresan en metros del modelo, con el morro hacia +X. El recurso de ajustes es compartido. Duplicalo si los cambios son exclusivos de una variante.
2. Indicá el identificador en `MissionDef.loadout`. `muzzles_m` y `rounds_per_gun` definen los orígenes visuales y el contador. Para una carga exterior, `rack` permanece en el avión y cada puesto de `stations_m` recibe una instancia de `store`. `release_count` indica cuántas salen por pulsación, hasta agotar el remanente. `parachute` activa la campana y el frenado. La versión [del polígono clásico](../src/combat/combat_system.gd) toma sus cantidades del recurso de combate y conserva los misiles, el cambio de blanco y los mandos anteriores.
3. Elegí la consecuencia en [MissionDef](../src/mission/mission_def.gd). `FORBIDDEN` cierra la salida por fuego amigo ante el primer contacto con el buque. `EXERCISE` cuenta los contactos y conserva intacta la réplica. `LIVE` permite aplicar daño y seguir volando. `HISTORICAL` conserva el buque a flote y registra los contactos por piloto. Trueno usa `inert_bombs` para representar la ausencia de detonación en el casco. Es una simplificación del episodio. `inert_bombs` permite registrar el contacto sin detonación ni daño de bomba. La opción `weapons_practice` usa el recorrido corto con reloj y parte propio de [armamento.tres](../data/campaign/armamento.tres).
4. Probá con otro intento y controlá el parte. [Armament](../src/weapons/armament.gd) mantiene las existencias y la cadencia por actor. [PilotIntent](../src/sim/flight/pilot_intent.gd) recibe las órdenes del controlador o del guion. El numeral conserva sus propios mandos y requiere una orden independiente. Al pausar o entrar en la cita con el cisterna, un mando sostenido queda inhibido hasta soltarlo. La elipsis conserva las cargas a bordo.

[WeaponRecord](../src/weapons/weapon_record.gd) registra las tandas, las bombas liberadas, los proyectiles de cañón, los contactos con el casco, las bombas al agua y las detonaciones. El resultado guarda copias en `weapons` y `wing_weapons`. Cerrar el ejercicio con cargas en el aire contabiliza la suelta y sólo los contactos ya ocurridos. El parte de vuelo y el archivo histórico son independientes.

[ArmamentSmoke](../tests/campaign/armament_smoke.gd) cubre el menú, ambas entradas, las mallas, los contadores, las tandas, la inhibición durante la cita, los impactos inertes y con daño, el numeral, la elipsis y los reintentos. [FormosaSmoke](../tests/campaign/formosa_smoke.gd) verifica la regla de fuego amigo. Ejecutá `bash tools/check.sh` para correr la batería completa.

## Reabastecimiento en vuelo

[Ver la maniobra en Godot](gdd.html#reabastecimiento) · [Probar con F6](../tests/Reabastecimiento.tscn) · [Perfil de LOCO](../data/campaign/rev_tc70.tres)

En una salida con carga, la secuencia es formación → encuentro → aproximación → transferencia → separación → descenso. El mismo intento conserva el avión, el tanque, la cámara y el reloj de misión. Una desconexión abre otra aproximación. Reintentar desde el menú empieza un nuevo intento.

### Exterior del KC-130H

El [exterior](../scenes/KC130Exterior.tscn) reúne la malla, las palas en reposo y el reflejo del cielo en los cristales. El [inventario](modelos.html#kc130) usa esa misma escena. En vuelo, [RefuelStage](../src/world/refuel_stage.gd) oculta las palas y monta el barrido de las cuatro hélices, las mangueras y las luces de transferencia.

Cada perfil elige la matrícula con `registration`. [Trueno](../data/campaign/rev_tc70.tres) usa TC-70 y [Sheffield](../data/campaign/rev_tc69.tres) usa TC-69. El orden de `registrations` en [KC130.tscn](../scenes/KC130.tscn) sigue las filas de la [hoja de matrículas](../assets/models/kc130_matriculas.png) de arriba hacia abajo. La escena desplaza las UV del material de esa instancia para que la misma matrícula se lea en ambos costados. Una matrícula de ensayo que falte en la hoja se dibuja con texto.

Para regenerar la malla y los mapas, corré `python3 tools/hercules.py` desde la raíz y reimportá el proyecto en Godot. [RefuelSmoke](../tests/RefuelSmoke.tscn) comprueba la pintura, las normales, los canales ORM, las matrículas y las bocas de las dos mangueras antes de ensayar el acople. [Referencias y capturas](estudio/procedencia.md#trueno-y-el-kc-130).

### Configurar otra salida

1. La aeronave necesita un perfil de vuelo `JetTuning` y una sonda. Medí la punta desde el origen del modelo en metros y asigná ese vector a [Airframe.probe_m](../src/campaign/airframe.gd). El eje +X apunta al morro, +Y hacia arriba y +Z al ala derecha. El cero queda reservado para modelos sin sonda.
2. Duplicá [rev_tc70.tres](../data/campaign/rev_tc70.tres) y asignalo a [MissionDef.refuel](../src/mission/mission_def.gd). En el inspector, `descent_at` indica en qué metro se inicia la cita. En una salida sin carga, dejá vacío `refuel` y ese mismo hito inicia el descenso desde el vuelo normal. Hoy se admite una cita por salida, antes del rasante.
3. Ajustá el [perfil](../src/mission/refuel_profile.gd) y dejá margen en `timeout_s` y en el consumo de la misión. Las alturas y distancias están en metros, el tiempo en segundos y las fracciones de combustible se refieren a la capacidad total del receptor.
4. Para otro cisterna, usá una escena con raíz [RefuelStage](../src/world/refuel_stage.gd) como [KC130.tscn](../scenes/KC130.tscn), asigná los centros de las hélices y calibrá la salida derecha y la caída de la manguera. La izquierda se construye por simetría. La representación actual supone dos mangueras y reserva la derecha para el jugador.

| Parámetros | Uso en Trueno |
|---|---|
| `registration`, `callsign`, `height_m`, `speed_mps` | El TC-70, indicativo LOCO, vuela a 3.000 m y 126 m/s. La sección empieza a esa altura. |
| `join_s`, `precontact_m` | 20 s de reunión guiada. La aproximación fina empieza a 74 m. |
| `socket_m`, `trail_m` | Origen en el ala y desplazamiento hasta la canasta libre. Se suma el movimiento de la estela. |
| `assistance`, `turbulence` | Ayuda de centrado y perturbaciones. El modo manual reduce la asistencia. |
| `capture_m`, `max_closure_mps`, `breakaway_m` | Para conectar, la punta debe entrar a 47 cm del centro y cerrar como máximo a 1,2 m/s. Un desvío transversal de más de 1,5 m o salirse del recorrido longitudinal corta el flujo. |
| `initial_fuel`, `target_fuel`, `allotment` | Partís con 70 %. El cisterna puede entregar hasta 65 puntos de capacidad y el tanque admite hasta el 98 % en esta maniobra. El motor consume durante todo el vuelo. |
| `transfer_s`, `limit_s`, `attempts` | Se suman 18 s de contacto. El límite de 165 s incluye la reunión y la salida. Cero intentos configurados permite repetir mientras queden tiempo y combustible. |

[RefuelFlight](../src/sim/flight/refuel_flight.gd) resuelve la posición relativa y el contacto a 120 Hz. El avión debe llegar al encuentro con rumbo de avance, estable y dentro de 500 m de la altura prevista. Durante la cita, los controles corrigen la posición respecto del Hércules y el gas regula la velocidad de cierre. El director recupera el modelo de vuelo libre tras la separación. `route_offset` desplaza los hitos siguientes por la distancia que recorrió la formación durante la carga. El buque queda 26,75 km por delante incluso si hizo falta un segundo intento.

[Wingman](../src/sim/control/wingman.gd) sigue su propia secuencia por la izquierda. El escenario interpola las canastas sobre las puntas de las sondas y maneja las luces, las palas y el sonido. [CampaignRun](../src/campaign/campaign_run.gd) silencia la radio durante la cita y la recupera al bajar. El parte guarda la transferencia efectiva y los cortes aparte de la reserva final.

Los modelos y sonidos se incluyen listos para importar. Para regenerarlos ejecutá `python3 tools/hercules.py` y `python3 tools/audio_rev.py` con NumPy, SciPy y Pillow. Volvé a importar el proyecto con Godot. [RefuelSmoke](../tests/campaign/refuel_smoke.gd) verifica el acople de ambas sondas, una desconexión, la pausa, la salida sin salto y un perfil de prueba a 2.650 m con un intento. También comprueba una misión sin cisterna. Para correr sólo ese bloque usá `godot --headless --path . --fixed-fps 30 res://tests/RefuelSmoke.tscn`.

## El escolta de Trueno

[Wingman](../src/sim/control/wingman.gd) evalúa el tramo de la misión, la posición, velocidad, actitud y carga del líder. A 120 Hz decide su propio rumbo, altura y velocidad. Integra su trayectoria con límites de aceleración, viraje y trepada. Cada numeral tiene su puesto, su intención de suelta y sus propios mandos.

| Estado | Decisión del numeral |
|---|---|
| Formación | Dos ocupa el puesto de la izquierda. Tres y Cuatro van escalonados a la derecha. En la primera pasada Dos y Tres se retrasan para dejar pasar al guía. |
| Ruptura | Se abre ante una inversión, una maniobra brusca o una pérdida. Si el líder se aleja en la vertical, espera en viraje. |
| Cobertura | Se adelanta, se abre y gana altura durante el reconocimiento o por debajo de 65 m. Para dejar la cobertura por altura, el líder debe superar los 85 m. |
| Reunión | Tras una ruptura espera 0,85 s de vuelo estable. Regula la velocidad de cierre hasta acercarse a 16 m del puesto que le corresponde. |
| Cisterna | Dos busca la canasta de babor y completa su propio turno. Tres se mantiene a un lado del cisterna. |
| Regreso anticipado | Cuatro se abre en viraje y sale de la formación antes de la cita. |
| Evasión | Tiene prioridad si proyecta una separación menor a 19 m durante el próximo segundo. Vira hacia afuera y asciende. |

La altura mínima de referencia del numeral es de 32 m sobre el mar. Las distancias, los umbrales y los tiempos se eligieron para el juego. Para ver las transiciones en Godot ejecutá `godot --headless --path . --fixed-fps 60 res://tests/WingmanSmoke.tscn -- --trace` después de importar.

## Modelo de vuelo

El [perfil del A-4B](../data/campaign/a4b_flight.tres) define una escala de 4 m por unidad y una gravedad de 9,80665 m/s². [JetDynamics](../src/sim/flight/jet_dynamics.gd) integra empuje, sustentación, resistencia y peso a 120 Hz. La trayectoria sigue la velocidad. El morro puede quedar por encima o por debajo de ella. Al inclinar las alas, [parte de la sustentación actúa hacia el interior del viraje](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/aircraft-motion-turns/). Sostener altura exige más carga y cuesta velocidad.

El morro también puede quedar a un costado de la trayectoria. Ese derrape curva el rumbo, frena el avión e inclina las alas. El perfil prioriza la acción. Se ampliaron la autoridad de los mandos, la carga admisible y la tolerancia del piloto a las aceleraciones para permitir acrobacias. Son parámetros de juego. El laboratorio conserva [el perfil del POC](../data/flight_tuning.tres) y sus trazas.

- **En ambos modos**, mantener la palanca de lado pide alabeo continuo. Tirar o empujar pide carga en el eje local del avión, incluso al pasar por la vertical o quedar invertido. A 350 nudos, con medio gas, la prueba completó el tonel en unos 2,1 s y el rulo en 9,1 s. El rulo exterior necesitó casi 900 m por debajo del avión.
- **Con asistencia**, tenés un margen breve para pasar de inclinar a tirar sin que se enderecen las alas. Al soltar ambos mandos, el avión recupera el vuelo nivelado de a poco: conserva un momento la trayectoria, baja el morro con una descarga limitada (`level_push_g`) y endereza las alas más despacio que el piloto (`bank_rate`). Si el mar queda cerca, la corrección entra entera y sin esperar. La guía de picada estima la altura necesaria para salir del descenso según la pendiente y la velocidad. Si soltás tarde todavía podés tocar el agua.
- **Palanca progresiva.** El primer 60 % del cabeceo responde enseguida. El resto, hasta la carga máxima, se gana sosteniendo (`firm_from`, `firm_rate`). Un toque corto sigue siendo fino y el rulo conserva toda la autoridad. El alabeo también tiene recorrido (`roll_stick_time`).
- **En manual**, la palanca controla la velocidad de alabeo y la carga. Al soltar, el alabeo se frena y el avión conserva la inclinación. Para salir del viraje hacé una corrección opuesta. Si la velocidad vertical es negativa seguís perdiendo altura.
- **Timón y derrape.** El timón se maneja con `,` y `.` o con la palanca derecha del joystick. A fondo durante 2 s desvía el rumbo unos 10° en el A-4B y 3,5° en el Super Étendard. Sirve para corregir la puntería del cañón sin inclinarse. En asistido, el viraje queda coordinado mientras no lo uses. En manual, el morro se atrasa un instante al alabear y al cambiar la inclinación. En pérdida, el timón puede iniciar el tirabuzón y el contrario lo corta. En la pista ayuda a la rueda de nariz. La bolita bajo el horizonte artificial muestra el derrape: se centra pisando el timón de su lado. Durante la búsqueda con el Agave, la palanca derecha mueve la cruz del radar y no el timón. El reabastecimiento conserva sus propios mandos finos.
- **Superficies móviles.** En el modelo se mueven el timón (22°), los alerones (18°) y el elevador (20° en el A-4B, 17° en el Super Étendard). Siguen los mandos ya filtrados por el vuelo, no la tecla. En la pista y durante el reabastecimiento siguen la palanca. En los numerales se deducen de su alabeo y su viraje, y el timón queda fijo. Son sólo visuales: no cambian la física. Los ángulos y las bisagras están en [JetExterior](../src/world/jet_exterior.gd) y en la escena de cada avión. Los generadores [skyhawk.py](../tools/skyhawk.py) y [etendard.py](../tools/etendard.py) cortan las piezas `Timon`, `Aleron…` y `Elevador…` por la bisagra pintada. El largo de los alerones y los ángulos son una aproximación visual, sin fuente técnica.
- **Velocidad en pantalla y sonido**. La cámara exterior acompaña el rulo sin invertir el encuadre en la cima. El campo visual se abre al acelerar y al acercarse al agua. Al acelerar, el avión se adelanta en el cuadro. Cerca de la pérdida las vistas exterior y de cabina vibran. Reducir movimiento desactiva estos efectos, la variación del campo visual, el rocío y el seguimiento parcial del alabeo. El sonido del viento responde a la velocidad, la altura y la carga. La turbina responde al gas.

Para ajustar la respuesta usá los parámetros de [JetTuning](../src/sim/flight/jet_tuning.gd). [FlightHandling](../tests/flight/handling_probe.gd) registra las maniobras en CSV si se le pasa una ruta al final.

```sh
godot --headless --path . --fixed-fps 120 res://tests/FlightHandling.tscn -- /tmp/vuelo.csv
```

En viraje nivelado a 407 nudos y 28,2° de inclinación medimos 1,44°/s. La prueba compara el giro estabilizado con la [relación de velocidad e inclinación de la FAA, capítulo 5](https://www.faa.gov/regulationspolicies/handbooksmanuals/aviation/phak/chapter-5-aerodynamics-flight). Se igualan la velocidad y el ángulo de alabeo, porque la amplitud de mando cambió respecto del POC. La prueba también cubre toques cortos, inversión de mando, recuperación de pérdida y vueltas completas con seguimiento de cámara.

## Controles por acción

En **Ajustes → Configurar controles** hay cuatro grupos. También se llega desde la ayuda de la ficha o la pausa. Las columnas de teclado y joystick se editan por separado. La dirección de la palanca cuenta como una entrada, así que para trasladar el cabeceo a otra palanca hay que cambiar tanto subir como bajar el morro.

| Grupo | Dónde se aplica |
|---|---|
| Vuelo | Maniobras, gas, cámara y ayuda compartidos. La pausa se aplica a las salidas de campaña. |
| Misión | Trueno, observación y práctica de armamento. El botón de «Sin confirmar» puede cerrar la práctica porque esas órdenes se dan en escenas distintas. |
| Polígono | Armamento del entrenamiento libre y reinicio del intento, también en la pasada rasante. |
| Ficha y escenas | Alternar láminas o retratos, pausar y omitir una secuencia. |

**Para reasignar**, elegí una fila y usá el nuevo control. Si ya está ocupado, podés confirmar el intercambio cuando las dos acciones lo admiten. Tocá Esc o el botón de volver para cancelar. Para asignar ese botón a una acción de vuelo, mantenelo un segundo. El menú conserva sus accesos de navegación incluso después de cambiar los mandos de vuelo. **Restablecer todos los controles** pide confirmación y recupera los cuatro grupos.

[Bindings](../src/autoload/bindings.gd) toma los valores originales de `InputMap` al arrancar. Guarda las diferencias en `user://controles.cfg` y conserva las teclas secundarias del proyecto. Un toque de teclado o un clic cambia las pistas al teclado. Un botón o una deflexión superior a 0,38 activa el mando. Para volver a contar el mismo movimiento, el eje debe regresar por debajo de 0,22. El editor pide superar 0,76 para capturar un eje. Al desconectar el mando activo se pausa la campaña.

### Agregar una indicación a una misión

1. Reutilizá una acción existente si hace lo mismo. Para una nueva, declarala en el mapa de entradas de Godot con teclado y mando para cualquier dispositivo. Agregá su nombre y grupo en `Bindings`. Revisá los contextos simultáneos en `_overlap`. Las acciones que se leen cada tick pueden admitir ejes mediante `AXIS_ACTIONS`.
2. Hacé que el controlador lea esa acción. Usá [ControlGlyphs](../src/ui/control_glyphs.gd) con la misma referencia en el dibujo. Por ejemplo, `ControlGlyphs.line(self, FACE, origen, "Mantené {observe_contact} para mirar", 26, WHITE, 440)` coloca el símbolo activo dentro de la frase. Las dos columnas de una ayuda pueden pedir explícitamente `Device.KEYBOARD` y `Device.PAD`.
3. Conectá `Bindings.changed` a `queue_redraw` si la pantalla queda quieta, como pasa en una secuencia pausada. En las instrucciones de cabeceo, tené en cuenta la inversión elegida por el jugador.
4. Probá [ControlsSmoke](../tests/ControlsSmoke.tscn). Usa un perfil temporal, inyecta eventos de un segundo mando y comprueba el efecto sobre el avión. Con una carpeta después de `--` y una ventana gráfica también guarda capturas. La [comparación del HUD](gdd.html#controles) muestra una configuración de prueba con la suelta en J y RB.

## Incorporar contenido

- Para cambiar de piloto, equipo o puesta, consultá la [guía de personajes](personajes.md). El [visor de reparto y vestuario](figura-humana.html#reparto) muestra a los tres actores y los dos conjuntos de vuelo.
- **Avión.** Duplicá [a4b.tres](../data/campaign/a4b.tres). Asigná otro identificador, nombre, escena exterior, perfil físico y configuraciones admitidas. Para ajustar otro perfil, duplicá también el recurso de vuelo que comparten Trueno y el polígono.
- **Salida.** Duplicá [trueno.tres](../data/campaign/trueno.tres) para dos pasadas o [observacion.tres](../data/campaign/observacion.tres) para una decisión por radio. Editá [MissionDef](../src/mission/mission_def.gd) y agregá la salida al arreglo `missions` de Campaign.
- **Carga.** Trueno toma su carga del perfil `trueno`. El tutorial usa `observacion`. El perfil determina el equipo, la misión decide la consecuencia del contacto.
- **Presentación.** Cada salida puede asociar su propio banco de diálogos, previa, cruce y prácticas. Las referencias se editan desde el inspector de Godot. La salida se puede probar también sin estos recursos.
- **Historia.** Cada salida incluye fecha, testimonio y fuente. El campo `memories` admite una lista de [testimonios](../src/mission/aircrew_memory.gd) que se leen desde «Voces de la Fuerza Aérea». La primera ficha recoge el aliento de pilotos de A-4 a la tripulación de Parca en [Alfredo Cano, Recuerdos transporteros, p. 136](https://www.asociacionatta.com.ar/Libros/Malvinas-1982-Cano.pdf#page=136). El [testimonio de Juan Cristóbal Gregorio](https://fundacionmalvinas.org/1-de-mayo/) corresponde al Formosa. El relevo de Cachón es un episodio distinto, del 8 de junio. La frase atribuida a Carballo proviene de un relato posterior recogido por [Rosana Guber, Tabula Rasa n.º 6, p. 241](https://www.argentina.gob.ar/sites/default/files/ar_faa_mlv_c79_020.pdf#page=45). Las voces del juego son ficticias. Ver [procedencia de imágenes y sonido](estudio/procedencia.md).

### Fichas de avión

El parte de **Misión 1 · Trueno** muestra el exterior del avión con la matrícula del guía y la carga elegida. Mientras leés, se precargan los personajes y se [ensaya el hangar](rendimiento.md#5-pausa-al-abrir-el-hangar) fuera de la vista. **Tab**, **X del mando** o un clic en la pestaña cambian la vista. Si pedís el plan durante la carga, la ficha sigue activa y el hangar se abre al terminar. Volver o elegir vuelo directo cancela la espera. [Ver la ficha de Trueno en Godot](estudio/ficha-a4b.mp4).

1. En [Airframe](../src/campaign/airframe.gd), completá `service`, los pares de rótulo y valor de `facts` y la lista `diagrams`. El [A-4B](../data/campaign/a4b.tres) tiene tres datos de cabecera y dos vistas. Si dejás la lista vacía, la campaña muestra el parte de texto.
2. Duplicá una vista de [sistemas](../data/campaign/a4b_sistemas.tres) o de [armamento](../data/campaign/a4b_carga.tres). En [AircraftDiagram](../src/campaign/aircraft_diagram.gd), `direction` apunta desde el centro hacia la cámara, `center_m` fija la mirada y `height_m` es la altura del encuadre ortográfico en metros. Ordená las referencias `left` y `right` de arriba abajo. En el A-4B entran tres por lado con dos o tres líneas de explicación.
3. Cada [AircraftCallout](../src/campaign/aircraft_callout.gd) tiene título, texto y un punto en metros. Con `BODY`, usá la posición local de la pieza en `offset_m`. Con `PROBE`, `MUZZLE` o `STORE`, el punto parte de la sonda, la boca del cañón o el puesto de carga del vuelo. Los dos últimos toman `index` desde cero. El desplazamiento se suma al anclaje. Para rodear otras piezas, `guides` admite desvíos en píxeles desde el punto proyectado sobre la lámina de 1920 × 1080.
4. Reservá las leyendas específicas para su `loadout`. En [Trueno](../data/campaign/trueno.tres), la referencia de las BRP acompaña la carga central. En [Observación](../data/campaign/observacion.tres), la misma vista omite el soporte, las bombas y esa leyenda. En la misión, `configuration` y `brief` describen la salida. Usá `briefing_note_title` y `briefing_note` para un dato histórico o una consigna de práctica que pueda leerse antes de despegar.
5. Para capturar cada vista del primer avión de campaña, creá una carpeta y ejecutá `godot --path . --resolution 1600x900 --fixed-fps 30 res://tests/CampaignScreens.tscn -- /ruta/a/capturas --fichas`. Revisá que los puntos toquen cada pieza y que una línea nunca se confunda con la de otro sistema.

La [Asociación de Pilotos de Caza](https://asociacionpilotosdecaza.com.ar/multimedia/aviones-escudos-y-panuelos/#:~:text=A-4B%20Skyhawk) detalla las dimensiones, el J65 y los cañones del A-4B. El [Museo Nacional de Aviación Naval de EE. UU.](https://navalaviationmuseum.org/a-4e-f-skyhawk/) explica por qué el ala corta del Skyhawk permitía prescindir del plegado. La historia de la FAA registra [la orden 1110 y las matrículas](https://asociacionatta.com.ar/Libros/La-Fuerza-Aerea-en-Malvinas-Tomo-I.pdf#page=275) y [el reabastecimiento con el TC-70](https://asociacionatta.com.ar/Libros/La-Fuerza-Aerea-en-Malvinas-Tomo-I.pdf#page=277). La disposición de los depósitos y el soporte sigue la [reconstrucción del exterior](armamento.html#trueno).

## Secuencias y radio

Para recorrer un ejemplo, abrí [la misión](../data/campaign/trueno.tres), [el plan](../data/campaign/trueno_1982_plan.tres) y [el banco de voces](../data/campaign/trueno_1982_radio.tres). El primer plano usa el bloque `plataforma`. El jefe de Operaciones llama a los pilotos a la mesa y Trueno pregunta por los buques propios. El nombre y los subtítulos se muestran centrados al pie de la escena.

Para escuchar ocho tomas de la campaña en 35 segundos, abrí [VocesTrueno.tscn](../tests/VocesTrueno.tscn) con F6. El [montaje](../tests/voces/ensayo.gd) usa el banco de la misión y ajusta la entrada de la primera voz en cada situación. Se puede escuchar también con [imagen y motor](estudio/trueno-eleven.mp4) o con [las voces solas](estudio/trueno-eleven-voces.mp3).

En el [guion de Trueno](guiones.html#escucha), el trato entre pilotos cambia según el momento. En tierra se explica el porqué de una indicación. En vuelo se transmite el dato que necesita el compañero y se le deja tiempo para contestar. La alarma sobre el agua y el alivio al contar los aviones interrumpen esa cadencia. El registro histórico y el texto de ficción se documentan por separado.

Para ensayar las dos escenas de tierra seguidas, abrí [GuionTrueno.tscn](../tests/GuionTrueno.tscn) con F6. Enter adelanta al parte, Espacio pausa y Tab cambia entre actores y retratos. El ensayo muestra el regreso sin bombas. En la campaña se conserva la carga que traiga cada avión.

### Armar otra conversación

1. Asigná un [DialogueBank](../src/mission/dialogue_bank.gd) a `MissionDef.dialogue`. Creá un [RadioRole](../src/mission/radio_role.gd) por interlocutor con indicativo, función o destino y una escena de retrato opcional. Reutilizá ese recurso en todas sus intervenciones.
2. Agregá los [RadioCue](../src/mission/radio_cue.gd) en orden de reproducción. Cada uno lleva una clave `id`, el nombre del bloque `track`, el texto, el interlocutor y el lado de pantalla `side`. `at` es el comienzo más temprano en segundos desde que se dispara el bloque. Usá −1 para encadenar. El banco usa `gap` (0,32 s) entre tomas. En `pausas` indicá cuántos segundos esperar después de una línea. El valor llega a `RadioCue.gap_after`. Cero encadena los audios sin superponerlos.
3. Podés probar el ritmo sólo con texto. Sin Ogg la duración se estima a 16 caracteres por segundo con un mínimo de dos segundos. Con voz se usa la longitud del audio. `minimum` permite dejar más tiempo de lectura. La envolvente `levels` lleva dígitos de 0 a 9 repartidos a lo largo del clip. Se puede dejar vacía al escribir.
4. En un plano usá el mismo nombre en `FilmShot.track`. Durante el vuelo, el director emite `transmission` con el nombre del bloque. Por ejemplo, el bloque `repetir` se dispara al elegir «Esperar». Un nuevo bloque sustituye al anterior. Para dos frases seguidas, incluilas en el mismo bloque. Un evento sin tomas deja libre el canal.

Para mostrar una frase larga por tramos, usá `cortes_subtitulo`. Cada par contiene la fracción de la toma y las palabras que abren el fragmento siguiente. Por ejemplo, `[0.825, "Era el Formosa"]` reserva el nombre para el final de la noticia. El compilador localiza el corte en el texto original. La voz y la animación continúan sin interrupciones.

### Conversación en tierra y radio en vuelo

El mismo canal sirve para las dos situaciones. En la [previa](../data/campaign/trueno_1982_plan.tres), activá `in_person` para centrar los subtítulos y retirar la tarjeta de radio. [MissionFilm](../src/campaign/mission_film.gd) llama a `FilmStage.perform(line, strength, progress, delta)` con la toma, intensidad y avance normalizado. En las pausas entre frases la toma es nula.

Si la misión usa [reparto](../data/campaign/trueno_1982_reparto.tres), cada `RadioRole.id` identifica un puesto. `MissionDef.cast_dialogue()` resuelve su ficha, voz, retratos y matrícula para la previa y el vuelo. En el [guion](../data/campaign/trueno_1982_voces.json), el diccionario `voces` identifica quién grabó cada papel. Al cambiar al ocupante de un puesto, asigná las nuevas tomas en la ficha. Un papel sin clave de voz conserva el comportamiento del banco original. Podés probar el [relevo](../tests/personal/relevo.gd) con **0** en [Personal.tscn](../tests/Personal.tscn).

[Hangar](../src/world/hangar.gd) ubica a los actores según las [marcas de la mesa](../src/world/crew_place.gd). Cada marca indica el interlocutor, el compañero y los apoyos. El diccionario opcional `miradas` permite elegir `carta`, `pareja` o `interlocutor` por intervención. Para ver cómo se miran los pilotos, buscá `coordinacion` y `conforme` en la [conversación de la sección](estudio/personal/trueno-reparto.mp4).

Para pasar de un interlocutor al otro en una misma frase, agregá un intervalo a `mirada_a_pareja` en el [guion](../data/campaign/trueno_1982_voces.json). En `orden`, la pareja `[0.29, 0.64]` dirige la mirada de Operaciones hacia Dos entre el 29 % y el 64 % de la toma. Después vuelve a Uno. En `listos` el intervalo llega a 1 y el guía sigue mirando a Dos durante el silencio. La marca del puesto debe tener `confidant`. El [compilador](../tools/locucion.py) valida que el intervalo esté ordenado dentro de la frase y que el foco base sea el interlocutor.

Para que quien habla consulte la carta y vuelva al interlocutor, usá `mirada_a_carta`. En `coordinacion`, el intervalo `[0.405, 0.603]` hace que Uno baje la mirada al distribuir los puestos. Dos sigue mirando a Uno. El foco habitual puede ser `pareja` o `interlocutor`. Ambos extremos del intervalo se expresan como fracciones de la duración de la frase, entre 0 y 1, en orden creciente y sin superponerse con `mirada_a_pareja`.

En la conversación de los pilotos, `ofrecer` deja una mano en el casco y `acordar` hace que el destinatario de la indicación asienta sin sonreír. Para el regreso se usan `informar`, `objetar`, `contener` y `tranquilizar`. En `mantener_oyentes` se anotan las intervenciones que no deberían hacer girar al resto. En `reparo`, por ejemplo, Uno sigue pendiente de Operaciones mientras habla Dos.

En vuelo, `mirada_a_instrumentos` indica el intervalo relativo durante el que un piloto enmascarado consulta el tablero. El aviso de altura usa el bloque `aviso_bajo`. Activá `MissionDef.low_warning_m` en metros sobre el nivel del mar para escucharlo una vez entre el descenso y el contacto. Cero lo desactiva.

El diccionario `gestos` asocia cada toma con una indicación. El [banco de animación](personajes.md#banco-de-animación) reúne las poses del orador, las reacciones de los oyentes y las acciones de salida. [CrewMotion](../src/world/crew_motion.gd) interpreta `convocar`, `preguntar`, `indicar`, `recorrer`, `orientar`, `asentir` y `recalcar`. Para que Dos asienta durante su respuesta, asociá `"conforme"` con `"asentir"`. La indicación en `RadioCue.gesture` avanza según la duración de la toma. Cada ficha indica la respiración, la demora de reacción, la mano preferida para descargar peso, la amplitud del asentimiento y el tiempo que anticipan los ojos al cuello.

[CrewRig](../src/world/crew_rig.gd) resuelve los codos después del torso y las clavículas. El gesto de la frase desplaza la muñeca y gira la palma. El contacto con el tablero recupera su sombra al bajar la mano. Dos mantiene la izquierda sobre el casco mientras responde con la derecha. Cada manga interpola su propio pliegue según el ángulo del brazo.

Para cerrar una reunión, asigná la acción `partir` a un [FilmShot](../src/mission/film_shot.gd) y definí las [pisadas de cada puesto](personajes.md#5-actuación-y-diálogo). El reloj de la acción arranca al entrar en el plano, incluso si se alargó una frase anterior. En Trueno el último plano dura 5,6 s. El encuadre alternativo de Tab muestra los aviones y las cabinas vacías. En el visor podés ir directo a la [salida](figura-humana.html#plan) con **S**.

[El control facial](../src/world/hangar_face.gd) usa en los tres actores nueve formas de boca, mandíbula, cejas, párpados y ojos. Las trece líneas de tierra de la reconstrucción llevan `visemas`. Marcá una letra por muestra de `levels` (unas 30 por segundo). Los espacios se ignoran. Usá las cinco vocales, `M` para el cierre de m, p o b, `F` para el labio bajo los dientes, `S` para las sibilantes, `L` para el contacto de la lengua con los dientes y `.` para reposo. Al cambiar una grabación revisá las marcas. El generador comprueba la cantidad y el alfabeto. Si omitís una pista, se usa la apertura por volumen de `Habla`.

Los ojos buscan al interlocutor antes del giro de cabeza. El parpadeo interpola la forma intermedia `Arco`. Los gestos y los pliegues de la [piel](../shaders/piel_trueno.gdshader) siguen el reloj de actuación incluso al silenciar las voces. La pausa congela la pose y «Reducir movimiento» mantiene el reposo. La [prueba de campaña](../tests/campaign/film_smoke.gd) comprueba estas transiciones.

Para cambiar de cámara al hablar, asigná a `FilmShot.reverse` otro encuadre e indicá en `reverse_cue` el identificador de la toma. En el [comienzo del tutorial](estudio/personal/trueno-hangar.mp4), la frase `partes` dispara el contraplano a los 4,74 s. El corte sigue el horario del banco de diálogo hasta el final del bloque. La vista de retratos conserva su propio encuadre de recurso.

En el hangar, Tab o X alterna entre los actores y la presentación con retratos. Para habilitar la opción en otra escena presencial, asigná a `FilmStage.people` el nodo que reúne al elenco. En cada `FilmShot` podés indicar un `cutaway` con la posición, el objetivo y el campo de visión de la cámara alternativa. Si se omite, se mantiene el encuadre original. El reloj, el audio, los rótulos y las pausas pertenecen al plano principal.

En la ficha de cada personaje, asigná a `portrait` una hoja transparente de 2 × 2 con boca cerrada, entreabierta, abierta y parpadeo. En un guion sin reparto, `RadioRole.cutout` guarda la hoja y `retratos_tierra` relaciona cada personaje con el nombre del archivo sin extensión en [assets/textures/hangar](../assets/textures/hangar/). El [shader de la charla](../shaders/retrato_hangar.gdshader) mantiene quieta la silueta y cambia sólo la expresión. La posición se toma de `side`. Si falta una hoja, la línea conserva la voz y los subtítulos. La preferencia «Retratos de radio» afecta al vuelo.

En vuelo, [FlightRadio](../src/campaign/radio.gd) muestra un solo interlocutor. Para agregar una identidad, duplicá una [escena de retrato](../scenes/radio/piloto.tscn) y conservá [RadioPortrait](../src/campaign/radio_portrait.gd) en la raíz. En `sheet` asigná una hoja de 2 × 2 con mipmaps. En orden de lectura, los pilotos enmascarados usan reposo, concentración, mirada al tablero y parpadeo. Para Torre las tres primeras celdas corresponden a la boca cerrada, entreabierta y abierta. Activá `masked` para el primer comportamiento. El [shader VHS](../shaders/senal.gdshader) va sólo en el rectángulo del retrato. Usa el reloj local de la línea. La pausa congela la señal y «Reducir movimiento» conserva la primera pose sin desplazamiento ni ruido animado.

Las hojas se muestran sin cámara auxiliar. Para usar una cabeza 3D en otra misión, dejá `sheet` vacío y agregá el modelo mirando a +Z. El visor de 320 × 320 se crea sólo para esta variante. Los nodos opcionales `Ojos`, `Mandibula` y `Mascara` parten del origen local. Se puede personalizar la animación con `speak(tiempo, intensidad, reducido)`.

### Pasar del guion a las tomas

El [generador](../tools/locucion.py) convierte un archivo como [trueno_1982_voces.json](../data/campaign/trueno_1982_voces.json) a recursos de Godot. Para ensayar una escena, guardá este ejemplo en `data/campaign/ensayo_voces.json`. Los actores llevan nombre, función, escena de retrato o `null` y factor de tono para la síntesis. Cada toma indica bloque, inicio, clave única, personaje, texto y opcionalmente el lado. La lista `interiores` identifica los bloques en los que se genera la voz en limpio. Los demás bloques se procesan como transmisiones de radio.

```json
{
  "interiores": ["sala"],
  "actores": {
    "voz": ["Uno", "Operaciones", "operaciones", 0.72],
    "tierra": ["Control", "Enlace", null, 0.68]
  },
  "tomas": [
    ["sala", 0.5, "uno", "voz", "Dos, ¿cómo me copiás?", "derecha"],
    ["sala", -1, "dos", "tierra", "Fuerte y claro."]
  ]
}
```

| Etapa | Comando desde la raíz | Resultado |
|---|---|---|
| Lectura | `python3 tools/locucion.py --mision ensayo --solo-texto` | Genera `ensayo_borrador.tres` con Python estándar. Asignalo a `dialogue` y elegí el bloque `sala` en un plano. |
| Tomas propias | `python3 tools/locucion.py --mision ensayo --grabaciones` | Lee `assets/audio/radio/ensayo/uno.ogg` y `dos.ogg` con FFmpeg y NumPy. Crea `ensayo_radio.tres` con las envolventes. Conserva los Ogg. |
| Voces de prueba | `python3 tools/locucion.py --mision ensayo /ruta/es_AR-daniela-high.onnx` | Sintetiza y reemplaza los Ogg y `ensayo_radio.tres`. Requiere Piper y su modelo con configuración, NumPy, SciPy y FFmpeg con rubberband y libvorbis. |

El tutorial conserva las tomas originales en `assets/audio/radio/`. La reconstrucción usa `assets/audio/radio/trueno_1982/`. Si regenerás un recurso se reemplazan las ediciones manuales de ese archivo. Los archivos incluidos bastan para jugar.

Para reconstruir el banco de campaña con las grabaciones actuales, ejecutá `python3 tools/locucion.py --mision trueno_1982 --grabaciones`. Al cambiar una grabación de interior, ajustá también sus visemas. El tutorial usa `--mision trueno`. Sus 17 tomas alternativas para el visor de vestuario se regeneran con `python3 tools/ensayo_reparto.py`. Reimportá los recursos en Godot antes de ejecutar las pruebas.

### Armar una previa o abreviar un tramo

Duplicá el [plan de Trueno](../data/campaign/trueno_1982_plan.tres) o el [cruce de dos planos](../data/campaign/trueno_tramo.tres). Asigná la nueva [FilmSequence](../src/mission/film_sequence.gd) a `briefing` o `passage` en la misión. Elegí una escena 3D, el ambiente y su volumen. En cada [FilmShot](../src/mission/film_shot.gd) definí la posición y el objetivo de la cámara al principio y al final, el campo de visión, el rótulo, la nota y los segundos. Los puntos coincidentes dejan la cámara fija. [MissionFilm](../src/campaign/mission_film.gd) extiende el plano si hace falta para terminar de hablar. Un plano sin bloque queda en silencio de radio.

Una escena estática de raíz Node3D alcanza para un decorado. Para ubicar aviones según la misión o animar utilería, extendé [FilmStage](../src/campaign/film_stage.gd). Usá `prepare(mission, camera)` al entrar y `sample(t)` con los segundos desde el inicio de la secuencia. Las coordenadas locales están en metros. `over_sea` habilita el océano compartido y `speed_mps` controla el desplazamiento visual. «Reducir movimiento» usa el punto medio de cada plano y congela las poses.

En Trueno, [Sortie](../src/mission/sortie.gd) ofrece el cruce una vez entre los km 10,95 y 16,85 después de la separación tras un segundo con la palanca centrada y vuelo estable. La altura debe superar 40 m y llegar como máximo a 135 m, con menos de 10° de inclinación y 3 m/s de velocidad vertical en valor absoluto. El montaje representa un tramo omitido del viaje. Se conserva el estado de vuelo, incluidos el combustible y los segundos para decidir. Omitir o terminar la toma devuelve la vista que estaba en uso. El director de reconocimiento conserva sus propias condiciones de contacto, informe y regreso.

### Prácticas y decisión

Cada [FlightLesson](../src/mission/flight_lesson.gd) indica título, maniobra, ventana en metros de avance, límites, segundos continuos y un bloque de radio opcional. Ordenalas por recorrido. Las tareas disponibles son alabeo y recuperación, potencia y rasante. Una corrección fuera del intervalo reinicia el progreso parcial. Completar una tarea la registra en el resultado del intento. El parte del tutorial también enumera las tareas completadas. Dejarla pendiente permite seguir volando.

En el tutorial de observación, después de «Esperar», la tarea se completa al permanecer 1,8 s por debajo de la cota de reconocimiento, dentro de 2.900 m y con menos de 32° de desvío. Espacio o X permite inspeccionar la cubierta. La cámara sigue el movimiento del avión y se recupera al soltar el botón o responder. Si la ventana se cierra sin respuesta, el parte queda incompleto.

## Mallas y dibujos persistentes

Las mallas glTF 2.0 se pueden importar en Blender. El generador trabaja en metros, con el morro en +X y arriba en +Y. Convertí los ejes al importar o exportar entre programas. La escala de juego se aplica al instanciar el modelo.

| Archivo | Piezas | Triángulos |
|---|---:|---:|
| [A-4B](../assets/models/a4b.glb) | 17 | 18.022 |
| [ELMA Formosa](formosa.md) | 15 | 14.920 |
| [Costa](../assets/models/costa.glb) | 1 | 840 |
| [Carga de práctica](../assets/models/practica.glb) | 1 | 152 |

En el [A-4B](estudio/a4b.jpg) cada superficie curva tiene su propio grupo de suavizado. El generador promedia las normales según el ángulo de cada esquina y mantiene la continuidad incluso en las costuras UV. Las tapas, las bisagras y los bordes de las superficies de mando conservan sus aristas. Para inspeccionar el resultado, abrí la [comparación de acabados](gdd.html#acabados). La toma con luz rasante se genera como `toma.png` al pasar `--airframe` a [CampaignScreens](../tests/campaign/screens.gd).

El GLB contiene 15 materiales PBR. El camuflaje cubre también el carenado dorsal, la base de la sonda y la cubierta detrás del piloto. Los herrajes, la manguera de oxígeno, el arnés, el casco, el visor y las luces usan color de vértice con un acabado específico para cada material. Mantené junto al GLB los cuatro PNG externos que referencia.

- [Pintura](../assets/models/a4b_pintura.png) de 2048 × 2048 con la costura principal bajo el fuselaje, paneles, remaches, escarapelas, aceite y hollín. El desgaste sigue el flujo hacia la [cola](estudio/a4b-cola.jpg).
- [Materiales](../assets/models/a4b_orm.png) de 2048 × 2048 con oclusión en rojo, rugosidad en verde y metal en azul. La pintura satinada refleja más luz que las franjas antideslizantes. Hay aluminio expuesto en pequeñas zonas del borde de ataque. Los cantos del timón y los estabilizadores conservan el esmalte.
- [Normales](../assets/models/a4b_normal.png) de 2048 × 2048 con el relieve de las juntas, las tapas y los remaches. Las escarapelas y las demás marcas pintadas siguen la superficie del avión.
- [Primera pareja](../assets/models/a4b_matriculas.png) y [segunda pareja](../assets/models/a4b_numerales.png). Cada avión lee una fila de 512 × 128 para ambos lados de la proa y de la popa. Las tapas del tren de nariz del hangar toman sólo las dos últimas cifras de esa fila. El GLB usa la primera hoja y [JetExterior](../src/world/jet_exterior.gd) elige la segunda cuando corresponde.

### Pintura de Trueno

| Indicativo | Matrícula en el juego | Tren desplegado |
|---|---|---|
| Uno | [C-215 · babor](estudio/a4b-C-215.webp) | [15](estudio/a4b-tren-C-215.webp) |
| Dos | [C-212 · estribor](estudio/a4b-C-212.webp) | [12](estudio/a4b-tren-C-212.webp) |
| Tres | [C-225 · babor](estudio/a4b-C-225.webp) | Fuera del hangar |
| Cuatro | [C-240 · estribor](estudio/a4b-C-240.webp) | Fuera del hangar |

El [comparador](gdd.html#pintura) muestra la deriva, el borde de fuga, la proa y el seguimiento. Para repetir las tomas, pasá una carpeta existente y la opción `--pintura` a [CampaignScreens](../tests/campaign/screens.gd). Agregá `--giro` para recorrer la cola del C-215 en 270 cuadros a 30 fps. Las [referencias de época](estudio/procedencia.md#pintura-de-trueno) explican qué marcas se reconstruyeron.

La [plantilla de pintura](../tools/skyhawk_markings.py) separa las marcas de la chapa. La curva de la bisagra y las alturas de las nervaduras se comparten con la malla. El generador comprueba que la bandera entre en la parte fija y que las 13 islas UV sigan separadas al extenderlas 12 píxeles. Antes de importar se rellena hasta 20 píxeles alrededor de cada isla con el valor válido más cercano en los tres mapas. Así se evita que la reducción de textura mezcle el reverso celeste con los cantos superiores.

Las [escarapelas](estudio/a4b-planta.jpg) se centran a mitad de la cuerda a 2,78 m del eje. Tienen un diámetro de un metro en el modelo. El generador compensa la distinta relación de píxeles por metro de la cara superior y la inferior. En el atlas se ven elípticas.

La portada de Trueno, su vuelo y el polígono instancian [A4B.tscn](../scenes/A4B.tscn). Esta escena hereda el GLB y asigna los materiales de Godot. El [cristal](../shaders/cristal.gdshader) refleja el panorama del cielo según el ángulo de la cámara. Cada [tobera](../shaders/tobera.gdshader) usa su propio régimen. En el jugador proviene de la turbina de `JetDynamics` y en el numeral se estima por la demanda de aceleración y trepada. «Reducir movimiento» desactiva la [distorsión térmica](../shaders/aire_caliente.gdshader).

Para regenerar sólo el avión y sus mapas, corré `python3 tools/skyhawk.py`. La [geometría](../tools/skyhawk.py) y la [pintura](../tools/skyhawk_paint.py) comparten las funciones de proyección UV. Para regenerar los archivos de producción desde la raíz se necesitan NumPy, SciPy y Pillow. Estos comandos sobrescriben los destinos. Guardá las ediciones manuales en otro archivo o incorporalas en el generador.

```sh
python3 tools/modelos.py
python3 tools/hangar.py
python3 tools/personal.py
python3 tools/instrumentos.py
python3 tools/oleaje.py
python3 tools/nubes.py
python3 tools/mar.py
```

El [generador de cascos](../tools/casco_vuelo.py) comparte la copa y el visor entre la [mesa de operaciones](figura-humana.html#utileria) y el [equipo de vuelo](../tools/equipo_vuelo.py). [Personal](../tools/personal.py) conserva los cuerpos de la primera prueba. Los [mecánicos](../src/world/hangar_mechanic.gd) de la misión comparten el esqueleto de los pilotos y usan el [conjunto de tierra](../data/personal/equipo/tierra.tres). Conservá las imágenes de [rostros](../assets/textures/personal.png) y [vestuario](../assets/textures/equipo.png). [Retratos](../tools/retratos.py) queda como fuente de los bustos de la prueba anterior.

La [tripulación](../assets/models/tripulacion/) se genera aparte con [MakeHuman y MPFB](estudio/procedencia.md#regenerar-los-modelos). El [vestuario](../tools/vestuario.py) y el [shader de las prendas](../shaders/indumentaria.gdshader) comparten el atlas de tela y cuero. Para [comparar la ropa](figura-humana.html#uniforme) en movimiento, ejecutá [Personal.tscn](../tests/Personal.tscn) con F6. Para probar la actuación sin pistas, usá M para silenciar las voces y H para ocultar el texto. Con 7, 8 o 9 podés inspeccionar un cuerpo en reposo y pulsar U para revisar el uniforme, F para centrar la cara o R para volver al cuerpo entero. El 5 salta a la pregunta de Uno y el 6 permite revisar [la nuca y las patillas](estudio/personal/trueno-nuca.mp4) durante el mismo diálogo. V alterna los modelos de la primera prueba de MakeHuman y los de la campaña sin cambiar la pose ni la cámara. La [comparación de Uno](estudio/personal/trueno-detalle.mp4) muestra la pregunta, el parpadeo en cámara lenta y los pliegues de la manga. Tab cambia entre modelos y retratos en ambas escenas.

El último comando requiere además FFmpeg. El tablero usa carátulas precalculadas. [FlightPanel](../src/ui/flight_panel.gd) dibuja las agujas, el horizonte, la rosa y la guía a partir de `HudState`. Los cinco instrumentos son una adaptación para leer en pantalla. Falta validar la variante de cabina y la pintura contra fotografías de un ejemplar concreto.

## Cielo y nubes bajas

El [cielo compartido](../shaders/cielo_austral.gdshaderinc) usa la misma pintura en el fondo, la cúpula y los reflejos del agua. La parte alta se proyecta sobre los ejes horizontales del mundo para que las nubes crucen el cenit sin converger en un punto. Detrás del avión se usa la zona gris de la pintura para conservar un solo sol.

Los [bancos bajos](gdd.html#nubes) se pueden atravesar. En Trueno partís a 3.000 m. Después de soltar la manguera, mantené W hasta el aviso de nivelación para [bajar entre las nubes](estudio/trueno-rev.mp4#t=58). En el polígono partís a 1.000 m. La [capa](../src/world/cloud_layer.gd) abarca de 385 a 845 m sobre el nivel medio del mar. Con el chubasco a pleno se espesa y baja al intervalo de 95 a 555 m. Los bordes se disipan antes de esos límites y la altura visible varía dentro de cada banco. Son cotas de diseño inspiradas en [partes de Malvinas](estudio/procedencia.md#nubes-bajas). El efecto sólo modifica la presentación.

El [generador](../tools/nubes.py) guarda la densidad, la luz del cielo, la transmisión solar y una segunda versión suavizada de la densidad en los cuatro canales de una textura de 192 × 192 × 24. Al regenerarla, conservá [la importación 3D](../assets/textures/estratos.png.import) de ocho columnas por tres filas. El volumen se repite cada 6.144 m y sigue el reloj del agua. El shader del mar consulta la luz en el corte inferior del volumen para proyectar las sombras con el mismo viento.

El [shader de nubes](../shaders/estratos.gdshader) recorre sólo el tramo del rayo dentro de la capa, hasta 4.800 m. Usa como máximo 28 muestras de densidad y termina antes en los bancos opacos. Dibuja en un único plano a un tercio de cada dimensión de la ventana, con tope de 512 × 288. La [bruma](../shaders/bruma.gdshader) combina cuatro lecturas vecinas y compara la distancia media de la nube con la profundidad de la escena. Esto aproxima la visibilidad de objetos dentro de un banco. Los reflejos de la cúpula y del mar conservan el cielo lejano.

Cerca del horizonte, las muestras mantienen distancias fijas a la cámara para que un cambio pequeño de altura no haga vibrar el borde del banco. Al mirar hacia arriba o hacia abajo se concentran gradualmente dentro de la capa. Una misma lectura devuelve las dos densidades. El shader las mezcla según la longitud de cada intervalo antes de calcular la opacidad. Así los detalles finos se funden de a poco al acercarse a los bordes.

Para comprobar la estabilidad con un dispositivo gráfico, ejecutá `godot --path . --resolution 960x540 res://tests/CloudMotion.tscn`. [CloudMotion](../tests/campaign/cloud_motion.gd) recorre cinco trayectorias de 100 cuadros a 180 m/s. Cuenta qué porcentaje de las muestras de opacidad sube y baja, o baja y sube, en tres cuadros consecutivos con saltos mayores a dos unidades sobre 255. La prueba también mide los bordes por separado, donde la opacidad está entre el 5 % y el 95 %. Una capa inmóvil o sin bordes también falla. Esta prueba necesita renderizar el volumen y se corre por separado de las pruebas sin pantalla.

## Oleaje y pasada rasante

Para [ver el efecto en movimiento](estudio/impacto-godot.mp4) elegí **Polígono de vuelo → Pasada rasante · 5 m**. También se puede ejecutar [Rasante.tscn](../scenes/Rasante.tscn) con F6. La [comparación con el plano original](gdd.html#oleaje) usa la misma trayectoria, luz y cámara lateral.

[OceanSurface](../src/world/ocean_surface.gd) prepara tres mallas indexadas al cargar la escena y dibuja una por cuadro. La cuadrícula se desplaza con el avión. El [shader del Atlántico](../shaders/atlantico.gdshader) evalúa nueve trenes de olas en coordenadas de mundo. Calcula la pendiente de cada ola para reflejar el mismo cielo que ve el piloto. A baja altura las filas centrales están separadas por 62 cm. El paso se ensancha hacia el horizonte. Las olas cortas desaparecen antes de quedar mal representadas y las filas intermedias se pliegan sobre las pares antes de cambiar de malla.

| Altitud de referencia | Cuadrícula en uso | Triángulos del agua |
|---|---:|---:|
| 5 m · Pasada libre | 208 × 208 | 86.528 |
| 300 m · En descenso | 104 × 104 | 21.632 |
| 1.000 m · Inicio del polígono | 52 × 52 | 5.408 |
| 3.000 m · Inicio de Trueno | 52 × 52 | 5.408 |

La CPU evalúa el mismo perfil de ola en unos pocos puntos. El mercante sigue las ondas largas y cada abanico de [spray](../src/world/sea_spray.gd) nace a la altura local del agua. A velocidad de crucero el [sonido](../src/world/flight_audio.gd) se mezcla por debajo de 52 m de separación y los penachos aparecen progresivamente en los últimos 26 m. Las muestras se emiten cada 1,4 m de recorrido. Un solo `MultiMesh` recicla hasta 384 instancias. El [shader de la estela](../shaders/estela.gdshader) desplaza la nube y las gotas en el mundo. En cabina quedan unas [gotas periféricas](../shaders/parabrisas.gdshader) que se van al trepar. «Reducir movimiento» desactiva ambos efectos y el ajuste del encuadre en rasante.

El altímetro y la guía de misión siguen referidos al nivel medio del mar. Las amplitudes de los cuatro trenes más largos aumentaron alrededor de un 50 % y las olas cortas entre un 26 % y un 42 %. La [bruma](../shaders/bruma.gdshader) usa la profundidad del cuadro para acumular humedad hasta la primera superficie visible. El chubasco sube la altura y la densidad de la bruma y aumenta la amplitud de las olas, sobre todo las cortas.

### Impacto en el agua

En Trueno, el polígono y la pasada libre, [Aircraft](../src/player/aircraft.gd) comprueba diez [puntos del A-4B](../src/world/jet_exterior.gd) a partir de los 14 m de altura. Cada tick compara sus posiciones en el mundo con la onda local. Si hay contacto, conserva la actitud y la velocidad del avión, ignora los mandos y emite una sola baja. Esta aproximación permite rozar con el ala en un viraje y sobrevolar el seno de la ola. Cualquier contacto termina el intento, incluso con poca velocidad. El laboratorio Main conserva el umbral de su perfil.

[WaterImpact](../src/world/water_impact.gd) toma el lugar del avión durante 2,8 s. Desprende las alas, los estabilizadores y la deriva, hunde el fuselaje y proyecta fragmentos. El [spray del impacto](../shaders/impacto.gdshader) usa una sola tanda de partículas y el propio mar dibuja la espuma. Una entrada rasante reparte más agua hacia delante. La picada aumenta la altura de la columna y la distancia de cámara. Tanto la breve ralentización como el movimiento de cámara se aplican sólo a esta toma. «Reducir movimiento» mantiene una vista fija.

Con los controles predeterminados, mantené **W** desde la pasada a cinco metros para probarlo. Enter o Start salta la toma. En campaña, el reloj y la reserva del parte se cierran al tocar el agua. En entrenamiento, el rearme espera al final de la toma y se recuperan la vista y el estado del tablero.

[SeaSmoke](../tests/campaign/sea_smoke.gd) comprueba los tres presupuestos de triángulos, la fase de las olas, la importación del volumen, el límite de resolución, el viento y su sombra, la base durante el chubasco, la pausa, el cambio de cámara, el sonido, el contacto de la punta de ala, la cámara de impacto y los reinicios. La prueba gráfica se hizo en Godot 4.6.3 con Forward+ y Vulkan por software. Queda medir el tiempo por cuadro en el hardware objetivo.

## Cómo verificar

1. Corré `bash tools/check.sh`. [FormosaSmoke](../tests/campaign/formosa_smoke.gd) comprueba que un tiro errado permita seguir, un impacto invalide el informe y una ráfaga pueda hundir el buque. También verifica el reintento. [CampaignSmoke](../tests/campaign/campaign_smoke.gd) inyecta acciones de piloto y botones, navega entre escenas, pausa y reinicia diez veces. Prueba dos informes válidos, silencio, salida del corredor y accidente. [WingmanSmoke](../tests/campaign/wingman_smoke.gd) comprueba la respuesta al tonel, rulo, picada y riesgo de cruce, la continuidad de la posición, la pausa y los materiales importados.
2. [TruenoSmoke](../tests/campaign/trueno_smoke.gd) vuela la salida completa con los mandos del juego. Repite el tramo final sin disparar, salta las secuencias y comprueba las reservas y los partes. Para grabar una sola salida usá `godot --path . --write-movie /tmp/trueno.avi --fixed-fps 30 res://tests/TruenoSmoke.tscn -- --muestra`. Agregá `--corto` al final para mostrar la formación y abreviar el recorrido hasta el contacto.
3. En el tutorial, [FilmSmoke](../tests/campaign/film_smoke.gd) comprueba el canal, las 24 tomas, la pausa, las poses y el paso del plan a los mandos. Para ver la trayectoria numérica usá `godot --headless --path . --fixed-fps 30 res://tests/CampaignSmoke.tscn -- --trace` después de importar. Comunicar la duda tomó 284,0 s con 47,3 % de reserva. Completar las tres prácticas y reconocer el mercante tomó 296,1 s con 43,2 %. La pasada manual identificó el buque en un vuelo de 304,1 s con 41,1 %. La misión aplica un factor de consumo de 0,44 a una copia del perfil para cubrir el recorrido ampliado. Los tiempos incluyen la carga y excluyen las secuencias. Son recorridos automatizados. [Parte al reconocer el mercante](estudio/trueno-parte.jpg).
4. Para revisar composición del tutorial, creá una carpeta y ejecutá `godot --path . --resolution 1280x720 --fixed-fps 60 res://tests/CampaignScreens.tscn -- /ruta/a/capturas` con dispositivo gráfico. Agregá `--airframe` después de la carpeta para revisar las alas, el vidrio y la tobera al 0, 50 y 100 %. Las [capturas](gdd.html#godot) salen de Godot con estados preparados para comparar encuadres.
5. Antes de distribuir, probá sesiones con teclado y mando físico en la máquina objetivo. Medí tiempo por cuadro, tirones al comenzar cada tramo y mezcla por auriculares. Quedan pendientes la exportación de distribución, el presupuesto de producción del resto de la campaña y la revisión del material temporal.

## Rendimiento

El juego apunta a 60 FPS estables. [Resumen de mejoras y cómo se aplicaron](rendimiento.md). [PerfProbe](../tests/PerfProbe.tscn) mide las escenas reales y separa tick, `_process`, dibujo 2D, envío y GPU. Necesita ventana. Las opciones están al comienzo de [perf_probe.gd](../tests/perf/perf_probe.gd).

```bash
ALTITUD_DEFAULT_CONTROLS=1 godot --path . --resolution 1920x1080 --fullscreen res://tests/PerfProbe.tscn -- --scene=res://tests/Radar.tscn --fps=60 --hitches
```

Mediciones iniciales a 1080p en una notebook con RTX 4060, con tope de 60 FPS. El medidor de esa pasada omitía una fracción de cada segundo. Ver la [revisión del medidor y de la previa](rendimiento.md#3-revisión-de-la-previa-y-la-radio).

| Caso | Antes | Ahora |
|---|---|---|
| Sheffield, dibujo 2D por cuadro | 7,8 ms | 0,17 ms |
| Trueno, dibujo 2D por cuadro | 2,1 ms | 0,3 ms |
| Primera bomba, cuadro más largo | 141 ms | menos de 21 ms |
| Primera ráfaga, cuadro más largo | 163 ms | menos de 21 ms |
| Caída al mar, cuadro más largo | 207 ms | menos de 21 ms |
| Llegada del cisterna, cuadro más largo | 54 ms | 26 ms |

[DrawLayer](../src/ui/draw_layer.gd) conserva el dibujo de cada parte del tablero mientras no cambien sus datos. [EffectWarmup](../src/world/effect_warmup.gd) prepara los efectos al comenzar la salida.
