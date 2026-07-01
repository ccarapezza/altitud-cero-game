# GDD — Prototipo B: Perspectiva Isométrica / 3·4 (estilo Desert Strike)

> **Altitud Cero** · variante de perspectiva del GDD original *Sky Strike 82*.
> Referentes de cámara: **Desert Strike**, **Jungle Strike**, **Urban Strike** (EA).
> Lo único que cambia respecto al GDD original es la **perspectiva** y todo lo que se deriva de
> ella (cámara, controles, lectura de altitud, estructura de misión). Ambientación, narrativa,
> personajes y pilares de arte se mantienen.

---

## 1. Concepto de la perspectiva

El mundo se ve con una **vista aérea inclinada (3·4 / isométrica)**. La cámara sigue al avión, que
se mueve libremente sobre el océano. Es la perspectiva que **más conserva el "feel" táctico
original** (vista cenital) pero **resolviendo la altitud** con dos señales visuales clásicas:

1. **La sombra sobre el agua.** Pegada al avión = vuelo bajo (Zero-Alt). Separada/desplazada =
   vuelo alto. Es el truco que Desert Strike usó exactamente para este problema.
2. **El escalado del sprite.** Más grande = más bajo/cerca; más chico = más alto.

A esto se suma el **wake de espuma** que solo aparece cuando estás realmente a ras de agua.

```
   alto:  ✈            bajo (Zero-Alt):   ✈
           ·  ← sombra                    ▔  ← sombra pegada + estela de espuma
         (sombra lejos del avión)        ~~~~~~~~
```

---

## 2. Cómo se traduce cada mecánica

| Mecánica (original) | En vista isométrica / 3·4 |
| :-- | :-- |
| **Sea-Skimming / Zero-Alt** | Acelerador de altitud al mínimo: la **sombra se pega** al casco, el sprite crece y aparece la **estela de espuma**. Triple señal redundante = legible. |
| **Fuel-Radar Paradox** | La altitud es un **valor continuo** que controlás (subir/bajar). Bajo = radar mínimo, `1.5×` fuel; alto = eficiente pero la barra de radar sube y entra el lock. |
| **Techo de radar / "el horizonte es muerte"** | Altura límite: al superar cierta altitud (sombra muy separada), la barra de radar se dispara y aparece el aviso de lock. Menos literal que en lateral, pero apoyado por UI. |
| **Wave-Skimmer Overdrive** | Mantener sombra-pegada N segundos lo activa. Glow + spray. Cualquier ganancia de altitud lo cancela (la sombra se separa = feedback). |
| **EMCON / Passive Mode** | Toggle. HUD verde fósforo atenuado, glow del motor baja. Los misiles guiados pierden el lock; al estar en vista 3·4 **se ve cómo se desvían en el plano** alrededor tuyo. |
| **Exocet Precision Strike** | **Lock-on de un buque elegido** entre los que tenés alrededor y lanzamiento dirigido. El posicionamiento (ángulo de aproximación, distancia) importa → decisión táctica real. |
| **Sea Dart / AA enemigo** | Los buques te baten desde su posición en el plano; podés **rodearlos**, usar su ángulo muerto, o bajar para salir de su envolvente. Posicionamiento 360°. |

---

## 3. Cámara y controles (mobile)

- **Cámara:** isométrica/3·4 que **sigue al avión** con leve adelanto en la dirección de vuelo.
  Sombras proyectadas sobre el mar y escalado de sprites para vender la altura.
- **Controles:**
  - **Joystick/drag** virtual: dirección de vuelo (movimiento libre u 8 direcciones).
  - **Acelerador de altitud:** botones subir/bajar, o un slider lateral (gesto vertical).
  - Botón **disparo**, botón **EMCON**, botón **Exocet** (lock + launch).
- Más rico que la Opción A, pero hay que cuidar que no se vuelva engorroso en pantalla táctil.

---

## 4. Estructura de misión

- Aprovecha el molde **"recolectar y golpear" de Desert Strike**: mapas más abiertos donde
  navegás entre objetivos (destructores del piquete, radares, lanchas) administrando **fuel,
  munición de cañón y stock limitado de Exocet**.
- El jugador elige rutas y ángulos de aproximación: rodear el piquete a baja cota en EMCON,
  emerger para el ataque, volver a desaparecer.
- **Climax:** llegar a la "Red Zone" del **HMS Invincible** sorteando los Type 42 que lo escoltan;
  primar el seeker en Zero-Alt y lanzar desde el ángulo y distancia correctos.
- Permite recompensas históricas y posicionamiento más fiel a la fantasía de "control del espacio
  de batalla" del GDD original.

---

## 5. Ventajas / Riesgos

**Ventajas**
- **Conserva la fantasía original** mejor que A: cabina + control táctico espacial 360° alrededor
  de los barcos, ahora *con* la altitud resuelta.
- La sombra es una solución probada (Desert Strike) y muy "leíble".
- Estructura de misión más rica (gestión de recursos + ruta), alineada con el pilar "tactical depth".

**Riesgos / lo que se pierde**
- **Más costo de arte:** sprites/ángulos isométricos, sistema de sombras proyectadas y escalado.
- La altitud es **menos precisa de leer** que el eje-Y literal de la Opción A; depende de afinar
  la sombra + escala + UI de apoyo para que el Fuel-Radar Paradox sea fino y justo.
- **Controles mobile más complejos** (dirección + altitud + acciones) → más riesgo de fricción.

---

## 6. Alcance del prototipo (qué validar)

1. **Sistema de sombra + escalado:** ¿comunican la altitud con precisión suficiente para jugar el
   Fuel-Radar Paradox? (la pregunta más importante de esta opción).
2. **Movimiento libre + acelerador de altitud** con estela de espuma en Zero-Alt.
3. **Posicionamiento contra 2-3 buques** que disparan desde su posición (rodear / ángulo muerto).
4. **Loop completo:** EMCON para infiltrarse → primar seeker en Zero-Alt → lock-on + Exocet → impacto.
5. *Métrica de éxito:* que un tester controle su altitud con confianza **solo mirando la sombra**,
   sin depender de la barra de UI.
