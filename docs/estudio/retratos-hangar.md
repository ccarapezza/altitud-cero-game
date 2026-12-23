# Retratos de la reunión de Trueno

La [hoja actual de Operaciones](../../assets/textures/hangar/oficial.png) se genera en Godot con el [modelo del oficial](../../assets/models/tripulacion/jefe.glb). Después de reimportar los modelos y materiales, ejecutá [Silueta.tscn](../../tools/Silueta.tscn) con F6. Se guardan cuatro celdas transparentes de 576 × 576 píxeles en orden de lectura, con la boca en reposo, entreabierta, abierta y un parpadeo. [Así se ve en el hangar con Tab](personal/trueno-silueta.jpg).

## Retratos originales

Se usó la herramienta integrada ImageGen para editar la [hoja de rostros ficticios del proyecto](../../assets/textures/personal.png) con el fondo transparente activado. El resultado de cada llamada se conservó con su canal alfa en `assets/textures/hangar/`. La [presentación en Godot](../../shaders/retrato_hangar.gdshader) conserva el contorno y usa las expresiones de la hoja para la boca y los párpados.

## Instrucción común

Cada llamada reemplazó la línea `SUBJECT` por la descripción del personaje correspondiente.

```text
Use case: identity-preserve. Edit the attached texture of fictional original game characters into a square transparent 2x2 four-frame dialogue sprite sheet OF JUST ONE MAN, repeated in all four quadrants with locked pose, clothes, exact scale and lighting. Reference image one is the source for the facial identity.
SUBJECT
Every cell is a complete, isolated, realistic character cutout of this same person seen in a slight three-quarter view, looking about 20 degrees toward viewer RIGHT, lit by soft daylight from the right of the image, subtle warm edge light from left. 1982 color 35mm still, crisp natural muted colors, sober cinematic realism. No helmet, no mask, no headset, no objects, no hands, no text.
Strict layout: EXACT 2 by 2 equal square cells. Align eyes and mouths identically in each quadrant. Each frame shows entire hair, head, neck and both shoulders down to upper chest, with space above the hair and between all silhouettes. Shoulders fit inside their own square with a transparent gap on BOTH sides. Each figure ends on a straight horizontal crop at the bottom of its cell. No lines, frames, photos or scenery. Transparent alpha background around each man.
Top left: eyes open, mouth closed at rest. Top right: eyes open, lips slightly parted, relaxed syllable. Bottom left: eyes open, mouth more open mid speech for a vowel, small glimpse of teeth, not shouting. Bottom right: both eyelids fully shut in a blink, lips closed. No other changes between frames. All 4 cells show the one identical character.
```

## [Primera versión de Operaciones](../../assets/textures/hangar/jefe.png)

```text
Edit only the top-left character, the 46-year-old Argentinian operations officer with short neatly combed back salt-and-pepper hair, receding temples, dark chevron mustache, weathered face and heavy eyebrows. His dark brown weathered leather flight jacket has a folded collar, brass zipper, simple small gold pilot wings and a dark wool underlayer. Small pale blue white pale blue Argentina flag on upper sleeve. He is stern, talking quietly with concern to his pilots.
```

## [Trueno](../../assets/textures/hangar/uno.png)

```text
Edit only the top-right face, the Argentine flight lead aged 32, thick dark brown wavy side-parted hair, sharp nose, clean shaven, long narrower face with dark eyes, angular jaw. Wearing a 1982 olive green cloth flight suit with open collar over a dark thermal undershirt, khaki canvas harness straps and brass hardware, gold pilot wings on chest. Small pale blue white pale blue Argentina flag on upper sleeve. Focused and speaking thoughtfully.
```

## [Dos](../../assets/textures/hangar/dos.png)

```text
Edit only the lower-left face, a young Argentine wingman aged 25, short very dark curly hair, youthful dark eyes, handsome Roman nose, narrow trim dark mustache as in the reference. Wearing a 1982 dark sage green cloth flight suit with open collar over a dark thermal undershirt, khaki canvas harness straps, brass hardware, gold pilot wings on chest. Small pale blue white pale blue Argentina flag on upper sleeve. His expression is young and alert, answering calmly.
```
