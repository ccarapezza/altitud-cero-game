extends Node
## EventBus (autoload) — señales globales para desacoplar sistemas.
## Emisor: EventBus.ship_destroyed.emit(ship). Oyentes (HUD, score, FX, audio)
## escuchan sin conocerse entre sí. Patrón: ver skill game-design-patterns.

# --- Combate ---
@warning_ignore("unused_signal") signal ship_destroyed(ship: Node)
@warning_ignore("unused_signal") signal player_hit(amount: float)
@warning_ignore("unused_signal") signal weapon_fired(kind: StringName)
@warning_ignore("unused_signal") signal impact(world_pos: Vector3, big: bool)
@warning_ignore("unused_signal") signal lock_changed(ship: Node)          # blanco lockeado (o null)
@warning_ignore("unused_signal") signal player_down(reason: StringName)   # derribado / estrellado (justo ANTES del respawn)
@warning_ignore("unused_signal") signal player_respawned()                # reponer armamento/estado

# --- Vuelo / sigilo ---
@warning_ignore("unused_signal") signal emcon_toggled(active: bool)
@warning_ignore("unused_signal") signal bandit_detected(harrier: Node)   # Sea Harrier te vectorea
@warning_ignore("unused_signal") signal signature_changed(value: float)  # firma de radar 0..1
@warning_ignore("unused_signal") signal overdrive_changed(active: bool)  # Wave Skimmer Overdrive on/off

# --- Misión (estructura en 3 actos) ---
@warning_ignore("unused_signal") signal act_changed(act: StringName)     # ingreso / picada / rasante
@warning_ignore("unused_signal") signal mission_started()                # arranca (o reinicia) un intento
@warning_ignore("unused_signal") signal mission_complete()
@warning_ignore("unused_signal") signal mission_failed(reason: StringName)
