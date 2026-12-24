"""Correcciones locales de retrato sobre la salida de personal_mh. No requiere IA."""
import argparse
import json
from pathlib import Path
import struct

import numpy as np

DATA = Path(__file__).resolve().parents[1]/'art/animacion/rostros.json'


def read_body(path):
    """Volver a abrir la salida compacta de Glb.write sin los paquetes de MakeHuman."""
    from personal_mh import Glb
    glb = Glb()
    data = path.read_bytes()
    magic, version, size, length, chunk = struct.unpack_from('<4s3I4s', data)
    if (magic, version, size, chunk) != (b'glTF', 2, len(data), b'JSON'):
        raise ValueError(f'Cabecera GLB inesperada en {path}')
    glb.doc = json.loads(data[20:20+length])
    glb.data = bytearray(data[28+length:])
    glb.nodes = glb.doc['nodes']
    glb.scene = glb.doc['scenes'][0]['nodes']
    if (glb.doc['asset']['generator'] != 'Altitud Cero / MPFB hm08'
            or len(glb.data) != glb.doc['buffers'][0]['byteLength']):
        raise ValueError(f'Se necesita un modelo de personal_mh en {path}')
    return glb


def array(glb, index):
    # Los accesores de personal_mh son contiguos, sin entrelazar.
    entry = glb.doc['accessors'][index]
    view = glb.doc['bufferViews'][entry['bufferView']]
    n = {'VEC3': 3, 'VEC2': 2, 'SCALAR': 1}[entry['type']]
    dtype = {5126: '<f4', 5123: '<u2'}[entry['componentType']]
    return np.frombuffer(glb.data, dtype, entry['count']*n, view['byteOffset']).reshape(-1, n)


def arrays(glb, mesh):
    primitive = mesh['primitives'][0]
    attr = primitive['attributes']
    shapes = dict(zip(mesh.get('extras', {}).get('targetNames', []), primitive.get('targets', [])))
    return (array(glb, attr['POSITION']), array(glb, primitive['indices']).reshape(-1, 3),
            array(glb, attr['TEXCOORD_0']), {k: array(glb, v['POSITION']) for k, v in shapes.items()})


def smooth(x):
    t = np.clip(x, 0, 1)
    return t*t*(3-2*t)


def sculpt(name, part, profile, points, shapes):
    """Desplazamientos en mm respecto de rasgos de la cara en reposo."""
    x, y, z = points.astype(float).T*1000
    side = abs(x)
    mm = profile['mm']
    cheek, cy = mm['pomulo']
    eye, ey = mm['ojo']
    nose, ny = mm['nariz']
    corner, lip = mm['boca']
    front = smooth((z-94)/29)
    if part == 'Piel' and not np.any((abs(y-lip) < 4) & (side < 4) & (z > 140)):
        raise ValueError(f'El perfil facial de {name} no corresponde al cuerpo')

    def area(cx, h, rx, ry):
        return front*np.exp(-((side-cx)/rx)**2 - ((y-h)/ry)**2)

    # Hundir el buccinador bajo el pómulo y separar el mentón del labio.
    # Conservar la órbita y la unión de párpados en todos los gestos.
    ridge, hollow, chin = {'uno': (1.65, 1.58, 1.32), 'dos': (2.05, 1.04, .85),
                           'jefe': (1.25, 2.06, 1.69)}[name]
    protect = smooth((abs(y-ey)-7)/9)
    arch = area(cheek-4, cy+11, 20, 14)*protect
    plane = area(cheek+1, lip+3+.31*(side-cheek), 15, 21)
    fold = area(nose+4+.39*(ny-y), ny-11, 4.8, 17)
    tip = area(0, mm['menton']+9, 20, 12)
    dz = ridge*arch*(1.+.12*np.sign(x))-hollow*plane-.75*fold+chin*tip
    dz += 1.13*area(eye-6, ey+18, 20, 9)*protect-.84*area(0, lip-14, 17, 4.8)
    dz += .76*area(nose-3, ny, 5.2, 5)-.7*area(0, ny-8, 3, 6)
    dz += .91*area(5, lip+4, 6, 4)+.67*area(0, lip-4, 14, 5)
    dx = (.46*arch-.52*plane+.28*tip)*np.tanh(x/12)
    dy = .56*area(6, lip+1, 5, 7)-.19*area(corner-2, lip, 6, 6)
    if 'Boca_A' in shapes:
        # Seguir la arcada a la que pertenece cada vértice, incluso en
        # las dos islas UV de la boca. Liberar el contacto al hablar.
        lower = smooth((-shapes['Boca_A'][:, 1]*1000-3)/5)
        seal = (lower-.42)*area(13, lip+.63, 11, 3.4)*1.38
        dy += seal
        for key, delta in shapes.items():
            if (key.startswith('Boca_') or key == 'Habla') and key != 'Boca_M':
                delta[:, 1] -= seal*.001
        # No amplificar por igual los nueve visemas. La U adelanta y
        # concentra la boca sin arrastrar los dientes ni el mentón.
        gap = profile['abertura_mm']
        shapes['Boca_A'] *= np.clip(9.7/gap['A'], .95, 1.1)
        excess = profile['ancho_U_mm']-1.58*corner
        rounding = np.clip(.23+.052*excess-.34*profile['fruncir_U'], .15, .59)
        u = shapes['Boca_U']
        u += rounding*(shapes['Boca_O']-u)
        purse = area(9, lip, 19, 12)*rounding
        u[:, 0] -= .00027*x*purse
        u[:, 2] += .0042*purse
        shapes['Boca_O'][:, 0] -= .00008*x*area(13, lip, 17, 11)
        # Redondear la fila inferior al soltar el contacto. En O y U
        # las comisuras se cierran y el labio cubre los caninos.
        curve = (1.38*area(0, lip, 4.8, 9)-.64*area(7, lip, 4.6, 6))*lower
        for key, delta in shapes.items():
            if key.startswith('Boca_') and key != 'Boca_M':
                delta[:, 1] += .001*curve
        for key, amount in [('Boca_O', .78), ('Boca_U', .97)]:
            pull = area(16, lip+1, 8, 8)
            shapes[key][:, 1] += .001*amount*((3.9*lower-2.8)*pull-1.3*area(0, lip+3, 15, 7)*(1-lower))
            shapes[key][:, 2] += .002*amount*pull
    shift = np.c_[dx, dy, dz]
    if not np.isfinite(shift).all() or np.linalg.norm(shift, axis=1).max() > 3.0:
        raise ValueError(f'Desplazamiento excesivo en {name}/{part}')
    points += shift*.001


