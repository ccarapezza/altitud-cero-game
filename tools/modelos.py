"""Fuentes de las mallas de campaña. python3 tools/modelos.py (NumPy, SciPy, Pillow).
Metros, morro +X, arriba +Y. El A-4B usa UV, materiales PBR y grupos de suavizado.
Las demás piezas usan colores de vértice y caras planas. Sin dependencias en juego.
"""
from pathlib import Path
from math import pi, cos, sin
import json
import struct
import numpy as np

OUT = Path(__file__).resolve().parents[1] / 'assets/models'
INK, FOAM, BLUE = '222932', 'ebe8cf', '60a2c5'


class Model:
    def __init__(self):
        self.parts = {}

    def part(self, name):
        self.tris = self.parts.setdefault(name, [])

    def face(self, color, *points):
        for a, b in zip(points[1:], points[2:]):
            self.tris.append((color, (points[0], a, b)))

    def box(self, color, center, dims):
        corners = np.array([[i, j, k] for i in (-1, 1) for j in (-1, 1) for k in (-1, 1)])
        p = center + corners * np.array(dims) / 2
        for side in ((0, 2, 6, 4), (1, 5, 7, 3), (0, 4, 5, 1),
                     (2, 3, 7, 6), (0, 1, 3, 2), (4, 6, 7, 5)):
            self.face(color, *p[list(side)])

    def tube(self, color, start, end, radius, sides=8):
        axis = np.subtract(end, start, dtype=float)
        u = np.cross(axis, [0, 0, 1] if abs(axis[2]) < .95*np.linalg.norm(axis) else [1, 0, 0])
        u *= radius / np.linalg.norm(u)
        v = np.cross(axis, u) / np.linalg.norm(axis)
        ring = [u*cos(a) + v*sin(a) for a in np.arange(sides)*2*pi/sides]
        for a, b in zip(ring, ring[1:] + ring[:1]):
            self.face(color, a+start, b+start, b+end, a+end)
            self.face(color, start, b+start, a+start)
            self.face(color, end, a+end, b+end)

    def loft(self, sections, paint, n=16):
        # (x, altura central, semialtura, semiancho, desplazamiento lateral)
        rings = [[(x, y+h*cos(a), z+w*sin(a)) for a in np.arange(n)*2*pi/n]
                 for x, y, h, w, z in sections]
        for i, (a, b) in enumerate(zip(rings, rings[1:])):
            for j in range(n):
                self.face(paint(i, j, a[j]), a[j-1], a[j], b[j], b[j-1])

    def write(self, name):
        # glTF 2.0 no indexado. Cada pieza comparte un material de doble cara.
        buf, views, accessors, meshes, nodes = bytearray(), [], [], [], []
        def attr(values):
            arr = np.asarray(values, dtype='<f4').reshape(-1, 3)
            views.append(dict(buffer=0, byteOffset=len(buf), byteLength=arr.nbytes))
            buf.extend(arr.tobytes())
            accessors.append(dict(bufferView=len(views)-1, componentType=5126, count=len(arr),
                                  type='VEC3', min=arr.min(axis=0).tolist(), max=arr.max(axis=0).tolist()))
            return len(accessors)-1
        for part, tris in self.parts.items():
            faces = np.array([t[1] for t in tris], float)
            normals = np.cross(faces[:, 1]-faces[:, 0], faces[:, 2]-faces[:, 0])
            lengths = np.linalg.norm(normals, axis=1)
            assert lengths.min() > 1e-8, part
            normals /= lengths[:, None]
            colors = np.array([list(bytes.fromhex(t[0])) for t in tris]) / 255.
            colors = np.where(colors <= .04045, colors/12.92, ((colors+.055)/1.055)**2.4)
            args = dict(POSITION=attr(faces), NORMAL=attr(normals.repeat(3, axis=0)),
                        COLOR_0=attr(colors.repeat(3, axis=0)))
            nodes.append(dict(mesh=len(meshes), name=part))
            meshes.append(dict(name=part, primitives=[dict(attributes=args, material=0)]))
        mat = dict(name='Pintura', doubleSided=True, pbrMetallicRoughness=dict(metallicFactor=.07, roughnessFactor=.72))
        doc = dict(asset=dict(version='2.0', generator='Altitud Cero'), scene=0,
                   scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes,
                   accessors=accessors, bufferViews=views, buffers=[dict(byteLength=len(buf))], materials=[mat])
        js = json.dumps(doc, separators=(',', ':')).encode()
        js += b' '*(-len(js) % 4)
        data = struct.pack('<4sIIII', b'glTF', 2, 28+len(js)+len(buf), len(js), 0x4e4f534a)
        (OUT / (name+'.glb')).write_bytes(data+js+struct.pack('<I4s', len(buf), b'BIN\0')+buf)
        print(name, len(nodes), 'piezas,', sum(map(len, self.parts.values())), 'triángulos')


