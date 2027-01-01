#!/usr/bin/env bash
# CHEQUEO DEL PROYECTO — correlo antes de dar por bueno un cambio:  tools/check.sh
#
#   1. compila            (este proyecto trata la inferencia desde Variant como error)
#   2. reglas de capas    (lo que la arquitectura promete, verificado con grep)
#   3. trazas doradas     (la matemática del vuelo no cambió — paso manual + bucle del motor)
#   4. suavidad           (tick fijo + interpolación: la pose que se dibuja no avanza a saltos)
#   5. herramientas       (autoloads Tuning y Debug)
#   6. combate            (prueba de humo: detección → AA, lock → Exocet, cañón, bomba)
#   7. misión             (prueba de humo: actos, guía en pantalla, reinicio, misión cumplida)
#   8. campaña            (portada, plan, radio, retratos, tutorial, decisiones, regreso y reinicio)
#   9. respuesta del A-4B y del Super Étendard, vuelo libre y campaña naval
#  10. numeral            (formación, maniobras, cobertura, evasión y materiales)
#  11. Atlántico Sur      (niveles de detalle, nubes, oleaje, pasada libre, spray y audio)
#
# Binario de Godot: variable GODOT, o `godot` en el PATH.   Opción: --no-rescan (saltea el rescan de clases).
set -u
cd "$(dirname "$0")/.."

BIN="${GODOT:-}"
[ -z "$BIN" ] && command -v godot >/dev/null 2>&1 && BIN="$(command -v godot)"
[ -z "$BIN" ] && [ -x "$HOME/Downloads/godot/Godot_v4.8-stable_linux.x86_64" ] && BIN="$HOME/Downloads/godot/Godot_v4.8-stable_linux.x86_64"
if [ -z "$BIN" ]; then echo "No encuentro Godot. Definí GODOT=/ruta/al/binario"; exit 2; fi

fails=0
section() { printf '\n── %s\n' "$1"; }
bad() { fails=$((fails + 1)); printf '   FALLA  %s\n' "$1"; }
good() { printf '   ok     %s\n' "$1"; }
godot() { ALTITUD_DEFAULT_CONTROLS=1 "$BIN" --headless --path . "$@" 2>&1 | grep -vE '^Godot Engine|^$'; return "${PIPESTATUS[0]}"; }

# ── 1. Compila ───────────────────────────────────────────────────────────────
section "1. Compila"
if [ "${1:-}" != "--no-rescan" ]; then
	# El editor puede cerrar antes de importar las mallas y voces si se usa --quit.
	if ! import_log="$("$BIN" --headless --import --path . 2>&1)"; then
		bad "no se pudieron importar los recursos"
		echo "$import_log" | tail -40
		exit 1
	fi
fi
errors="$("$BIN" --headless --path . --quit-after 3 2>&1 | grep -iE 'error|parse|invalid|inferred')"
if [ -n "$errors" ]; then bad "errores de compilación:"; echo "$errors" | sed 's/^/          /'; else good "sin errores"; fi

# ── 2. Reglas de capas ───────────────────────────────────────────────────────
# Cada regla: una descripción, un patrón que NO debe aparecer, y dónde. Los comentarios no cuentan.
section "2. Reglas de capas"

# Deuda conocida: violaciones que vienen del prototipo, con la fase del plan que las salda. No hacen fallar el
# chequeo, pero se listan siempre. Formato: "archivo|regex|nota". Cuando una se salda, BORRÁ su línea.
DEBT=(
	"src/mission/mission_director.gd|FlightCamera|el director mueve la cámara → que la cámara escuche act_changed (fase E)"
)

rule() {  # rule "<descripción>" "<regex prohibida>" <archivos...>
	local desc="$1" pattern="$2"; shift 2
	local hits entry file rx note owed
	hits="$(grep -nHE "$pattern" "$@" 2>/dev/null | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | sed -E 's/[[:space:]]+#.*$//' | grep -E "$pattern")"
	for entry in "${DEBT[@]}"; do
		IFS='|' read -r file rx note <<< "$entry"
		owed="$(echo "$hits" | grep -E "^$file:[0-9]+:.*$rx")"
		if [ -n "$owed" ]; then
			printf '   deuda  %s — %s (%s)\n' "$file" "$note" "$(echo "$owed" | wc -l) línea/s"
			hits="$(echo "$hits" | grep -vE "^$file:[0-9]+:.*$rx")"
		fi
	done
	if [ -n "$hits" ]; then bad "$desc"; echo "$hits" | sed 's/^/          /'; else good "$desc"; fi
}
sim_files=$(find src/player src/sim src/combat src/mission src/weapons -name '*.gd')
widget_files=$(find src/ui -name '*.gd' ! -name 'hud.gd')
game_files=$(find src -name '*.gd' ! -path 'src/debug/*')

