"""Compila el diálogo de una misión a DialogueBank. Ver docs/campana.md."""
import argparse
import io
import json
import math
from pathlib import Path
import subprocess
import wave

ROOT = Path(__file__).resolve().parents[1]
SR = 22050


def band(signal, low, high):
    from scipy.signal import butter, sosfilt
    return sosfilt(butter(3, [low, high], btype="bandpass", fs=SR, output="sos"), signal)


def envelope(samples):
    import numpy as np
    chunks = np.array_split(samples, max(3, round(len(samples)/SR*30)))
    energy = np.array([np.sqrt(np.mean(s*s)) for s in chunks])
    energy = np.convolve(energy, [.17, .66, .17], mode="same")
    peak = max(.00001, np.percentile(energy, 92))
    return "".join(str(int(n)) for n in np.clip(9*energy/peak, 0, 9))


def measure(path):
    import numpy as np
    audio = subprocess.check_output(["ffmpeg", "-loglevel", "error", "-i", str(path),
        "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"])
    samples = np.frombuffer(audio, dtype="<f4")
    if len(samples) < 3:
        raise ValueError(f"Toma vacía en {path}")
    return envelope(samples), len(samples)/SR


def synthesize(voice, text, pitch, interior, path, rng):
    import numpy as np
    from piper_tts import SynthesisConfig
    with io.BytesIO() as buf:
        with wave.open(buf, "wb") as wav:
            voice.synthesize_wav(text, wav, syn_config=SynthesisConfig(
                length_scale=1.015*pitch if interior else 1.16, noise_scale=.5, noise_w_scale=.58))
        # En tierra, ajustar el ritmo en la síntesis y cambiar el tono con
        # una sola conversión de frecuencia, sin procesador de voz de radio.
        if interior:
            effect = f"asetrate={round(SR*pitch)},aresample={SR}"
        else:
            effect = f"asetrate=19404,aresample={SR},rubberband=pitch={pitch/.88}:tempo=1.09:formant=preserved"
        audio = subprocess.check_output(["ffmpeg", "-loglevel", "error", "-i", "-",
            "-af", effect, "-f", "f32le", "-ar", str(SR), "-"], input=buf.getvalue())
    y = np.frombuffer(audio, dtype="<f4")
    voiced = np.flatnonzero(abs(y) > .013)
    if not voiced.size:
        raise ValueError(f"No se detectó voz para {path.name}")
    y = y[max(0, voiced[0]-600):voiced[-1]+720]
    if interior:
        # Sólo ganancia lineal. Conservar la dinámica, sin banda, eco ni saturación.
        y = y*min(.87/np.max(abs(y)),.153/y.std())
    else:
        y = band(y, 260, 3450)
        y = np.tanh(.35*y/y.std())
    y = np.pad(y, (3500, 5100))
    levels = envelope(y)
    t = np.arange(len(y))/SR
    edge = np.minimum(t, t[-1]-t)
    if not interior:
        hiss = band(rng.standard_normal(len(y)), 480, 4100)*(.029+.11*np.exp(-((edge-.075)/.035)**2))
        click = np.sin(2*np.pi*498*t)*np.exp(-((edge-.05)/.012)**2)*.16
        y = band(y+hiss+click, 190, 3860)
        y *= .55*np.clip(edge/.022, 0, 1)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR),
        "-i", "-", "-c:a", "libvorbis", "-q:a", "6", str(path)], input=y.astype("<f4").tobytes(), check=True)
    return levels, len(y)/SR


def subtitle_breaks(key, text, cuts):
    """Anclar cada corte al comienzo de una palabra del guion."""
    result = []
    previous, index = 0, 0
    for cut in cuts:
        if not isinstance(cut, list) or len(cut) != 2:
            raise ValueError(f"Revisá el corte de subtítulo de {key}")
        at, first_words = cut
        if (type(at) not in (int, float) or not previous < at < 1
                or not isinstance(first_words, str) or not first_words.strip()):
            raise ValueError(f"Revisá el corte de subtítulo de {key}")
        index = text.find(" "+first_words, index+1)+1
        if not index:
            raise ValueError(f"No se encontró «{first_words}» al inicio de una palabra de {key}")
        result.extend((str(at), str(index)))
        previous = at
    return ", ".join(result)


