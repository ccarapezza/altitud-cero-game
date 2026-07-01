# GDD — Prototipo A: Perspectiva Lateral (Side-Scrolling)

> **Altitud Cero** · variante de perspectiva del GDD original *Sky Strike 82*.
> Referentes de cámara: **Silkworm**, **Choplifter**, **R-Type**, **Wings of Fury**.
> Lo único que cambia respecto al GDD original es la **perspectiva** y todo lo que se deriva
> de ella (cámara, controles, layout de combate, level design). Ambientación, narrativa,
> personajes y pilares de arte se mantienen.

---

## 1. Concepto de la perspectiva

El mundo se ve **de perfil**. El avión vuela hacia la derecha con scroll lateral; el océano
ocupa la franja inferior y el cielo (con su techo de radar) la superior.

**La idea clave:** la **altitud es el eje Y de la pantalla**. No hay nada que aprender, nada que
leer en una barra: si el avión está abajo, está a ras del agua; si sube, está alto. La gestión de
altitud —el corazón del juego— pasa a ser instantánea y puramente visual.

```
  ─────────────────────────  ← TECHO DE RADAR (cruzarlo = lock garantizado)
  cielo / nubes (parallax)
        ✈  ← alto: eficiente en fuel, pero el radar te ve
                 ✈  ← media
  ~~~~~~~~~~~~~~ ✈ ~~~~~~~~  ← ZERO-ALT: estela de espuma + spray, invisible
  ███ destructor ███   ▟▙ portaaviones ███  (objetivos perfilados sobre el mar)
```

---

## 2. Cómo se traduce cada mecánica

| Mecánica (original) | En vista lateral |
| :-- | :-- |
| **Sea-Skimming / Zero-Alt** | Volar pegado a la línea de agua (parte baja de pantalla). Se dispara **estela de espuma + spray** bajo las alas. Lectura inmediata. |
| **Fuel-Radar Paradox** | El eje Y *es* el trade-off: **abajo** = barra de radar mínima pero `1.5×` consumo; **arriba** = fuel eficiente pero la barra sube y entra el lock. |
| **Techo de radar / "el horizonte es muerte"** | **Una línea horizontal** en la parte alta de la pantalla. Acercarse la hace parpadear (alerta); cruzarla = lock inmediato. El límite mortal ahora es *literal y visible*. |
| **Wave-Skimmer Overdrive** | Se activa al mantener la franja de agua N segundos. Glow del motor + partículas. Cualquier subida (movimiento hacia arriba en Y) lo cancela — refuerzo visual perfecto. |
| **EMCON / Passive Mode** | Toggle. El HUD verde fósforo se atenúa, el glow del motor baja. Los misiles guiados pierden el lock y siguen trayectoria recta — **se ve cómo pasan de largo** en el plano lateral. |
| **Exocet Precision Strike** | El Exocet es un misil **sea-skimming**: se lanza hacia adelante y vuela rasante sobre el agua hasta el buque. Perfil icónico e históricamente fiel. El "priming" exige mantener Zero-Alt. |
| **Sea Dart / AA enemigo** | Los buques disparan **hacia arriba**: misiles que suben, cortinas de flak. Volar bajo te mete bajo el alcance mínimo de varios sistemas → recompensa espacial clara. |

---

## 3. Cámara y controles (mobile)

- **Cámara:** lateral con scroll automático suave hacia la derecha (o "on-rails" por tramos).
  Ligero parallax multicapa (nubes, mar lejano, oleaje cercano) para dar profundidad.
- **Controles (simples, una mano):**
  - Zona izquierda: **subir / bajar** (eje Y = altitud). Opcional: leve adelantar/frenar en X.
  - Botón de **disparo** (o autofire).
  - Botón **EMCON** (toggle).
  - Botón **Exocet** (cuando el seeker está primado).
- El gesto físico de "deslizar el pulgar hacia abajo para rasar el agua" mapea 1:1 con la fantasía.

---

## 4. Level design

- Niveles como **corredores horizontales**: el jugador penetra la línea de piquetes (destructores
  Type 42) avanzando hacia el portaaviones al final del tramo.
- Capas de amenaza colocadas en altura: flak baja, misiles que suben, drones/aviones enemigos
  que entran desde la derecha a distintas alturas → obligan a "bailar" en el eje Y.
- **Climax:** el HMS Invincible como **silueta-jefe gigante** al fondo del nivel; la ventana de
  lanzamiento del Exocet exige bajar a Zero-Alt y mantenerlo bajo fuego.
- Eventos de ambiente (bancos de niebla, "sea smoke") que tapan parte de la pantalla y premian
  el vuelo bajo memorizado.

---

## 5. Ventajas / Riesgos

**Ventajas**
- Altitud **totalmente intuitiva** sin tutorial: es dónde está el avión en pantalla.
- Costo de arte bajo: **un solo ángulo**, perfiles 2D limpios (encaja con el pixel art "Tactical Retro").
- Controles mobile mínimos; muy "easy to play".
- El "techo de radar" como línea es una de las imágenes más fuertes que puede tener el juego.

**Riesgos / lo que se pierde**
- Se acerca al **shmup horizontal clásico**: se pierde el posicionamiento táctico 360° alrededor
  de los barcos. Los objetivos quedan "al frente", más en carril.
- Menos sensación de "cabina" / inmersión espacial que la Opción B.
- El profiling lateral limita maniobras de aproximación variadas a un mismo buque.

---

## 6. Alcance del prototipo (qué validar)

1. **Núcleo de altitud:** subir/bajar con estela de espuma en Zero-Alt y consumo de fuel acelerado.
2. **Techo de radar visible** + barra que sube al acercarse → genera el "miedo al horizonte".
3. **Un tramo** con 2-3 destructores disparando hacia arriba y un buque final.
4. **Loop completo:** primar seeker en Zero-Alt → lanzar Exocet rasante → impacto.
5. *Métrica de éxito:* que un tester entienda la gestión de altitud **sin explicación**.
