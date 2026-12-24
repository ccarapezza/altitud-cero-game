"""Reparto del hangar, a partir de los datos CC0 de MPFB y MakeHuman.
Ver docs/estudio/procedencia.md. Requiere NumPy e ImageMagick.
"""
import argparse
import hashlib
import json
import re
import struct
import subprocess
import tempfile
import zipfile
from pathlib import Path

import numpy as np

import trueno_uno
import vestuario
import servicio
import equipo_vuelo

REVISION = '232321450cb8f1090efb30dd70465c6749dc94d6'
SOURCES = {
    'mpfb.zip': 'd1f46f86b23b30cbbf7131773d0d849148491aa1a9ab5b09502a4c928aba7f12',
    'system.zip': 'b542127a8e25547c7c29c19f2d1d2adb9a664c80396ecd694095dbc8028a0107',
    'faceunits01.zip': 'd113107bd7eb59f3af4df6fc0ec29bfcc593f496d0b336aec14f086a80ce7146',
    'visemes02.zip': 'a69ab6fb95ddd5f56f70acc7e859f5f9c6ae613c527d577ea1571eff2183d29e'
}


def unpack(folder, temp):
    root = f'mpfb2-{REVISION}/src/mpfb/data/'
    clothing = ('clothes/male_casualsuit01/', 'clothes/male_casualsuit05/', 'clothes/shoes03/',
                'eyebrows/eyebrow005/',
                'eyes/low-poly/', 'eyes/materials/brown_eye.png',
                'skins/young_caucasian_male',
                'skins/middleage_caucasian_male/')
    for name, digest in SOURCES.items():
        path = folder / name
        with path.open('rb') as source:
            if hashlib.file_digest(source, 'sha256').hexdigest() != digest:
                raise ValueError(f'Cambió el paquete {name}. Revisá su licencia y versión.')
        with zipfile.ZipFile(path) as archive:
            for file in archive.namelist():
                if name == 'mpfb.zip':
                    if file.startswith((root+'3dobjs/', root+'targets/', root+'rigs/standard/')):
                        archive.extract(file, temp)
                elif file.startswith(clothing) or file.startswith(('targets/visemes/', 'targets/faceunits/')):
                    archive.extract(file, temp/'assets')
    return temp/root, temp/'assets'


def read_obj(path):
    positions, uv, triangles, cubes = [], [], [], {}
    group = 'body'
    for line in path.read_text().splitlines():
        if line.startswith('v '):
            positions.append(line.split()[1:4])
        elif line.startswith('vt '):
            uv.append(line.split()[1:3])
        elif line.startswith('g '):
            group = line.split()[1]
        elif line.startswith('f '):
            face = [tuple(int(v)-1 for v in item.split('/')[:2]) for item in line.split()[1:]]
            if group.startswith('joint-'):
                cubes.setdefault(group, set()).update(v for v, _ in face)
            elif not group.startswith('helper-'):
                for j in range(2, len(face)):
                    triangles.append((face[0], face[j-1], face[j]))
    return np.array(positions, float), np.array(uv, float), np.array(triangles, int), cubes


