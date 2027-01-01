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
    # La misma fila de la plantilla se lee en proa y debajo del estabilizador.
    # Respetar las diagonales del loft para que la calca no atraviese el paño.
    m.part('Matriculas')
    profile = np.asarray(sections).T
    steps = np.linspace(0,pi,17)
    def station(i, j, s):
        x,y,h,w = sections[i]
        a = steps[j]
        return np.array((x,y+(h+.003)*cos(a),s*(w+.003)*sin(a)))

    for s in (-1,1):
        def stamp(x, a):
            i = bisect_right(profile[0],x)-1
            j = bisect_right(steps,a)-1
            p = (x-profile[0,i])/(profile[0,i+1]-profile[0,i])
            q = (a-steps[j])/(steps[j+1]-steps[j])
            if s<0:
                q = 1-q
                j += 1
            return ((1-max(p,q))*station(i,j,s) + min(p,q)*station(i+1,j+s,s)
                    + max(p-q,0)*station(i+1,j,s) + max(q-p,0)*station(i,j+s,s))
        # La base de la sonda obliga a subir la identificación de estribor.
        nose = (3.31,1.075 if s>0 else 1.18,.995,.442)
        for center, angle, width, height in [nose,(-4.616,1.237,.801,.378)]:
            def code(x, a):
                return uv.SIZE*(.5+s*(x-center)*.995/width), uv.SIZE*(.25+.49*(a-angle)/height)
            def cuts(mid, size, grid):
                start,end = mid-size*.5,mid+size*.5
                return [start]+[val for val in grid if start<val<end]+[end]
            m.patch(cuts(center,width,profile[0]),cuts(angle,height,steps),
                    stamp,code,material='Codigo',flip=s<0)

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
                    (x-.245,y+h,.009*s)],color='989780')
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
    pilot(m)
    canopy_glass(m)


def pilot(m):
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


def canopy_glass(m):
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


def painted_edges(m, point, project, spans, chord, side, moving=None):
    """Continuar el esmalte del extradós sobre los cantos de la superficie."""
    start,stop,hinge = moving or (9.,0.,0.)
    for a,b in zip(spans,spans[1:]):
        for edge in [1] if a>=start and b<=stop else [0,1]:
            inside = .018 if not edge else .982
            m.face([point(a,edge),point(b,edge),point(b,edge,-1),point(a,edge,-1)],
                   [project(a,edge),project(b,edge),project(b,inside),project(a,inside)],
                   flip=(side>0) != bool(edge))
    end = spans[-1]
    for a,b in zip(chord,chord[1:]):
        if stop>=end and b<=hinge:
            continue
        m.face([point(end,a),point(end,b),point(end,b,-1),point(end,a,-1)],
               [project(end,a),project(end,b),project(end-.026,b),project(end-.026,a)],
               flip=side>0)


SIDES = [(-1,'Babor'),(1,'Estribor')]
# Alerón desde el flap hasta la puntera y elevador en todo el estabilizador.
# Inicio, fin y bisagra en fracción de la cuerda.
AILERON = (2.26,3.94,.185)
ELEVATOR = (.04,2.04,.279)


def wing_surface(s):
    def point(z,u,sign=1,dy=0):
        x = uv.chord_x(z,u)
        chord_length = uv.chord_x(z,1)-uv.chord_x(z,0)
        foil = .009+.015*min(1,u/.08) + .036*chord_length*sin(u*pi)**.68
        return (x, -.395+.074*z+sign*foil+dy, s*z)
    span = [.4,.68,.88,1.16,1.49,1.93,2.21,2.26,2.6,3.09,3.55,3.91,3.94,4.03,4.105,4.16,4.19]
    chord = [0,.08,.185,.196,.29,.43,.55,.68,.76,.855,.868,.925,.979,1.]
    def project(z,u,sign=1):
        x = uv.chord_x(z,u)
        return uv.wing(s,x,z) if sign>0 else uv.underside(x,z)
    return point,span,chord,project


def stab_surface(s):
    def point(z,u,sign=1):
        depth = .008+.01*min(1.,u/.15)+(.075-.028*z)*sin(pi*u)
        if u==.279:
            depth -= .007
        return (uv.tail_x(z,u),1.06+.106*z+sign*depth,s*z)
    spans = [.04,.18,.68,1.02,1.55,1.91,2.04]
    lengths = [0,.147,.262,.279,.296,.48,.62,.83,.94,1.]
    def project(z,u,sign=1):
        return (uv.tail if sign>0 else uv.tail_lower)(uv.tail_x(z,u),z)
    return point,spans,lengths,project


def wings(m):
    for s,name in SIDES:
        m.part('Ala'+name)
        point,span,chord,project = wing_surface(s)
        fixed_wing(m,point,project,span,chord,s,AILERON,'34342c',(.185,.196,.855,.868))
        for z in [1.01,1.58,2.17,2.69,3.24,3.88]:
            # El extremo que apoya en el alerón se mueve con él.
            back = .185 if AILERON[0]<z<AILERON[1] else .08
            m.tube(point(z,back,-1,-.005 if back>.08 else 0),point(z,.31,-1,-.012),.03,SHADE,6,material='AceroPavonado')
            m.tube(point(z,.838,-1,-.025),point(z,.966,-1),.028,METAL,6,material='Aluminio')
        for z in [1.08,2.242,3.94]:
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


