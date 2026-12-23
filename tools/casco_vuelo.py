"""Casco del hangar y del piloto equipado. +Z al frente, cotas en mm.

python3 tools/casco_vuelo.py genera el objeto suelto. personal_mh.py usa el mismo
patrón y las mismas UV para montarlo en la cabeza, con la máscara de oxígeno.
"""
from math import cos, exp, pi, sin, sqrt
from pathlib import Path
import numpy as np

# UV2.x selecciona el acabado en casco.gdshader. El visor es una pieza aparte.
FIBRA, GOMA, ACERO, CINTA, CUERO, CALCA = range(6)
BLANCO, NEGRO, GRAFITO = 'deddd6', '232728', '434845'
CENTRO = 100.


def mix(a, b, t):
    return a+(b-a)*t


def smooth(t):
    t = min(1.,max(0.,t))
    return t*t*(3-2*t)


class Pieza:
    def __init__(self):
        self.points, self.faces, self.uv, self.detail, self.colors = [],[],[],[],[]

    def patch(self, sample, nu, nv, color, kind, *, flip=False, loop=False, mapping=None):
        """Separar la costura UV del índice espacial para suavizar los anillos."""
        first = len(self.points)
        rgb = np.array(list(bytes.fromhex(color)))/255.
        rgb = np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
        stride = nu+1
        for j in range(nv+1):
            for i in range(stride):
                u,v = i/nu,j/nv
                self.points.append(sample(u,v))
                self.colors.append(rgb)
                self.detail.append([kind,0.])
                s,t = mapping(u,v) if mapping else (u,v)
                self.uv.append([s,1.-t])
                if i and j:
                    a = first+(j-1)*stride+i-1
                    b,c,d = a+stride,a+stride+1,a+1
                    def index(k):
                        return (k-nu if loop and (k-first)%stride==nu else k,k)
                    for tri in [(a,b,c),(a,c,d)]:
                        self.faces.append([index(k) for k in (tri[::-1] if flip else tri)])

    def rail(self, path, radius, color=NEGRO, kind=GOMA, sides=7):
        """Ribete de sección redonda. El marco acompaña la curva sin saltos."""
        points = np.asarray(path,float)
        tangent = np.gradient(points,axis=0)
        tangent /= np.linalg.norm(tangent,axis=1,keepdims=True)
        u = np.eye(3)[np.argmin(abs(tangent[0]))]
        frames = []
        for t in tangent:
            v = np.cross(t,u)
            v /= np.linalg.norm(v)
            u = np.cross(v,t)
            frames.append((u,v))
        def sweep(a,b):
            n = round(b*(len(path)-1))
            x,y = frames[n]
            return points[n]+radius*(cos(a*2*pi)*x+sin(a*2*pi)*y)
        self.patch(sweep,sides,len(points)-1,color,kind,loop=True,flip=True)

    def disc(self, center, axis, radius, thickness, color, kind=ACERO, n=16):
        axis = np.array(axis,float)
        axis /= np.linalg.norm(axis)
        u = np.eye(3)[np.argmin(abs(axis))]
        u = np.cross(axis,u)
        u /= np.linalg.norm(u)
        v = np.cross(axis,u)
        def profile(a,b):
            r,h = [(1.,0.),(1.,.78),(.87,1.),(.015,1.)][round(3*b)]
            return center+axis*thickness*h+radius*r*(cos(a*2*pi)*u+sin(a*2*pi)*v)
        self.patch(profile,n,3,color,kind,flip=True,loop=True)

    def export(self, glb, name, center, head):
        xyz = np.array(self.points)*.001+center
        weights = np.tile(head,(len(xyz),1)) if head is not None else None
        geom = xyz,np.array(self.uv),np.array(self.faces),weights,np.array(self.colors)
        glb.mesh(name,geom,None,0,rough=.14 if name=='Visor' else .38,
                 metal=.16 if name=='Visor' else 0.,detail_uv=self.detail)


