# Mejoras de rendimiento

31 de diciembre de 2026 · Godot 4.8, Forward+ · [Guía de campaña](campana.md#rendimiento)

El objetivo era sostener 60 FPS sin tirones y sin cambios visibles en la imagen. Había dos causas dentro del juego: los paneles se redibujaban enteros en cada cuadro y los efectos compilaban su sombreador al aparecer por primera vez. Las dos están corregidas. Una tercera causa es de la notebook de desarrollo y [sigue pendiente](#alimentación-de-la-notebook).

## Resultados de la primera pasada

Mediciones a 1920×1080 con tope de 60 FPS, en una notebook con i7-13620H y RTX 4060. La versión inicial de PerfProbe omitía los primeros 80 ms de cada segundo. Los máximos y el conteo de tirones corresponden a los cuadros registrados y pueden subestimar los picos. Con el medidor corregido se repitieron los casos de la columna «Ahora»: bombas y ráfaga 21,1 ms, caída al mar 21,4 ms, cisterna 22,9 ms, Sheffield 20,8 ms. El polígono, que no usa `EffectWarmup`, llegó a 21,0 ms con Exocet, bomba y cañón. Los valores de «Antes» no se repitieron.

| Caso | Antes | Ahora |
|---|---|---|
| Sheffield, dibujo 2D por cuadro (media) | 7,8 ms | 0,17 ms |
| Trueno, dibujo 2D por cuadro (media) | 2,1 ms | 0,3 ms |
| Sheffield, cuadros de más de 27 ms en 8-9 s | 7 | 0 |
| Primera bomba, cuadro más largo | 141 ms | menos de 21 ms |
| Primera ráfaga, cuadro más largo | 163 ms | menos de 21 ms |
| Caída al mar, cuadro más largo | 207 ms | menos de 21 ms |
| Llegada del cisterna, cuadro más largo | 54 ms | 26 ms |
| CPU del proceso en Sheffield | referencia | −42 % |
| CPU del proceso en Trueno | referencia | −16 % |
| Potencia de GPU, Sheffield / Trueno | 22 W / 15 W | sin cambio |

## 1. Paneles que se redibujan sólo si cambian

**Problema.** `NavalPanel`, `FlightPanel` y `CockpitFrame` llamaban a `queue_redraw()` en cada `_process`. Godot conserva las primitivas de un `CanvasItem`, pero cada redibujo vuelve a triangular círculos y arcos y a componer los textos. El panel del Agave costaba unos 6,3 ms por cuadro y el de vuelo 1,7 ms.

**Solución.** [DrawLayer](../src/ui/draw_layer.gd) representa una parte del instrumento. Recibe sus datos con `present([...])`, los compara con los anteriores y redibuja sólo si son distintos.

```gdscript
_range = DrawLayer.on(self, _paint_range)          # una vez, al crear el panel
_range.present([left, "%.1f KM" % distance_km])    # en cada _process

func _paint_range(c: DrawLayer, left: float, text: String) -> void:
	c.draw_string(NUM, Vector2(left + 244, 84), text, HORIZONTAL_ALIGNMENT_RIGHT, 220, 23, WHITE)
```

La función de dibujo usa sólo los datos que recibe. Si leyera el estado por su cuenta, un cambio podría no verse en pantalla.

| Archivo | Cómo se aplicó |
|---|---|
| [naval_panel.gd](../src/campaign/naval_panel.gd) | El tubo, el barrido, los ecos, el cursor, las perillas y los textos son capas separadas. Durante un barrido sólo se redibujan el haz y su barra. |
| [agave_plot.gd](../src/campaign/agave_plot.gd) | `tube` se dividió en `field`, la parte quieta, y `beam`, el haz. `tube` sigue disponible para las láminas. |
| [flight_panel.gd](../src/ui/flight_panel.gd) | Las agujas, la rosa de rumbos y la escala de alabeo giran su capa, sin redibujo. La esfera se redibuja al cambiar el cabeceo. Cada bloque de texto tiene su capa. |
| [cockpit_frame.gd](../src/ui/cockpit_frame.gd) | El marco se redibuja al cambiar de vista, de avión o de tamaño. |

Dos detalles de la implementación:

- **Las capas son `Node2D`.** Godot redondea la posición de los `Control` a píxeles enteros, y eso corría el tablero menos de un píxel.
- **Algunos valores continuos se redondean.** El cabeceo usa pasos de 1/32 de píxel y la intensidad de los ecos, de 1/512. No se distingue y evita redibujos en vuelo recto.

## 2. Efectos preparados al comenzar la salida

**Problema.** Godot compila un sombreador cuando una malla lo usa por primera vez. La primera bomba, la primera ráfaga, el impacto en el agua y el Hércules detenían la imagen en pleno vuelo.

**Solución.** [EffectWarmup](../src/world/effect_warmup.gd) crea esas piezas ocultas al armar la misión y las conserva durante la salida. Si se liberaran, se podría perder la compilación de los materiales estándar. [CampaignRun](../src/campaign/campaign_run.gd) lo agrega en `_ready`. El arranque de la misión no se alargó en la medición: 88 ms contra 95 ms.

Para preparar exactamente lo mismo que se ve en vuelo, los constructores se separaron del código que lanza cada efecto:

| Archivo | Constructor reutilizado |
|---|---|
| [weapon_impact.gd](../src/world/weapon_impact.gd) | `make` |
| [water_impact.gd](../src/world/water_impact.gd) | `rehearse` |
| [projectile.gd](../src/combat/projectile.gd) | `tracer` |
| [ship.gd](../src/ships/ship.gd) | `smoke` |
| [refuel_stage.gd](../src/world/refuel_stage.gd) | `rehearse` |

Un efecto nuevo que aparezca en pleno vuelo también debe agregarse a `EffectWarmup`.

## 3. Revisión de la previa y la radio

En Trueno, si elegís **Ver el plan y volar** mientras se leen los personajes, la ficha sigue visible y responde a los controles. La primera pulsación alcanza. Podés volver o elegir vuelo directo para cancelar la espera. La pausa al abrir la escena 3D se trata en la [sección 5](#5-pausa-al-abrir-el-hangar).

[FlightRadio](../src/campaign/radio.gd) conserva el texto hasta que cambia la intervención, el tramo del subtítulo o la presentación. Las barras de nivel se dibujan en una capa aparte. [MissionFilm](../src/campaign/mission_film.gd) separa el indicador de progreso y el fundido de los títulos y las instrucciones. Se conserva la animación de entrada de la cartela.

| Conteo de redibujos en Trueno | Antes de separar las capas | Después |
|---|---:|---:|
| Radio en el hangar, 265 cuadros | 233 | 7 |
| Cartela principal, mismos cuadros | 254 | 18 |
| Radio en vuelo, 180 cuadros | 145 | 4 |

La comparación aisló la interfaz a 1920×1080 con paso fijo de 30 FPS y voz sincronizada al reloj de la prueba. Las doce capturas de la interfaz coincidieron píxel por píxel, incluidas vistas con retratos y pausa. La tabla cuenta las llamadas de dibujo del elemento principal. Las barras y el progreso mantienen sus propias actualizaciones. Los conteos no equivalen a una ganancia de FPS.

**Preparación del cisterna.** Al extraer la malla del KC-130 se creaban dos reproductores que nunca entraban al árbol. [RefuelStage](../src/world/refuel_stage.gd) ahora los crea al entrar en escena. Tras cinco ciclos de preparación y liberación, el incremento pasó de diez nodos huérfanos a cero. [RefuelSmoke](../tests/campaign/refuel_smoke.gd) comprueba que el conteo se mantiene tras tres ciclos.

## 4. Medidor de rendimiento

[PerfProbe](../tests/PerfProbe.tscn) mide las escenas reales y separa tick, `_process`, dibujo 2D, envío y GPU.

```bash
ALTITUD_DEFAULT_CONTROLS=1 godot --path . --resolution 1920x1080 --fullscreen \
  res://tests/PerfProbe.tscn -- --scene=res://tests/Radar.tscn --fps=60 --hitches
```

Por defecto el medidor usa 60 FPS. La muestra normal incluye todos los cuadros después del calentamiento. Sólo la comparación con `--off` excluye las transiciones entre bloques. Al reactivar cada nodo se recuperan su visibilidad y su modo de procesamiento o actualización. El medidor registra las vistas al entrar o salir del árbol, sin recorrer la escena completa en cada cuadro.

Para probar una entrada temprana al hangar, usá `--scene=res://scenes/Campaign.tscn --call=choose:brief@0.5 --call=choose:plan@0.7 --hitches`. Repetí con la caché caliente y anotá el tiempo hasta ver el primer plano, además del cuadro más largo.

| Opción | Uso |
|---|---|
| `--fps=60` | Mide con el tope del juego. |
| `--hitches` | Anota cada cuadro largo y qué parte lo demoró. |
| `--off=NavalPanel` | Alterna bloques con ese nodo encendido y apagado en la misma corrida. |
| `--press=campaign_bomb@2` | Pulsa un control en el segundo 2. |
| `--view=1` | Elige la cámara. 1 es la cabina. |
| `--shot=/ruta/x.png` | Guarda una captura al terminar. |

### Mediciones con el medidor revisado

Godot 4.8, RTX 4060 Laptop, ventana de 1920×1080, audio Dummy, 60 FPS, 3 s de calentamiento y 8 s de muestra. Cada escena registró 481 cuadros. Ninguno superó 27 ms en estas dos muestras breves.

| Escena | Dibujo 2D medio | Cuadro medio | Percentil 99 | Máximo |
|---|---:|---:|---:|---:|
| Sheffield · `tests/Radar.tscn` | 0,18 ms | 16,66 ms | 19,88 ms | 20,95 ms |
| Trueno · `tests/Trueno.tscn` | 0,24 ms | 16,66 ms | 20,10 ms | 22,70 ms |

En la prueba de entrada temprana al **hangar** (7 s), el dibujo 2D mediano pasó de 1,60 a 1,10 ms. El cuadro más largo pasó de 1310 a 1106 ms. De esos 1106 ms, 928 ms transcurrieron entre el inicio y el fin del envío de dibujo. Otra corrida revisada registró 1040 ms. La ficha siguió activa durante la lectura de los modelos, pero el tiempo total hasta ver el hangar no mejoró de forma concluyente. La primera presentación 3D se resolvió después, en la sección 5.

## 5. Pausa al abrir el hangar

Al abrir el hangar, Godot compilaba en un solo cuadro unas 120 combinaciones de material y malla. La piel de los personajes, además, activa otro modo de dibujo y obliga a recompilar lo ya cargado.

[StageWarmup](../src/campaign/stage_warmup.gd) hace ese trabajo antes:

1. **En el arranque** dibuja una muestra oculta de piel. Son unos 300 ms que no se pueden repartir y quedan dentro de la carga inicial.
2. **Mientras se lee la ficha** arma una copia del hangar en una vista de 64 × 64 que no se muestra. Traduce los sombreadores de a uno, arma el decorado por pasos y devuelve una malla por cuadro.
3. **Al entrar**, la escena real encuentra todo compilado. La copia se descarta al empezar la película, al volver o al ir directo al vuelo. En la misma sesión no se repite.

| Trueno, 1080p a 60 FPS, caché caliente | Antes | Después |
|---|---:|---:|
| Cuadro más largo al entrar, tras 4 s en la ficha | 876 y 571 ms | 65 y 57 ms |
| Cuadro más largo al entrar, con el plan pedido a los 0,2 s | 1149 ms | 94 y 63 ms |
| Del pedido al primer cuadro, con el plan pedido a los 0,2 s | 1,5 s | 2,1 y 1,7 s |

Si se pide el plan enseguida, la espera total es algo mayor, pero la ficha sigue activa en lugar de congelarse. El ensayo lleva unos 2,5 s y durante ese tiempo la ficha tiene cuadros de hasta unos 60-90 ms. En una corrida hubo uno de 240 ms. Falta medir con la caché de sombreadores vacía, como en la primera ejecución tras instalar.

La portada, tres momentos del hangar y el despegue coincidieron píxel por píxel con la versión anterior. Pasaron las 18 pruebas. [CampaignSmoke](../tests/campaign/campaign_smoke.gd) comprueba que el ensayo no se vea, que no cambie la pasada de profundidad y que se descarte al volver.

**Al agregar un sombreador al hangar**, sumalo a `LOOKS` en [hangar.gd](../src/world/hangar.gd). Otro decorado puede usar el mismo ensayo si define `looks()` y `steps()`, declarados en [FilmStage](../src/campaign/film_stage.gd).

## Cómo se verificó la primera pasada

- **Imagen.** Se compararon los paneles anteriores y los nuevos en 42 estados. En los 17 del panel naval, la mayor diferencia fue de 2 niveles sobre 255. En los 25 del panel de vuelo, a lo sumo 41 píxeles de una captura superaron los 24 niveles. La herramienta de comparación era temporal y no quedó en el proyecto.
- **Pruebas.** Pasaron las 18 pruebas de `tools/check.sh`, incluidas las trazas doradas, y las reglas de capas. Se corrieron en paralelo, fuera del script.
- **Sin tocar.** No cambiaron los sombreadores, la física ni los valores de vuelo.

Falta la validación en vuelo por una persona, sobre todo en Sheffield.

## Pendientes

### Alimentación de la notebook

Sin tope de FPS, la batería alternaba entre carga y descarga con el cargador enchufado. La CPU caía a 400 MHz y la GPU a 52-210 MHz, con unos 60 °C. La causa probable es que el cargador no entrega suficiente potencia, aunque no se comprobó con otro. Con el tope de 60 FPS el corte no apareció. Conviene mantener el tope y revisar el cargador, el conector y la batería.

### En el juego

- **Previa de Sheffield.** Su escena no usa el ensayo y detiene la imagen unos 210 ms al abrirse, igual que antes.
- **Potencia de GPU.** No bajó. El menor consumo de CPU es la única mejora térmica.
- **60 FPS en 165 Hz.** No son múltiplos y el movimiento puede verse algo desparejo. Una prueba simple es poner la pantalla a 60 Hz.