class Human:
    def __init__(self, role, height, age, muscle, details):
        self.points, self.uv, self.faces, cubes = read_obj(DATA / '3dobjs/base.obj')
        self.hide = np.zeros(len(self.points), bool)
        for period, strength in [('young', 1-age), ('old', age)]:
            self.points += strength*self.delta('macrodetails/caucasian-male-'+period)
            self.points += strength*muscle*self.delta('macrodetails/universal-male-'+period+'-maxmuscle-averageweight')
        for target, weight in details.items():
            self.points += weight*self.delta(target if '/' in target else target.split('-')[0]+'/'+target)
        rig = json.loads((DATA / 'rigs/standard/rig.game_engine.json').read_text())
        weights = json.loads((DATA / 'rigs/standard/weights.game_engine.json').read_text())['weights']
        self.bones = list(rig)
        self.parents = [bone['parent'] for bone in rig.values()]
        self.weights = np.zeros((len(self.points), len(rig)))
        for col, name in enumerate(self.bones):
            for i, weight in weights[name]:
                self.weights[i, col] = weight
        self.scale = (height-.02)/np.ptp(self.points[self.faces[:,:,0],1])
        self.points *= self.scale
        self.points[:,1] += .02-self.points[self.faces[:,:,0],1].min()
        self.joints = np.array([self.points[sorted(cubes[bone['head']['cube_name']])].mean(0)
                                for bone in rig.values()])
        self.role = role
        self.jacket = False

    def delta(self, target):
        change = np.zeros_like(self.points)
        rows = np.loadtxt(DATA / 'targets' / (target+'.target.gz'))
        change[rows[:,0].astype(int)] = rows[:,1:]
        return change

    def garment(self, asset):
        folder = PACK / asset
        obj, uv, faces, _ = read_obj(next(folder.glob('*.obj')))
        mhclo = next(folder.glob('*.mhclo')).read_text()
        # Cada prenda indica los vértices del cuerpo que cubre.
        config, _, masked = mhclo.partition('delete_verts')
        for first, last in re.findall(r'(\d+)(?:\s*-\s*(\d+))?', masked):
            self.hide[int(first):int(last or first)+1] = True
        # Un índice o tres índices, coordenadas baricéntricas y distancia al cuerpo.
        data = [row.split() for row in config.split('verts 0')[1].splitlines()
                if row.strip() and row.strip()[0].isdigit()]
        assert len(data) == len(obj) and all(len(row) in (1,9) for row in data), asset
        mapping = np.array([row if len(row)==9 else row*3+[1,0,0,0,0,0] for row in data], float)
        idx = mapping[:,:3].astype(int)
        offset = mapping[:,6:].copy()
        for axis, a, b, distance in re.findall(r'([xyz])_scale\s+(\d+)\s+(\d+)\s+([.\d]+)', config):
            j = 'xyz'.index(axis)
            offset[:,j] *= abs(self.points[int(a),j]-self.points[int(b),j])/float(distance)
        def transfer(values):
            return np.einsum('ij,ijk->ik', mapping[:,3:6], values[idx])
        v = transfer(self.points)+offset
        w = np.maximum(transfer(self.weights), 0.)
        if asset.startswith(('eyes/', 'eyebrows/')):
            w[:] = 0.
            w[:,self.bones.index('head')] = 1.
        return v, uv, faces, w

    def skin(self):
        faces = self.faces[~self.hide[self.faces[:,:,0]].any(1)]
        return self.points, self.uv, faces, self.weights