def validate(script):
    for actor, sheet in script.get("retratos_tierra", {}).items():
        if actor not in script["actores"] or not sheet.isidentifier() or not (ROOT/f"assets/textures/hangar/{sheet}.png").is_file():
            raise ValueError(f"Revisá el retrato de tierra de {actor}")
    for actor, (name, unit, avatar, pitch) in script["actores"].items():
        if not actor.isidentifier() or actor in ("bank", "role", "cue") or actor.startswith(("wav_", "line_")):
            raise ValueError(f"Identificador de personaje inválido '{actor}'")
        if avatar and (not avatar.isidentifier() or not (ROOT/f"scenes/radio/{avatar}.tscn").is_file()):
            raise ValueError(f"Falta el retrato de {name} en scenes/radio/{avatar}.tscn")
        if not name or not isinstance(unit, str) or not math.isfinite(pitch) or pitch <= 0:
            raise ValueError(f"Revisá los datos de {actor}")
    seen = set()
    breaks = {}
    for group, at, key, actor, text, *position in script["tomas"]:
        if not group.isidentifier() or not key.isidentifier() or key in seen:
            raise ValueError(f"Bloque o clave inválida o repetida en {group}/{key}")
        if actor not in script["actores"] or not text.strip() or not math.isfinite(at) or at < -1:
            raise ValueError(f"Revisá el personaje, texto y tiempo de {key}")
        if position not in ([], ["izquierda"], ["derecha"]):
            raise ValueError(f"Posición inválida en {key}")
        breaks[key] = subtitle_breaks(key, text, script.get("cortes_subtitulo", {}).get(key, []))
        seen.add(key)
    for actor, voice in script.get("voces", {}).items():
        if actor not in script["actores"] or not isinstance(voice, str) or not voice.isidentifier():
            raise ValueError(f"Revisá la voz de {actor}")
    for key, focus in script.get("miradas", {}).items():
        if key not in seen or focus not in ["carta", "pareja", "interlocutor"]:
            raise ValueError(f"Revisá la mirada de {key}")
    for target, allowed in (("pareja", ("interlocutor",)), ("carta", ("interlocutor", "pareja"))):
        for key, window in script.get("mirada_a_"+target, {}).items():
            if (key not in seen or script.get("miradas", {}).get(key, "interlocutor") not in allowed
                    or not isinstance(window, list) or len(window) != 2
                    or not all(type(t) in (int, float) for t in window) or not 0 <= window[0] < window[1] <= 1):
                raise ValueError(f"Revisá la mirada a {target} de {key}")
            if target == "carta" and key in script.get("mirada_a_pareja", {}):
                start, end = script["mirada_a_pareja"][key]
                if window[0] < end and start < window[1]:
                    raise ValueError(f"Se superponen las miradas de {key}")
    for key, gesture in script.get("gestos", {}).items():
        if key not in seen or not isinstance(gesture, str) or not gesture.isidentifier():
            raise ValueError(f"Revisá la toma y el gesto de {key}")
    for key, gap in script.get("pausas", {}).items():
        if key not in seen or type(gap) not in (int, float) or not 0 <= gap <= 5:
            raise ValueError(f"Revisá la pausa después de {key}")
    for key in script.get("mantener_oyentes", []):
        if key not in seen:
            raise ValueError(f"Revisá la intervención de {key}")
    for key in script.get("cortes_subtitulo", {}):
        if key not in seen:
            raise ValueError(f"Revisá los subtítulos de {key}")
    for key, window in script.get("mirada_a_instrumentos", {}).items():
        if (key not in seen or not isinstance(window, list) or len(window) != 2
                or not all(type(t) in (int, float) for t in window) or not 0 <= window[0] < window[1] <= 1):
            raise ValueError(f"Revisá la mirada al tablero de {key}")
    for key, track in script.get("visemas", {}).items():
        if key not in seen or not isinstance(track, str) or not track.strip() or set(track) - set("AEIOUMSFL. "):
            raise ValueError(f"Revisá la toma y los visemas de {key}")
    return breaks


