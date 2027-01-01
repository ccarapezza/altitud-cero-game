# Altitud Cero

Juego de vuelo y combate aéreo en el Atlántico Sur en 1982. Trueno, Sheffield y el ensayo libre del Super Étendard para PC en **Godot 4.8, Forward+ y GDScript**.

[**Modelos y texturas**](docs/modelos.html) · Inventario por misión y estado. Abrí el HTML en el navegador para girar los modelos y ver los mapas por canales.

[**Voces de Trueno · 35 s en Godot**](docs/estudio/trueno-eleven.mp4) · [Sólo voces](docs/estudio/trueno-eleven-voces.mp3) · [Guion y referencias de 1982](docs/guiones.html#escucha) · F6 en [VocesTrueno.tscn](tests/VocesTrueno.tscn)

[**Río Gallegos · El plan de Trueno en el hangar**](docs/estudio/personal/puesta-trueno.mp4) · [Comparar ocho planos](docs/figura-humana.html#hangar) · 40,5 s en Godot, 1080p sin audio

[**Trueno en Godot · Resumen con desenlace y voces anteriores · 2 min 53 s**](docs/estudio/trueno-historia.mp4) · [Plan de vuelo](docs/gdd.html#m1) · [Guion y 39 tomas](docs/guiones.html#m1) · [Reabastecimiento y descenso](docs/estudio/trueno-rev.mp4) · [Hangar del tutorial](docs/estudio/personal/trueno-hangar.mp4)

[A-4B en detalle · 16 s](docs/estudio/detalle-godot.mp4) · [Comparar los acabados](docs/gdd.html#acabados) · [Vuelo en formación · 13 s](docs/estudio/escolta-godot.mp4) · [Maniobras en Godot · 23 s](docs/estudio/vuelo-godot.mp4) · [Portada en 3D](docs/estudio/godot-portada.png) · [Vuelo y radio](docs/estudio/godot-trueno.png) · [Polígono](docs/estudio/godot-poligono.png)

[Pintura del C-215 · 9 s](docs/estudio/a4b-giro.mp4) · [Comparar la cola y la proa en Godot](docs/gdd.html#pintura) · [Matrículas de Trueno](docs/campana.md#pintura-de-trueno)

[**Super Étendard · 13 s en Godot**](docs/estudio/sue-vuelo.mp4) · [Ficha de sistemas](docs/estudio/sue-sistemas.webp) · [Comparar el vuelo con el A-4B](docs/campana.md#super-étendard)

[**Misión 2 · Sheffield**](docs/sheffield.html) · [Vuelo asistido a 720p](docs/estudio/sheffield-asistido.mp4) · [Vuelo manual a 1080p](docs/estudio/sheffield-manual.mp4) · Dos recorridos acelerados de 47 s sin audio.

## Jugar

Abrí `project.godot` en Godot 4.8, esperá la importación y ejecutá con **F5**. Cerrá cualquier editor anterior que tenga abierto el mismo proyecto antes de migrar. La entrada es [Campaign.tscn](scenes/Campaign.tscn). Los modelos y sonidos ya están incluidos.

**Ajustes → Resolución 3D máxima** permite elegir 1080p (predeterminado), 1440p, nativa o 720p. En una TV 4K, 1080p reduce el mundo 3D a un cuarto de los píxeles y conserva los textos y el HUD en 4K. El límite se adapta al tamaño de la ventana y se guarda entre partidas. En Linux el juego apunta a 60 FPS con sincronización vertical desactivada. La simulación sigue a 120 Hz.

**Misión 1 · Trueno** abre la [ficha animada del A-4B](docs/estudio/ficha-a4b.mp4). Usá **Tab**, **X del mando** o las pestañas para ver los sistemas, el armamento y los tanques mientras se prepara el hangar. [Cómo armar la ficha de otro avión](docs/campana.md#fichas-de-avión).

**Misión 2 · Sheffield → Ver el plan y volar** arranca en el Neptune. En la mesa podés ensayar el radar sin límite de tiempo. T o L3 salta la práctica. [Guía del Agave](docs/agave.html) · [Seis láminas en PDF](docs/estudio/agave-laminas.pdf) · [Práctica en 22 s](docs/estudio/agave-practica.mp4). **Ir directo al vuelo** te deja en cabecera con el Dos. [Guía con capturas, teclado y joystick](docs/sheffield.html#jugar) · [Sistemas y pruebas](docs/campana.md#sheffield)

- Para **salir**, poné un punto de flaps con F, acelerá con E y levantá el morro con S cerca de 170 kt. Subí el tren con G, recogé flaps con V y nivelá por encima de 540 m al 000°. En la cita con el Hércules usá medio gas y toques cortos.
- Para **buscar**, entrá al rasante al 000°. Al aparecer el radar, subí a 180–360 m. Tocá R una vez y esperá la barra llena. El primer barrido queda vacío. Bajá de 140 m, tocá M una vez para avisarle al Dos y recorré 2.700 m al rasante. Subí y emití otra vez.
- **Marcá** el eco de la zona celeste con un clic o mové la cruz con J/I/K/L y confirmá con Espacio. Z borra la marca. B ordena el lanzamiento y T inicia el regreso. Tras observar contactos, volvé al rasante y virá al 180°. [Guía para mando y teclado](docs/agave.html#vuelo).
- Para **aterrizar**, en final bajá el tren con G y poné flaps 2 con F dos veces. Con ayudas, mantené el 22 % de gas inicial y cuidá el eje. Tras el toque reducí con Q y frená con Espacio hasta detenerte. Si te accidentás podés repetir esa aproximación con la misma reserva y cargas.
- Con **F6**, [Sheffield](tests/Sheffield.tscn) abre la misión en cabecera, [Pista](tests/Pista.tscn) deja practicar el circuito y [Radar](tests/Radar.tscn) arranca en la búsqueda con el Dos. H abre la ayuda. Los nuevos grupos de controles son Pista, Radar y Cursor.

**Vuelo libre · Super Étendard → Ir directo al vuelo** te deja solo sobre el mar a 300 m y 400 nudos. El 3-A-202 lleva un AM39 asegurado y un tanque de 1.100 litros. Podés probar los mandos sin objetivos ni cuenta regresiva. Para entrar sin pasar por la portada, abrí [Etendard.tscn](tests/Etendard.tscn) y pulsá **F6**.

**Para sentir la diferencia**, sostené D o llevá la palanca a la derecha. Con el Super Étendard un tonel lleva casi tres segundos. Probá dar gas a la salida de un viraje y mirá cómo la barra celeste de la turbina alcanza la marca de la palanca. **C o Y** cambia la cámara con los controles predeterminados.

**Ajustes → Configurar controles** muestra el [mapa de teclado y joystick](docs/estudio/mandos-vuelo.webp). También podés abrirlo desde **Ver controles** en la ficha o **Pausa → Controles** en campaña. Cambiá de grupo con izquierda y derecha, elegí una acción y pulsá la nueva tecla o botón. Para las maniobras y las armas también podés mover una palanca o un gatillo. El cambio se guarda y se ve en las ayudas del juego. [Comparar el HUD de ambos dispositivos](docs/gdd.html#controles).

**Polígono de vuelo → Armamento · A-4B** abre la práctica de 75 segundos. También podés abrir [Armamento.tscn](tests/Armamento.tscn) y pulsar **F6**. Mantené **Espacio o X** para mirar bajo el avión. Tocá **B o LB** y seguí la caída de las tres bombas inertes. Soltá la vista para volver al avión. Mantené **F o RB** para disparar los dos cañones. **Enter o A** cierra la práctica y muestra el parte. La réplica queda a flote. [Video con sonido · 17 s](docs/estudio/armamento-godot.mp4) · [Cargas para otras misiones](docs/campana.md#armamento-por-salida)

**Polígono de vuelo → Pasada rasante · 5 m** te deja a unos 350 nudos sobre el mar, sin blancos. Con mandos asistidos, soltá la palanca para mantener el rasante. Cambiá de cámara con C o Y. H o Back oculta y recupera los instrumentos. Enter o Start repite la pasada. [Video con sonido · 16 s](docs/estudio/rasante-godot.mp4) · [Comparar el oleaje](docs/gdd.html#oleaje)

**Para probar el impacto**, en la pasada rasante mantené **W** con los controles predeterminados. El avión se rompe al tocar una ola. La cámara se aleja durante 2,8 s y después volvés a volar. Enter o Start adelanta el reinicio. [Ver el descenso, el spray y el choque · 10 s con sonido](docs/estudio/impacto-godot.mp4)

**Misión 1 · Trueno → Ver el plan y volar** abre *Trueno* en el hangar de Río Gallegos. Salís al frente de cuatro A-4B. Después de la falla de Cuatro, cargás con el Hércules y conducís a Dos y Tres hacia las islas. **Ir directo al vuelo** y los reintentos arrancan a 3.000 m en formación. Calculá unos siete minutos con la previa, el reabastecimiento, las dos pasadas y el regreso.

**Para probar las dos pasadas**, abrí [Trueno.tscn](tests/Trueno.tscn) y pulsá **F6**. Empezás en rasante poco antes del primer aviso. Podés soltar en la ida y hacer una ráfaga a la vuelta. También podés pasar de largo en cualquiera de las dos. Seguí la guía al este, mirá el viraje y, después de la segunda pasada, recuperá altura y seguí al oeste. El parte distingue tu vuelo del episodio histórico. **Enter** omite la escena en curso.

**Para practicar la carga**, abrí [Reabastecimiento.tscn](tests/Reabastecimiento.tscn) y pulsá **F6**. Entrás en la misma misión al encontrarte con el Hércules. Dos ocupa la manguera izquierda. Apuntá a la derecha, dejá el gas cerca del **50 %** con E/Q o RT/LT y seguí las agujas con toques de A/D y W/S o con la palanca izquierda. Con la luz verde, mantené la posición durante **18 s** en total. Si te soltás, recuperá el centro y probá de nuevo. Conservás lo que cargaste. Cuando termine la carga y se encienda la luz roja, reducí con **Q o LT** hasta separarte y volvé al 50 %. Con **C o Y** podés ver la sonda desde cabina. [Video y guía](docs/gdd.html#reabastecimiento) · [Cómo reutilizarlo en otra misión](docs/campana.md#reabastecimiento-en-vuelo)

**Tab** o **X** en el mando alterna entre la reunión en 3D y los retratos sin fondo mientras hablan en el hangar. También funciona en pausa. [Compará las dos versiones y escuchá las voces](docs/personal.html). El tratamiento de radio se reserva para el vuelo.

**Para comparar los rostros**, abrí el [video del plan de Trueno](docs/figura-humana.html#dialogos) o alterná las [cinco poses de estudio](docs/figura-humana.html#rostros). La [guía de ajuste facial](docs/ia-personajes.md) explica cómo medir una cara y regenerar los modelos y los mapas. La IA se usa al preparar los modelos. Para jugar alcanza con Godot.

**Para revisar la caminata**, abrí [Marcha.tscn](tests/Marcha.tscn) con **F6**. **B** alterna entre poses y ciclo completo. **Espacio** pausa, **← →** avanza o retrocede y **L** cambia la velocidad a ¼×. [Antes y ahora · caminata y manos, 17 s](docs/estudio/personal/trueno-movimiento.mp4) · [Visor cuadro por cuadro](docs/figura-humana.html#marcha) · [Video de 8 s](docs/estudio/personal/trueno-marcha.mp4) · [Acciones de Blender y exportación](docs/personajes.md#banco-de-animación)

**Para probar el reparto**, abrí [Personal.tscn](tests/Personal.tscn) y pulsá **F6**. Con **2** ves la mesa y la carta, con **3** a los pilotos, con **4** a Operaciones y con **5** la pregunta del guía. Pulsá **S** para ir a la salida de la mesa. Desactivá «Reducir movimiento» para ver las animaciones. **Espacio** pausa y **V** compara los modelos con la primera prueba de MakeHuman. **0** intercambia a los pilotos y desplaza la mesa.

**Para ver el vestuario**, elegí **9** y pulsá **U** para acercarte al cuello y las hombreras del oficial. También podés [comparar los uniformes](docs/figura-humana.html#calce) y [ver los gestos en movimiento](docs/figura-humana.html#en-movimiento). Con **7** u **8** y después **U** podés revisar los pañuelos de los pilotos. **C** cambia el equipo y **R** vuelve al cuerpo entero. Arrastrá para girar la figura y usá la rueda para acercarte. [Cascos, mesa y rostro · antes y después](docs/figura-humana.html#utileria) · [Primera prueba de uniforme y pañuelos](docs/figura-humana.html#uniforme) · [Cuatro láminas](docs/figura-humana.html#vestuario) · [Armar otra salida con los mismos personajes](docs/personajes.md) · [Primeros uniformes](docs/personal.html#uniformes).

Además de la carga obligatoria, la guía de la derecha propone tres prácticas opcionales. Con los mandos predeterminados, tocá A o D hasta inclinarte unos 10° y soltá. Cuando Dos te pida más motor, llevá el gas al 60 % con E. Después de la carga, al abrirse el claro, bajá con W, soltá al ver el aviso de nivelación e intentá mantenerte entre 140 y 440 pies durante cinco segundos. Si llegás bajo y estable, dos planos exteriores abrevian el cruce. El parte registra qué pudiste hacer.

**Para atravesar las nubes**, después de soltar la manguera en Trueno, mantené **W** hasta que la guía te pida nivelar. Seguí el horizonte artificial mientras perdés de vista el agua. En **Polígono de vuelo → Entrar al polígono** los ves desde arriba, a 1.000 m. [Ver el descenso en Godot](docs/estudio/trueno-rev.mp4#t=58) · [Comparar el cielo](docs/gdd.html#nubes)

**Para probar al escolta**, empezá Trueno con asistencia y mantené D unos dos segundos. Soltá al completar el tonel y seguí derecho. El C-212 se abre, puede salir del encuadre y vuelve por la izquierda. En el rasante gana altura para cubrirte.

### Controles predeterminados

En la portada se ven los dos esquemas. Durante el vuelo, la ficha y las escenas, los símbolos siguen al último dispositivo que usaste. Los mandos PlayStation identificados muestran [los símbolos de sus botones](docs/estudio/mandos-playstation.webp). En mandos genéricos se usa la convención Xbox.

| Acción | Teclado | Mando tipo Xbox |
|---|---|---|
| Menú, elegir, volver | ↑ ↓, Enter, Esc | Cruceta, A, B |
| Hangar · Alternar modelos y retratos | Tab | X |
| Pausar o seguir una escena | Espacio | Y |
| Omitir una escena | Enter | A o Start |
| Bajar / subir el morro | W / S | Stick ↑ / ↓ |
| Inclinar y virar | A / D | Stick ← / → |
| Aumentar / reducir gas | E / Q | RT / LT |
| Responder a Torre en el tutorial | 1 / 2 | A / B |
| Observar el buque en las dos pasadas | Mantener Espacio | Mantener X |
| Soltar la carga en la primera pasada | B | LB |
| Ráfaga en la segunda pasada | F | RB |
| Cambiar vista | C | Y |
| Ayuda / pausa de campaña | H / Esc | Back / Start |

**Polígono de vuelo → Observación · Tutorial** conserva el entrenamiento de radio. Con **1** comunicás «Sin confirmar» y con **2** esperás a que abra el chubasco. Sostené el rumbo y la altura. Mantené **Espacio** para buscar las grúas en la [vista ampliada](docs/estudio/observacion-godot.jpg). Cuando se complete la observación, **2** informa «Mercante». En este ejercicio un impacto sobre el buque hace fallar la salida por fuego amigo.

**ELMA Formosa** · En la reconstrucción histórica el buque sigue a flote. Para inspeccionarlo sin volar, abrí [Formosa.tscn](tests/Formosa.tscn) con F6. Girá con las flechas, acercate con la rueda, hacé clic para probar daños y pulsá R para reponer el barco. [Modelo y controles](docs/formosa.md) · [Vista en Godot](docs/estudio/formosa.png) · [Daños simulados](docs/estudio/formosa-dano.png)

**Para probar las maniobras**, entrá al polígono. Con los mandos predeterminados, mantené **S** para hacer un rulo o **A / D** para dar una vuelta de alabeo. Para virar, tocá **A / D** y enseguida tirá con **S**. Probá con pulsaciones cortas antes de bajar al ras.

**Ajustes → Mandos asistidos** se aplica a las dos salidas y al polígono. Con ayuda, al soltar se nivelan las alas y la trayectoria de forma gradual. En manual, enderezá las alas con una corrección opuesta y vigilá la velocidad vertical en m/s. Ver [modelo de vuelo](docs/campana.md#modelo-de-vuelo).

**Polígono de vuelo → Entrar al polígono** abre el entrenamiento de combate arcade con carga ficticia. H o Back muestra los controles. Enter o Start reinicia. En ambas prácticas, Esc o mantener Back vuelve a la portada. El laboratorio original [Main.tscn](scenes/Main.tscn) queda disponible para las pruebas de regresión.

## Documentación

- [Índice del proyecto](docs/index.html) y [GDD v0.4](docs/gdd.html) con capturas, alcance y criterios para evaluar una publicación en Steam.
- [Guía de implementación](docs/campana.md) y [cómo armar otra secuencia](docs/campana.md#secuencias-y-radio) con diálogos, cámaras, retratos y prácticas.
- [Guion de Trueno](docs/guiones.html#m1), [ficha histórica](docs/misiones.html#m1) y [referencias fotográficas](docs/direccion.html#archivo-visual). La radio jugable es una dramatización con voces sintéticas de prueba.
- [Maqueta interactiva](docs/direccion.html#vuelo) y [video de 23 s](docs/estudio/trueno.mp4) con trayectoria dirigida. El [GDD del POC](docs/archive/gdd-poc.html) y el [diseño técnico inicial](docs/arquitectura.html) conservan el contexto anterior.

## Verificación

Ejecutá `bash tools/check.sh` desde la raíz. Usá Godot 4.8 en el PATH o definí `GODOT` con la ruta al ejecutable. La batería incluye compilación, capas, trazas de vuelo, interpolación, herramientas, [cambio de dispositivo y reasignación](tests/ControlsSmoke.tscn), combate, armamento por salida, misión de entrenamiento, campaña, [comparación entre los dos jets](tests/EtendardSmoke.tscn), [Sheffield de pista a pista](tests/SheffieldSmoke.tscn), escolta, nubes y pasada rasante.

El directorio `docs/` queda fuera de la importación por `.gdignore`. Los materiales de prueba seleccionados para el juego viven en `assets/`. Consultá la [procedencia y los créditos](docs/estudio/procedencia.md) antes de preparar una distribución.
