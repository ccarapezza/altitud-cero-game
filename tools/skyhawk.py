"""Exterior del A-4B, en metros. +X hacia el morro, +Z a estribor.
python3 tools/skyhawk.py regenera sólo el avión y sus mapas.
"""
from pathlib import Path
from bisect import bisect_right
from math import pi, sin, cos
import json
import struct

import numpy as np
from scipy.interpolate import PchipInterpolator
import skyhawk_paint as uv

OUT = Path(__file__).resolve().parents[1] / "assets/models"
METAL, SHADE, DARK, PAINT, GREY = 'c8cbca', '414641', '202427', '54573c', 'afb1a5'


def _finish(rough, metal=0., **params):
    return dict(doubleSided=True, pbrMetallicRoughness=dict(
        metallicFactor=metal, roughnessFactor=rough, **params))


def _lens(rgb):
    return dict(_finish(.16), emissiveFactor=rgb)


# Los nombres de los acabados también quedan disponibles al abrir el GLB en Blender.
# El camuflaje usa factores unitarios porque ambos canales vienen del mapa ORM.
FINISHES = {
    'Camuflaje': dict(_finish(1., 1., baseColorTexture=dict(index=0), metallicRoughnessTexture=dict(index=1)),
                      occlusionTexture=dict(index=1), normalTexture=dict(index=3)),
    'Esmalte': _finish(.49),
    'Cristal': dict(_finish(.085, baseColorFactor=[.48,.72,.81,.21]), alphaMode='BLEND', doubleSided=False),
    'Codigo': dict(_finish(.54, baseColorTexture=dict(index=2)), alphaMode='MASK', alphaCutoff=.45),
    'AceroTermico': _finish(.37, 1.),
    'Aluminio': _finish(.31, 1.),
    'AceroPavonado': _finish(.45, .92),
    'Caucho': _finish(.82),
    'Antirreflejo': _finish(.88),
    'Tejido': _finish(.94),
    'Casco': _finish(.28),
    'Visor': _finish(.105),
    'LenteRoja': _lens([.18, .004, .002]),
    'LenteVerde': _lens([.002, .13, .045]),
    'LenteClara': _lens([.12, .11, .085]),
}


def _normals(faces, groups):
    """Normales por esquina. Grupo cero para caras planas y cortes duros."""
    cross = np.cross(faces[:,1]-faces[:,0], faces[:,2]-faces[:,0])
    lengths = np.linalg.norm(cross,axis=1)
    assert lengths.min() > 1e-9, faces[lengths.argmin()]
    normals = (cross / lengths[:,None]).repeat(3,axis=0)
    group = np.repeat(groups, 3)
    mask = group != 0
    if not mask.any():
        return normals
    # La costura de UV en ±pi duplica puntos. Ignorar ese redondeo sin
    # compartir normales entre piezas que sólo se tocan o tienen tapas.
    positions = faces.reshape(-1,3)[mask].round(7)
    keys = np.column_stack((group[mask],positions))
    vertices, indices = np.unique(keys,axis=0,return_inverse=True)
    indices = indices.ravel()
    # El ángulo de cada esquina evita que la diagonal elegida para triangular
    # un paño o la longitud de una sección sesguen la dirección del brillo.
    left = np.roll(faces, 1, axis=1) - faces
    right = np.roll(faces,-1, axis=1) - faces
    angles = np.arctan2(lengths[:,None], (left*right).sum(axis=2))
    smooth = np.zeros((len(vertices),3))
    np.add.at(smooth, indices, normals[mask] * angles.reshape(-1,1)[mask])
    length = np.linalg.norm(smooth,axis=1,keepdims=True)
    assert length.min() > 1e-9
    normals[mask] = (smooth/length)[indices]
    return normals