def generate(mission, model=None, text_only=False, ensayo=False):
    if not mission.isidentifier():
        raise ValueError("Usá un identificador de misión sin espacios")
    data = ROOT/("tests/voces" if ensayo else "data/campaign")
    script = json.loads((data/f"{mission}_voces.json").read_text(encoding="utf-8"))
    breaks = validate(script)
    folder = data/mission if ensayo else ROOT/"assets/audio/radio"
    if not ensayo and mission != "trueno":
        folder /= mission
    if model:
        import numpy as np
        from piper_tts import PiperVoice
        voice = PiperVoice.load(str(model))
        rng = np.random.default_rng(1982)
        folder.mkdir(parents=True, exist_ok=True)
    ext, sub, lines = [], [], []
    for key, file in (("bank", "dialogue_bank"), ("role", "radio_role"), ("cue", "radio_cue")):
        ext.append(f'[ext_resource type="Script" path="res://src/mission/{file}.gd" id="{key}"]')
    for actor, (name, unit, avatar, _) in script["actores"].items():
        face = ""
        if avatar:
            ext.append(f'[ext_resource type="PackedScene" path="res://scenes/radio/{avatar}.tscn" id="{actor}"]')
            face = f'\navatar = ExtResource("{actor}")'
        sheet = script.get("retratos_tierra", {}).get(actor)
        if sheet:
            ext.append(f'[ext_resource type="Texture2D" path="res://assets/textures/hangar/{sheet}.png" id="tierra_{actor}"]')
            face += f'\ncutout = ExtResource("tierra_{actor}")'
        voice_id = script.get("voces", {}).get(actor, "")
        voice_field = f'voice = &{json.dumps(voice_id)}\n' if voice_id else ""
        sub.append(f'[sub_resource type="Resource" id="{actor}"]\nscript = ExtResource("role")\n'
                   f'id = &"{actor}"\n{voice_field}badge = {json.dumps(name, ensure_ascii=False)}\nlocation = {json.dumps(unit, ensure_ascii=False)}{face}')
    for group, at, key, actor, text, *position in script["tomas"]:
        sound = ""
        if not text_only:
            path = folder/f"{key}.ogg"
            if model:
                pitch = script["actores"][actor][3]
                inside = group in script.get("interiores", [])
                levels, duration = synthesize(voice, text, pitch, inside, path, rng)
            else:
                levels, duration = measure(path)
            print(group, key, round(duration, 2), flush=True)
            relative = path.relative_to(ROOT).as_posix()
            ext.append(f'[ext_resource type="AudioStream" path="res://{relative}" id="wav_{key}"]')
            sound = f'\naudio = ExtResource("wav_{key}")\nlevels = "{levels}"'
            visemes = script.get("visemas", {}).get(key, "").replace(" ", "")
            if visemes:
                if len(visemes) != len(levels):
                    raise ValueError(f"{key} necesita {len(levels)} visemas para esta grabación")
                sound += f'\nvisemes = "{visemes}"'
        side = 1 if position == ["derecha"] else 0
        gesture = script.get("gestos", {}).get(key)
        acting = f'gesture = &"{gesture}"\n' if gesture else ""
        if breaks[key]:
            acting += f'subtitle_breaks = PackedVector2Array({breaks[key]})\n'
        if key in script.get("pausas", {}):
            acting += f'gap_after = {script["pausas"][key]}\n'
        if key in script.get("mantener_oyentes", []):
            acting += 'hold_listeners = true\n'
        focus = script.get("miradas", {}).get(key)
        if focus in ("carta", "pareja"):
            acting += f'focus = {1 if focus == "carta" else 2}\n'
        for target, prop in (("pareja", "partner_window"), ("carta", "chart_window"),
                             ("instrumentos", "instrument_window")):
            window = script.get("mirada_a_"+target, {}).get(key)
            if window:
                acting += f'{prop} = Vector2({window[0]}, {window[1]})\n'
        sub.append(f'[sub_resource type="Resource" id="line_{key}"]\nscript = ExtResource("cue")\n'
                   f'id = &"{key}"\n{acting}track = &"{group}"\nat = {at}\nrole = SubResource("{actor}")\n'
                   f'side = {side}\ntext = {json.dumps(text, ensure_ascii=False)}{sound}')
        lines.append(f'SubResource("line_{key}")')
    content = ['[gd_resource type="Resource" script_class="DialogueBank" format=3]',
               "\n".join(ext), *sub, '[resource]\nscript = ExtResource("bank")\n'
               'cues = Array[ExtResource("cue")]([' + ", ".join(lines) + "])"]
    target = data/f"{mission}_{'borrador' if text_only else 'radio'}.tres"
    target.write_text("\n\n".join(content)+"\n", encoding="utf-8")
    print(target.relative_to(ROOT))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--mision", default="trueno", help="nombre del archivo sin _voces.json")
    parser.add_argument("--ensayo", action="store_true", help="usar guion, tomas y banco de tests/voces")
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("modelo", nargs="?", type=Path, help="modelo de Piper para sintetizar y reemplazar los Ogg")
    mode.add_argument("--solo-texto", action="store_true", help="generar un borrador sin audio ni dependencias")
    mode.add_argument("--grabaciones", action="store_true", help="medir los Ogg existentes sin modificarlos")
    args = parser.parse_args()
    try:
        generate(args.mision, args.modelo, args.solo_texto, args.ensayo)
    except (ValueError, KeyError, TypeError, OSError, subprocess.CalledProcessError) as error:
        parser.error(str(error))
