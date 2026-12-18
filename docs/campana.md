# Trueno en Godot

**Entrada** · [Campaign.tscn](../scenes/Campaign.tscn) · [Controles](../README.md) · [GDD](gdd.html#m1)

En la primera salida el jugador decide qué puede afirmar sobre un buque antes de que se pierda la oportunidad de observarlo. La concentración del piloto, el compañero a la vista y la responsabilidad de volver con él sostienen la tensión. El parte evita puntuar personas o bajas. El archivo distingue lo que ocurrió el 1 de mayo de lo que acaba de hacer el jugador.

## Qué corre en cada escena

| Escena | Para qué sirve |
|---|---|
| [Campaign](../scenes/Campaign.tscn) | Portada, parte, vuelo, pausa, reintento, cierre y testimonios. El modelo de portada y el del vuelo se instancian del mismo recurso. |
| [Training](../scenes/Training.tscn) | Tres actos del polígono con combate ficticio. Usa el mismo avión, modelo de vuelo y preferencias de pilotaje que Trueno. |
| [Rasante](../scenes/Rasante.tscn) | Vuelo libre a partir de 5 m sobre el nivel medio del mar. La cabina, el tablero y los mandos son los de la campaña. H permite ocultar el tablero. |
| [Main](../scenes/Main.tscn) | Laboratorio con geometría simple y referencias de regresión. |

[Campaign](../src/campaign/campaign.gd) mantiene el entorno, los menús y la música. Cada [CampaignRun](../src/campaign/campaign_run.gd) crea el avión, la cámara, el compañero, el buque, el director de misión, la radio y el HUD. Pausar desactiva el intento y congela las voces. Al terminar se libera el grupo completo y la pantalla de resultado lee los datos de ese vuelo. Se conservan las preferencias en `user://preferencias.cfg`. El progreso entre misiones queda para cuando haya una segunda salida.

[Sortie](../src/mission/sortie.gd) evalúa los tramos a 120 Hz. Las distancias de [Trueno](../data/campaign/trueno.tres) están en metros. Se convierten con `FlightTuning.meters_per_unit`. La guía y el altímetro usan pies, el velocímetro usa nudos. Los pedidos de radio nacen del recorrido. La duración de las voces y los cuadros del monitor no modifican la física.

El retorno se resuelve con un punto de reunión desplazado desde la posición del informe, con ascenso y viraje. Se omite el resto del trayecto a la base. La costa es escenografía. El resultado depende del vuelo del jugador y del informe. En esta salida no se simulan el aterrizaje ni las colisiones con el terreno o entre aviones.

## El escolta de Trueno

[Wingman](../src/sim/control/wingman.gd) lee la posición, la velocidad, la actitud y la carga del líder y el tramo de la misión. A 120 Hz decide un rumbo, una altura y una velocidad. Integra su propia trayectoria con límites de aceleración, viraje y trepada. El alabeo sale del viraje y el cabeceo de la velocidad vertical. Es un modelo cinemático para acompañar una misión de observación. El escolta no usa el mando del jugador ni participa del combate del polígono.

| Estado | Decisión del numeral |
|---|---|
| Formación | Busca un puesto 47 m por delante y 20 m a la izquierda del rumbo del líder, a la vista desde la cámara de seguimiento. |
| Ruptura | Se abre ante una inversión, una maniobra brusca o una pérdida. Si el líder se aleja en la vertical, espera en viraje. |
| Cobertura | Se adelanta, se abre y gana altura durante el reconocimiento o por debajo de 65 m. Para dejar la cobertura por altura, el líder debe superar los 85 m. |
| Reunión | Tras una ruptura espera 0,85 s de vuelo estable. Regula la velocidad de cierre hasta acercarse a 16 m del puesto que le corresponde. |
| Evasión | Tiene prioridad si proyecta una separación menor a 19 m durante el próximo segundo. Vira hacia afuera y asciende. |

La altura mínima de referencia del numeral es de 32 m sobre el mar. Las distancias, los umbrales y los tiempos se eligieron para el juego. Para ver las transiciones en Godot ejecutá `godot --headless --path . --fixed-fps 60 res://tests/WingmanSmoke.tscn -- --trace` después de importar.

## Modelo de vuelo

El [perfil del A-4B](../data/campaign/a4b_flight.tres) define una escala de 4 m por unidad y una gravedad de 9,80665 m/s². [JetDynamics](../src/sim/flight/jet_dynamics.gd) integra empuje, sustentación, resistencia y peso a 120 Hz. La trayectoria sigue la velocidad. El morro puede quedar por encima o por debajo de ella. Al inclinar las alas, [parte de la sustentación actúa hacia el interior del viraje](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/aircraft-motion-turns/). Sostener altura exige más carga y cuesta velocidad.

El modelo supone vuelo coordinado sin resbalamiento lateral. El perfil prioriza la acción. Se ampliaron la autoridad de los mandos, la carga admisible y la tolerancia del piloto a las aceleraciones para permitir acrobacias. Son parámetros de juego. El laboratorio conserva [el perfil del POC](../data/flight_tuning.tres) y sus trazas.

- **En ambos modos**, mantener la palanca de lado pide alabeo continuo. Tirar o empujar pide carga en el eje local del avión, incluso al pasar por la vertical o quedar invertido. A 350 nudos, con medio gas, la prueba completó el tonel en unos 2,1 s y el rulo en 9,1 s. El rulo exterior necesitó casi 900 m por debajo del avión.
- **Con asistencia**, tenés un margen breve para pasar de inclinar a tirar sin que se enderecen las alas. Al soltar ambos mandos, el avión intenta recuperar el vuelo nivelado. La guía de picada estima la altura necesaria para salir del descenso según la pendiente y la velocidad. Si soltás tarde todavía podés tocar el agua.
- **En manual**, la palanca controla la velocidad de alabeo y la carga. Al soltar, el alabeo se frena y el avión conserva la inclinación. Para salir del viraje hacé una corrección opuesta. Si la velocidad vertical es negativa seguís perdiendo altura.
- **Velocidad en pantalla y sonido**. La cámara exterior acompaña el rulo sin invertir el encuadre en la cima. El campo visual se abre al acelerar y al acercarse al agua. Reducir movimiento desactiva esta variación, el rocío y el seguimiento parcial del alabeo. El sonido del viento responde a la velocidad, la altura y la carga. La turbina responde al gas.

Para ajustar la respuesta usá los parámetros de [JetTuning](../src/sim/flight/jet_tuning.gd). [FlightHandling](../tests/flight/handling_probe.gd) registra las maniobras en CSV si se le pasa una ruta al final.

```sh
godot --headless --path . --fixed-fps 120 res://tests/FlightHandling.tscn -- /tmp/vuelo.csv
```

En viraje nivelado a 407 nudos y 28,2° de inclinación medimos 1,44°/s. La prueba compara el giro estabilizado con la [relación de velocidad e inclinación de la FAA, capítulo 5](https://www.faa.gov/regulationspolicies/handbooksmanuals/aviation/phak/chapter-5-aerodynamics-flight). Se igualan la velocidad y el ángulo de alabeo, porque la amplitud de mando cambió respecto del POC. La prueba también cubre toques cortos, inversión de mando, recuperación de pérdida y vueltas completas con seguimiento de cámara.

## Incorporar contenido

- **Avión.** Duplicá [a4b.tres](../data/campaign/a4b.tres). Asigná otro identificador, nombre, escena exterior, perfil físico y configuraciones admitidas. Para ajustar otro perfil, duplicá también el recurso de vuelo que comparten Trueno y el polígono.
- **Salida.** Duplicá [trueno.tres](../data/campaign/trueno.tres) y completá [MissionDef](../src/mission/mission_def.gd). Para el recorrido actual, mantené el descenso antes del pedido de informe y dejá margen hasta el buque para escuchar, esperar y responder. Agregá el recurso a `missions` en Campaign. La entrada elige el índice 0. Un futuro selector puede llamar a `select_mission(index)` antes de abrir el parte. Otro tipo de misión necesitará su propia lógica de objetivos.
- **Carga.** La campaña valida que `loadout` esté entre las configuraciones de la aeronave. Sólo se implementó observación. Para habilitar combate histórico hacen falta un montaje compatible y una revisión por avión y fecha. El polígono conserva la combinación arcade del POC.
- **Radio.** Las ocho entradas de [trueno_radio.gd](../data/campaign/trueno_radio.gd) reúnen texto, interlocutor, Ogg y envolvente. Al sustituir una voz, regenerá también las amplitudes con la toma limpia. [FlightRadio](../src/campaign/radio.gd) consulta la posición del audio para animar los retratos de cuatro poses. El piloto mantiene la máscara puesta. La torre abre la boca en función de la amplitud. Las opciones permiten mantener el subtítulo sin sonido y desactivar movimiento o retratos.
- **Historia.** Cada salida incluye fecha, testimonio y fuente. El campo `memories` admite una lista de [testimonios](../src/mission/aircrew_memory.gd) que se leen desde «Voces de la Fuerza Aérea». La primera ficha recoge el aliento de pilotos de A-4 a la tripulación de Parca en [Alfredo Cano, Recuerdos transporteros, p. 136](https://www.asociacionatta.com.ar/Libros/Malvinas-1982-Cano.pdf#page=136). El [testimonio de Juan Cristóbal Gregorio](https://fundacionmalvinas.org/1-de-mayo/) corresponde al Formosa. El relevo de Cachón es un episodio distinto, del 8 de junio. La frase atribuida a Carballo proviene de un relato posterior recogido por [Rosana Guber, Tabula Rasa n.º 6, p. 241](https://www.argentina.gob.ar/sites/default/files/ar_faa_mlv_c79_020.pdf#page=45). Las voces del juego son ficticias. Ver [procedencia de imágenes y sonido](estudio/procedencia.md).

## Mallas y dibujos persistentes

Las mallas glTF 2.0 se pueden importar en Blender. El generador trabaja en metros, con el morro en +X y arriba en +Y. Convertí los ejes al importar o exportar entre programas. La escala de juego se aplica al instanciar el modelo.

| Archivo | Piezas | Triángulos |
|---|---:|---:|
| [A-4B](../assets/models/a4b.glb) | 16 | 16.554 |
| [Mercante](../assets/models/mercante.glb) | 3 | 796 |
| [Costa](../assets/models/costa.glb) | 1 | 840 |
| [Carga de práctica](../assets/models/practica.glb) | 1 | 152 |

En el [A-4B](estudio/a4b.jpg) cada superficie curva tiene su propio grupo de suavizado. El generador promedia las normales según el ángulo de cada esquina y mantiene la continuidad incluso en las costuras UV. Las tapas, las bisagras y los bordes de las superficies de mando conservan sus aristas. Para inspeccionar el resultado, abrí la [comparación de acabados](gdd.html#acabados). La toma con luz rasante se genera como `toma.png` al pasar `--airframe` a [CampaignScreens](../tests/campaign/screens.gd).

El GLB contiene 15 materiales PBR. El camuflaje cubre también el carenado dorsal, la base de la sonda y la cubierta detrás del piloto. Los herrajes, la manguera de oxígeno, el arnés, el casco, el visor y las luces usan color de vértice con un acabado específico para cada material. Mantené junto al GLB los cuatro PNG externos que referencia.

- [Pintura](../assets/models/a4b_pintura.png) de 2048 × 2048 con la costura principal bajo el fuselaje, paneles, remaches, escarapelas, aceite y hollín. El desgaste sigue el flujo hacia la [cola](estudio/a4b-cola.jpg).
- [Materiales](../assets/models/a4b_orm.png) de 2048 × 2048 con oclusión en rojo, rugosidad en verde y metal en azul. La pintura satinada refleja más luz que las franjas antideslizantes. El desgaste deja ver el aluminio en los bordes.
- [Normales](../assets/models/a4b_normal.png) de 2048 × 2048 con el relieve de las juntas, las tapas y los remaches. Las escarapelas y las demás marcas pintadas siguen la superficie del avión.
- [Matrículas](../assets/models/a4b_matriculas.png) con C-215 y C-212. El escolta cambia el desplazamiento UV de su propia calca. Los depósitos son visuales y dejan sitio a la carga ficticia en el polígono.

Las [escarapelas](estudio/a4b-planta.jpg) se centran a mitad de la cuerda a 2,78 m del eje. Tienen un diámetro de un metro en el modelo. El generador compensa la distinta relación de píxeles por metro de la cara superior y la inferior. En el atlas se ven elípticas.

La portada, Trueno y el polígono instancian [A4B.tscn](../scenes/A4B.tscn). Esta escena hereda el GLB y asigna los materiales de Godot. El [cristal](../shaders/cristal.gdshader) refleja el panorama del cielo según el ángulo de la cámara. Cada [tobera](../shaders/tobera.gdshader) usa su propio régimen. En el jugador proviene de la turbina de `JetDynamics` y en el numeral se estima por la demanda de aceleración y trepada. «Reducir movimiento» desactiva la [distorsión térmica](../shaders/aire_caliente.gdshader).

Para regenerar sólo el avión y sus mapas, corré `python3 tools/skyhawk.py`. La [geometría](../tools/skyhawk.py) y la [pintura](../tools/skyhawk_paint.py) comparten las funciones de proyección UV. Para regenerar los archivos de producción desde la raíz se necesitan NumPy, SciPy y Pillow. Estos comandos sobrescriben los destinos. Guardá las ediciones manuales en otro archivo o incorporalas en el generador.

```sh
python3 tools/modelos.py
python3 tools/instrumentos.py
python3 tools/oleaje.py
python3 tools/nubes.py
python3 tools/mar.py
```

El último comando requiere además FFmpeg. El tablero usa carátulas precalculadas. [FlightPanel](../src/ui/flight_panel.gd) dibuja las agujas, el horizonte, la rosa y la guía a partir de `HudState`. Los cinco instrumentos son una adaptación para leer en pantalla. Falta validar la variante de cabina y la pintura contra fotografías de un ejemplar concreto.

## Cielo y nubes bajas

El [cielo compartido](../shaders/cielo_austral.gdshaderinc) usa la misma pintura en el fondo, la cúpula y los reflejos del agua. La parte alta se proyecta sobre los ejes horizontales del mundo para que las nubes crucen el cenit sin converger en un punto. Detrás del avión se usa la zona gris de la pintura para conservar un solo sol.

Los [bancos bajos](gdd.html#nubes) se pueden atravesar. En Trueno partís a 300 m. Esperá cuatro segundos y mantené S para [pasar de abajo hacia arriba](estudio/vuelo-godot.mp4#t=4). En el polígono partís a 1.000 m. La [capa](../src/world/cloud_layer.gd) abarca de 385 a 845 m sobre el nivel medio del mar. Con el chubasco a pleno se espesa y baja al intervalo de 95 a 555 m. Los bordes se disipan antes de esos límites y la altura visible varía dentro de cada banco. Son cotas de diseño inspiradas en [partes de Malvinas](estudio/procedencia.md#nubes-bajas). El efecto sólo modifica la presentación.

El [generador](../tools/nubes.py) guarda la densidad, la luz del cielo, la transmisión solar y el detalle de borde en los cuatro canales de una textura de 192 × 192 × 24. Al regenerarla, conservá [la importación 3D](../assets/textures/estratos.png.import) de ocho columnas por tres filas. El volumen se repite cada 6.144 m y sigue el reloj del agua. El shader del mar consulta la luz en el corte inferior del volumen para proyectar las sombras con el mismo viento.

El [shader de nubes](../shaders/estratos.gdshader) recorre sólo el tramo del rayo dentro de la capa, hasta 4.800 m. Usa como máximo 28 muestras de densidad y termina antes en los bancos opacos. Dibuja en un único plano a un tercio de cada dimensión de la ventana, con tope de 512 × 288. La [bruma](../shaders/bruma.gdshader) combina cuatro lecturas vecinas y compara la distancia media de la nube con la profundidad de la escena. Esto aproxima la visibilidad de objetos dentro de un banco. Los reflejos de la cúpula y del mar conservan el cielo lejano.

Cerca del horizonte, las muestras mantienen distancias fijas a la cámara para que un cambio pequeño de altura no haga vibrar el borde del banco. Al mirar hacia arriba o hacia abajo se concentran gradualmente dentro de la capa. El detalle fino se atenúa al entrar en la nube y en las zonas donde las muestras quedan muy separadas.

Para comprobar la estabilidad con un dispositivo gráfico, ejecutá `godot --path . --resolution 960x540 res://tests/CloudMotion.tscn`. [CloudMotion](../tests/campaign/cloud_motion.gd) recorre cinco trayectorias de 100 cuadros a 180 m/s. Cuenta qué porcentaje de las muestras de opacidad sube y baja, o baja y sube, en tres cuadros consecutivos con saltos mayores a dos unidades sobre 255. Una capa inmóvil también falla. Esta prueba necesita renderizar el volumen y se corre por separado de las pruebas sin pantalla.

## Oleaje y pasada rasante

Para [ver el efecto en movimiento](estudio/rasante-godot.mp4) elegí **Polígono de vuelo → Pasada rasante · 5 m**. También se puede ejecutar [Rasante.tscn](../scenes/Rasante.tscn) con F6. La [comparación con el plano original](gdd.html#oleaje) usa la misma trayectoria, luz y cámara lateral.

[OceanSurface](../src/world/ocean_surface.gd) prepara tres mallas indexadas al cargar la escena y dibuja una por cuadro. La cuadrícula se desplaza con el avión. El [shader del Atlántico](../shaders/atlantico.gdshader) evalúa nueve trenes de olas en coordenadas de mundo. Calcula la pendiente de cada ola para reflejar el mismo cielo que ve el piloto. A baja altura las filas centrales están separadas por 62 cm. El paso se ensancha hacia el horizonte. Las olas cortas desaparecen antes de quedar mal representadas y las filas intermedias se pliegan sobre las pares antes de cambiar de malla.

| Altitud de referencia | Cuadrícula en uso | Triángulos del agua |
|---|---:|---:|
| 5 m · Pasada libre | 208 × 208 | 86.528 |
| 300 m · Inicio de Trueno | 104 × 104 | 21.632 |
| 1.000 m · Inicio del polígono | 52 × 52 | 5.408 |

La CPU evalúa el mismo perfil de ola en unos pocos puntos. El mercante sigue las ondas largas y cada abanico de [spray](../src/world/sea_spray.gd) nace a la altura local del agua. A velocidad de crucero el [sonido](../src/world/flight_audio.gd) se mezcla por debajo de 40 m de separación y los penachos aparecen progresivamente en los últimos 16 m. Las muestras se emiten cada 1,4 m de recorrido. Un solo `MultiMesh` recicla hasta 384 instancias. El [shader de la estela](../shaders/estela.gdshader) desplaza la nube y las gotas en el mundo. En cabina quedan unas [gotas periféricas](../shaders/parabrisas.gdshader) que se van al trepar. «Reducir movimiento» desactiva ambos efectos y el ajuste del encuadre en rasante.

El altímetro, el umbral de impacto y la guía de misión siguen referidos al nivel medio del mar. El oleaje interviene en la presentación y el sonido. Las crestas individuales carecen de colisión. La [bruma](../shaders/bruma.gdshader) usa la profundidad del cuadro para acumular humedad hasta la primera superficie visible. El chubasco sube la altura y la densidad de la bruma y aumenta la amplitud de las olas, sobre todo las cortas.

[SeaSmoke](../tests/campaign/sea_smoke.gd) comprueba los tres presupuestos de triángulos, la fase de las olas, la importación del volumen, el límite de resolución, el viento y su sombra, la base durante el chubasco, la pausa, el cambio de cámara, el sonido y los reinicios desde el menú. La prueba gráfica se hizo en Godot 4.6.3 con Forward+ y Vulkan por software. Queda medir el tiempo por cuadro en el hardware objetivo.

## Cómo verificar

1. Corré `bash tools/check.sh`. [CampaignSmoke](../tests/campaign/campaign_smoke.gd) inyecta acciones de piloto y botones, navega entre escenas, pausa y reinicia diez veces. Prueba dos informes válidos, silencio, salida del corredor y accidente. [WingmanSmoke](../tests/campaign/wingman_smoke.gd) comprueba la respuesta al tonel, rulo, picada y riesgo de cruce, la continuidad de la posición, la pausa y los materiales importados.
2. Para ver la trayectoria numérica usá `godot --headless --path . --fixed-fps 30 res://tests/CampaignSmoke.tscn -- --trace` después de importar. En la prueba asistida a medio gas, comunicar la duda tomó 73,6 s con 48,5 % de reserva. Esperar y reconocer el mercante tomó 78,7 s con 44,9 %. La pasada manual con el mismo informe tomó 79,6 s con 44,3 %. Son recorridos automatizados. La duración de cada partida depende de cómo volás.
3. Para revisar composición, creá una carpeta y ejecutá `godot --path . --resolution 1280x720 --fixed-fps 60 res://tests/CampaignScreens.tscn -- /ruta/a/capturas` con dispositivo gráfico. Agregá `--airframe` después de la carpeta para revisar las alas, el vidrio y la tobera al 0, 50 y 100 %. Las [capturas](gdd.html#godot) salen de Godot con estados preparados para comparar encuadres.
4. Antes de distribuir, probá sesiones con teclado y mando físico en la máquina objetivo. Medí tiempo por cuadro, tirones al comenzar cada tramo y mezcla por auriculares. Quedan pendientes la exportación de distribución, el presupuesto de producción del resto de la campaña y la revisión del material temporal.
