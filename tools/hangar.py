"""Escenografía de Río Gallegos para el plan de vuelo. Metros, salida al este (+X)."""
from math import sin, cos, pi
from modelos import Model, INK, BLUE, FOAM

m = Model()
box, tube = m.box, m.tube
STEEL, CHROME, TYRE, YELLOW, RED = '394a50', 'a8aeaa', '222629', 'df9c32', 'a43325'


def wheel(x, y, z, r, axle):
    for k, color, size in [(1, TYRE, 1), (1.03, CHROME, .55), (1.06, STEEL, .34), (1.09, 'dad2b2', .15)]:
        half = k * axle * .5
        tube(color,(x,y,z-half),(x,y,z+half),r*size,16)


def gear(x, z):
    for side in [-1, 1]:
        w = z+side*1.18
        tube('c7cab9',(x-.41,1.68,w),(x-.74,.31,w),.075)
        tube(CHROME,(x+.23,1.51,w),(x-.69,.57,w),.042)
        tube('868e7d',(x-.68,.65,w),(x-.76,.28,w),.093)
        box('a6afa6',(x-.49,1.24,w+side*.18),(.55,.73,.056))
        wheel(x-.74,.325,w,.325,.22)
        for dx in [-.35,.35]:
            box(YELLOW,(x-.74+dx,.06,w),(.16,.12,.36))
    tube(CHROME,(x+3.23,1.49,z),(x+3.44,.235,z),.065)
    tube('cacec4',(x+2.45,1.53,z),(x+3.41,.5,z),.04)
    tube('cacec4',(x+3.39,.54,z),(x+3.46,.24,z),.074)
    for side in [-1,1]:
        wheel(x+3.46,.229,z+side*.095,.23,.119)
        box('bfc3b6',(x+3.19,1.17,z+side*.14),(.73,.4,.029))


def cart(x, z, color):
    for dx in [-.56,.56]:
        for dz in [-.33,.33]:
            wheel(x+dx,.147,z+dz,.15,.13)
    box('2c3842',(x,.31,z),(1.55,.16,.98))
    box(color,(x,.695,z),(1.44,.71,.89))
    box('474c45',(x,1.064,z),(1.46,.064,.93))
    for k in range(7):
        box('2d3332',(x+.26,.49+.072*k,z+.453),(.71,.034,.015))
    for k in range(3):
        box('cfd0be',(x-.42,.58+.13*k,z+.453),(.25,.034,.014))
    tube(CHROME,(x+.68,.31,z),(x+1.57,.185,z),.046)


