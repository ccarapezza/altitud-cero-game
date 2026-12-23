# ELMA Formosa en Trueno

[Galería en el GDD](gdd.html#formosa) · [Vista en Godot](estudio/formosa.png) · [Puente y chimenea](estudio/formosa-puente.png) · [Proa](estudio/formosa-proa.png) · [Hélice](estudio/formosa-helice.png) · [Daños simulados](estudio/formosa-dano.png) · [Escena de inspección](../tests/Formosa.tscn)

La [reconstrucción de Trueno](campana.md#dos-pasadas-y-regreso) usa la carga del 1 de mayo. B o LB permite soltar en la primera pasada y F o RB permite una ráfaga en la segunda. Con Espacio o X se distingue la cubierta. Los contactos se registran sin interrumpir el vuelo. El buque sigue a flote hasta el regreso, incluso si lo alcanza el jugador. El resultado histórico se presenta por separado.

En **Polígono de vuelo → Observación**, el primer impacto en el Formosa cierra el informe con el resultado de fuego amigo, incluso durante el regreso. Un disparo que pasa de largo permite continuar. La ráfaga puede seguir hasta 0,95 s antes del cambio de cámara. Si se destruye el buque o el avión toca el agua, la cámara cambia antes. Si solo hay averías, el parte aparece a partir de los cuatro segundos del primer impacto, una vez que ya no quedan proyectiles que puedan acercarse al barco. La toma exterior permite ver la avería o el hundimiento. El parte conserva el tiempo y la reserva del primer impacto.

## Inspección con F6

Abrí `tests/Formosa.tscn` y pulsá F6. B encuadra el puente, P la proa y H la hélice. La vista de la hélice oculta el mar durante la inspección. Repetí la tecla para volver a la vista general. Las flechas giran la cámara, la rueda cambia la distancia y el clic izquierdo simula un impacto en el punto señalado. Probá dos clics en una misma sección para ver el incendio. Con cinco impactos en total empieza el hundimiento. R repone el modelo. En esta escena podés probar el daño sin alterar la campaña.

## Del disparo al parte del tutorial

1. El [tutorial de observación](../data/campaign/observacion.tres) asigna la escena a `MissionDef.vessel` y la carga de [observación](../data/weapons/observacion.tres) a `MissionDef.loadout`. [CampaignController](../src/sim/control/campaign_controller.gd) lee la acción `campaign_cannon`. El polígono mantiene `fire_cannon`.
2. [CampaignRun](../src/campaign/campaign_run.gd) recibe los disparos de [Armament](../src/weapons/armament.gd) y crea un [Projectile](../src/combat/projectile.gd) por cañón. El proyectil comprueba el segmento recorrido en cada paso de física hasta el contacto con la superficie de las olas. El primer triángulo que cruza determina el punto de impacto.
3. La señal `struck` llama a `Sortie.hit_merchant()`. El [director de la salida](../src/mission/sortie.gd) fija el resultado `fuego_amigo` y emite `EventBus.mission_failed` una vez. La simulación del daño continúa durante la toma exterior.
4. Al terminar la toma, `CampaignRun` agrega el indicador `sunk` al resultado. [CampaignMenu](../src/campaign/campaign_menu.gd) elige el [texto del parte](guiones.html#parte-observacion). Reintentar crea otro barco intacto.

### Ajustes de juego

| Recurso | Parámetro | Valor y efecto |
|---|---|---|
| [Ajustes del A-4B](../data/weapons/a4b.tres) | `cannon_cd` y `cannon_damage` | Intervalo de juego de 0,08 s entre pares. Cada proyectil aporta 0,25 puntos. El polígono clásico conserva sus propios ajustes. |
| [Formosa](../data/ships/formosa.tres) | `break_at` | 2 puntos en una misma zona provocan incendio y desprendimiento de equipo cercano. El primer impacto en cada zona genera humo. |
| Formosa | `strength` | 5 puntos en total activan la destrucción y los incendios restantes. El daño puede concentrarse en una sola zona. |
| Formosa | `sink_seconds` y `sink_depth_m` | La inmersión dura 7 s y desplaza el modelo 42 m hacia abajo. |

Para cambiar la cadencia o el daño solo en campaña, duplicá el recurso de combate y asigná la copia a `tuning` en el [perfil de carga](campana.md#armamento-por-salida). Para ajustar la resistencia del barco, editá el perfil del Formosa.

## Referencias y límites

La [ficha de HISTARMAR](https://www.histarmar.com.ar/archivo/BuquesMercantes/Marina%20Mercante%20Argentina/Carga/Formosa-3.htm) identifica al carguero Santa Fe 77 por su IMO 7407623. Se tomaron 159 m de eslora, 22,84 m de manga, cinco bodegas y cuatro grúas. El [perfil lateral](https://www.histarmar.com.ar/archivo/BuquesMercantes/Marina%20Mercante%20Argentina/Carga/Formosa-3-dib.jpg) orientó la posición de la superestructura y los dos pares de grúas. [El archivo del Apostadero](https://aposmalvinas.com.ar/ftfmsh02.htm) reúne fotos de abril y mayo de 1982. No se distribuyen imágenes de terceros con el modelo.

La [maqueta del Formosa del Ministerio de Economía](https://www.argentina.gob.ar/sites/default/files/elma_nota_3.jpg) sirvió de referencia para las tapas grises de bodega, las terrazas blancas del puente y la chimenea integrada junto a la timonera. La insignia está simplificada.

La cubierta comparte el rojo naval del fondo del casco. Las tapas y barandas son grises. El castillo tiene un escalón de 2,5 m y el nombre va sobre cada ancla. La altura del escalón, la hélice de cuatro palas, las secciones del casco, el calado durante el regreso, las plumas auxiliares, las inscripciones y los colores son aproximaciones. La resistencia, los efectos y el ritmo de inundación son decisiones de juego. El [relato del capitán](https://fundacionmalvinas.org/1-de-mayo/) documenta el incidente histórico. El buque sobrevivió.

## Producción y reutilización

- Con NumPy instalado, `python3 tools/formosa.py` genera únicamente `assets/models/formosa.glb`. Comparte el escritor glTF de `tools/modelos.py`. El GLB anterior queda como referencia. Godot genera niveles de detalle al importar.
- `python3 tools/canon.py` sintetiza el disparo sin bibliotecas externas. La toma exterior reutiliza el audio de impacto del proyecto.
- [Formosa.tscn](../scenes/ships/Formosa.tscn) contiene un nodo Modelo con piezas en metros y origen común. La proa apunta a +X y la flotación está en Y=0. El material combina color de vértice, rugosidad, óxido y una marca por zona. Para otro modelo mantené las mallas como hijas directas con transformación identidad. Las piezas desprendibles se reconocen por los prefijos Grua y Palo, o el nombre Antenas.
- [DamageableShip](../src/ships/ship.gd) recibe segmentos globales mediante `hit_segment`. Comprueba los triángulos del nivel más detallado y acumula daño en popa, centro y proa. Los efectos se habilitan al cruzar umbrales. La escora depende del costado alcanzado y el asiento de la distribución longitudinal. La inundación es una animación paramétrica a 120 Hz. No hay simulación hidráulica por compartimentos.
- [El perfil](../data/ships/formosa.tres) determina la resistencia, el umbral de desprendimiento y el tiempo y profundidad de hundimiento. La señal local `struck` indica la zona y el punto en metros. `EventBus.ship_destroyed` se emite al perder el buque y `sunk` al terminar la inmersión. La regla de fuego amigo pertenece a Trueno, fuera del modelo. El mercante queda fuera del grupo de enemigos y carece de artillería.
## Verificación

[FormosaSmoke](../tests/campaign/formosa_smoke.gd) comprueba huecos entre grúas, fallo tras el informe, reintento, disparo en vuelo, hundimiento y emisión única del resultado. Se incluye en `bash tools/check.sh`. Para repetir las capturas con pantalla ejecutá `godot --path . --resolution 1280x720 --fixed-fps 30 res://tests/Formosa.tscn -- --capture`.

Desde la raíz, con Godot en el PATH y los recursos importados, ejecutá las dos pruebas por separado.

```sh
godot --headless --fixed-fps 60 --quit-after 200000 res://tests/FormosaSmoke.tscn
godot --headless --fixed-fps 30 --quit-after 200000 res://tests/CampaignSmoke.tscn
```

Comprobá que cada prueba imprima su resumen con `0 fallo(s)`. El límite de cuadros deja tiempo para cerrar el audio en equipos rápidos. La batería completa se ejecuta con `bash tools/check.sh`.

Con Godot 4.6.3 en Linux, la versión de referencia del proyecto, pasaron los once bloques de `tools/check.sh` en una copia limpia del PR #1. Las trazas originales `flameout` y `overdrive` quedaron dentro de tolerancia. También se revisaron el buque intacto y los daños en la escena de inspección con Forward+.

En la revisión de `6fa3f4d` con Godot 4.7 en macOS, ambas pruebas de campaña pasaron en una copia limpia tras repetir la importación con `godot --headless --single-threaded-scene --import --path .`. La batería general detectó diferencias en las trazas `flameout` y `overdrive` que también se reprodujeron en la base `1176052`. Se conservaron las trazas originales.
