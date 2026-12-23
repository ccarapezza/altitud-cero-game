"""Campera de servicio de Operaciones. Patrón de ficción para el cuerpo hm08.

Y se mide a partir de la articulación del hombro. Las piezas que van cosidas
a la prenda toman de ella tanto la curvatura como los pesos del esqueleto.
"""
from math import cos, pi, sin
import numpy as np

from vestuario import CANVAS, Trim, bindings, collar, joint, panel, pockets, smooth

# Identificadores de los materiales de equipo_trueno.gdshader y colores lineales.
SARGA, CAMISA, CORBATA, BADANA = range(10, 14)
AZUL = (.034, .053, .087)
RIBETE = (.018, .026, .044)
CELESTE = (.145, .227, .318)
TINTA = (.013, .023, .045)


def camisa(human, base, cloth):
    """Pechera por debajo de la cremallera, pie de cuello y dos puntas.
    La corbata sale del nudo y desaparece por dentro de la campera."""
    spine, neck = [np.eye(len(human.bones))[human.bones.index(name)]
                   for name in ('spine_03','neck_01')]

    def at(x, y, z):
        b = .18*smooth((y-.02)/.085)
        return np.array([x, base+y, z]), spine*(1-b)+neck*b

    # Perfiles sucesivos del pie y el delantero, desde el interior del cuello.
    rows = np.array([
        (86,53,56,24),(96,65,68,23),(95,71,73,22),(90,72,74,22),
        (67,76,78,23),(54,81,87,20),(35,90,104,12),(7,105,127,7),
        (-24,116,142,3),(-57,121,154,1),(-99,121,163,-1),(-141,118,161,-2)
    ])*.001

    def breast(u,v,edge):
        a = (u-.5)*2*pi
        y, x, r, z = rows[round(v*(len(rows)-1))]
        back = max(0.,-cos(a))
        return at(x*sin(a), y-.014*back, z+r*cos(a)+.016*back+.083*back*v**2)

    cloth.patch(breast,CANVAS,56,len(rows)-1,CELESTE,kind=CAMISA)
    for side in (-1,1):
        # La pala se pliega sobre el nudo y termina con una punta viva.
        def leaf(u,v,edge):
            top = np.array([.012+.052*u,.093+.005*u,.119-.054*u**1.6])
            end = np.array([.043+.039*u,.009+.044*u,.148-.031*u])
            x,y,z = (1-v)*top+v*end
            z += .004*sin(pi*u)+.003*sin(pi*v)-(.005 if edge else 0.)
            return at(x*side,y,z)
        cloth.patch(leaf,CANVAS,9,9,(.204,.31,.412),.024,kind=CAMISA)

    def tie(u,v,edge):
        w = .013+.024*v
        y = .051-.187*v
        z = np.interp(y,[-.135,-.106,-.055,-.024,.007,.035,.042],
                     [.156,.17,.165,.156,.143,.125,.121])
        dent = .0035*np.exp(-((u-.55)/.15)**2-v*5)
        return at((2*u-1)*w+.002*sin(4*v),y,z+.005*sin(pi*u)-dent-(.004 if edge else 0.))
    cloth.patch(tie,CANVAS,10,14,TINTA,.03,kind=CORBATA)

    # Tapar ambas bocas del nudo. El extremo inferior abraza la pala.
    rings = [(87,1,98,1),(92,20,103,11),(91,25,107,16),
             (86,25,109,17),(63,18,116,16),(46,15,121,14),
             (42,14,122,14),(42,10,122,9),(43,1,121,1)]
    def knot(u,v,edge):
        a = (u-.5)*2*pi
        y,span,z,depth = rings[round(v*(len(rings)-1))]
        # Leve sesgo del nudo y frente más plano que la vuelta trasera.
        return at(.001*span*sin(a),.001*(y+2*sin(a)),.001*(z+depth*cos(a)+2*sin(a)**2))
    cloth.patch(knot,CANVAS,22,len(rings)-1,(.015,.025,.044),kind=CORBATA)


