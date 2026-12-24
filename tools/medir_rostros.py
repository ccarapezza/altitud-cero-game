"""Medir las tomas de EstudioFacial en CPU. Ver docs/ia-personajes.md."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np

from ajuste_facial import arrays, read_body

MODEL = '64184e229b263107bc2b804c6625db1341ff2bb731874b0bcc2fe6544e0bc9ff'
POSES = ['reposo', 'cerrado', *'AEIOUMSFL']


def project(points, faces, uv, xy):
    """Rayo ortográfico. De las caras que cubren el píxel, elegir la más próxima."""
    tri = points[faces]
    basis = np.concatenate([tri[:, :, :2], np.ones((*tri.shape[:2], 1))], axis=2)
    weights = np.r_[xy, 1.] @ np.linalg.pinv(basis)
    depth = (weights * tri[:, :, 2]).sum(1)
    depth[weights.min(1) < -1.e-5] = -np.inf
    i = depth.argmax()
    u, v = weights[i] @ uv[faces[i]]
    if depth[i] < 100 or not (.744 < u < 1. and .325 < v < .709):
        raise ValueError(f'Punto fuera de la piel visible en {xy}. Revisá la toma de reposo.')
    # Coordenadas del mapa lineal en piel_trueno.gd.
    return np.array([abs(v-.5168), u])*1000


def measure(net, load_image, folder, name, camera, model):
    if camera['width'] != camera['height'] or camera['width'] < 640:
        raise ValueError('Se espera una captura cuadrada de al menos 640 píxeles')
    samples = {}
    for pose in POSES:
        suffix = '-sin' if camera['sin_bigote'] else ''
        file = folder / f'{name}-{pose}{suffix}.png'
        image = load_image(str(file))
        result = net.detect(image)
        if (image.width != camera['width'] or image.height != camera['height']
                or len(result.face_landmarks) != 1 or len(result.face_landmarks[0]) != 478):
            raise ValueError(f'Revisá el encuadre de {file}')
        p = np.array([(l.x, l.y) for l in result.face_landmarks[0]])
        xy = ((p-.5)*[1, -1]*camera['height_m'] + [0, camera['center_y']])*1000
        if not 52 < xy[473, 0]-xy[468, 0] < 70 or abs(xy[13, 0]) > 4:
            raise ValueError(f'Revisá la orientación y la escala de {file}')
        scores = {v.category_name: v.score for v in result.face_blendshapes[0]}
        samples[pose] = xy, scores
    neutral = samples['reposo'][0]
    gap = {k: round(float(xy[13, 1]-xy[14, 1]), 2) for k, (xy, _) in samples.items()}
    if max(abs(gap['M']), abs(gap['reposo'])) > 2 or not 5 < gap['A'] < 16:
        raise ValueError(f'{name} · revisar oclusiones de los labios {gap}')
    skin = next(m for m in model.doc['meshes'] if m['name'] == 'Piel')
    pos, faces, uv, _ = arrays(model, skin)
    def pair(i, j, atlas=False):
        pair = neutral[[i, j]]
        if atlas:
            pair = [project(pos*1000, faces, uv, xy) for xy in pair]
        return np.abs(pair).mean(0).round(2).tolist()

    def blink(k):
        score = samples[k][1]
        return (score['eyeBlinkLeft']+score['eyeBlinkRight'])/2
    if blink('cerrado') <= blink('reposo')+.1:
        raise ValueError(f'{name} · comprobar cierre de párpados')
    return {
        'mm': {'ojo': pair(468, 473), 'pomulo': pair(50, 280),
               'nariz': pair(98, 327), 'boca': pair(61, 291),
               'menton': round(float(neutral[152, 1]), 2)},
        'uv': {'nariz': pair(98, 327, True), 'boca': pair(61, 291, True),
               'pomulo': pair(50, 280, True)},
        'abertura_mm': gap,
        'fruncir_U': round(samples['U'][1]['mouthPucker'], 3),
        'ancho_U_mm': round(float(samples['U'][0][291, 0]-samples['U'][0][61, 0]), 2)
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('renders', type=Path)
    parser.add_argument('modelo', type=Path, help='face_landmarker.task v1 float16')
    parser.add_argument('cuerpos', type=Path, help='GLB con los que se renderizaron las tomas')
    parser.add_argument('destino', type=Path, help='Mediciones JSON')
    args = parser.parse_args()
    if hashlib.sha256(args.modelo.read_bytes()).hexdigest() != MODEL:
        parser.error('La versión del detector no coincide con la de la calibración')
    # Sólo se usa visión. Evitar abrir PortAudio al importar las tareas de audio
    # opcionales de MediaPipe en un equipo sin dispositivo de sonido.
    sys.modules.setdefault('sounddevice', None)
    import mediapipe as mp

    vision = mp.tasks.vision
    options = vision.FaceLandmarkerOptions(
        base_options=mp.tasks.BaseOptions(model_asset_path=str(args.modelo)),
        output_face_blendshapes=True)
    cameras = json.loads((args.renders/'camara.json').read_text())
    if not cameras or not all(name.isidentifier() for name in cameras):
        parser.error('Comprobá los identificadores de camara.json')
    measurements = {}
    with vision.FaceLandmarker.create_from_options(options) as net:
        for name, frame in cameras.items():
            body = read_body(args.cuerpos / (name+'.glb'))
            measurements[name] = measure(net, mp.Image.create_from_file, args.renders, name, frame, body)
            print(name, measurements[name])
    args.destino.write_text(json.dumps(measurements, indent=2)+'\n')


if __name__ == '__main__':
    main()