class Glb:
    """glTF en metros, +Y arriba, +Z adelante. La pose neutra queda editable."""
    def __init__(self, human=None):
        self.data = bytearray()
        self.textures = {}
        self.nodes = [{} for _ in human.bones] if human else []
        self.scene = []
        self.doc = dict(asset=dict(version='2.0', generator='Altitud Cero / MPFB hm08',
                                   copyright='MPFB and MakeHuman Team CC0. Altitud Cero / Retratos y vestuario'),
                        bufferViews=[], accessors=[], images=[], textures=[], materials=[],
                        nodes=self.nodes, meshes=[], scene=0, scenes=[dict(nodes=self.scene)])
        if human is None:
            # Para el mismo accesorio apoyado en la mesa, sin rig ni piel.
            self.doc['asset']['copyright'] = 'Altitud Cero'
            del self.doc['images'], self.doc['textures']
            return
        inverse = np.tile(np.eye(4), (len(self.nodes),1,1))
        inverse[:,3,:3] = -human.joints
        self.doc['skins'] = [dict(joints=list(range(len(self.nodes))),
                                  inverseBindMatrices=self.access(inverse.reshape(-1,16)))]
        for i, (name, parent) in enumerate(zip(human.bones, human.parents)):
            p = human.joints[i].copy()
            if parent:
                j = human.bones.index(parent)
                p -= human.joints[j]
                self.nodes[j].setdefault('children', []).append(i)
            else:
                self.scene.append(i)
            self.nodes[i].update(name=name, translation=p.tolist())

    def view(self, data):
        self.data.extend(bytes(-len(self.data)%4))
        views = self.doc['bufferViews']
        views.append(dict(buffer=0, byteOffset=len(self.data), byteLength=len(data)))
        self.data.extend(data)
        return len(views)-1

    def access(self, a, ctype=5126):
        dtype = {5126:'<f4',5123:'<u2',5121:'u1'}[ctype]
        a = np.asarray(a,dtype=dtype).reshape(len(a),-1)
        entry = dict(bufferView=self.view(a.tobytes()), componentType=ctype,
                     count=len(a), type={1:'SCALAR',2:'VEC2',3:'VEC3',4:'VEC4',16:'MAT4'}[a.shape[1]])
        if a.shape[1] == 3:
            entry.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        self.doc['accessors'].append(entry)
        return len(self.doc['accessors'])-1

    def texture(self, name, path, size, mask=False):
        # Límite por material para que cada archivo sirva solo, también fuera del proyecto.
        key = path,size,mask
        if key in self.textures:
            return self.textures[key]
        ext = 'png' if mask else 'jpeg'
        dest = PACK.parent / 'cache' / (path.stem+str(size)+'.'+ext)
        dest.parent.mkdir(exist_ok=True)
        if not dest.exists():
            subprocess.run(['convert',str(path),'-resize',f'{size}x{size}>','-strip','-quality','94',str(dest)],check=True)
        index = len(self.doc['images'])
        self.doc['images'].append(dict(name=name, mimeType='image/'+ext, bufferView=self.view(dest.read_bytes())))
        self.doc['textures'].append(dict(source=index))
        self.textures[key] = dict(index=index)
        return self.textures[key]

    def mesh(self, name, geom, image, size, rgb=(1,1,1), cut=0, rough=.82, shapes=None,
             uv2=None, metal=0., maps=None, detail_uv=None):
        v, uv, f, w, *colors = geom
        idx, remap = np.unique(f.reshape(-1,2),axis=0,return_inverse=True)
        vert, tex = idx.T
        tris = f[:,:,0]
        def normals(points):
            p = points[tris]
            n = np.cross(p[:,1]-p[:,0], p[:,2]-p[:,0])
            sums = np.zeros_like(v)
            for i in range(3):
                np.add.at(sums, tris[:,i], n)
            sums /= np.maximum(np.linalg.norm(sums,axis=1,keepdims=True),1.e-12)
            return sums[vert]
        assert len(idx)<65536
        normal = normals(v)
        attributes = dict(POSITION=self.access(v[vert]), NORMAL=self.access(normal),
                          TEXCOORD_0=self.access(uv[tex]*[1,-1]+[0,1]))
        if w is not None:
            ji = np.argsort(-w[vert],axis=1)[:,:4]
            wt = np.take_along_axis(w[vert],ji,axis=1)
            ji[wt == 0] = 0
            assert wt.sum(axis=1).min() > .001
            attributes.update(JOINTS_0=self.access(ji,5121),
                              WEIGHTS_0=self.access(wt/wt.sum(axis=1,keepdims=True)))
        if uv2 is not None:
            # UV por esquina. El mismo par (posición, UV) comparte coordenada secundaria.
            detail = np.empty((len(idx),2))
            detail[remap.flatten()] = uv2.reshape(-1,2)
            attributes['TEXCOORD_1'] = self.access(detail*[1,-1]+[0,1])
        if detail_uv is not None:
            assert uv2 is None
            attributes['TEXCOORD_1'] = self.access(np.asarray(detail_uv)[vert])
        if colors:
            assert colors[0].min()>=0 and colors[0].max()<=1
            attributes['COLOR_0'] = self.access(colors[0][vert])
        index = len(self.doc['meshes'])
        prim = dict(attributes=attributes, material=index, indices=self.access(remap.flatten(),5123))
        mesh = dict(name=name, primitives=[prim])
        if shapes:
            mesh['extras'] = dict(targetNames=list(shapes))
            mesh['weights'] = [0.]*len(shapes)
            prim['targets'] = [dict(POSITION=self.access(d[vert]), NORMAL=self.access(normals(v+d)-normal))
                               for d in shapes.values()]
        pbr = dict(baseColorFactor=[*rgb,1], roughnessFactor=rough, metallicFactor=metal)
        if image:
            color_tex = self.texture(name,PACK/image,size,cut>0)
            pbr['baseColorTexture'] = dict(color_tex,texCoord=int(uv2 is not None))
        material = dict(name=name, doubleSided=True, pbrMetallicRoughness=pbr)
        if maps:
            normal = self.texture('Pliegues',PACK/(maps+'_normal.png'),1024,True)
            material['normalTexture'] = dict(normal,scale=.89)
            material['occlusionTexture'] = self.texture('Oclusion',PACK/(maps+'_ao.png'),1024)
        if cut:
            material.update(alphaMode='MASK', alphaCutoff=cut)
        self.doc['materials'].append(material)
        self.doc['meshes'].append(mesh)
        self.scene.append(len(self.nodes))
        node = dict(name=name, mesh=index)
        if w is not None:
            node['skin'] = 0
        self.nodes.append(node)

    def write(self, path):
        self.data.extend(bytes(-len(self.data)%4))
        self.doc['buffers'] = [dict(byteLength=len(self.data))]
        raw = json.dumps(self.doc,separators=(',',':')).encode()
        raw += b' '*(-len(raw)%4)
        with path.open('wb') as file:
            file.write(struct.pack('<4s3I4s',b'glTF',2,28+len(raw)+len(self.data),len(raw),b'JSON'))
            file.write(raw)
            file.write(struct.pack('<I4s',len(self.data),b'BIN\0'))
            file.write(self.data)
        print(path, len(self.data))