rule "la simulación no lee teclado ni joystick (sólo los Controller lo hacen)" '\bInput\.' $(echo "$sim_files" | tr ' ' '\n' | grep -v 'src/sim/control/')
rule "la simulación corre a tick fijo: nada de _process por frame" 'func _process\(' $sim_files
rule "la simulación no conoce la presentación (HUD, cámara, UI)" '\b(Hud|HudState|FlightCamera|Camera3D|CanvasLayer|Control)\b' $(echo "$sim_files" | tr ' ' '\n' | grep -v 'src/sim/control/')
rule "los widgets del HUD sólo leen HudState, nunca el juego" '\b(Aircraft|CombatSystem|EnemyShip|Projectile|FlightCamera)\b' $widget_files
rule "el juego no conoce las herramientas de debug" '\bDebug\.|\bDebugTools\b|\bTelemetry\b' $game_files
rule "no quedaron prints de depuración temporales" '\b(DEBUG|DBG)\b' $(find src tests -name '*.gd')


# ── 3. Trazas doradas ────────────────────────────────────────────────────────
section "3. Trazas doradas del vuelo"
godot --fixed-fps 120 res://tests/GoldenRunner.tscn | sed 's/^/   /'
[ "${PIPESTATUS[0]}" -ne 0 ] && bad "el vuelo cambió respecto de tests/golden/ (si fue a propósito y lo validaste por feel: regrabá con -- --record)"

# ── 4. Suavidad ──────────────────────────────────────────────────────────────
section "4. Suavidad (tick fijo + interpolación)"
godot --fixed-fps 144 res://tests/SmoothnessProbe.tscn | sed 's/^/   /'
[ "${PIPESTATUS[0]}" -ne 0 ] && bad "la pose de presentación avanza a saltos"

# ── 5. Herramientas ──────────────────────────────────────────────────────────
section "5. Herramientas de desarrollo"
godot res://tests/ToolsTest.tscn | sed 's/^/   /'
[ "${PIPESTATUS[0]}" -ne 0 ] && bad "fallaron las pruebas de Tuning / Debug"

# ── 6. Combate ───────────────────────────────────────────────────────────────
section "6. Combate (prueba de humo sobre la escena real)"
godot --fixed-fps 120 res://tests/CombatSmoke.tscn | sed 's/^/   /'
[ "${PIPESTATUS[0]}" -ne 0 ] && bad "la cadena de combate se rompió"

# ── 7. Misión ────────────────────────────────────────────────────────────────
section "7. Misión (prueba de humo sobre la escena real)"
godot --fixed-fps 120 res://tests/MissionSmoke.tscn | sed 's/^/   /'
[ "${PIPESTATUS[0]}" -ne 0 ] && bad "la estructura de misión se rompió"

section "8. Campaña · Trueno"
# Las pruebas con audio esperan al mezclador en tiempo real al salir. En máquinas
# rápidas ese último cuarto de segundo puede consumir decenas de miles de cuadros.
audio_limit=200000
film_log="$(godot --fixed-fps 30 --quit-after "$audio_limit" res://tests/FilmSmoke.tscn)"
film_status=$?
echo "$film_log" | sed 's/^/   /'
if [ "$film_status" -ne 0 ] || ! grep -q 'FilmSmoke: 0 fallo(s)' <<< "$film_log" || grep -q 'ERROR:' <<< "$film_log"; then
	bad "fallaron las secuencias o el canal de diálogo"
fi
controls_log="$(godot --fixed-fps 30 --quit-after "$audio_limit" res://tests/ControlsSmoke.tscn)"
controls_status=$?
echo "$controls_log" | sed 's/^/   /'
if [ "$controls_status" -ne 0 ] || ! grep -q 'ControlsSmoke: 0 fallo(s)' <<< "$controls_log" || grep -q 'ERROR:' <<< "$controls_log"; then
	bad "falló el cambio de dispositivo o la reasignación de controles"
fi

campaign_log="$(godot --fixed-fps 30 --quit-after "$audio_limit" res://tests/CampaignSmoke.tscn)"
campaign_status=$?
echo "$campaign_log" | sed 's/^/   /'
if [ "$campaign_status" -ne 0 ] || ! grep -q 'CampaignSmoke: 0 fallo(s)' <<< "$campaign_log" || grep -q 'ERROR:' <<< "$campaign_log"; then
	bad "falló la salida de campaña"
fi

trueno_log="$(godot --fixed-fps 30 --quit-after "$audio_limit" res://tests/TruenoSmoke.tscn)"
trueno_status=$?
echo "$trueno_log" | sed 's/^/   /'
if [ "$trueno_status" -ne 0 ] || ! grep -q 'TruenoSmoke: 0 fallo(s)' <<< "$trueno_log" || grep -q 'ERROR:' <<< "$trueno_log"; then
	bad "fallaron la formación, las dos pasadas o la revelación de Trueno"