def update_meshes(glb, name, profile):
    for mesh in glb.doc['meshes']:
        part = mesh['name']
        if part not in ('Piel', 'Cejas', 'Bigote', 'Dientes'):
            continue
        prim = mesh['primitives'][0]
        attr = prim['attributes']
        points, faces, _, shapes = arrays(glb, mesh)
        if part == 'Dientes':
            # Retraer las dos arcadas y atenuar la luz que llega al esmalte.
            points[:, 2] -= .0009
            array(glb, attr['COLOR_0'])[:] *= .63
            depth = float(points[:, 2].max())
        else:
            # Compartir el promedio de normales a través de las costuras UV.
            _, group = np.unique(points, axis=0, return_inverse=True)
            group = group.ravel()

            def normals(p):
                a, b, c = p[faces].astype(float).transpose(1, 0, 2)
                normal = np.cross(b-a, c-a)
                total = np.zeros_like(p, dtype=float)
                for col in faces.T:
                    np.add.at(total, group[col], normal)
                total /= np.maximum(np.linalg.norm(total, axis=1, keepdims=True), 1.e-12)
                return total[group]

            sculpt(name, part, profile, points, shapes)
            rest = normals(points)
            array(glb, attr['NORMAL'])[:] = rest
            for target in prim['targets']:
                delta = array(glb, target['POSITION'])
                array(glb, target['NORMAL'])[:] = normals(points+delta)-rest

        for channels in [attr, *prim['targets']]:
            for key in ('POSITION', 'NORMAL', 'COLOR_0'):
                if key in channels:
                    index = channels[key]
                    data = array(glb, index)
                    glb.doc['accessors'][index].update(min=data.min(0).tolist(), max=data.max(0).tolist())
    return depth


def tongue(glb, lip, depth):
    """Pequeña superficie curva detrás de la arcada inferior. Reutiliza dos canales."""
    width, rows = 13, 11
    grid = np.mgrid[0:rows, 0:width].reshape(2, -1).T
    row, s = (grid/[rows-4, width-1]).T
    t = np.minimum(1., row)
    edge = np.maximum(0., (row-1.)*(rows-4))
    x = 2*s-1
    tip = smooth((t-.4)/.6)
    y = lip-2.8-5.5*x*x-7*(t-.68)**2-.55*np.exp(-(x/.14)**2)-1.55*edge**1.4
    z = depth*1000-42+35*t-8*x*x*tip+1.75*np.sin(edge)
    points = np.c_[19*x, y, z]*.001
    triangles = []
    for j, i in grid:
        if j and i:
            k = j*width+i
            triangles.extend([(k-width-1, k-1, k), (k-width-1, k, k-width)])
    faces = np.array(triangles)
    weights = np.zeros((len(s), len(glb.doc['skins'][0]['joints'])))
    head = next(i for i, node in enumerate(glb.nodes) if node.get('name') == 'head')
    weights[:, glb.doc['skins'][0]['joints'].index(head)] = 1.
    light = (.17+.83*t)*(1-.81*x*x)*np.exp(-.84*edge)
    colors = light[:, None]*[.068, .011, .009]
    jaw = np.c_[s*0, -6.-6*t, -2.5*t]*.001
    lift = np.c_[s*0, 7*tip, 1.5*tip]*.001
    glb.mesh('Lengua', (points, np.c_[s,row], np.stack([faces, faces], axis=2), weights, colors),
             None, 0, rough=.85, shapes={'Mandibula': jaw, 'Boca_L': lift})


def refine(glb, name, profiles=DATA):
    if glb.doc['asset'].get('extras', {}).get('retrato'):
        raise ValueError('El retrato ya se ajustó. Usá la exportación original sin ajuste.')
    parts = {mesh['name'] for mesh in glb.doc['meshes']}
    if not {'Cejas', 'Piel', 'Dientes'}.issubset(parts) or 'Lengua' in parts:
        raise ValueError(f'Se necesita el retrato base de personal_mh para {name}')
    profile = json.loads(profiles.read_text())[name]
    depth = update_meshes(glb, name, profile)
    tongue(glb, profile['mm']['boca'][1], depth)
    glb.doc['asset'].setdefault('extras', {})['retrato'] = 1


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('origen', type=Path)
    parser.add_argument('destino', type=Path)
    parser.add_argument('--perfiles', type=Path, default=DATA)
    args = parser.parse_args()
    if args.origen.resolve() == args.destino.resolve():
        parser.error('Conservá los originales en otra carpeta')
    roles = json.loads(args.perfiles.read_text())
    if not roles or not all(role.isidentifier() for role in roles):
        parser.error('Comprobá los identificadores de los perfiles')
    args.destino.mkdir(exist_ok=True, parents=True)
    for role in roles:
        body = read_body(args.origen/(role+'.glb'))
        refine(body, role, args.perfiles)
        body.write(args.destino/(role+'.glb'))
