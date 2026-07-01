# Altitud Cero — Comparativa de Perspectivas (Prototipos A vs B)

> ⚠️ **Decisión tomada: se eligió el Prototipo B.** El GDD de producción canónico es
> [`03-GDD-B-Produccion.md`](03-GDD-B-Produccion.md) — esa es la fuente de verdad.
> Este documento y `01`/`02` quedan como registro histórico de la selección de perspectiva.

> Documento índice. Parte del GDD original **"Sky Strike 82: The Sea-Skimming Shadow"**
> (ver `old-docs/Sky Strike 82 GDD.pdf`). Mantiene intactos: ambientación, narrativa,
> personajes, pilares artísticos y el set de mecánicas. **Solo cambia la perspectiva.**

## El problema que estamos resolviendo

Todo el juego gira alrededor de **la altitud**:

- **Fuel-Radar Paradox** — volar bajo = invisible pero consume combustible; volar alto = eficiente pero te marca el radar.
- **Wave-Skimmer Overdrive (Zero-Alt)** — premio por mantener altitud mínima.
- **"El horizonte es una sentencia de muerte"** — el techo de radar es un límite vertical mortal.

En **Top-Down (vista cenital) la altitud no tiene eje en pantalla**: el jugador la lee en una
barra de UI en vez de *verla*. Eso convierte la mecánica más importante del juego en un número
abstracto. Las dos opciones de abajo hacen la altitud **100% visual**.

## Resumen de las dos apuestas

| | **Opción A — Lateral (Side-Scroll)** | **Opción B — Isométrica / 3·4** |
| :-- | :-- | :-- |
| Referentes | Silkworm, Choplifter, R-Type | Desert Strike, Jungle Strike |
| Cómo se lee la altitud | **Posición Y en pantalla** (literal) | **Sombra sobre el agua + escala del sprite** |
| Techo de radar | Línea horizontal en la parte superior | Anillo/altura límite + intensidad de barra |
| Movimiento | 2 ejes, scroll forzado hacia un lado | Libre / 8 direcciones, cámara que sigue |
| Sensación táctica de barcos | "Carril" — objetivos al frente | **Posicionamiento espacial** alrededor tuyo |
| Fidelidad al "feel" original | Media (se vuelve shmup horizontal) | **Alta** (conserva el control táctico cenital) |
| Costo de arte | **Bajo** (perfiles 2D, 1 ángulo) | Alto (sprites iso, sombras, escalado) |
| Costo de controls mobile | **Bajo** (sube/baja + dispara) | Medio (dirección + acelerador + altitud) |
| Riesgo principal | Pierde profundidad táctica | Altitud menos precisa de leer; más arte |

## Qué debe validar cada prototipo

- **Prototipo A** → ¿La altitud-como-eje-Y se siente tan buena e intuitiva como creemos?
  ¿El "techo de radar" como línea genera la tensión del "horizonte mortal"?
- **Prototipo B** → ¿La sombra + escala comunican la altitud con suficiente precisión para que el
  Fuel-Radar Paradox sea jugable? ¿Se conserva la fantasía de "cabina" + control táctico?

Detalle completo en:

- [`01-GDD-A-Lateral.md`](01-GDD-A-Lateral.md)
- [`02-GDD-B-Isometrica.md`](02-GDD-B-Isometrica.md)