def control(m, part, surface, levels, chords, project, color, side=0, top=None):
    """Superficie de mando articulada. El último valor de chords es la bisagra.
    surface(nivel,u,cara) es la misma función de la parte fija, así la pintura
    coincide. side es cero en la deriva y el signo de Z en las alas.
    El borde de ataque es medio cilindro centrado en la bisagra. Al girar
    sigue tangente a la chapa fija y no deja un hueco. top pinta la punta."""
    m.part(part)
    # Cambiar envergadura por altura invierte el sentido de los triángulos.
    mirror = side>0
    for s in (-1,1):
        m.patch(levels,chords,lambda y,u:surface(y,u,s),lambda y,u:project(y,u,s),flip=(s<0)!=mirror)
    tail = chords[0]+(chords[1]-chords[0])*.6
    for a,b in zip(levels,levels[1:]):
        m.face([surface(a,chords[0],-1),surface(a,chords[0],1),surface(b,chords[0],1),surface(b,chords[0],-1)],
               [project(a,chords[0],1),project(a,tail,1),project(b,tail,1),project(b,chords[0],1)],flip=mirror)
    def axis(y):
        under,over = (np.array(surface(y,chords[-1],s)) for s in (-1,1))
        return (under+over)/2, (over-under)/2
    def nose(y,a):
        center,half = axis(y)
        return center+.97*(half*cos(a)+np.array([np.linalg.norm(half)*sin(a),0,0]))
    arc = np.linspace(0,pi,9)
    # En la punta el cilindro queda apenas por debajo de la tapa de la deriva.
    rows = levels[:-1]+[levels[-1]-(.006 if top else 0)]
    m.patch(rows,arc,nose,color=color,material='Esmalte',flip=not mirror)
    for y,cut,tint in [(levels[0],rows[0],color),(levels[-1],rows[-1],top or color)]:
        down = (y==levels[0])!=mirror
        slab(m,surface,y,chords,tint,down)
        for a,b in zip(arc,arc[1:]):
            m.face([axis(cut)[0],nose(cut,a),nose(cut,b)],color=tint,material='Esmalte',flip=down)


def slab(m, surface, y, chords, color, down=False):
    # Tapa entre las dos caras de un perfil.
    for a,b in zip(chords,chords[1:]):
        m.face([surface(y,a,-1),surface(y,a,1),surface(y,b,1),surface(y,b,-1)],
               color=color,material='Esmalte',flip=down)


def fixed_wing(m, point, project, spans, chords, side, moving, color, creases=()):
    """Ala o estabilizador sin el tramo móvil (desde, hasta, bisagra)."""
    start,end,hinge = moving
    split,low,high = chords.index(hinge),spans.index(start),spans.index(end)
    for sign in (1,-1):
        def surface(z,u):
            return point(z,u,sign)
        def mapping(z,u):
            return project(z,u,sign)
        m.patch(spans,chords[split:],surface,mapping,flip=sign*side>0,
                creases=[u for u in creases if u>hinge])
        for rest in (spans[:low+1],spans[high:]):
            if len(rest)>1:
                m.patch(rest,chords[:split+1],surface,mapping,flip=sign*side>0,
                        creases=[u for u in creases if u<hinge])
    painted_edges(m,point,lambda z,u:project(z,u,1),spans,chords,side,moving)
    if low:
        slab(m,point,start,chords[:split+1],color,side>0)
    if high<len(spans)-1:
        slab(m,point,end,chords[:split+1],color,side<0)


def moving_rows(spans, start, end, gap=.003):
    first = start+gap if start>spans[0] else start
    last = end-gap if end<spans[-1] else end
    return [first]+[z for z in spans if start<z<end]+[last]


def tail_surface():
    # El filete delantero prolonga el borde hasta el lomo del fuselaje.
    rows = [(.55,-5.28,-1.22,.128),(.706,-5.34,-1.405,.167),(.849,-5.36,-1.92,.151),
            (.937,-5.36,-2.28,.143),(1.06,-5.36,-2.65,.132),(1.29,-5.36,-2.985,.115),
            (1.74,-5.34,-3.425,.095),(2.19,-5.32,-3.857,.079),(2.65,-5.30,-4.306,.062),
            (2.772,-5.29,-4.47,.052),(2.82,-5.255,-4.69,.042)]
    # u = 1 sigue la bisagra. Las nervaduras tienen espesor en la propia
    # piel del timón, sin chapitas suspendidas ni pasadores de metal blanco.
    profile = np.asarray(rows).T
    levels = sorted(set(profile[0]) | {y+d for y in uv.RIBS for d in (-.019,0,.019)} | set(uv.RUDDER))
    chord = [0,.08,.68,.91,.965,1.,1.04,1.16,1.38,1.65,1.87,1.97,2.]
    ribs = set(uv.RIBS)
    def fin(y,u,s):
        back,front,w = (np.interp(y,profile[0],column) for column in profile[1:])
        hinge = uv.hinge(y)
        x = back+(hinge-back)*u if u<=1 else hinge+(front-hinge)*(u-1)
        ratio = max(0.,min(1.,(x-back)/(front-back)))
        depth = .007 + .009*ratio + w*sin(pi*ratio)**.73
        if y in ribs and 0<u<.965:
            depth += .011 if u<=.68 else .006
        if u==1 and y>1.31:
            depth -= .007
        return x,y,s*depth

    def project(y,u):
        return uv.fin(*fin(y,u,1)[:2])
    return fin,levels,chord,project