def structure():
    m.part('Galpon')
    box('687472',(-18,5,0),(.22,10,32))
    box('384953',(-18,1.8,0),(.27,3.6,32))
    box('b29258',(-17.846,3.61,0),(.035,.16,32))
    for n in range(65):
        box('495a5d',(-17.857,6.3,n*.5-16),(.055,5.12,.063))
    for s in [-1,1]:
        box('5b6d71',(-3,4.8,16*s),(30,9.6,.22))
        box('344b52',(-3,1.47,15.84*s),(30,3.,.17))
        box('deb454',(-3,3.,15.74*s),(30,.11,.05))
        for i in range(60):
            box('41545b',(-17.85+.5*i,4.37,15.83*s),(.055,2.55,.088))
        for k in range(12):
            for j in range(2):
                box('96b4b6' if k%4 else '798d90',(-16.75+k*2.5,6.29+j*1.18,s*15.82),(2.38,1.08,.087))
        for x in [-17.6,-12,-6,0,6,11.8]:
            box(STEEL,(x,4.65,s*15.45),(.32,9.3,.45))
            box('34414a',(x,4.65,s*15.16),(.58,9.3,.09))
            box(YELLOW,(x,.57,s*15.1),(.62,1.14,.19))
            tube(STEEL,(x,7.95,15.3*s),(x,11,0),.129,5)
            for n in range(6):
                a=s*2.5*n
                b=s*2.5*(n+1)
                tube(STEEL,(x,10.94-n*.495,a),(x,8.,b),.074,4)
                tube(STEEL,(x,10.94-n*.495,a),(x,8.,a),.066,4)
            box(STEEL,(x,8,0),(.24,.28,31))
        for k in range(14):
            box('2e3a41',(-3,11.24-.218*k,(.6+k*1.1)*s),(30,.21,1.17))
            box('4c5d62',(-3,11.05-.218*k,(.6+k*1.1)*s),(30,.16,.11))
        box('3b4d54',(12,4.45,s*13.15),(.47,8.9,6.))
        for i in range(4):
            box('657779',(12.3,4.38,s*(10.35+1.44*i)),(.1,8.65,.077))
    for x in [-16.,-10.,-4.,2.,8.]:
        for z in [-10,-3,4,11]:
            tube('252d2c',(x,8.6,z),(x,7.43,z),.021)
            tube('2f3e43',(x,7.4,z),(x,7.18,z),.38,10)
    # Portones, herramientas y cortavientos.
    for x in [-14,-8,-1,6]:
        for j in range(5):
            box('314047',(x+j*.76,1.17,-15.),(.745,2.32,.72))
            box('617376',(x+j*.76,1.2,-14.62),(.66,2.12,.042))
            for k in range(3):
                box('2c3941',(x+j*.76,1.87+k*.07,-14.59),(.34,.029,.02))
    # Armarios de piloto y perchas al fondo de la sala de operaciones.
    for bank in [0.,6.6]:
        for j in range(6):
            x=bank+.81*j
            box('222f33',(x,1.47,15.02),(.80,2.94,.8))
            box('39494c',(x,1.48,14.605),(.76,2.85,.05))
            box('22292b',(x+.245,1.485,14.559),(.08,.24,.05))
            box('beaf8c',(x,2.32,14.57),(.19,.088,.02))
            for k in range(4):
                box('242d32',(x,2.55+.056*k,14.559),(.38,.022,.024))
    for i in range(4):
        box('665338',(4.89,.41+i*.56,14.96),(1.42,.54,1.2))
    for z in [-11,-4,2,8,12]:
        for j in range(4):
            box('72634a',(-16.1+j%2*1.5,.49+j//2*.96,z),(1.46,.92,1.42))
            for dx in [-.55,.55]:
                box('988969',(-16.1+j%2*1.5+dx,.49+j//2*.96,z),(.122,.99,1.49))
    for s in [-1,1]:
        for i in range(6):
            tube(RED if i%3 else '34483f',(-9+i*.62,.0,s*6.6),(-9+i*.62,.88,s*6.6),.29,12)
            for y in [.22,.66]:
                tube('3f4543',(-9+i*.62,y,s*6.6),(-9+i*.62,y+.043,s*6.6),.303,12)
    for i in range(3):
        x,z = 90+12*i,-57+55*i
        box('968975',(x,2,z),(21,4,27))
        box('49545c',(x,4,z),(23,.5,29))
        for j in range(7):
            box('444e51',(x-10.58,1.63,z-11+j*3.64),(.18,3.26,3.49))
    # Torre y manga de viento frente a la plataforma.
    box('b3ae99',(54,5,-16),(4.6,10,4.6))
    for y in [1.8,4.8,7.8]:
        box('39434a',(52,y,-16),(1.,1.,2.8))
        box('39434a',(54,y,-14),(2.8,1.,1.))
    for y,span,hue in [(9.88,7,'434f55'),(10.59,5.5,'bcad88'),(11.39,6.,'37505a'),(12.17,7.6,'2f3a42')]:
        box(hue,(54,y,-16),(span,.8,span))
    tube(STEEL,(54,12,-16),(54,16,-16),.093)
    tube(FOAM,(28,.01,-5),(28,5.3,-5),.052)
    for i in range(6):
        tube(RED if not i%2 else FOAM,(28,5.15-.08*i,-5+i*.51),(28,5.07-.08*i,-4.49+i*.51),.34-.041*i)
    for i in range(36):
        x=i*4-16
        box('c5c7c0',(x,.54,23),(.06,1.08,.07))
    for i in range(9):
        box('6b6250',(39+i*11,.025,14),(10.8,.04,8))


def flag():
    m.part('Bandera')
    for i,col in enumerate([BLUE,FOAM,BLUE]):
        for j in range(40):
            points=[]
            for k in (j,j+1):
                x=-5.4+ k*.21
                z=-14.92+.15*cos(k*.64)+.034*sin(1.35*k)
                y=7.77-i*1.51-.055*cos(.54*k)
                points.append(((x,y,z),(x,y-1.52,z)))
            m.face(col,points[0][0],points[0][1],points[1][1],points[1][0])
    for i in range(32):
        a=i*pi/16
        p=[(-1.2+cos(a+b)*r,5.48+sin(a+b)*r,-14.65) for b,r in [(-.14,.21),(0,.606),(.14,.21)]]
        m.face('ca9228',*p)
    tube('eaba52',(-1.2,5.48,-14.68),(-1.2,5.48,-14.63),.309,20)


def table():
    m.part('Operaciones')
    box('634332',(6.4,1.,6.3),(3.64,.12,2.18))
    for x in [4.8,8.]:
        for z in [5.5,7.1]:
            box('424e4c',(x,.5,z),(.092,1,.088))
    for i,c in enumerate(['968261','e6d4ad','817151','d4c39f']):
        box(c,(4.87+.04*i,1.083+i*.035,6.52),(.48,.035,.78))
    for i in range(2):
        tube('292e30',(7.98,1.089,6.1+i*.1),(7.98,1.089,6.68+i*.1),.009)
        tube('e6bb7d',(7.98,1.089,6.06+i*.1),(7.98,1.089,6.1+i*.1),.007)
    tube('e1e3d2',(7.86,1.06,5.65),(7.86,1.196,5.65),.063,14)
    tube('40322b',(7.86,1.196,5.65),(7.86,1.197,5.65),.055,14)
    tube('293537',(5.,1.07,5.63),(5.,1.123,5.63),.15)
    tube('46534b',(5.,1.1,5.63),(5.,1.79,5.63),.025)
    tube('46534b',(5.,1.78,5.63),(5.47,1.95,5.77),.023)
    tube('31574f',(5.47,1.95,5.77),(5.47,1.81,5.77),.16,12)


if __name__ == '__main__':
    structure()
    flag()
    m.part('Plataforma')
    for x,z in [(0,0),(-4,-9)]:
        gear(x,z)
        # Escalera de servicio del lado de babor.
        for dx in (-.24,.24):
            tube(YELLOW,(x+3+dx,.05,z-1.89),(x+3+dx,2.84,z-.72),.032)
        for i in range(9):
            y=.21+.29*i
            tube('cda340',(x+2.76,y,z-1.9+.42*y),(x+3.24,y,z-1.9+.42*y),.038)
    for x,z,c in [(-6,4,'b03f2d'),(-1,-5.1,'be892f'),(7,-9,'ac472d'),(-10,-3,'b98742')]:
        cart(x,z,c)
    table()
    m.write('hangar')