def cup(a, v, lining=False):
    # Visera abierta en el frente, pabellones largos a los lados y nuca recortada.
    front = cos(a)
    base = -94.+139.*smooth((front-.34)/.37)+26.*smooth((-front-.02)/.83)
    y = mix(141.,base,.5-.5*cos(pi*(.006+.994*v)))
    r = max(0.,1.-(max(0.,y)/141.)**2)**.46
    r *= 1.-.044*(min(0.,y)/94.)**2
    p = np.array([116.*r*sin(a),y,139.*r*front-3.])
    if lining:
        p *= [.817,.873,.832]
        p[1] -= 7.
    return p


def shell(m, loose):
    def outside(u,v):
        return cup((u-.5)*2*pi,v)
    m.patch(outside,64,27,BLANCO,FIBRA,loop=True)
    m.disc([0,140.,-3.],[0,1,0],3.1,1.,BLANCO,FIBRA,10)
    rim = [outside(u,1.) for u in np.linspace(0,1,89)]
    m.rail(rim,4.2,'262927',GOMA,8)
    if loose:
        # La copa está realmente abierta. El labio de cuero une exterior y forro.
        def inside(u,v):
            return cup((u-.5)*2*pi,v,True)
        m.patch(inside,48,15,'282623',CUERO,flip=True,loop=True)
        def lip(u,v):
            p = mix(outside(u,1.),inside(u,1.),v)
            p[1] -= 5.2*sin(pi*v)
            return p
        m.patch(lip,64,6,'413d36',CUERO,loop=True)
        m.rail([lip(u,.82) for u in np.linspace(0,1,77)],1.4,'695e4b',CINTA)
        for j in range(6):
            def cushion(u,v):
                a = (j+u*.955)*pi/3
                p = cup(a,.15+.55*v,True)
                return p*(1.-.064*(sin(pi*u)*sin(pi*v))**.57)
            m.patch(cushion,8,7,'383833',CUERO,flip=True)
    # Bandera pintada, adherida al radio de la nuca.
    for row,c in enumerate(['6793ac','e1dfcb','6793ac']):
        def flag(u,v):
            h = 5.+(row+v)*8.5
            a = (u-.5)*.409
            r = (1.-(h/141.)**2)**.46
            return [117.*r*sin(a),h,-3.-140.*r*cos(a)]
        m.patch(flag,12,1,c,CALCA)
    m.disc([0.,17.75,-142.6],[0,0,-1],3.1,.55,'b39148',CALCA,10)


def optical(m, lens):
    # Pantalla ahumada con rebaje nasal. Las dos guías se reúnen en la carcasa.
    def glass(u,v):
        a = (u-.5)*2.43
        lo = -43.+27.*abs(sin(a))**6+23.*exp(-42.*a*a)
        y = mix(58.-27.*abs(sin(a))**4,lo,v)
        return np.array([(126.-.0026*y*y)*sin(a),y,21.+145.*cos(a)-.0048*y*y])
    lens.patch(glass,44,11,'1b2528',GOMA)
    m.rail([glass(t,1.) for t in np.linspace(0,1,51)],2.4)
    def cover(u,v):
        a = (u-.5)*2.62
        c = cos(a)
        low = 52.-31.*abs(sin(a))**5
        high = 87.+42.*c*c
        y = mix(low,high,v)
        r = (1.-(y/143.)**2)**.46
        return np.array([(117.*r+14.*(1.-v))*sin(a),y,
                          141.*c*r-2.+(1.-v)**1.18*(29.+15.*c)])
    m.patch(cover,44,13,'e1e0d8',FIBRA)
    m.rail([cover(t,.0) for t in np.linspace(0,1,51)],3.5)
    m.rail([cover(t,.035) for t in np.linspace(0,1,51)],1.8,'cfcec6',FIBRA)
    for side in (-1,1):
        end = .5+side*.5
        m.rail([cover(end,t) for t in np.linspace(0,1,15)],3.,'414543')
        m.rail([glass(end,t) for t in np.linspace(0,1,12)],3.3)
        for t in [.07,.38,.71]:
            uk = .5+side*.446
            axis = [.89*side,.33+.25*t,.41]
            m.disc(cover(uk,t)-np.array(axis),axis,3.2,2.1,'858779',n=10)
    # Corredera central y perilla de bloqueo del visor.
    track = np.array([cover(.5,v) for v in np.linspace(.105,.91,21)])
    m.rail(track,4.,'373c3c')
    for side in (-1.,1.):
        m.rail(track+[side*4.7,0.,0.],1.45,'b3b4aa',ACERO)
    axis = np.array([0.,.55,.835])
    m.disc(track[4],axis,8.,5.,'868a83')
    m.disc(track[4]+axis*4.,axis,10.,5.,'373737',GOMA,20)
    m.disc(track[4]+axis*8.,axis,5.2,2.,'86847b')