def fastener(metal, surface, x, y, depth, radius=.006):
    """Broche abombado con resalto en el canto."""
    section = [(1.,-.002),(1.,0.),(.87,.001),(.7,.0006),(.52,.001),(.008,.0015)]
    def stud(u,v,edge):
        r,h = section[round(v*(len(section)-1))]
        return surface(x+r*radius*cos(2*pi*u),y+r*radius*sin(2*pi*u),depth+h)
    metal.patch(stud,CANVAS,12,len(section)-1,(.71,.77,.8))


def boards(outfit,base,trim,badge):
    top = panel(outfit,[0,base,0],[1,0,0],[0,0,-1])
    for side in [-1,1]:
        # La punta de la hombrera se orienta hacia el cuello en ambos lados.
        def band(u,v,edge):
            length = .201-.098*u
            z = .040+(v-.5)*.048+.006*(1.-u)
            p,w = top(side*length,-z,.002 if edge else .005)
            return p,w
        trim.patch(band,CANVAS,14,6,RIBETE,.028,kind=SARGA)

        def slide(u,v,edge):
            p,w = band(u,v,False)
            return p+[0,.0016,0],w
        badge.patch(slide,CANVAS,15,7)


def frente(front,cloth,metal):
    # El frente del OBJ está abierto. Tender la tapeta entre las dos orillas
    # de la campera sin transferirle los pesos de la camisa de abajo.
    def closure(x,y,h):
        a,wa = front(-.063,y,0.)
        b,wb = front(.063,y,0.)
        t = .5+x/.126
        p = (1-t)*a+t*b
        p[2] += .006 + .008*sin(pi*t)+h
        return p,(1-t)*wa+t*wb

    cloth.tab(closure,0,-.273,.105,.328,CANVAS,.002,12,28,AZUL,.014,kind=SARGA)
    cloth.tab(closure,.004,-.271,.042,.324,CANVAS,.007,6,28,RIBETE,.019,kind=SARGA)
    cloth.tab(closure,.006,-.271,.035,.323,CANVAS,.010,5,26,AZUL,.02,kind=SARGA)
    for y in [-.127,-.255,-.391]:
        fastener(metal,closure,.006,y,.014)
    for s in (-1,1):
        # Las dos vistas del cierre siguen la V del escote.
        def facing(u,v,edge):
            x = .071*(1-v)+.003*v
            y = .063-.178*v
            p,w = front(s*max(.066,x),y,0.)
            p[0] = s*(x+.024*u)
            p[2] += .013+.010*v+.004*sin(pi*u)-(.007 if edge else 0.)
            return p,w
        cloth.patch(facing,CANVAS,5,18,AZUL,.028,kind=SARGA)

        # Los bolsillos originales quedan bajo las tapas y sus broches.
        cloth.tab(front,.110*s,-.238,.115,.135,CANVAS,.007,10,12,AZUL,.024,kind=SARGA)
        cloth.tab(front,.110*s,-.194,.119,.051,CANVAS,.012,12,5,AZUL,.042,kind=SARGA)
        fastener(metal,front,.110*s,-.2,.016)
    # Parche de cuero del aviador sobre la tetilla izquierda.
    cloth.tab(front,.105,-.079,.099,.051,CANVAS,.006,14,7,(.025,.022,.021),.036,kind=BADANA)


def tailor(human,outfit):
    cloth,metal,trim = Trim(),Trim(),Trim()
    base = joint(human,'upperarm_l')[1]
    front = panel(outfit,[0,base,0],[1,0,0],[0,1,0])
    patches = {'Pecho':Trim(),'Hombreras':Trim()}
    patches['Pecho'].tab(front,.105,-.079,.084,.029,CANVAS,.009,12,5,rim=0.)
    pockets(human,outfit,cloth,metal,patches)
    bindings(human,cloth)
    camisa(human,base,cloth)
    collar(human,base,trim)
    frente(front,cloth,metal)
    boards(outfit,base,trim,patches['Hombreras'])
    return cloth,metal,{'Campera':trim},patches
