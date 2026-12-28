# Personajes reutilizables en Altitud Cero

[Revisar el hangar](figura-humana.html#hangar) · [Comparar el vestuario](figura-humana.html#calce) · [Ver los gestos en la mesa](figura-humana.html#en-movimiento) · [Cascos, mesa y oficial](figura-humana.html#utileria) · [Comparar los rostros](figura-humana.html#rostros) · [Guion de campaña](campana.md) · [Créditos y archivos de origen](estudio/procedencia.md#archivos-de-origen)

En el hangar de la primera misión hay tres personajes en la mesa y cinco mecánicos en la plataforma. Torre interviene por voz y retrato. Para probar si el sistema admite otra salida, intercambiá al guía y al numeral en el visor. La persona se lleva su cara, sus retratos, su voz y su manera de gesticular. El puesto conserva el indicativo, el avión, la ropa de esa salida y las intervenciones del guion.

[![Guía y numeral con mamelucos distintos, junto a Operaciones con uniforme de servicio](estudio/personal/trueno-elenco.jpg)](estudio/personal/trueno-elenco.jpg)

## Cómo probarlo en Godot

Con **F5**, elegí **Iniciar misión → Ver el plan y volar** en Trueno. Con **Tab** o **X del mando** alternás entre la mesa con los tres actores y las siluetas en tierra. El reloj, las voces limpias y los subtítulos siguen en el mismo punto. El ruido de transmisión y la señal VHS aparecen en vuelo.

Para ver la caminata aislada, abrí [Marcha.tscn](../tests/Marcha.tscn) con **F6**. Consultá el [banco de animación](#banco-de-animación) para comparar las poses o editar los clips en Blender.

Para inspeccionar el reparto, abrí [tests/Personal.tscn](../tests/Personal.tscn) y usá **F6**. Es una escena de prueba en bucle, independiente de la partida.

| Teclas o ratón | Acción |
|---|---|
| 1 a 4 | Volver al hangar, la carta, los pilotos o la orden de Operaciones. |
| S | Ir a la salida con los cascos y la caminata hacia los aviones. |
| 5 y 6 | Ir a la pregunta del guía o mirar su nuca. |
| 7, 8 y 9 | Ver guía, numeral y Operaciones de cuerpo entero en reposo. |
| F | Con 7, 8 o 9, encuadrar el rostro a la altura de los ojos. R vuelve al cuerpo entero. |
| U | Con 7, 8 o 9, acercarse al cuello, los hombros y el pecho en tres cuartos. R vuelve al cuerpo entero. |
| C | Con 7 u 8, pasar por tierra, vuelo, protección verde y protección naranja. |
| Arrastre izquierdo, rueda, R | Girar, acercar o volver al encuadre. El arrastre derecho cambia la altura en el estudio de cuerpo entero. |
| 0 | Intercambiar a los pilotos y desplazar la mesa. Repetir para restaurar la misión. |
| Espacio, Tab y V | En el plan, pausar, alternar con siluetas o comparar la versión 3D con la primera base MakeHuman. |
| H, M y Esc | Ocultar los rótulos, silenciar la voz o salir del visor. |

Las capturas de Godot con sonido a 30 cuadros por segundo permiten revisar [el plan completo con la salida de los pilotos](estudio/personal/trueno-hangar.mp4) y [el intercambio entre los pilotos y la última orden](estudio/personal/trueno-reparto.mp4). En el [visor](figura-humana.html#reparto) podés pasar a [primeros planos](estudio/personal/trueno-caras.mp4) o al [detalle de las manos](estudio/personal/trueno-manos.mp4) sin perder el momento de la conversación.

### Cámara y luz del hangar

[El plan de Trueno](estudio/personal/puesta-trueno.mp4) se ve en Godot desde **Iniciar misión → Ver el plan y volar**. La [comparación](figura-humana.html#hangar) permite detener la reproducción en ocho instantes y recuperar la versión anterior con la misma frase o acción. La captura muestra los controles del mando. En el juego cambian al usar el teclado o reasignar un botón.

- En [el plan](../data/campaign/trueno_1982_plan.tres), cada `FilmShot` admite la posición inicial y final, la mira y un desvío opcional en metros (`arc`). El segundo encuadre se calcula desde el inicio de `reverse_cue`. Sumá segundos en `reverse_offset` para mostrar la reacción en mitad de la frase o usá un valor negativo para entrar antes de la respuesta. El primer recorrido llega a su destino justo antes del corte. Las cámaras de recurso siguen disponibles durante la pausa.
- En [el parte](../data/campaign/trueno_parte.tres), `light_cue` cambia la iluminación al comenzar un plano. Con `anochecer` se ve el avión a la vuelta y con `manana` empieza la reunión del día siguiente. Si el campo queda vacío se conserva la luz anterior. Las cargas visibles dependen de las que quedaron en cada avión.
- [El decorado](../src/world/hangar.gd) tiene ambiente y reflejos propios. El cielo de vuelo queda intacto. En esta GPU las variantes de materiales producían manchas al compilar en frío con la pasada previa de profundidad. Mientras hay un hangar en el árbol se desactiva esa pasada en memoria. La última instancia restaura el valor de entrada, incluso al cancelar la charla. Las sombras de apoyo de las botas se calculan a partir del tobillo y el metatarso de cada pie.
- Para medir la entrada, abrí [CostePersonal.tscn](../tests/CostePersonal.tscn) con **F6**. Además del costo de los cuadros, informa cuánto cambia la luminosidad del fuselaje al cortar desde la marcha al soporte. La cámara y la actuación permanecen inmóviles durante la comparación.

## 1. Separar a la persona del puesto

El [reparto de Trueno](../data/campaign/trueno_1982_reparto.tres) es un recurso opcional de [MissionDef](../src/mission/mission_def.gd). Una misión que omite `roster` conserva su banco de diálogo. En una misión con reparto se prepara una copia de las intervenciones asignadas para esa salida. El guion original queda disponible para otros repartos.

| Puesto | Ficha | Función y matrícula en Trueno | Tierra | Vuelo |
|---|---|---|---|---|
| `uno` | [piloto_a](../data/personal/fichas/piloto_a.tres) | Guía, C-215 | Oliva | Oliva equipado |
| `dos` | [piloto_b](../data/personal/fichas/piloto_b.tres) | Numeral, C-212 | Verde frío | Verde equipado |
| `tres` | [piloto_c](../data/personal/fichas/piloto_c.tres) · [Dos franjas](../assets/textures/trueno_tres.png) | Numeral, C-225 | Fuera de cuadro | Verde equipado |
| `cuatro` | [piloto_d](../data/personal/fichas/piloto_d.tres) · [Visera](../assets/textures/trueno_cuatro.png) | Numeral, C-240 | Fuera de cuadro | Verde equipado |
| `jefe` | [oficial](../data/personal/fichas/oficial.tres) | Operaciones, Río Gallegos | [Campera de servicio](../data/personal/equipo/campera.tres) | — |
| `torre` | [control](../data/personal/fichas/control.tres) | Torre, Gallegos | — | Voz y retrato |

Para armar otra salida en el inspector de Godot seguí estos pasos.

1. Reutilizá una [ficha](../src/mission/crew_member.gd) o creá otra en [fichas](../data/personal/fichas/). Definí `identity`, la clave de voz, el archivo del cuerpo, la silueta de tierra y el avatar de radio. La fase, la respiración, el énfasis y la demora de reacción son propios de cada persona.
2. Creá un [reparto](../src/mission/crew_roster.gd) y una [asignación](../src/mission/crew_assignment.gd) por puesto. Usá en `slot` la clave de `RadioRole.id`. Indicá el personaje, el indicativo, la función y las prendas de tierra y vuelo. El índice de avión comienza en 0. Dejalo en −1 para el personal sin avión.
3. Asigná el reparto a la misión y revisá `roster.issues(dialogue)`. Detecta puestos, matrículas o índices de avión repetidos, cuerpos ausentes, máscaras sin casco y tomas que faltan. Al colocar cada actor también se comprueban los huesos y las piezas necesarias.
4. En [Hangar.tscn](../scenes/Hangar.tscn) ubicá una [marca](../src/world/crew_place.gd) por puesto bajo la mesa. Mirá hacia +Z local. Ajustá la inclinación y los apoyos en metros locales, elegí el interlocutor y el compañero y vinculá el casco si corresponde. Si movés la mesa a otro lugar de la sala, reencuadrá también las cámaras.

## 2. Cuerpo entero y equipo

[![Trueno Uno de frente, perfil y espalda con el mameluco del hangar](estudio/personal/trueno-mameluco.jpg)](estudio/personal/trueno-mameluco.jpg)

En la [primera inspección](estudio/personal/trueno-cuerpo.jpg) las cañas atravesaban la tela y los tirantes terminaban en el aire. Se ajustaron los borceguíes bajo las perneras y se agregaron cinturón, anclajes y hebillas. La flexión de cada codo comprime la manga de ese lado.

El [casco](../tools/casco_vuelo.py) mide 25,6 cm de ancho tanto en la mesa como [en vuelo](estudio/personal/trueno-casco-vuelo.jpg). Al levantarlo se ven el forro, las almohadillas y las correas. Se ajustó el apoyo de la mano de Dos sobre la copa y se alejó la cámara de los pilotos 16 cm para mantener los dos cascos en cuadro. El [tablero](estudio/personal/trueno-tablero.jpg) conserva la superficie de apoyo a 1,06 m del piso.

En la [primera comparación de vestuario](figura-humana.html#uniforme) podés detener la orden para ver las hombreras, las puntas de la camisa y el brevet de Operaciones. La cámara del plano de misión se bajó un poco para mantener el rostro, las insignias y el apoyo de las manos en cuadro. Los acercamientos de estudio mantienen la misma luz, cámara y pose entre versiones.

En [el cuello actual de Operaciones](estudio/personal/calce-cuello.webp) las vistas de la campera cierran sobre la corbata. El exportador retira la camisa y las solapas originales del traje antes de montar el [patrón de servicio](../tools/servicio.py). Los bolsillos del saco están cosidos al cuerpo. Para reemplazarlos, se redistribuyen los vértices dentro de cada perímetro y se toman los mapas de una zona de tela lisa de la espalda. Los índices de esos perímetros corresponden a la versión fijada de `male_casualsuit05`.

Para revisar el calce, mirá el nudo de frente y en tres cuartos, y después seguí la orden mientras se gira el oficial. En los pilotos, comprobá que [las clavículas queden cubiertas](estudio/personal/calce-mameluco.webp) al separar el brazo del cuerpo. El bolsillo de cada lado sigue la inclinación de su cierre y se abomba hacia el centro.

[![Mismo piloto equipado con casco, máscara, manguera, guantes y chaleco](estudio/personal/trueno-vuelo.jpg)](estudio/personal/trueno-vuelo.jpg)

El [exportador](../tools/personal_mh.py) omite la piel cubierta. El [vestuario](../tools/vestuario.py) y el [equipo de vuelo](../tools/equipo_vuelo.py) se ajustan a cada cuerpo al construir el GLB. Una prenda que exponga una zona cubierta requiere regenerar esa zona. Los accesorios son mallas separables que siguen el mismo esqueleto.

En ejecución se elige un [conjunto](../src/mission/flight_kit.gd). [CrewModel](../src/world/crew_model.gd) crea los materiales de cada instancia según las piezas disponibles, independientemente de las expresiones faciales. Para variar un color sin tocar otros puestos, duplicá el recurso del conjunto antes de editarlo. `cloth` multiplica el color lineal del tejido, `wear` regula el desgaste y `shell` da el tono del casco. Al dejar vacío un distintivo se oculta su soporte.

En los pilotos, `scarf` muestra el pañuelo y `scarf_color` permite cambiar el amarillo por el color de otra unidad. En el oficial, `shoulder_boards` asigna el grado a las dos hombreras y `left_chest` el distintivo del pecho. Para cambiar el grado con la misma forma de hombrera basta con reemplazar la textura en el conjunto. Los soportes de las piezas deben existir en el GLB elegido.

## 3. Variantes y referencias históricas

[![Muestras de protección antiexposición verde y naranja junto al piloto equipado para volar](estudio/personal/trueno-variantes.jpg)](estudio/personal/trueno-variantes.jpg)

Cada [conjunto](../data/personal/equipo/) incluye un campo `evidence`. Registrá allí unidad, lugar, fecha y qué parte de la prenda es una interpretación. El reparto y sus caras son ficticios.

- **Operaciones.** El guion define la función del oficial. Elegimos el grado de brigadier para que se reconozca a un oficial superior en la mesa. El [dibujo de las hombreras](../assets/textures/distintivos/brigadier.svg) simplifica las dos estrellas y el emblema de las [insignias de la FAA](https://www.argentina.gob.ar/fuerzaaerea/nuestra-identidad/insignias-de-la-fuerza-aerea-argentina). La campera azul pizarra, la camisa celeste y la corbata toman como referencia el [RAG 5, edición de 2004, pág. 20](https://sastreriaaeronautica.faa.mil.ar/documentos/RAG%205.pdf#page=20). El grado es una decisión narrativa y queda pendiente verificar la combinación de prendas e insignias para mayo de 1982.
- **Grupo 5 de Caza.** La [Asociación de Pilotos de Caza](https://asociacionpilotosdecaza.com.ar/wp-content/uploads/2020/11/Capitulo-06-A-4B-SKYHAWK.pdf#page=1) vincula el distintivo del grupo y el pañuelo amarillo con los pilotos de A-4B. En el [detalle de cuello](estudio/personal/trueno-panuelo.jpg) se ven dos vueltas cruzadas con los extremos dentro del mameluco. Ese pliegue y el tono ocre son decisiones de arte. La [foto junto al C-239](https://fundacionmalvinas.org/los-valientes-halcones-del-12-de-mayo-de-1982/) orienta la silueta del personal de Río Gallegos en mayo. El oliva de Uno y el verde más frío de Dos también son elecciones de arte para la escena del 1 de mayo.
- **Distintivos.** El [escudo de manga](../assets/textures/distintivos/grupo5.svg) simplifica el motivo del grupo sin leyendas posteriores al conflicto. El [brevet](../assets/textures/distintivos/brevet.svg) toma como referencia las [insignias de la FAA](https://www.argentina.gob.ar/fuerzaaerea/nuestra-identidad/insignias-de-la-fuerza-aerea-argentina). Elegimos manga derecha y pecho izquierdo para la puesta. La [bandera](../assets/textures/distintivos/bandera.svg) se puede asignar, pero queda desactivada en los cuerpos de esta salida. El dibujo, las posiciones y las combinaciones son aproximaciones sin validar para cada piloto en esa fecha.
- **Antiexposición.** [La Fuerza Aérea en Malvinas, tomo III, pp. 290–291](https://www.asociacionatta.com.ar/Libros/La-Fuerza-Aerea-en-Malvinas-Tomo-III.pdf#page=291) documenta escasez y préstamos de esa protección. [J. L. Martínez, p. 220](https://esga.mil.ar/web/storage/Testimonio-de-una-Trilogia-MARTINEZ.pdf#page=221) describe trajes de neopreno verdes y naranja en pilotos de Dagger en San Julián el 5 de junio. Las dos variantes de inspección comparten el molde base y agregan cierre y acabado propios. Quedan fuera del reparto de Trueno. La escasez de protección por sí sola tampoco permite deducir el color de cada mameluco.

## 4. Probar otro reparto y otra puesta

Con **0** en el visor, [el ensayo de relevo](../tests/personal/relevo.gd) intercambia las fichas, desplaza la mesa 76 cm hacia −X y 45 cm hacia +Z y compensa el encuadre. Probá **5** para escuchar al nuevo guía y **3** para comparar las respuestas. Los puestos conservan los apoyos sobre la carta y el casco. Volvé a pulsar **0** para recuperar el original.

Las 17 tomas del relevo son material de ensayo, generado sólo para el visor y las pruebas. Para cambiar de intérprete, entregá en `CrewMember.takes` un banco con la clave y el texto de cada línea, su audio, la envolvente y los visemas que correspondan. Si falta la toma de la nueva voz, quedan el subtítulo y la duración originales, con un diagnóstico al validar. Los cortes se calculan con el banco resuelto para esa salida.

En tierra, **Tab** alterna entre los modelos y las siluetas. Los pilotos conservan sus ilustraciones recortadas y [Silueta.tscn](../tools/Silueta.tscn) genera las cuatro poses del oficial a partir del modelo de campaña. En vuelo se usan los retratos enmascarados y el [piloto ligero del A-4B](../src/world/jet_exterior.gd) toma de la asignación el tono de la ropa y del casco. Los dos aviones estacionados tienen el asiento vacío. Las hojas pintadas conservan sus propios detalles de insignias y equipo. Para una matrícula nueva hay que preparar la marca exterior del avión, hoy disponible para C-215 y C-212.

## 5. Actuación y diálogo

[Comparar tres intervenciones de Trueno](figura-humana.html#dialogos) · [Revisar las vocales y el parpadeo](figura-humana.html#rostros) · [Mediciones y ajuste con visión artificial](ia-personajes.md)

Los tres cuerpos comparten un esqueleto de 53 huesos. El GLB aporta las proporciones, los pesos y las formas de la cara y la ropa. Los movimientos se calculan en Godot. Los siguientes recuentos corresponden al archivo completo, incluidas las piezas ocultas.

| Modelo | Mallas | Triángulos | Formas de piel | Formas de mangas | Clips grabados |
|---|---:|---:|---:|---:|---:|
| [Uno](../assets/models/tripulacion/uno.glb) | 26 | 111.918 | 21 | 2 | 0 |
| [Dos](../assets/models/tripulacion/dos.glb) | 27 | 111.336 | 21 | 2 | 0 |
| [Operaciones](../assets/models/tripulacion/jefe.glb) | 17 | 61.499 | 21 | 2 | 0 |

La lengua sigue la forma `Mandibula` de los dientes y levanta la punta con `Boca_L`. El controlador enlaza vocales separadas por una muestra vacía y da prioridad al cierre de M, P y B. Los tres personajes comparten las reglas. Cada GLB incorpora las correcciones calculadas con sus propios rasgos.

En la [comparación de frente y en tres cuartos](figura-humana.html#rostros) podés contrastar la misma pose antes y después del ajuste. Dos tiene los pómulos más marcados, cejas oscuras, pelo corto ondulado y bigote fino. El [oficial de Operaciones](estudio/personal/trueno-oficial.jpg) está afeitado y tiene pelo entrecano, mentón marcado y surcos en la frente y bajo los ojos. Las cuatro expresiones del [retrato que aparece con Tab](estudio/personal/trueno-silueta.jpg) se generan con el mismo modelo. Los tres son personajes de ficción.

Cada [ficha](../src/mission/crew_member.gd) asigna el color del pelo y del iris, la proporción de canas y las dos texturas de detalle de la piel. Para otro cuerpo con las mismas UV de hm08, asigná `skin_detail` y `skin_relief` juntos. Si faltan, se usa el color de la piel del GLB. En Dos, las doce formas de la malla `Bigote` acompañan las nueve de pronunciación, la apertura por volumen, la presión labial y las mejillas.

El [guion](../data/campaign/trueno_1982_voces.json) da la intención, la mirada y las marcas de pronunciación de las ocho intervenciones presenciales. [CrewMotion](../src/world/crew_motion.gd) calcula la respiración, el cambio de peso, los gestos y la reacción al escuchar. Cuando cambia el foco, los ojos se adelantan, la cabeza acelera y frena según el ángulo del giro y el torso termina de acompañarla. [HangarFace](../src/world/hangar_face.gd) combina la mirada, los párpados, las cejas, la mandíbula y nueve formas de boca. Los modelos simples conservan el parpadeo y el habla por volumen.

Para preparar otro [puesto](../src/world/crew_place.gd), ubicá las muñecas con `right` y `left`. Orientá las manos sobre la mesa con `right_direction` y `left_direction`. En `finger_curl`, X corresponde a la derecha e Y a la izquierda. El valor 0 carga el peso, 1 relaja los dedos y 2 adelanta el índice. [HangarActor](../src/world/hangar_actor.gd) desplaza la muñeca según el gesto de la frase. [CrewRig](../src/world/crew_rig.gd) resuelve los brazos después de mover el torso. [CrewHand](../src/world/crew_hand.gd) ajusta cada falange para que Operaciones pueda levantar el índice manteniendo el pulgar en la mesa. Con `on_helmet` y la referencia `helmet`, la izquierda de Dos rodea el casco y aprieta al confirmar la orden.

El personaje conserva `hand_bias` (preferencia de mano al cambiar de apoyo), `nod_scale` (amplitud de la cabeza) y `eyes_lead` (segundos de ventaja de los ojos). El puesto aporta los interlocutores y la posición de los apoyos. El [guion de la orden](campana.md) indica cuándo mirar al segundo interlocutor. Al intercambiar a los pilotos con **0**, comprobá el asentimiento y el agarre del casco en el plano **3**.

[CrewMotion](../src/world/crew_motion.gd) lee la envolvente `levels` al empezar cada intervención. Una pausa de al menos 200 ms permite otra toma de aire si ya pasaron más de 780 ms desde la entrada anterior. Sin marcas, prepara la entrada inicial. La respiración y el acento siguen el tiempo del diálogo aun con el sonido silenciado. La muñeca sale y regresa por arcos distintos sólo cuando está levantada. Los apoyos del clip se conservan al bajar la mano.

En el [plano de salida](../data/campaign/trueno_1982_plan.tres), la acción `partir` da paso a la marcha. Cada puesto de [Hangar](../scenes/Hangar.tscn) trae una lista `footprints`. Cada terna indica X y Z en metros dentro del nodo Mesa y el rumbo del pie en grados. Usá `left_first` para elegir qué pie sale primero, `step_seconds` para el tiempo entre pisadas y `delay` para escalonar a los actores. El piloto recoge el casco antes de avanzar. Operaciones deja libre la mesa con dos pasos atrás.

[La marcha](../src/world/crew_walk.gd) interpola la posición de la pelvis entre huellas. El talón y la punta se relevan como pivotes del pie de apoyo. La flexión depende del avance entre las marcas. La rodilla se calcula con el largo de la pierna de cada modelo. El brazo libre acompaña a la pierna contraria y la mano que lleva el casco gira con él. Los [mecánicos](../src/world/hangar_mechanic.gd) comparten el cálculo de brazos y piernas. Tres cruzan el hangar en distintos momentos, uno trabaja en el carro y otro en la escalera.

La pausa congela la pose. Con «Reducir movimiento» se mantiene la postura de reposo. La salida cubre los primeros pasos hacia los aviones. Las rutas están marcadas a mano para este decorado. Si movés obstáculos, revisá las huellas en el visor. El embarque queda fuera de esta secuencia.

### Banco de animación

[Antes y ahora · marcha y manos, 17 s](estudio/personal/trueno-movimiento.mp4) · [Revisar cuadro por cuadro](figura-humana.html#marcha) · [Ver ocho segundos de poses y marcha](estudio/personal/trueno-marcha.mp4) · [Abrir el archivo de Blender](../art/animacion/trueno.blend)

#### Primero, el paso de Trueno Uno

1. **Revisar la silueta.** Abrí [Marcha.tscn](../tests/Marcha.tscn) con **F6**. Las tres figuras muestran el mismo instante, de perfil, frente y tres cuartos. **B** mantiene cada pose durante tres cuadros. **Espacio** pausa, **← →** avanza o retrocede y **Inicio** vuelve al contacto.
2. **Leer el peso.** En el [visor](figura-humana.html#marcha), pausá en el cuadro 4 y alterná **Versión anterior**. Seguí el cinturón de perfil y el apoyo de frente. El cuerpo ya recupera altura mientras la rodilla sigue flexionada. La muñeca llega atrás un cuadro después del talón.
3. **Comprobar el apoyo.** Volvé al ciclo completo y pulsá **L** para verlo a ¼×. Hay 32 cm entre marcas. La referencia recorre 1,28 m por segundo. Al rodar la bota, el punto fijo pasa del talón a la planta y después al antepié. El tobillo se mueve con ella.

Las ocho poses del [ejercicio de Richard Williams explicado por Wobbe F. Koning](https://animation.monmouth.edu/instruct/animation/walk-cycle/) sirven para revisar la silueta. En [animación 3D](https://www.animationmentor.com/blog/tutorial-animating-human-walk-cycle/) también se ajustan los tiempos de las articulaciones por separado. Para este paso usamos [cuatro caminatas capturadas en Carnegie Mellon](estudio/procedencia.md#reparto-de-trueno) como referencia del ritmo relativo entre pie, cadera y muñeca. Al recibir el peso, la rodilla amortigua y luego se extiende, como describe la [guía de marcha de la AAPM&R](https://now.aapmr.org/biomechanics-normal-gait/).

| Apoyo izquierdo | Apoyo derecho | Pose | Qué mirar en la versión actual |
|---|---|---|---|
| 1 | 13 | Contacto | Entra el talón y el otro pie sigue sobre la punta. |
| 4 | 16 | Carga | La rodilla ya pasó su máxima flexión de carga. El centro de la pelvis está 8 mm por encima del contacto. |
| 7 | 19 | Paso | La bota libre cruza cerca del piso. La pelvis se desplazó unos 27 mm hacia el lado de apoyo desde el eje del cuerpo. |
| 10 | 22 | Impulso | El talón se levanta. La pelvis ya pasó su punto alto y la otra pierna avanza. |

En el ciclo de estudio cada paso mide 64 cm y las huellas se separan 11,4 cm de lado a lado. En el hangar manda la ruta del puesto. En la salida de Uno, al cargar la pierna izquierda entre 2,78 y 2,95 s del plano, el pico de flexión pasó de 37,7° a 21,4°. Es el ángulo entre muslo y pierna medido a 60 Hz en el esqueleto de Godot. Sirve para comparar esas tomas del juego.

La clave 25 cierra el ciclo con la misma pose que la 1. El visor reproduce del 1 al 24. El [clip de esqueleto](../data/personal/animaciones/marcha.tres) contiene la marcha en el lugar, lista para un `AnimationPlayer` con `Skeleton3D` bajo la raíz de reproducción.

#### Después, la actuación en el hangar

4. **Girar, frenar y cargar peso.** En [Personal.tscn](../tests/Personal.tscn), pulsá **S**. La mirada y el pecho anticipan el cambio de rumbo. Uno carga el casco a la derecha y Dos a la izquierda. Cada mano conserva su punto de agarre mientras se balancea la copa. Operaciones da dos pasos cortos hacia atrás y se detiene.
5. **Interpretar la frase y la escucha.** Con **2** revisá el gesto de recorrer la carta. Con **3** mirá los dos acentos de Uno al repartir las tareas. Con **4** comprobá que el pulgar de Operaciones siga apoyado al levantar el índice. En el [registro de manos](estudio/personal/trueno-manos.mp4) se puede seguir la preparación del gesto, el acento y el regreso al apoyo.
6. **Reutilizar las acciones.** Con **0** intercambiá a los pilotos. Las posiciones de mesa, la mano ocupada y las rutas pertenecen al puesto. Los tres mecánicos que cruzan la plataforma usan el mismo paso. Los otros dos alternan pausas y alcances distintos en el carro y la escalera.

La [ficha de personaje](../src/mission/crew_member.gd) controla la amplitud del brazo libre (`arm_swing`), la transferencia lateral del peso (`weight_transfer`) y la inclinación adicional del tronco en grados (`forward_lean`). Uno tiene el paso más erguido y el brazo más suelto que Dos. Al cambiar de reparto esas diferencias siguen al personaje.

La [biblioteca de manos](../data/personal/animaciones/manos.tres) anima por separado los quince huesos de cada mano. La muñeca inicia el gesto y la palma termina de girar después. Al señalar, el índice se extiende mientras los demás dedos se cierran en secuencia. En el descenso, [CrewHand](../src/world/crew_hand.gd) vuelve a la postura de apoyo entre 87 y 24 mm de elevación de la muñeca. Al caminar, la mano libre toma sus rotaciones del ciclo. La que lleva el casco conserva el agarre. Para ajustar la intención de un gesto, revisá [el ejemplo de Animation Mentor](https://www.animationmentor.com/blog/tutorial-how-to-animate-hand-gestures/) y mirá la toma de manos junto con la voz.

#### Editar y exportar

El [archivo de trabajo](../art/animacion/trueno.blend) contiene una copia de Uno, los controles y tres cámaras. En Blender 5.2, seleccioná el esqueleto y elegí la acción en *Dope Sheet → Action Editor*. En *Pose Mode*, mové `pie_l/r` y `mano_l/r` para ubicar los extremos. Los polos `rodilla_l/r` y `codo_l/r` orientan la flexión. La colección **Deformación MPFB** permite inspeccionar los huesos del modelo.

| Acción en Blender | Intervalo | Uso |
|---|---|---|
| `Poses` y `Marcha` | 1–25 | Referencia escalonada y ciclo interpolado. Editá `Marcha` para cambiar lo que se exporta. |
| `Casco_l`, `Casco_r` | 1–25 | Arco de la mano que sostiene la copa. Godot coloca el casco del puesto. |
| `Giro`, `Freno` | 1–25 | Acento de cabeza y torso sobre la ruta. |
| `Convocar`, `Preguntar`, `Indicar`, `Recorrer`, `Orientar`, `Asentir`, `Recalcar` | 1–49 | Muñecas, palmas, dedos y pecho del orador. El audio determina la duración. |
| `Apoyo`, `Despejar` | 1–49 | Transferir el peso o retirar la mano para dejarle la carta a otro. |
| `Carro`, `Escalera` | 1–97 | Pausas, alcances y seguimiento de la tarea con la cabeza. |

Para ver una acción larga, ampliá el final de la línea de tiempo al cuadro que indica la tabla. Los gestos se editan sobre apoyos de referencia. La [biblioteca del hangar](../data/personal/animaciones/hangar.tres) guarda las pistas de control en metros y radianes. [CrewClips](../src/world/crew_clips.gd) las lee con el reloj de la frase o de la pisada. Godot resuelve la longitud de cada miembro, las huellas, el agarre, los dedos y la mirada. Revisá las manos con el vestuario y la mesa reales después de cada cambio.

Para ajustar dedos individuales, mostrá **Deformación MPFB** y editá sus rotaciones locales. Las claves de los nudillos y las puntas se pueden desplazar por separado. Guardá el archivo y corré estos comandos desde la raíz para exportar las tres bibliotecas y verificar el resultado.

```sh
blender -b art/animacion/trueno.blend --python-exit-code 1 --python tools/marcha.py
bash tools/check.sh
```

Para reconstruir el archivo base desde el GLB, [marcha.py](../tools/marcha.py) usa las [anotaciones de actuación](../tools/actuacion.py). La opción `--crear` **reemplaza el .blend y las bibliotecas**, así que conservá aparte cualquier edición manual antes de usarla.

```sh
blender -b --factory-startup --python-exit-code 1 --python tools/marcha.py -- --crear
```

La [prueba del plan](../tests/campaign/film_smoke.gd) controla el cierre, la carga, la contrarrotación, el retraso de las muñecas, la diferencia de flexión entre índice y anular al señalar, la mano libre de cada piloto y la permanencia de los apoyos. Recorre las rutas completas a 24, 60 y 120 Hz, incluso el tramo posterior al corte de cámara. El límite de 1 mm se mide sobre la huella reconstruida a partir de los huesos. En la malla la flexión de la goma puede variar unos milímetros. La [corrección de los borceguíes](../tools/borceguis.gd) se aplica al importar los tres cuerpos. Si cambiás esos pesos, reimportá los GLB y mantené la misma corrección en Blender.

## 6. Producción y rendimiento

La [precarga](../src/campaign/crew_loader.gd) comienza en el primer cuadro del parte y lee un cuerpo a la vez en segundo plano. Si se entra al plan de inmediato, el hilo principal espera la lectura en curso y completa las que faltan. Retiene los tres modelos si se cancela y se vuelve a entrar. Al salir del parte o despegar suelta las referencias y recoge cualquier carga en curso. Con las siluetas se suspende la actuación alrededor de la mesa y se conserva el avance de la salida para poder volver al mismo paso. La importación genera niveles de detalle y los parches mantienen el detalle a mayor distancia. El personal de plataforma comparte las mallas de los pilotos, con menos piezas, un nivel de detalle más bajo y sin animación facial.

La [prueba de costo](../tests/CostePersonal.tscn) mide dos entradas al primer plano general, con tres protagonistas, cinco mecánicos y el decorado. Godot 4.6.3, Forward+, RTX 4060 Laptop, 1280 × 720, sin VSync. Se avanza la escena a pasos de 1/30 s, se descartan los primeros cuadros y se miden 118 cuadros por pasada. Los tiempos son de ejecución local, sin limitar la velocidad de presentación.

| Medida | Primera entrada | Segunda entrada |
|---|---:|---:|
| Precarga durante el parte | 438 ms | 363 ms |
| Preparar el plano con los cuerpos cargados | 244 ms | 97 ms |
| Cuadro completo, mediana / percentil 95 | 2,29 / 20,12 ms | 2,30 / 13,05 ms |
| Radio y actuación, mediana / percentil 95 | 0,69 / 6,16 ms | 0,72 / 3,56 ms |
| Llamadas de dibujo / primitivas, medianas | 608 / 831.475 | 608 / 831.475 |
| Salir del plano | 4,9 ms | 7,9 ms |
| Memoria de video total, en escena → tras salir | 508,5 → 393,9 MiB | 508,5 → 393,9 MiB |
| Nodos, en escena → tras salir | 309 → 43 | 309 → 43 |

Cada columna resume la mediana de tres ejecuciones del mismo ensayo con los uniformes nuevos. El percentil 95 del cuadro completo varió entre 4,57 y 20,85 ms en las seis entradas. Algunas superaron los 16,67 ms por cuadro que exige sostener 60 FPS. La prueba mide la escena entera y no permite atribuir los picos a una pieza del personaje. La precarga se midió con archivos abiertos en pruebas previas. Puede demorar más al abrir el juego por primera vez. Para repetir la medición, usá el renderizador gráfico. Para la suite funcional alcanza con Godot en modo sin ventana.

```sh
godot --path . --resolution 1280x720 --audio-driver Dummy --disable-vsync --fixed-fps 30 res://tests/CostePersonal.tscn
bash tools/check.sh
```

Para reconstruir los cuerpos usá Python con NumPy, ImageMagick y los cuatro [paquetes de origen](estudio/procedencia.md#archivos-de-origen). El exportador verifica sus sumas SHA-256. Guardalos como `mpfb.zip`, `system.zip`, `faceunits01.zip` y `visemes02.zip`. Los siguientes comandos regeneran archivos del proyecto. El segundo conserva los Ogg de campaña. El tercero requiere el filtro Rubber Band de FFmpeg y regenera sólo el ensayo. La escena Silueta requiere el renderizador gráfico para producir el retrato del oficial.

```sh
python3 tools/personal_mh.py /ruta/a/paquetes assets/models/tripulacion
python3 tools/locucion.py --mision trueno --grabaciones
python3 tools/ensayo_reparto.py
godot --headless --path . --script tools/piel_trueno.gd
godot --headless --path . --script tools/cuero.gd
python3 tools/casco_vuelo.py
python3 tools/hangar.py
godot --headless --path . --script tools/materiales_hangar.gd
godot --headless --path . --import
godot --path . --audio-driver Dummy res://tools/Silueta.tscn
godot --headless --path . --import
```

La [prueba de actuación](../tests/campaign/film_smoke.gd) recorre el reparto, los cambios de ropa, los apoyos, las expresiones, las voces y el relevo. La [prueba de campaña](../tests/campaign/campaign_smoke.gd) comprueba la cancelación antes y durante la carga, el retorno al parte y la descarga de los tres cuerpos al despegar mediante referencias débiles. Para distribución quedan la elección y autorización de las voces finales, la revisión de los emblemas y los [créditos de los recursos](estudio/procedencia.md#reparto-de-trueno).