def build(role, height, age, muscle, hair, skin, details, jacket=False, whiskers=None,
          color=(.79,.66,.555), refine=True):
    human = Human(role, height, age, muscle, details)
    human.jacket = jacket
    glb = Glb(human)
    suit = 'male_casualsuit05' if jacket else 'male_casualsuit01'
    pattern = 'clothes/'+suit+'/'+suit
    outfit, uv2, sleeves = vestuario.fit(human,human.garment('clothes/'+suit))
    tailor = servicio.tailor if jacket else vestuario.tailor
    cloth, metal, layers, patches = tailor(human,outfit)
    glb.mesh('Uniforme',outfit,vestuario.ATLAS,1254,rough=.84 if jacket else .87,
             uv2=uv2,maps=pattern,shapes=sleeves)
    glb.mesh('Equipo',cloth.mesh(),vestuario.ATLAS,1254,rough=.76,
             detail_uv=cloth.detail)
    for name,item in layers.items():
        if name in ('Hebillas','Tiradores'):
            glb.mesh(name,item.mesh(),None,0,(.43,.40,.32),rough=.32,metal=.74)
        else:
            glb.mesh(name,item.mesh(),vestuario.ATLAS,1254,detail_uv=item.detail)
    for name,item in patches.items():
        v,_,f,w = item.mesh()[:4]
        glb.mesh(name,(v,np.array(item.detail)*[1,-1]+[0,1],f,w),None,0)
    glb.mesh('Herrajes',metal.mesh(),None,0,(.47,.405,.29),rough=.34,metal=.74)
    boots = human.garment('clothes/shoes03')
    vestuario.boots(human,boots)
    glb.mesh('Borceguis',boots,'clothes/shoes03/shoes03_diffuse.png',512,rough=.59)
    if not jacket:
        equipo_vuelo.build(human,glb,outfit)
    trueno_uno.portrait(human,glb,PACK,skin,hair,whiskers,color)
    if refine:
        import ajuste_facial
        ajuste_facial.refine(glb,role)
    glb.write(OUT/(role+'.glb'))


def build_cast(only_lead=False, refine=True):
    build('uno',1.795,.245,.42,None,'young_caucasian_male',trueno_uno.FEATURES,refine=refine)
    if only_lead:
        return
    build('dos',1.755,.11,.34,'waves','young_caucasian_male2',
          trueno_uno.NUMERAL,whiskers='trim',color=(.71,.57,.47),refine=refine)
    build('jefe',1.785,.54,.37,'swept','middleage_caucasian_male',
          trueno_uno.OFICIAL,jacket=True,color=(.536,.453,.409),refine=refine)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('paquetes', type=Path, help='Carpeta con '+', '.join(SOURCES))
    parser.add_argument('salida', type=Path, help='Destino de los modelos GLB')
    parser.add_argument('--solo-uno', action='store_true', help='Generar únicamente el guía de Trueno')
    parser.add_argument('--sin-ajuste', action='store_true', help='Exportar cuerpos base para volver a medirlos')
    args = parser.parse_args()
    OUT = args.salida
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        DATA, PACK = unpack(args.paquetes, Path(tmp))
        build_cast(args.solo_uno, not args.sin_ajuste)
