# Altitud Cero — el juego

Combate aéreo arcade en 3D · Guerra de Malvinas (1982) · **Godot 4.6 · Forward+ · desktop-first**.

> Este es el **proyecto del juego real**. Los **prototipos** (A lateral / B iso / C full-3D) viven
> aparte en `../altitud-cero` como archivo de referencia jugable — no se tocan.

## Documentación (la biblia de diseño)

- **GDD-C** (vivo, online): Claude Design — y copia offline en [`docs/GDD-C.html`](docs/GDD-C.html).
- **Moodboard**: [`docs/moodboard/Moodboard.html`](docs/moodboard/Moodboard.html) (35 refs reales).
- **Historia de decisiones**: `docs/00..03-*.md`.

## Estructura

```
scenes/        escenas del juego (Main.tscn = entrada)
src/
  autoload/    GameState, EventBus (singletons)
  player/      avión del jugador (vuelo, armas)
  world/       océano, cámaras, ambiente
  enemies/     buques, Sea Harrier, AA
  weapons/     cañón, bomba, Exocet, proyectiles
  ui/          HUD de combate, menús
  states/      máquinas de estado (misión en 3 actos, IA)
data/          Resources .tres (aviones, misiones, armas) — data-driven
assets/        models / textures / audio / fonts
```

Convenciones y patrones: skill **`game-design-patterns`**. Workflow de correr/verificar:
skill **`godot-dev`**. Afinar el feel: skill **`tune-mechanic`**.

## Correr

- Binario: `~/Downloads/godot/Godot_v4.6.3-stable_linux.x86_64`
- Editor: abrir esta carpeta. Chequeo headless:
  `<bin> --headless --path . res://scenes/Main.tscn --quit-after 60`

## Estado / próximos pasos

1. **Vertical slice = feel sandbox**: avión + océano + cámara chase. Hacer que **volar enganche** antes que nada (mecánica #1 del loop `tune-mechanic`).
2. Triángulo agua↔fuel↔radar → combate → estructura 3 actos → contenido (Misión 1: San Carlos).
