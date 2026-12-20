# Altitud Cero

Juego de vuelo y combate aéreo en el Atlántico Sur en 1982. Primera salida de campaña para PC en **Godot 4.6.3, Forward+ y GDScript**.

[**Trueno · Del hangar a los mandos · 49 s con sonido**](docs/estudio/plan-godot.mp4) · [Plan de vuelo](docs/gdd.html#m1) · [Guion y 24 tomas](docs/guiones.html#m1)

[A-4B en detalle · 16 s](docs/estudio/detalle-godot.mp4) · [Comparar los acabados](docs/gdd.html#acabados) · [Vuelo en formación · 13 s](docs/estudio/escolta-godot.mp4) · [Maniobras en Godot · 23 s](docs/estudio/vuelo-godot.mp4) · [Portada en 3D](docs/estudio/godot-portada.png) · [Vuelo y radio](docs/estudio/godot-trueno.png) · [Polígono](docs/estudio/godot-poligono.png)

## Jugar

Abrí `project.godot` en Godot, esperá la importación y ejecutá con **F5**. La entrada es [Campaign.tscn](scenes/Campaign.tscn). Los modelos y sonidos ya están incluidos.

**Polígono de vuelo → Pasada rasante · 5 m** te deja a unos 350 nudos sobre el mar, sin blancos. Con mandos asistidos, soltá la palanca para mantener el rasante. Cambiá de cámara con C o Y. H o Back oculta y recupera los instrumentos. Enter o Start repite la pasada. [Video con sonido · 16 s](docs/estudio/rasante-godot.mp4) · [Comparar el oleaje](docs/gdd.html#oleaje)

**Para probar el impacto**, en la pasada rasante mantené **W** con los controles predeterminados. El avión se rompe al tocar una ola. La cámara se aleja durante 2,8 s y después volvés a volar. Enter o Start adelanta el reinicio. [Ver el descenso, el spray y el choque · 10 s con sonido](docs/estudio/impacto-godot.mp4)

**Iniciar misión → Ver el plan y volar** abre *Trueno* en el hangar de Río Gallegos. El plan dura unos 35 s. Operaciones y los dos pilotos se reúnen alrededor de la carta. En el aire, las caras de quienes hablan por radio llevan un filtro de cinta VHS. **Ir directo al vuelo** y los reintentos arrancan en el aire. Calculá unos tres minutos para la salida completa.

**Tab** o **X** en el mando alterna entre la reunión en 3D y los retratos sin fondo mientras hablan en el hangar. También funciona en pausa. [Compará las dos versiones y escuchá las voces](docs/personal.html). El tratamiento de radio se reserva para el vuelo.

**Para comparar los uniformes**, abrí [Personal.tscn](tests/Personal.tscn) y pulsá **F6**. Arranca en el plano de los pilotos con la ropa de campaña. **Espacio** pausa y **V** alterna la ropa de los modelos 3D. **3** muestra a los pilotos y **4** a Operaciones. También podés [comparar seis pares de capturas](docs/personal.html#uniformes) sin abrir Godot.

La guía de la derecha propone tres prácticas opcionales. Con los mandos predeterminados, tocá A o D hasta inclinarte unos 10° y soltá. Cuando Dos te pida más motor, llevá el gas al 60 % con E. Al abrirse el claro, bajá con W, soltá al ver el aviso de nivelación e intentá mantenerte entre 140 y 440 pies durante cinco segundos. Si llegás bajo y estable, dos planos exteriores abrevian el cruce. El parte registra qué pudiste hacer.

**Para atravesar las nubes**, volá derecho unos cuatro segundos en Trueno y mantené **S** con los mandos predeterminados. Arrancás a 300 m, debajo de los bancos. En **Polígono de vuelo → Entrar al polígono** los ves desde arriba, a 1.000 m. [Ver el cruce en Godot](docs/estudio/vuelo-godot.mp4#t=4) · [Comparar el cielo](docs/gdd.html#nubes)

**Para probar al escolta**, empezá Trueno con asistencia y mantené D unos dos segundos. Soltá al completar el tonel y seguí derecho. El C-212 se abre, puede salir del encuadre y vuelve por la izquierda. Durante el reconocimiento vuela más alto para cubrirte.

| Acción | Teclado | Mando tipo Xbox |
|---|---|---|
| Menú, elegir, volver | ↑ ↓, Enter, Esc | Cruceta, A, B |
| Hangar · Alternar modelos y retratos | Tab | X |
| Pausar o seguir una escena | Espacio | Y |
| Omitir una escena | Enter | A o Start |
| Bajar / subir el morro | W / S | Stick ↑ / ↓ |
| Inclinar y virar | A / D | Stick ← / → |
| Aumentar / reducir gas | E / Q | RT / LT |
| Responder a Torre | 1 / 2 | A / B |
| Observar el buque al esperar | Mantener Espacio | Mantener X |
| Cañón en Trueno · fuego prohibido | F | RB |
| Cambiar vista | C | Y |
| Ayuda / pausa de campaña | H / Esc | Back / Start |

Cuando Torre te pida el informe, **1** comunica «Sin confirmar» y **2** espera a que abra el chubasco. Si esperás, mantené el rumbo y la altura. Con **Espacio** podés buscar las grúas en la [vista ampliada](docs/estudio/observacion-godot.jpg) mientras seguís volando. Cuando se complete la observación, **2** informa «Mercante». En ambos casos, subí y seguí la guía de rumbo hasta reunirte con la sección. Si pasás de largo sin responder, el informe queda pendiente.

**ELMA Formosa** · En Trueno, el primer impacto contra el mercante hace fallar la misión por fuego amigo. Para inspeccionarlo sin volar, abrí [Formosa.tscn](tests/Formosa.tscn) con F6. Girá con las flechas, acercate con la rueda, hacé clic para probar daños y pulsá R para reponer el barco. [Modelo y controles](docs/formosa.md) · [Vista en Godot](docs/estudio/formosa.png) · [Daños simulados](docs/estudio/formosa-dano.png)

**Para probar las maniobras**, entrá al polígono. Con los mandos predeterminados, mantené **S** para hacer un rulo o **A / D** para dar una vuelta de alabeo. Para virar, tocá **A / D** y enseguida tirá con **S**. Probá con pulsaciones cortas antes de bajar al ras.

**Ajustes → Mandos asistidos** se aplica tanto a Trueno como al polígono. Con ayuda, al soltar se nivelan las alas y la trayectoria de forma gradual. En manual, enderezá las alas con una corrección opuesta y vigilá la velocidad vertical en m/s. Ver [modelo de vuelo](docs/campana.md#modelo-de-vuelo).

**Polígono de vuelo → Entrar al polígono** abre el entrenamiento de combate arcade con carga ficticia. H o Back muestra los controles. Enter o Start reinicia. En ambas prácticas, Esc o mantener Back vuelve a la portada. El laboratorio original [Main.tscn](scenes/Main.tscn) queda disponible para las pruebas de regresión.

## Documentación

- [Índice del proyecto](docs/index.html) y [GDD v0.4](docs/gdd.html) con capturas, alcance y criterios para evaluar una publicación en Steam.
- [Guía de implementación](docs/campana.md) y [cómo armar otra secuencia](docs/campana.md#secuencias-y-radio) con diálogos, cámaras, retratos y prácticas.
- [Guion de Trueno](docs/guiones.html#m1), [ficha histórica](docs/misiones.html#m1) y [referencias fotográficas](docs/direccion.html#archivo-visual). La radio jugable es una dramatización con voces sintéticas de prueba.
- [Maqueta interactiva](docs/direccion.html#vuelo) y [video de 23 s](docs/estudio/trueno.mp4) con trayectoria dirigida. El [GDD del POC](docs/archive/gdd-poc.html) y el [diseño técnico inicial](docs/arquitectura.html) conservan el contexto anterior.

## Verificación

Ejecutá `bash tools/check.sh` desde la raíz. Usá Godot 4.6.3 en el PATH o definí `GODOT` con la ruta al ejecutable. La batería incluye compilación, capas, trazas de vuelo, interpolación, herramientas, combate, misión de entrenamiento, campaña, respuesta del A-4B, escolta, nubes y pasada rasante.

El directorio `docs/` queda fuera de la importación por `.gdignore`. Los materiales de prueba seleccionados para el juego viven en `assets/`. Consultá la [procedencia y los créditos](docs/estudio/procedencia.md) antes de preparar una distribución.