class Jet:
    """Grupos de suavizado por superficie, acabados PBR reutilizables por pieza."""
    def __init__(self):
        self.parts = {}
        self._group = 0

    def part(self, name, finish='Esmalte'):
        self.surfaces = self.parts.setdefault(name, {})
        self.finish = finish

    def new_group(self):
        self._group += 1
        return self._group

    def face(self, points, coords=None, color='ffffff', material=None, flip=False, group=0):
        if material is None:
            material = 'Camuflaje' if coords else self.finish
        tris = self.surfaces.setdefault(material, [])
        tex = [(u/uv.SIZE, v/uv.SIZE) for u,v in coords] if coords else [(0,0)]*len(points)
        for i in range(1,len(points)-1):
            ids = (0,i+1,i) if flip else (0,i,i+1)
            tris.append(([points[j] for j in ids], [tex[j] for j in ids], color, group))

    def patch(self, u, v, surface, mapping=None, creases=(), **kwargs):
        # Una articulación separa dos paños aunque ocupen la misma posición.
        groups = [self.new_group() for _ in range(len(creases)+1)]
        for a,b in zip(u,u[1:]):
            for c,d in zip(v,v[1:]):
                corners = [(a,c),(a,d),(b,d),(b,c)]
                points = [surface(i,j) for i,j in corners]
                tex = [mapping(i,j) for i,j in corners] if mapping else None
                self.face(points, tex, group=groups[bisect_right(creases,c)], **kwargs)

    def loft(self, sections, mapping=None, n=28, **kwargs):
        # (x, altura del eje, radio vertical, radio transversal, z)
        def at(i, a):
            x,y,h,w,z = sections[i]
            return (x,y+h*cos(a),z+w*sin(a))
        tex = (lambda i,a: mapping(sections[i][0],a)) if mapping else None
        self.patch(range(len(sections)),np.linspace(-pi,pi,n+1),at,tex,**kwargs)

    def tube(self, start, end, radius, color=METAL, n=8, tip=None, material=None):
        axis = np.subtract(end,start,dtype=float)
        axis /= np.linalg.norm(axis)
        u = np.cross(axis, [0,0,1] if abs(axis[2]) < .95 else [1,0,0])
        u /= np.linalg.norm(u)
        v = np.cross(axis, u)
        ring = [u*cos(a)+v*sin(a) for a in np.arange(n)*2*pi/n]
        r = tip if tip is not None else radius
        barrel = self.new_group()
        for a,b in zip(ring,ring[1:]+ring[:1]):
            self.face([start+radius*a,start+radius*b,end+r*b,end+r*a],color=color,material=material,group=barrel)
            self.face([start,start+radius*b,start+radius*a],color=color,material=material)
            self.face([end,end+r*a,end+r*b],color=color,material=material)

    def box(self, center, dims, color, material=None):
        corners = np.array([[i,j,k] for i in (-1,1) for j in (-1,1) for k in (-1,1)])
        p = center + corners * np.array(dims) / 2
        for side in ((0,2,6,4),(1,5,7,3),(0,4,5,1),(2,3,7,6),(0,1,3,2),(4,6,7,5)):
            self.face(p[list(side)], color=color, material=material)

    def write(self, out, filename='a4b', finishes=FINISHES, images=None):
        buf, views, accessors, meshes, nodes = bytearray(), [], [], [], []

        def attr(values, dim=3):
            arr = np.asarray(values,dtype='<f4').reshape(-1,dim)
            views.append(dict(buffer=0,byteOffset=len(buf),byteLength=arr.nbytes))
            buf.extend(arr.tobytes())
            accessors.append(dict(bufferView=len(views)-1,componentType=5126,count=len(arr),
                                  type='VEC'+str(dim),min=arr.min(axis=0).tolist(),max=arr.max(axis=0).tolist()))
            return len(accessors)-1

        count = 0
        materials = [dict(name=name, **params) for name,params in finishes.items()]
        material_index = {name:i for i,name in enumerate(finishes)}
        for name, parts in self.parts.items():
            primitives = []
            for mat, tris in parts.items():
                count += len(tris)
                faces, tex, cols, groups = zip(*tris)
                faces, tex = np.array(faces), np.array(tex)
                args = dict(POSITION=attr(faces),NORMAL=attr(_normals(faces,groups)))
                if 'baseColorTexture' in finishes[mat]['pbrMetallicRoughness']:
                    assert tex.min() >= 0 and tex.max() <= 1, (name,tex.min(),tex.max())
                    if mat in ('Camuflaje','Codigo'):
                        assert np.abs(np.linalg.det(tex[:,1:] - tex[:,:1])).min() > 1e-12, name
                    args.update(TEXCOORD_0=attr(tex,2))
                else:
                    c = np.array([list(bytes.fromhex(x)) for x in cols])/255.
                    linear = np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
                    args.update(COLOR_0=attr(linear.repeat(3,axis=0)))
                primitives.append(dict(attributes=args,material=material_index[mat]))
            nodes.append(dict(mesh=len(meshes),name=name))
            meshes.append(dict(name=name,primitives=primitives))

        maps = images if images is not None else ['a4b_'+k+'.png' for k in ('pintura','orm','matriculas','normal')]
        doc = dict(asset=dict(version='2.0',generator='Altitud Cero'),scene=0,
                   scenes=[dict(nodes=list(range(len(nodes))))],nodes=nodes,meshes=meshes,
                   accessors=accessors,bufferViews=views,buffers=[dict(byteLength=len(buf))],
                   materials=materials,textures=[dict(source=i) for i in range(len(maps))],
                   images=[dict(uri=uri) for uri in maps])
        js = json.dumps(doc,separators=(',',':')).encode()
        js += b' '*(-len(js)%4)
        header = struct.pack('<4sIIII',b'glTF',2,28+len(js)+len(buf),len(js),0x4e4f534a)
        (out/(filename+'.glb')).write_bytes(header+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
        print(filename,len(nodes),'piezas,',count,'triángulos')


def airframe(m):
    m.part('Fuselaje')
    sections = [(-5.20,.085,.46,.45),(-4.97,.092,.505,.48),(-4.6,.096,.55,.523),
                (-4.2,.105,.61,.575),(-3.8,.108,.665,.626),(-3.22,.103,.724,.679),
                (-2.62,.094,.774,.730),(-1.90,.083,.812,.765),(-1.25,.067,.845,.787),
                (-.48,.042,.875,.80),(.22,.018,.889,.806),(.98,.01,.89,.783),
                (1.62,.012,.85,.704),(1.95,.011,.817,.665),(2.3,.006,.783,.65),
                (2.68,-.015,.734,.64),(3.15,-.042,.671,.605),(3.55,-.069,.61,.558),
                (3.91,-.092,.56,.506),(4.28,-.119,.50,.466),(4.72,-.153,.433,.407),
                (5.09,-.17,.36,.365),(5.46,-.185,.274,.273),(5.71,-.19,.188,.18),
                (5.86,-.19,.112,.108)]
    m.loft([(*p,0) for p in sections],uv.body,32)
    m.tube((5.852,-.19,0),(5.934,-.19,0),.112,DARK,16,.065,material='Caucho')
    m.tube((5.932,-.19,0),(5.948,-.19,0),.055,METAL,14,.036,material='Aluminio')
    # Dos matrículas en una sola calca. Seguir la curvatura real de la piel.
    m.part('Matriculas')
    profile = np.asarray(sections).T
    for s in (-1,1):
        def stamp(x, a):
            y,h,w = (np.interp(x,profile[0],column) for column in profile[1:])
            return x, y+(h+.007)*cos(a), s*(w+.007)*sin(a)
        def code(x, a):
            return 1024+s*(x-3.15)*1740, (a-.96)*1024/.48
        m.patch([2.59,2.68,2.9,3.15,3.35,3.55,3.71], np.linspace(.96,1.44,7), stamp, code, material='Codigo',flip=s<0)

    m.part('Tomas')
    for s in (-1,1):
        # Entradas ovoides con labio, borde interior rojo y conducto hundido.
        rings = [(-.83,.035,.34,.16,.612),(-.43,.052,.47,.225,.648),
                 (.27,.068,.54,.287,.706),(.99,.094,.593,.311,.76),
                 (1.54,.132,.59,.334,.8),(1.93,.161,.555,.337,.827),
                 (2.055,.165,.537,.328,.835)]
        def intake(row,a):
            x,y,h,w,z = row
            # Perfil en D. La pared interna del conducto despeja el fuselaje.
            inner_edge = np.interp(x,[-.83,-.43,.27,.99,1.54,2.06],[.36,.47,.54,.63,.697,.685])
            inner_edge += .013*(1+sin(a)) + max(0,.33-w)*.48
            lateral = max(z+w*sin(a)*(1-.23*cos(a)**2), inner_edge)
            return (x+.058*cos(a), y+h*cos(a),s*lateral)
        def segment(rows, col=None, finish=None):
            tex = None if col else lambda i,a:uv.inlet(s,rows[i][0],a)
            m.patch(range(len(rows)),np.linspace(-pi,pi,25),lambda i,a:intake(rows[i],a),
                    tex,color=col or 'ffffff',flip=s<0,material=finish)
        segment(rings)
        lip = (2.084,.165,.518,.313,.835)
        segment([rings[-1],lip], '81705a')
        inner = (1.985,.165,.47,.274,.835)
        segment([lip,(2.069,.165,.486,.296,.835),inner],'9e392b')
        hole = (1.64,.156,.41,.247,.806)
        segment([inner,hole],'373331','Antirreflejo')
        m.face([intake(hole,a) for a in np.arange(24)*pi/12], color='111617', material='Antirreflejo')
        m.tube((1.03,.458,.962*s),(1.51,.496,1.047*s),.027,GREY,6)
    # Sonda recta a estribor y carenado de la base.
    m.part('Sonda')
    m.loft([(2.84,.001,.07,.07,.527),(3.26,.012,.127,.11,.612),
            (3.72,.008,.102,.097,.692),(4.15,.003,.052,.054,.716)],uv.probe,n=10)
    m.tube((3.99,.006,.714),(6.71,.006,.714),.043,'655d47',10,.037)
    for a,b,r,c,finish in [(4.09,4.2,.054,METAL,'Aluminio'),(6.36,6.58,.042,METAL,'Aluminio'),
                           (6.58,6.74,.066,SHADE,'AceroPavonado'),(6.74,6.87,.072,METAL,'Aluminio'),
                           (6.87,6.96,.048,DARK,'Caucho')]:
        m.tube((a,.006,.714),(b,.006,.714),r,c,12,material=finish)
    # Carenado dorsal bajo y antenas.
    m.part('Antenas')
    m.loft([(-1.78,.85,.024,.12,0),(-1.44,.882,.105,.22,0),(-.66,.888,.16,.28,0),
            (.22,.89,.14,.255,0),(.72,.882,.09,.19,0),(.89,.867,.02,.15,0)],uv.spine,n=14)
    for x,y,h in [(1.19,.88,.31),(-.85,-.76,-.27)]:
        for s in (-1,1):
            m.face([(x-.17,y,.018*s),(x+.13,y,.018*s),(x-.13,y+h,.009*s),
                    (x-.245,y+h,.009*s)],color='cbcbbd')
    m.tube((-.73,.992,0),(-.73,1.077,0),.066,'a13325',10,.04,material='LenteRoja')


def nozzle(m):
    m.part('Tobera','AceroTermico')
    for x1,x2,r1,r2,c in [(-5.18,-5.28,.462,.452,'6d6860'),(-5.28,-5.345,.452,.44,'938b7b'),
                           (-5.345,-5.38,.44,.414,'514b47'),(-5.38,-5.38,.414,.386,'b3a88e'),
                           (-5.38,-5.35,.386,.381,'514b42'),(-5.35,-5.14,.381,.357,'2d2b27'),
                           (-5.14,-4.995,.357,.321,'191a1b')]:
        m.loft([(x1,.085,r1,r1,0),(x2,.085,r2,r2,0)],n=32,color=c,flip=True)
    m.tube((-4.98,.085,0),(-4.998,.085,0),.323,'111316',32)
    m.tube((-5,.085,0),(-5.11,.085,0),.128,'443b32',16,.06)
    for i in range(24):
        a = i*pi/12
        def at(x,r,b):
            return (x,.085+r*cos(b),r*sin(b))
        m.face([at(-5.015,.123,a),at(-5.03,.33,a+.04),at(-5.03,.33,a+.17),
                at(-5.015,.123,a+.1)],color='2e2926')
        m.tube(at(-5.26,.45,a),at(-5.36,.433,a),.009,'514c46',5)
    # Gancho recogido y actuadores.
    m.part('Mecanismos')
    m.tube((-3.1,-.61,0),(-5.46,-.446,0),.036,'c8c1a5')
    for i in range(6):
        x,y = -3.48-.33*i,-.583+.023*i
        m.tube((x,y,0),(x-.131,y+.009,0),.038,DARK)
    m.tube((-5.46,-.446,0),(-5.55,-.376,0),.05,SHADE,material='AceroPavonado')
    for s in (-1,1):
        m.tube((-4.98,-.11,.44*s),(-4.26,-.12,.545*s),.028,METAL,material='Aluminio')
        m.tube((-3.38,.012,.673*s),(-2.54,.003,.738*s),.035,'494737')
        m.tube((-2.9,.006,.723*s),(-2.38,.003,.764*s),.019,METAL,material='Aluminio')
        m.tube((-2.24,.285,.728*s),(-1.77,.283,.757*s),.028,'353527',material='AceroPavonado')


def canopy(m):
    m.part('Puesto','Antirreflejo')
    # Bañera oscura y visera. Recubren la parte de la piel que queda bajo el cristal.
    m.loft([(2.24,.674,.124,.38,0),(2.68,.639,.114,.435,0),(3.15,.58,.11,.412,0),
            (3.52,.532,.093,.37,0),(3.82,.46,.07,.315,0)],color='202627',n=20)
    m.box((2.59,.797,0),(.24,.506,.53),DARK)
    m.box((2.56,1.061,0),(.18,.211,.357),SHADE,material='Tejido')
    m.box((2.66,1.078,0),(.048,.169,.311),'252925',material='Tejido')
    m.loft([(3.33,.61,.119,.249,0),(3.45,.604,.163,.286,0),
            (3.62,.56,.133,.254,0),(3.86,.48,.045,.129,0)],color='212829',n=12)
    for s in (-1,1):
        m.tube((2.559,1.158,.139*s),(2.582,1.214,.094*s),.012,'d8b747',material='Tejido')
        m.tube((2.582,1.214,.094*s),(2.591,1.179,.043*s),.012,'171a16',material='Tejido')
    m.part('Piloto','Tejido')
    m.loft([(2.63,.794,.125,.15,0),(2.82,.829,.161,.279,0),(3.03,.809,.128,.217,0),
            (3.21,.737,.069,.132,0)],color='4e5232',n=12,material='Tejido')
    # Casco, visor y manguera de la máscara. Se leen a través de la cúpula.
    m.loft([(2.718,1.04,.045,.075,0),(2.746,1.062,.106,.103,0),
            (2.804,1.063,.156,.146,0),(2.883,1.067,.17,.162,0),
            (2.96,1.073,.149,.146,0),(3.008,1.075,.12,.122,0),
            (3.053,1.079,.077,.076,0)],color='d6cfb7',n=18,material='Casco')
    m.loft([(2.895,1.075,.032,.16,0),(2.96,1.071,.081,.169,0),
            (3.047,1.074,.072,.137,0),(3.08,1.072,.044,.081,0),
            (3.088,1.068,.02,.041,0)],color='131c21',n=16,material='Visor')
    m.tube((3.006,1.017,0),(3.083,.96,0),.081,'433f35',material='Caucho')
    m.tube((3.078,.965,0),(3.124,.915,0),.045,'333935',material='Caucho')
    m.tube((3.124,.915,0),(3.17,.76,.112),.033,DARK,material='Caucho')
    for s in (-1,1):
        m.tube((2.86,1.043,.145*s),(2.86,1.043,.17*s),.057,'b9b599',12,.047,material='Casco')
        m.tube((2.89,1.035,.162*s),(3.05,.983,.07*s),.013,'393631',6)
        m.tube((2.8,.942,.194*s),(3.065,.899,.167*s),.036,'545835')
        m.tube((3.061,.897,.167*s),(3.233,.728,.12*s),.033,'414a33')
        m.tube((2.695,.955,.198*s),(2.873,.958,.15*s),.026,'b5a687')
        m.tube((2.873,.958,.15*s),(3.014,.767,.213*s),.026,'96886b')

    m.part('Cabina')
    hoops = [(1.38,.699,.172,.297),(1.79,.675,.316,.398),(2.08,.663,.457,.468),
             (2.24,.643,.543,.493),(2.56,.606,.681,.503),(2.87,.582,.752,.493),
             (3.10,.55,.75,.466),(3.356,.506,.665,.438),(3.46,.491,.625,.429),
             (3.70,.452,.423,.387),(4.03,.4,.154,.314),(4.225,.352,.055,.205)]
    # Interpolar el perfil longitudinal sin sobrepasar los arcos del marco.
    sections = np.asarray(hoops)
    profile = PchipInterpolator(sections[:,0],sections[:,1:])
    def glass(x,a):
        y,h,w = profile(x)
        return (x,y+h*cos(a),w*sin(a))
    angles = np.linspace(-pi/2,pi/2,25)
    m.patch(sections[:4,0],angles,glass,uv.hood)
    for i in (3,7,8,11):
        x = hoops[i][0]
        for a,b in zip(angles, angles[1:]):
            m.tube(glass(x,a),glass(x,b),.026 if i in (3,7) else .016,'454638',5)
    for s in (-1,1):
        for x,x2 in zip(sections[2:,0],sections[3:,0]):
            for angle in (pi*.50,pi*.474):
                m.tube(glass(x,s*angle),glass(x2,s*angle),.021,DARK,5,material='Caucho')
            if x >= hoops[8][0]:
                m.tube(glass(x,s*.63),glass(x2,s*.63),.023,'242b2a',5)
    m.part('Cristal','Cristal')
    stations = np.linspace(sections[3:-1,0],sections[4:,0],4,endpoint=False).T.ravel()
    m.patch(np.append(stations,hoops[-1][0]),angles,glass,color='e5f3fa')


def wings(m):
    for s,name in [(-1,'Babor'),(1,'Estribor')]:
        m.part('Ala'+name)
        def point(z,u,sign=1,dy=0):
            x = uv.chord_x(z,u)
            chord_length = uv.chord_x(z,1)-uv.chord_x(z,0)
            foil = .024 + .036*chord_length*sin(u*pi)**.68
            return (x, -.395+.074*z+sign*foil+dy, s*z)
        span = [.4,.68,.88,1.16,1.49,1.93,2.21,2.6,3.09,3.55,3.91,4.03,4.105,4.16,4.19]
        chord = [0,.08,.185,.196,.29,.43,.55,.68,.76,.855,.868,.925,.979,1.]
        for sign in (1,-1):
            def mapping(z,u):
                x = point(z,u)[0]
                return uv.wing(s,x,z) if sign>0 else uv.underside(x,z)
            m.patch(span,chord,lambda z,u:point(z,u,sign),mapping,flip=sign*s>0,
                    creases=(.185,.196,.855,.868))
        for a,b in zip(span,span[1:]):
            for u,col in [(0,'555342'),(1,'9a9380')]:
                m.face([point(a,u),point(b,u),point(b,u,-1),point(a,u,-1)],color=col)
            # Ranuras entre los alerones, los flaps y los slats.
            for u,v in [(.185,.196),(.855,.868)]:
                m.face([point(a,u,1,.002),point(a,v,1,.002),point(b,v,1,.002),point(b,u,1,.002)],color='39392d')
        for a,b in zip(chord,chord[1:]):
            m.face([point(4.19,a),point(4.19,b),point(4.19,b,-1),point(4.19,a,-1)],color='645b47')
        for z in [1.01,1.58,2.17,2.69,3.24,3.88]:
            m.tube(point(z,.08,-1),point(z,.31,-1,-.012),.03,SHADE,6,material='AceroPavonado')
            m.tube(point(z,.838,-1,-.025),point(z,.966,-1),.028,METAL,6,material='Aluminio')
        for z in [1.08,2.26,3.94]:
            m.face([point(z,0,1,.003),point(z+.018,0,1,.003),point(z+.018,.19,1,.003),
                    point(z,.19,1,.003)],color='34342c')
        light = 'db4134' if s<0 else '31b194'
        m.tube(point(4.18,.60,1),point(4.19,.96,1),.038,light,8,.029,
               material='LenteRoja' if s<0 else 'LenteVerde')
        m.tube(point(4.18,.06),point(4.19,.27),.028,'e7dfb4',8,material='LenteClara')
        m.tube((1.28,-.32,.91*s),(2.55,-.30,.91*s),.105,'4a4b3e',10,.065)
        m.tube((2.46,-.30,.91*s),(2.88,-.286,.91*s),.042,'505358',material='AceroPavonado')
        m.tube((2.83,-.286,.91*s),(2.93,-.285,.91*s),.059,SHADE,material='AceroPavonado')

        m.part('Depositos')
        # Tanques desmontables. Los soportes del polígono ocupan estos anclajes.
        z = 1.78*s
        m.loft([(-1.36,-.436,.046,.028,z),(-1.03,-.466,.195,.076,z),
                (.27,-.459,.204,.085,z),(.63,-.541,.09,.054,z),
                (.75,-.539,.024,.018,z)],color='787868',n=8)
        m.tube((-1.17,-.649,z),(.48,-.649,z),.108,GREY,8)
        radii = [(-2.53,.035),(-2.35,.084),(-1.93,.161),(-1.43,.235),(-.95,.304),
                 (-.44,.351),(.34,.36),(.91,.348),(1.45,.307),(1.88,.24),(2.16,.152),
                 (2.31,.064),(2.338,.017)]
        m.loft([(x,-.99,r,r,z) for x,r in radii],uv.tank,n=20)
        m.tube((-2.558,-.99,z),(-2.5,-.99,z),.042,METAL,material='Aluminio')
        for a in (-1,1):
            m.face([(-2.45,-.96,z),(-2.55,-.61,z+a*.35),(-2.29,-.64,z+a*.32),
                    (-1.78,-.94,z)],color='8e978f')


def empennage(m):
    m.part('Deriva')
    # El filete delantero prolonga el borde hasta el lomo del fuselaje.
    rows = [(.55,-5.28,-1.22,.128),(.706,-5.34,-1.405,.167),(.849,-5.36,-1.92,.151),
            (.937,-5.36,-2.28,.143),(1.06,-5.36,-2.65,.132),(1.29,-5.36,-2.985,.115),
            (1.74,-5.34,-3.425,.095),(2.19,-5.32,-3.857,.079),(2.65,-5.30,-4.306,.062),
            (2.772,-5.29,-4.47,.052),(2.82,-5.255,-4.69,.042)]
    def fin(i,u,s):
        y,b,f,w = rows[i]
        return b+(f-b)*u,y,s*(.018+w*sin(pi*u)**.64)
    chord = [0,.07,.18,.24,.36,.49,.62,.81,.95,1.]
    profile = np.asarray(rows).T
    for s in (-1,1):
        m.patch(range(len(rows)),chord,lambda i,u:fin(i,u,s),
                lambda i,u:uv.fin(*fin(i,u,s)[:2]),flip=s<0)
        # Costillas externas del timón, muy visibles desde la cámara de seguimiento.
        for y in np.linspace(1.42,2.72,10):
            back,front,w = (np.interp(y,profile[0],column) for column in profile[1:])
            end = min(front-.068,-4.77+.116*(y-1.42))
            def rib(x,dy):
                return x,y+dy,s*(.026+w*sin(pi*(x-back)/(front-back))**.64)
            xs = np.linspace(back+.005,end,6)
            group = m.new_group()
            for x,x2 in zip(xs,xs[1:]):
                m.face([rib(x,-.011),rib(x,.011),rib(x2,.011),rib(x2,-.011)],color='4a4937',group=group)
            m.tube(rib(end,0),rib(end,-.039),.019,METAL,5,material='Aluminio')
        m.tube((-4.38,2.29,.082*s),(-4.08,2.31,.075*s),.033,'555340')
        m.part('Estabilizador'+('Babor' if s<0 else 'Estribor'))
        def stab(z,u,sign=1):
            return (-5.015-.28*z+(2.12-.713*z)*u,1.06+.106*z+sign*(.018+(.075-.028*z)*sin(pi*u)),s*z)
        spans = [.04,.18,.68,1.02,1.55,1.91,2.04]
        lengths = [0,.147,.279,.31,.48,.62,.83,.94,1.]
        m.patch(spans,lengths,stab,lambda z,u:uv.tail(stab(z,u)[0],z),flip=s>0,creases=(.279,))
        m.patch(spans,lengths,lambda z,u:stab(z,u,-1),color='a3a49a',flip=s<0,creases=(.279,))
        for z0,z1 in zip(spans,spans[1:]):
            for edge in (0,1):
                m.face([stab(z0,edge),stab(z1,edge),stab(z1,edge,-1),stab(z0,edge,-1)],
                       color=METAL,material='Aluminio')
            m.tube(stab(z0,.28),stab(z1,.28),.012,SHADE,5,material='AceroPavonado')
        for a,b in zip(lengths,lengths[1:]):
            m.face([stab(2.04,a),stab(2.04,b),stab(2.04,b,-1),stab(2.04,a,-1)],color=PAINT)
        m.part('Deriva')
    for i in range(len(rows)-1):
        for u in [0,1]:
            m.face([fin(i,u,-1),fin(i,u,1),fin(i+1,u,1),fin(i+1,u,-1)],color='655f4d')
    for a,b in zip(chord,chord[1:]):
        m.face([fin(-1,a,-1),fin(-1,a,1),fin(-1,b,1),fin(-1,b,-1)],color='726955')
    m.tube((-5.22,2.821,0),(-5.078,2.82,0),.046,'ad3428',10,.035,material='LenteRoja')
    m.tube((-5.363,1.29,0),(-5.441,1.29,0),.037,'ded4b3',10,.024,material='LenteClara')


def build(textures=True):
    if textures:
        uv.paint(OUT)
    jet = Jet()
    for fn in (airframe,canopy,wings,empennage,nozzle):
        fn(jet)
    jet.write(OUT)


if __name__ == '__main__':
    build()
