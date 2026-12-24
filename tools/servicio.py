"""Campera de servicio de Operaciones. Patrón de ficción para el cuerpo hm08.

Y se mide a partir de la articulación del hombro. Las piezas que van cosidas
a la prenda toman de ella tanto la curvatura como los pesos del esqueleto.
"""
from math import cos, pi, sin
import numpy as np

from vestuario import CANVAS, Trim, bindings, collar, joint, panel, pockets, smooth

# Identificadores de los materiales de equipo_trueno.gdshader y colores lineales.
SARGA, CAMISA, CORBATA, BADANA = range(10, 14)
TAPETA = 16
AZUL = (.034, .053, .087)
RIBETE = (.018, .026, .044)
CELESTE = (.145, .227, .318)
TINTA = (.013, .023, .045)


def camisa(human, base, cloth):
    """Un solo pie de cuello, cerrado por el nudo. Las puntas doblan hacia
    fuera desde el borde superior y entran bajo la solapa de la campera."""
    spine, neck = [np.eye(len(human.bones))[human.bones.index(name)]
                   for name in ('spine_03','neck_01')]

    def at(x,y,z):
        b = .22*smooth((y-.015)/.078)
        return np.array([x,base+y,z]),spine*(1.-b)+neck*b

    # La línea del escote baja hacia el nudo. A diferencia de un tubo
    # horizontal no deja una segunda punta sobre la pala al girar la cabeza.
    rows = np.array([
        (82,53,56,24),(91,67,72,23),(90,72,76,22),(84,74,78,22),
        (66,79,86,18),(43,90,103,11),(17,104,120,7),(-12,112,137,3),
        (-48,119,150,1),(-84,121,155,0),(-124,119,156,0)
    ])*.001

    def breast(u,v,edge):
        a = (u-.5)*2*pi
        y,span,r,z = rows[round(v*(len(rows)-1))]
        back = max(0.,-cos(a))
        opening = max(0.,cos(a))**8*(1.-smooth(v/.5))
        band = .014*sin(a)**2*(1.-smooth(v/.51))
        return at(span*sin(a),y-.012*back-.017*opening+band,
                  z+r*cos(a)+(.016+.083*v*v)*back)
    start = len(cloth.points)
    cloth.patch(breast,CANVAS,56,len(rows)-1,CELESTE,kind=CAMISA)
    for i in range(start,len(cloth.points)):
        p = cloth.points[i]
        # Sombra de contacto de la vuelta y de la corbata.
        cloth.colors[i] *= .52+.23*smooth((abs(p[0])-.017)/.021)

    for side in (-1,1):
        def leaf(u,v,edge):
            top = np.array([.013+.056*u,.080+.018*u,.114-.059*u**1.65])
            tip = np.array([.043+.036*u,.016+.043*u,.145-.035*u])
            x,y,z = (1.-v)*top+v*tip
            y += side*.0022+.002*sin(pi*u)
            x -= .011*sin(pi*v)*(1.-u)
            z += .005*sin(pi*u)+.005*sin(pi*v)-(.006 if edge else 0.)
            return at(x*side,y,z)
        cloth.patch(leaf,CANVAS,12,12,(.186,.271,.353),.024,kind=CAMISA)

    def blade(u,v,edge):
        y = .048-.148*v
        z = np.interp(y,[-.100,-.073,-.043,-.012,.017,.043],
                     [.146,.150,.155,.146,.135,.125])
        # Hendidura bajo el nudo. La pala se ensancha y va perdiendo
        # el pliegue a medida que desaparece dentro de la tapeta.
        dent = .005*np.exp(-((u-.54+.08*v)/.145)**2-5.*v)
        x = (2*u-1)*(.014+.031*v)+.001*sin(5.*v)
        return at(x,y,z+.006*sin(pi*u)-dent-(.004 if edge else 0.))
    cloth.patch(blade,CANVAS,14,18,TINTA,.023,kind=CORBATA)

    rings = [(78,2,98,2),(84,18,100,12),(83,24,104,16),
             (78,25,107,17),(72,24,109,17),(56,18,116,16),
             (46,16,120,15),(43,15,121,14),(42,10,122,10),(43,1,121,1)]
    def knot(u,v,edge):
        a = (u-.5)*2*pi
        y,span,z,depth = rings[round(v*(len(rings)-1))]
        return at(.001*(span*sin(a)+1.2*cos(pi*v)),.001*(y+2.3*sin(a)),
                  .001*(z+depth*cos(a)+3*sin(a)**2))
    cloth.patch(knot,CANVAS,28,len(rings)-1,(.015,.025,.044),kind=CORBATA)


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
            length = .201-.088*u
            z = .040+(v-.5)*.048+.006*(1.-u)
            p,w = top(side*length,-z,.002 if edge else .005)
            return p,w
        trim.patch(band,CANVAS,14,6,RIBETE,.028,kind=SARGA)

        def slide(u,v,edge):
            p,w = band(u,v,False)
            return p+[0,.0016,0],w
        badge.patch(slide,CANVAS,15,7)