fi

refuel_log="$(godot --fixed-fps 30 --quit-after "$audio_limit" res://tests/RefuelSmoke.tscn)"
refuel_status=$?
echo "$refuel_log" | sed 's/^/   /'
if [ "$refuel_status" -ne 0 ] || ! grep -q "RefuelSmoke: 0 fallo(s)" <<< "$refuel_log" || grep -q "ERROR:" <<< "$refuel_log"; then
	bad "falló el encuentro con el cisterna"
fi

formosa_log="$(godot --fixed-fps 60 --quit-after "$audio_limit" res://tests/FormosaSmoke.tscn)"
formosa_status=$?
echo "$formosa_log" | sed 's/^/   /'
if [ "$formosa_status" -ne 0 ] || ! grep -q 'FormosaSmoke: 0 fallo(s)' <<< "$formosa_log" || grep -q 'ERROR:' <<< "$formosa_log"; then
	bad "fallaron los daños del Formosa o el parte de fuego amigo"
fi

armament_log="$(godot --fixed-fps 60 --quit-after "$audio_limit" res://tests/ArmamentSmoke.tscn)"
armament_status=$?
echo "$armament_log" | sed 's/^/   /'
if [ "$armament_status" -ne 0 ] || ! grep -q "ArmamentSmoke: 0 fallo(s)" <<< "$armament_log" || grep -q "ERROR:" <<< "$armament_log"; then
	bad "fallaron las cargas, los mandos o el parte del ejercicio de armamento"
fi

section "9. Respuesta de vuelo del A-4B y del Super Étendard"
profiles_log="$(godot --quit-after 10 res://tools/PerfilesVuelo.tscn -- --check)"
profiles_status=$?
echo "$profiles_log" | sed 's/^/   /'
if [ "$profiles_status" -ne 0 ] || ! grep -q 'Perfiles de vuelo ·' <<< "$profiles_log" || grep -q 'ERROR:' <<< "$profiles_log"; then
	bad "revisá la exportación de los perfiles de vuelo del GDD con tools/PerfilesVuelo.tscn"
fi
etendard_log="$(godot --fixed-fps 60 --quit-after "$audio_limit" res://tests/EtendardSmoke.tscn)"
etendard_status=$?
echo "$etendard_log" | sed 's/^/   /'
if [ "$etendard_status" -ne 0 ] || ! grep -q 'EtendardSmoke: 0 fallo(s)' <<< "$etendard_log" || grep -q 'ERROR:' <<< "$etendard_log"; then
	bad "falló el vuelo de prueba o la comparación del Super Étendard con el A-4B"
fi

naval_log="$(godot --fixed-fps 30 --quit-after "$audio_limit" res://tests/SheffieldSmoke.tscn)"
naval_status=$?
echo "$naval_log" | sed 's/^/   /'
if [ "$naval_status" -ne 0 ] || ! grep -q 'SheffieldSmoke: 0 fallo(s)' <<< "$naval_log" || grep -q 'ERROR:' <<< "$naval_log"; then
	bad "Sheffield: pista, radar, reintento y parte de la sección"
else
	good "Sheffield · despegue, búsqueda y regreso"
fi
handling_log="$(godot --fixed-fps 120 --quit-after "$audio_limit" res://tests/FlightHandling.tscn)"
handling_status=$?
echo "$handling_log" | sed 's/^/   /'
if [ "$handling_status" -ne 0 ] || ! grep -q 'FlightHandling: 0 fallo(s)' <<< "$handling_log" || grep -q 'ERROR:' <<< "$handling_log"; then
	bad "falló la respuesta del avión"
fi

section "10. Escolta y exterior del A-4B"
wing_log="$(godot --fixed-fps 60 --quit-after "$audio_limit" res://tests/WingmanSmoke.tscn)"
wing_status=$?
echo "$wing_log" | sed 's/^/   /'
if [ "$wing_status" -ne 0 ] || ! grep -q 'WingmanSmoke: 0 fallo(s)' <<< "$wing_log" || grep -q 'ERROR:' <<< "$wing_log"; then
	bad "falló el escolta o el exterior del avión"
fi

section "11. Atlántico Sur y pasada rasante"
sea_log="$(godot --fixed-fps 60 --quit-after "$audio_limit" res://tests/SeaSmoke.tscn)"
sea_status=$?
echo "$sea_log" | sed 's/^/   /'
if [ "$sea_status" -ne 0 ] || ! grep -q 'SeaSmoke: 0 fallo(s)' <<< "$sea_log" || grep -q 'ERROR:' <<< "$sea_log"; then
	bad "fallaron el entorno del Atlántico Sur o la pasada rasante"
fi

printf '\n'
if [ "$fails" -eq 0 ]; then echo "TODO OK"; else echo "$fails CHEQUEO(S) FALLARON"; fi
exit "$fails"