def empennage(m):
    m.part('Deriva')
    fin,levels,chord,project = tail_surface()
    # No permitir que una nueva silueta vuelva a recortar la bandera.
    x,y,width,height = uv.markings.FLAG
    for h in (y-height*.5,y+height*.5):
        assert uv.hinge(h)+.06 < x-width*.5 and x+width*.5 < fin(h,2,1)[0]-.06
    # El timón ocupa el tramo entre las dos costillas pintadas. Abajo queda el
    # cono con la luz de cola y arriba la punta con las antenas.
    split = chord.index(1.)
    low,high = (levels.index(y) for y in uv.RUDDER)
    for s in (-1,1):
        m.patch(levels,chord[split:],lambda y,u:fin(y,u,s),project,flip=s<0)
        for fixed in (levels[:low+1],levels[high:]):
            m.patch(fixed,chord[:split+1],lambda y,u:fin(y,u,s),project,flip=s<0)
        # Aro de la antena sobre la deriva. Ambos extremos entran en la
        # chapa siguiendo el estrechamiento de la punta.
        loop = []
        for a in np.linspace(-1.36,1.36,11):
            x = -4.573+.137*sin(a)
            y = 2.456-.091*cos(a)
            u = 1.+(x-uv.hinge(y))/(fin(y,2,s)[0]-uv.hinge(y))
            loop.append((x,y,fin(y,u,s)[2]+s*.022))
        for a,b in zip(loop,loop[1:]):
            m.tube(a,b,.009,'373932',6)
        for x,y,z in [loop[0],loop[-1]]:
            m.tube((x,y,z-.036*s),(x,y,z+.005*s),.022,'4a493c',8,tip=.015)
        m.part('Estabilizador'+('Babor' if s<0 else 'Estribor'))
        stab,spans,lengths,paint = stab_surface(s)
        fixed_wing(m,stab,paint,spans,lengths,s,ELEVATOR,'3d4230')
        m.part('Deriva')
    for a,b in zip(levels,levels[1:]):
        for u in [0,2] if b<=uv.RUDDER[0] or a>=uv.RUDDER[1] else [2]:
            inset = .048 if u==0 else 1.966
            m.face([fin(a,u,-1),fin(a,u,1),fin(b,u,1),fin(b,u,-1)],
                   [project(a,u),project(a,inset),project(b,inset),project(b,u)],flip=u==2)
    top = levels[-1]
    for a,b in zip(chord,chord[1:]):
        m.face([fin(top,a,-1),fin(top,a,1),fin(top,b,1),fin(top,b,-1)],
               [project(top,a),project(top-.022,a),project(top-.022,b),project(top,b)])
    slab(m,fin,uv.RUDDER[0],chord[:split+1],'3d4230')
    slab(m,fin,uv.RUDDER[1],chord[:split+1],'3d4230',True)
    m.tube((-5.206,2.819,0),(-5.05,2.819,0),.035,'444538',10,.019)
    m.tube((-5.19,2.848,0),(-5.095,2.848,0),.024,'9d3027',12,.021,material='LenteRoja')
    m.tube((-5.341,1.29,0),(-5.409,1.29,0),.039,'4a4937',12,.025)
    m.tube((-5.406,1.29,0),(-5.433,1.29,0),.021,'aaa394',10,.013,material='LenteClara')


def movable(m):
    # Al final para conservar el orden de las piezas que usan las escenas.
    fin,levels,chord,project = tail_surface()
    control(m,'Timon',fin,moving_rows(levels,*uv.RUDDER),[u for u in chord if u<=1.],
            lambda y,u,s:project(y,u),'474c38')
    for s,name in SIDES:
        for part,shape,(start,end,hinge) in [('Aleron',wing_surface,AILERON),('Elevador',stab_surface,ELEVATOR)]:
            point,spans,chord,project = shape(s)
            control(m,part+name,point,moving_rows(spans,start,end),[u for u in chord if u<=hinge],
                    project,'474c38',s)
            if part=='Aleron':
                for z in [2.69,3.24,3.88]:
                    m.tube(point(z,.08,-1),point(z,.185,-1,-.005),.03,SHADE,6,material='AceroPavonado')


def build(textures=True):
    jet = Jet()
    for fn in (airframe,canopy,wings,empennage,nozzle,movable):
        fn(jet)
    if textures:
        uv.paint(OUT,jet)
    jet.write(OUT)


if __name__ == '__main__':
    build()