def frente(front,cloth,metal):
    # Cruzar ambas orillas tomando los mismos pesos que la campera. La
    # tapeta pisa la V, sigue la curva del vientre y se pliega sobre el canto.
    def closure(x,y,h):
        a,wa = front(-.063,y,0.)
        b,wb = front(.063,y,0.)
        t = .5+x/.126
        p = (1-t)*a+t*b
        p[2] += .005+.010*sin(pi*t)+h
        return p,(1-t)*wa+t*wb

    def fly(u,v,edge):
        x = (u-.5)*.082-.005+.0014*sin(11.*v)
        y = -.068-.369*v-.005*(1.-u)**3
        tuck = .003*sin(u*pi)-.005*smooth((u-.73)/.21)
        p,w = closure(x,y,.004+tuck-(.006 if edge else 0.))
        return p,w
    cloth.patch(fly,CANVAS,12,36,AZUL,.011,kind=TAPETA)

    def overlap(u,v,edge):
        x = (u-.5)*.036+.002+.0014*sin(11.*v)
        y = -.066-.370*v-.006*(1.-u)**2
        h = .010+.002*sin(pi*u)+.0015*sin(14.*v)-(.005 if edge else 0.)
        return closure(x,y,h)
    cloth.patch(overlap,CANVAS,7,34,AZUL,.009,kind=TAPETA)
    for y in [-.086,-.190,-.294,-.397]:
        fastener(metal,closure,.003,y,.014,.0056)

    # Puntos de corte de la vista, desde el hombro hasta debajo del broche.
    # Se solapan con la pechera para que el interior quede cerrado al inclinarse.
    cut = np.array([(53,61,93),(24,46,120),(15,28,136),(16,12,146),
                    (14,-9,154),(9,-33,161),(4,-57,166),(0,-79,162)])*.001
    steps = np.linspace(0.,1.,len(cut))
    for side in (-1,1):
        def facing(u,v,edge):
            x,y,z = [np.interp(v,steps,col) for col in cut.T]
            outer,w = front(side*.087,y,0.)
            width = .024+.021*sin(pi*v)**2+.009*v
            outer[0] = side*(x+width*u)
            outer[2] = z+.003*sin(pi*u)-.010*u**2-.0015*np.exp(-((u-.21)/.07)**2)
            if edge:
                outer[2] -= .008
            return outer,w
        cloth.patch(facing,CANVAS,12,21,AZUL,.025,kind=TAPETA)

        # El fuelle se aplana bajo la tapa. Las esquinas inferiores y la
        # punta junto al broche se recortan en el patrón, no en la textura.
        def pocket(u,v,edge):
            x = (u-.5)*(.115-.017*smooth((v-.84)/.16))
            y = -.169-.136*v+.008*(2*u-1)**6*v**3
            h = .004+.007*sin(pi*u)**.6*sin(pi*v)**.5
            return front(side*(.110+x),y,h-(.005 if edge else 0.))
        cloth.patch(pocket,CANVAS,14,14,AZUL,.018,kind=SARGA)

        def flap(u,v,edge):
            x = (u-.5)*(.120-.008*v**5)
            y = -.167-v*(.038+.016*(1.-abs(2*u-1)**1.4))
            h = .011+.003*sin(pi*v)+.002*v-.003*np.exp(-((u-.5)/.14)**2)*v
            return front(side*(.110+x),y,h-(.006 if edge else 0.))
        cloth.patch(flap,CANVAS,16,7,AZUL,.031,kind=SARGA)
        fastener(metal,front,.110*side,-.206,.014)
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
