# Ajuste de personajes con visión artificial

[Comparar la actuación](figura-humana.html#dialogos) · [Cambiar de pose](figura-humana.html#rostros) · [Abrir el video sin sonido](estudio/personal/dialogos-trueno.mp4) · [Reparto y vestuario](personajes.md)

Para Trueno elegimos **medir las caras que ya tenemos y corregirlas en el proceso de exportación**. La IA localiza rasgos y estima expresiones en imágenes de Godot. Los ajustes de anatomía, el color y el movimiento quedan en código editable. La campaña carga los GLB y los mapas terminados. Los pesos del detector y Python quedan fuera del juego.

## Qué investigamos

Los criterios fueron conservar la identidad ficticia de cada personaje, las UV, los controles de Blender, los apoyos en la mesa y el tiempo de cada parlamento. También importaba repetir el trabajo en otra misión sin depender de un servicio. La comparación de métodos es documental. Probamos MediaPipe con los tres modelos del proyecto.

| Trabajo | Alternativas y decisión |
|---|---|
| Construir una pieza nueva | [TRELLIS.2 de Microsoft](https://github.com/microsoft/TRELLIS.2) genera mallas con materiales. Tiene interés para utilería. Reemplazar una cabeza exigiría transferir pesos, rehacer o adaptar las formas de expresión y revisar las costuras del cuello. |
| Corregir una malla con controles | [Face Landmarker de Google](https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker) entrega 478 puntos y 52 coeficientes de expresión. Usamos sus referencias en el plano de la cámara y limitamos los desplazamientos a zonas anatómicas. [Laplacian Surface Editing](https://igl.ethz.ch/projects/Laplacian-mesh-processing/Laplacian-mesh-editing/) estudia cómo conservar el detalle al mover una región. Para estos cambios pequeños alcanzaron campos suaves de distancia, sin resolver un sistema laplaciano. |
| Obtener mapas de material | [MaterIA de Adobe Research](https://research.adobe.com/publication/materia/) estima propiedades de una superficie a partir de una foto. Es un candidato para muestras de tela o cuero. En una cara iluminada del hangar, la luz y la forma ya están mezcladas. Conservamos el albedo y proyectamos las referencias sobre las UV para calcular matiz, rugosidad, relieve, oclusión y pliegues. |
| Animar el habla | [Audio2Face de NVIDIA](https://developer.nvidia.com/blog/nvidia-open-sources-audio2face-animation-model/) genera animación a partir de audio. Sería útil para muchas tomas nuevas, tras adaptar sus salidas al rig. El reparto ya tiene nueve formas de pronunciación y marcas por toma. Elegimos medir su lectura, corregirlas y enlazarlas con el reloj del diálogo. |
| Completar movimiento corporal | [Ubisoft La Forge](https://www.ubisoft.com/en-us/studio/laforge/news/2NBPwJzPl3DwCAzGTav7Tg/robust-motion-inbetweening) estudia transiciones aprendidas entre poses. Antes de aplicarlas al hangar haría falta validar los contactos con casco, mesa y suelo. Esta pasada conserva las acciones de manos y marcha del [banco de Blender](personajes.md#banco-de-animación). |

## Qué cambió en Trueno

La [escena de calibración](../tools/EstudioFacial.tscn) fija la cámara ortográfica, la luz y la altura de cada cara. Son once tomas frontales por actor, dos vistas de inspección y once tomas extra de Dos sin bigote. Se guardan 50 imágenes. [El análisis](../tools/medir_rostros.py) usa 33. Descarta del cálculo las vistas oblicuas y mide a Dos con el labio despejado.

En Dos, con la boca en reposo, el detector estimó 4,79 mm de separación con el bigote visible y 0,36 mm al ocultarlo. La geometría era idéntica. Por eso el bigote se retira sólo en la segunda toma de medición. El jugador siempre lo ve. Las distancias son proyecciones sobre el plano de la cámara. Un coeficiente alto de expresión no certifica que el gesto sea natural.

- **Modelo.** [El ajuste](../tools/ajuste_facial.py) toma las referencias del ojo, la nariz, los pómulos, las comisuras y el mentón. Conserva las filas de párpados y recalcula las normales de la piel y de sus formas a ambos lados de las costuras. La lengua suma 240 triángulos por personaje y sigue la mandíbula. La punta se eleva al pronunciar la L.
- **Materiales.** Los rayos que atraviesan el pómulo, la nariz y la comisura seleccionan el triángulo visible. Las coordenadas baricéntricas llevan cada punto al atlas. [El generador de piel](../tools/piel_trueno.gd) sitúa allí la sombra del pómulo, el surco nasolabial y el relieve. El [material de la boca](../shaders/piel_trueno.gdshader) cubre toda la isla interior. Se revisaron también la córnea, el bigote y el reflejo de la lámpara.
- **Actuación.** Se ajustan la apertura de A y la redondez de U con las [mediciones de cada actor](../art/animacion/rostros.json). [HangarFace](../src/world/hangar_face.gd) anticipa el sonido siguiente y conserva parte del anterior. Una marca vacía aislada entre dos sonidos se enlaza. Una pausa larga deja volver la boca al reposo. M, P y B comparten un cierre prioritario. Al escuchar, la mirada baja brevemente a la boca del interlocutor.
- **Cámara.** El [plan de Trueno](../data/campaign/trueno_1982_plan.tres) corta a Dos cuando empieza su respuesta. Cada [plano](../src/mission/film_shot.gd) puede elegir una lente de Godot. La vista de los aviones recupera el fondo al cambiar a retratos. Se mantienen el guion, las voces, los tiempos y los controles de campaña.

## Revisión en Godot

[![Trueno Uno, Trueno Dos y Operaciones en la pose A](estudio/personal/perfil-despues-A.webp)](figura-humana.html#rostros)

| Personaje | Ancho aparente de la boca en U, antes → ahora | Abertura estimada en M, ahora | Mayor cambio de la piel en reposo |
|---|---:|---:|---:|
| Uno | 46,24 → 37,68 mm | 0,20 mm | 1,79 mm |
| Dos | 44,69 → 38,12 mm | 0,21 mm | 2,19 mm |
| Operaciones | 46,45 → 36,43 mm | 0,20 mm | 2,00 mm |

Las dos primeras medidas provienen del detector. La última compara las coordenadas de cada vértice. El límite de desplazamiento de 3 mm es una decisión de arte para conservar el parecido entre versiones.

| Momento | Problema que se veía | Resultado de la revisión |
|---|---|---|
| A y U sostenidas | Fondo rosa, labio inferior en V y poca diferencia entre vocales. | Se distingue la lengua detrás de los dientes. La O conserva más abertura que la U en los tres actores. |
| Enlaces y cierres | La boca rebotaba hacia el reposo en huecos de una muestra. | El enlace se sostiene al buscar el mismo instante a 30 y 60 Hz. M cierra la mandíbula incluso con una sola marca. |
| Respuesta del numeral | Su gesto se perdía en el plano abierto. | Se ve al hablante y el apoyo sobre el casco. Al volver de retratos se recuperan la lente y el encuadre. |
| Pausa y movimiento reducido | Riesgo de animar durante una pausa o perder los puntos de apoyo. | Pasaron las pruebas de pausa, poses, marcha, casco, hombros y manos. |

**Resultado.** La pasada es apta para el encuadre actual del plan. El labio y los dientes aún se ven simplificados en un acercamiento extremo. Las vistas de perfil requieren inspección visual. Las caras son ficticias.

Para aislar la animación de los cambios de cámara medimos el peso de mandíbula en las ocho tomas del plan, a 30 Hz. En 801 cuadros, el percentil 95 de la segunda diferencia absoluta bajó de 0,3353 a 0,2173. La apertura máxima pasó de 0,5300 a 0,5288. La referencia fue el controlador de `5a23220` con las mismas tomas. Es una reducción del 35 % en ese indicador de cambios bruscos. El video permite juzgar el gesto completo.

En Godot 4.6.3 con Forward+, RTX 4060 Laptop, 1280 × 720 y VSync desactivado, medimos 64 cuadros tras 21 de preparación para cada plano. En la segunda pasada, las medianas fueron 3,24 ms para Uno, 2,04 ms para Dos y 2,05 ms para Operaciones. El percentil 95 fue de 4,22, 2,76 y 5,27 ms, respectivamente. Son tiempos locales del cuadro completo, con el fondo desenfocado. La [medición del plano general](personajes.md#6-producción-y-rendimiento) incluye la precarga.

## Repetir las pruebas

Para jugar alcanza con Godot. Desde la raíz del proyecto, estos dos comandos miden las curvas y vuelven a capturar los rostros actuales. El segundo necesita una ventana gráfica cuadrada.

```sh
godot --headless --path . res://tools/EstudioFacial.tscn -- --curvas
godot --path . --resolution 960x960 --fixed-fps 30 --audio-driver Dummy res://tools/EstudioFacial.tscn -- /tmp/trueno-poses
```

La medición opcional usa la [API de Python de MediaPipe](https://ai.google.dev/edge/mediapipe/solutions/vision/face_landmarker/python). Usamos Python 3.13, NumPy 2.2.4 y MediaPipe 0.10.32. El programa verifica el SHA-256 de la versión 1 en precisión float16 antes de iniciar el detector. Después de la instalación se puede trabajar sin conexión.

```sh
python3 -m venv /tmp/trueno-vision
/tmp/trueno-vision/bin/python -m pip install numpy==2.2.4 mediapipe==0.10.32
curl -fL https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task -o /tmp/trueno-vision/face_landmarker.task
/tmp/trueno-vision/bin/python tools/medir_rostros.py /tmp/trueno-poses /tmp/trueno-vision/face_landmarker.task assets/models/tripulacion /tmp/trueno-medidas.json
```

### Volver a generar los modelos

El [exportador habitual](../tools/personal_mh.py) aplica la calibración guardada. Para verificar por separado las bases actuales y el ajuste, usá los [paquetes originales](estudio/procedencia.md#archivos-de-origen) y dos carpetas temporales. La revisión `5a23220` conserva el vestuario, los dientes y los peinados del ensayo anterior.

```sh
python3 tools/personal_mh.py /ruta/a/paquetes /tmp/trueno-base --sin-ajuste
python3 tools/ajuste_facial.py /tmp/trueno-base /tmp/trueno-ajustado
```

Volvimos a generar así los tres archivos y coincidieron byte por byte con los de campaña. Blender 5.2.1 abrió las tres mallas con 53 huesos, 21 formas de piel y los dos controles de lengua. El paso de ajuste facial conserva los índices de los triángulos existentes, las UV, los pesos, el esqueleto y la ropa.

### Calibrar otro reparto hm08

1. Generá las bases con `python3 tools/personal_mh.py /ruta/a/paquetes /tmp/trueno-base --sin-ajuste` usando los [paquetes originales](estudio/procedencia.md#archivos-de-origen). Conservá esas bases aparte. El ajustador rechaza una segunda corrección sobre un cuerpo ya ajustado.
2. En una copia de trabajo, usá las bases como cuerpos de las fichas. Importá en Godot y repetí la captura y la medición con los mismos GLB que ve la cámara. Los resultados de medir los modelos terminados sirven para control. Para calibrar partí siempre de las capturas de los originales.
3. Revisá el cierre de M, el pestañeo, las comisuras y el par de tomas con y sin vello. Probá el perfil con `python3 tools/ajuste_facial.py /tmp/trueno-base /tmp/trueno-prueba --perfiles /tmp/trueno-medidas.json`. Para un cuarto cuerpo habrá que agregar su identificador y su criterio de volumen a la escena de estudio, al ajuste y al generador de piel.
4. Una vez revisada la prueba, actualizá `art/animacion/rostros.json` y los GLB. Regenerá los mapas con `godot --headless --path . --script tools/piel_trueno.gd`, reimportá y corré `bash tools/check.sh`. El [generador de la silueta de Operaciones](../tools/silueta.gd) usa el modelo nuevo. Las siluetas ilustradas de los pilotos y los retratos de radio se conservan.