def skyhawk():
    from skyhawk import build
    build()


def practice_store():
    # Carga ficticia y soporte del polígono. El centro coincide con el nodo
    # visual que se oculta al gastar una unidad del inventario de prueba.
    m = Model()
    m.part('Practica')
    m.box('888c84',(-.08,.28,0),(.9,.28,.115))
    m.loft([(-1.12,0,.06,.06,0),(-.65,0,.182,.182,0),(.53,0,.182,.182,0),
            (.64,0,.17,.17,0),(.84,0,.11,.11,0),(.91,0,.03,.03,0)],
           lambda i,j,p: ['424d51','607c89','d3c7a6','607c89','434b4c'][i], 10)
    for k in range(4):
        a = pi * (.25 + .5*k)
        m.face('485d60', *[(x, r*sin(a), r*cos(a)) for x,r in
                          [(-1.11,.04),(-1.11,.27),(-.86,.27),(-.58,.09)]])
    m.tube('373d42',(-1.12,0,0),(-1.13,0,0),.07)
    m.write('practica')


def merchant():
    m=Model()
    m.part('Casco')
    hull=[(-73,8),(-56,11),(35,11),(57,9),(76,.14)]
    for d in [-1,1]:
        for (a,w),(b,v) in zip(hull,hull[1:]):
            m.face('786656',(a,9,0),(b,9,0),(b,9,d*v),(a,9,d*w))
            for h,k,col in [(-2,2,'9b4c37'),(2,8,'303944'),(8,9,FOAM)]:
                m.face(col,(a,h,d*w),(b,h,d*v),(b,k,d*v),(a,k,d*w))
    m.box('384351',(-73,4,0),(.4,10,16))
    m.part('Puente')
    for i in range(3):
        h=10.6+i*3
        m.box('dcd5bb',(-45+i,h,0),(21-i*4,3,18))
        m.box(FOAM,(-44+i,h+1.5,0),(23-i*4,.4,19))
        for d in [-1,1]:
            m.box(INK,(-44+i,h+.5,d*9),(13-i*2,.89,.16))
    for i,col in enumerate([BLUE,FOAM,BLUE,INK]):
        m.box(col,(-51,18.8+i*2,0),(5,2,5.5))
    m.part('Bodegas')
    for x in [-20,4,28,50]:
        m.box('8b7861',(x,10,0),(15,2,13))
        m.box('504a43',(x,11,0),(15.3,.44,13.4))
    for x in [-30,-6,18,42]:
        m.box('c2985b',(x,17,0),(.9,18,.9))
        for d in [-1,1]:
            m.tube('c0ad81',(x,12,0),(x+12,21,d*5),.45)
            m.tube(INK,(x,26,0),(x+12,21,d*5),.14,4)
    m.write('mercante')


def headland():
    # Cortes paralelos de roca, pasto y turba para las costas de fondo.
    m = Model()
    m.part('Turba')
    rng = np.random.default_rng(1982)
    previous = None
    for i in range(61):
        x = 55*(i-30)
        width = max(.025, sin(i*pi/60))**.68
        z = 67*sin(.009*x)+103*cos(.004*x)+rng.uniform(-17, 17)
        h = width*(145+44*sin(.006*x)+24*cos(.014*x)+rng.uniform(-7,7))
        section = [(x,-5,z-18),(x,.9,z-10),(x,.95,z),(x, .23*h,z+23),
                   (x,.34*h,z+40),(x,.72*h,z+160),(x,h,z+332),(x,-6,z+830)]
        if previous:
            for k,palette in enumerate([['565d5d'],['cdd9d6'],['555450','4d4d46','6a6253'],
                                        ['736f58','757059'],['7a764e','6f6f49','656440'],
                                        ['8a885f','777952','797654'],['595c43']]):
                m.face(rng.choice(palette),previous[k],previous[k+1],section[k+1],section[k])
        previous = section
    m.write('costa')


if __name__ == '__main__':
    skyhawk()
    practice_store()
    merchant()
    headland()