def fittings(m, loose):
    for s in (-1.,1.):
        # Almohadilla de auricular, pivote y receptor de la bayoneta de la máscara.
        axis = np.array([s,0.,0.])
        ear = np.array([s*108.,-36.,-4.])
        m.disc(ear,axis,51.,8.,'c5c4b8',FIBRA,28)
        m.disc(ear+axis*6.,axis,44.,4.,'d3d2c9',FIBRA,28)
        if loose:
            m.disc(ear-axis*13.,-axis,44.,14.,'191d1e',GOMA,24)
            pad = [ear-axis*27.+[0.,39.*sin(a),31.*cos(a)] for a in np.linspace(0,2*pi,29)]
            m.rail(pad,8.,'433d36',CUERO,10)
        for y,z in [(27.,43.),(-35.,-4.)]:
            p = np.array([s*110.,y,z])
            m.disc(p,axis,12.,10.,'323536',GOMA)
            m.disc(p+axis*9.,axis,9.,3.,'9d9c8d')
            m.disc(p+axis*11.,axis,4.,2.,'424847')
        def plate(u,v):
            return [s*(118.+3.*sin(pi*u)),-19.-49.*v-4.*u,23.+22.*u-12.*v]
        m.patch(plate,5,6,'565b57',ACERO,flip=s<0.)
        for u in [0.,1.]:
            m.rail([plate(u,t) for t in [0.,1.]],2.4,'94958b',ACERO)
        for v in [.12,.88]:
            m.disc(np.array(plate(.5,v))-axis,axis,3.,3.,'b4af9f',n=10)
        for y in [-15.,-47.]:
            m.rail([[s*120.,y,29.],[s*118.,y-3.,46.],[s*105.,y-6.,66.]],4.1,'343a3c')
        if loose:
            # El barboquejo descansa por dentro del borde al apoyar el casco.
            def strap(u,v):
                return [s*(109.-66.*v**1.8),-58.-32.*sin(2.6*v)+8.*v,8.+21.*u+18.*v]
            m.patch(strap,3,13,'615b46',CINTA)
            m.rail([strap(.08,t) for t in np.linspace(0,1,15)],1.2,'978a65',CINTA)
            m.disc([s*115.,-69.,9.],axis,5.3,4.,'a19979')


def build(glb, center=None, head=None):
    loose = head is None
    if loose:
        center = np.array([0.,CENTRO*.001,0.])
    m,lens = Pieza(),Pieza()
    shell(m,loose)
    optical(m,lens)
    fittings(m,loose)
    m.export(glb,'Casco',center,head)
    lens.export(glb,'Visor',center,head)


def export(path):
    from personal_mh import Glb
    glb = Glb()
    build(glb)
    glb.write(path)


if __name__=='__main__':
    export(Path(__file__).resolve().parents[1]/'assets/models/casco.glb')
