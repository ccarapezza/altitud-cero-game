"""KC-130 y canasta. Metros, +X proa, +Y arriba, +Z estribor. python3 tools/hercules.py"""
from math import pi, sin, cos
import numpy as np
from skyhawk import Jet, OUT, _finish, _lens

BLACK, RUBBER, STEEL, FOAM = '172125', '343733', '9a9c94', 'e2dfce'
GOLD, BLUE, WHITE = 'e2ae38', '69b3d4', 'f8f7df'
SKIN = 'Chapa'
MATS = {SKIN:_finish(.52,.14),'Pintura':_finish(.61),'Vidrio':_finish(.15,.53),
        'Acero':_finish(.38,.73),'Verde':_lens([.1,.85,.27]),'Rojo':_lens([.97,.05,.02])}


def body(m):
    m.part('Casco', SKIN)
    shell = [(-16.22,1.75,.04,.06),(-15.65,1.8,.30,.38),(-14.2,1.82,.51,.76),
             (-12.4,1.7,.67,.96),(-10,1.42,.91,1.30),(-8,.96,1.23,1.63),
             (-6,.53,1.62,1.82),(-4.3,.12,1.97,1.91),(-3.6,0,2.03,1.95),
             (5.9,0,2.03,1.95),(8.82,.02,2.01,1.95),(9.9,.03,1.96,1.82),
             (10.6,-.08,1.79,1.65),(11.28,-.32,1.44,1.48),(11.98,-.62,1.02,1.23)]
    m.loft([(*p,0) for p in shell], n=36)
    m.part('Radomo','Pintura')
    m.loft([(11.94,-.62,1.024,1.24,0),(12.6,-.65,.87,.99,0),
            (13.10,-.61,.58,.67,0),(13.48,-.55,.26,.32,0),(13.56,-.53,.03,.04,0)],color=BLACK)
    m.part('Ventanillas','Pintura')
    for side in [-1,1]:
        s=side
        # Parabrisas con montantes, ventanillas laterales y ventanillas de observación.
        edges = [((11.98,.53,0),(10.91,1.62,0)),((11.90,.49,.67),(10.86,1.55,.69)),
                 ((11.55,.45,1.2),(10.72,1.37,1.22)),((10.88,.42,1.62),(10.30,1.3,1.53)),
                 ((10.10,.4,1.84),(9.95,1.25,1.63)),((9.45,.4,1.94),(9.40,1.18,1.73))]
        for (a,b),(c,d) in zip(edges,edges[1:]):
            a,b,c,d=[np.array(v)*[1,1,s] for v in (a,b,c,d)]
            m.face([a,b,d,c],color='284355',material='Vidrio')
            for begin,end in [(a,b),(b,d),(c,a)]:
                m.tube(begin,end,.041,'555b50',6)
        for x in [-5.03,-3.78,5.06,6.41,8.17]:
            z=1.95 if x>-4 else 1.9
            y=.12 if x>0 else .37
            m.tube((x,y,(z-.06)*s),(x,y,(z+.013)*s),.257,'3d413d',20)
            m.tube((x,y,(z+.014)*s),(x,y,(z+.026)*s),.212,'24303a',20,material='Vidrio')
        # Tren principal carenado, salidas de aire y uniones de compuertas.
        m.part('Casco',SKIN)
        m.loft([(x,y,h,w,1.76*s) for x,y,h,w in
                [(-4.93,-.77,.04,.05),(-4.35,-.86,.55,.40),(-3.4,-1.,.69,.56),
                 (.98,-1.,.69,.57),(2.5,-1.,.55,.5),(3.7,-.87,.04,.06)]],n=16)
        m.part('Ventanillas','Pintura')
        m.box((-.4,-1.66,1.84*s),(4.6,.049,.31),'454b46')
        for x in [1.24,1.42,1.60]:
            m.box((x,-.95,2.32*s),(.08,.31,.028),RUBBER)
        for x in [-5.52,-4.42]:
            m.tube((x,-.66,1.68*s),(x,.86,1.83*s),.022,BLACK)
        for x,y,w in [(7.48,.8,.76),(7.48,-.75,.76)]:
            m.box((x,y,1.83*s),(w,.042,.04),GOLD)
        for x in [7.1,7.86]:
            for a,b in zip([-.44,-.22,0,.22],[-.22,0,.22,.44]):
                m.tube((x,1.83*sin(a),1.96*s*cos(a)),(x,1.83*sin(b),1.96*s*cos(b)),.022,GOLD)
        # Límites de la rampa trasera y escape auxiliar.
        m.tube((-4.55,-1.35,s*1.28),(-10.18,1.02,s*1.11),.025,BLACK)
        m.tube((-10,1.14,s*1.32),(-15.15,1.74,s*.44),.018,RUBBER)
    m.tube((-15.64,1.8,0),(-16.5,1.95,0),.093,STEEL,10,.025)
    for x in [-5.6,3.9,8.1]:
        m.face([(x,2.01,0),(x-.23,2.52,0),(x-.39,2.49,0),(x-.53,2.01,0)],color='505743')
    m.tube((-2.32,2.16,0),(-2.32,2.33,0),.105,'ff7a48',10,material='Rojo')


def foil(m, spans, side, upright=False):
    # Secciones con borde de ataque redondeado, fuga delgada y un corte de timón.
    points=[(0,.018),(.16,.58),(.24,.69),(.58,1.),(.87,.72),(.965,.41),(1.,0.),
            (.965,-.31),(.87,-.52),(.58,-.62),(.24,-.49),(.16,-.39),(0,-.018),(0,.018)]
    def surface(i,j):
        d,x0,x1,y,h=spans[i]
        a,b=points[j]
        x=x0+(x1-x0)*a
        return (x,d,b*h) if upright else (x,y+b*h,d*side)
    m.patch(range(len(spans)),range(len(points)),surface,creases=(1,11,12),flip=(side<0) != upright)
    m.face([surface(-1,j) for j in range(13)],flip=side>0)


def wings(m):
    m.part('Planos',SKIN)
    foil(m,[(1.55,-14.95,-5.1,0,.35),(3.,-15.25,-9.9,0,.38),
            (7.95,-16.42,-13.36,0,.18),(8.42,-16.25,-13.64,0,.12)],1,True)
    for s in [-1,1]:
        m.part('Planos',SKIN)
        foil(m,[(0,-15.22,-10.82,2.16,.28),(4.3,-15.8,-12.02,2.36,.24),
                (7.86,-16.05,-12.97,2.54,.16),(8.14,-15.89,-13.22,2.55,.09)],s)
        foil(m,[(0,-2.47,3.47,1.74,.6),(7,-2.47,3.47,1.74,.57),
                (10,-2.32,3.36,1.76,.51),(16.3,-1.93,2.59,1.89,.32),
                (19.83,-1.67,2.1,2.02,.21),(20.2,-1.54,1.89,2.02,.12)],s)
        m.part('Insignias','Pintura')
        for z in (3.,5.6,8.4,11.,13.,15.6):
            x=-2.4+max(0,z-7)*.06
            m.loft([(x-.62,1.51,.02,.025,z*s),(x+.44,1.48,.18,.14,z*s),
                    (x+1.48,1.5,.11,.1,z*s)],color='65695b',n=10)
        for a,b in zip([2,7,10,16.3],[7,10,16.3,19.9]):
            def hinge(z):
                return (-1.50+.037*max(0,z-7),1.51+.036*max(0,z-7),s*z)
            m.tube(hinge(a),hinge(b),.026,'494e43',6)
        for i,c in enumerate((BLUE,WHITE,BLUE)):
            y=6.37+i*.255
            m.face([(-15.8,y,s*.23),(-13.29,y,s*.23),(-13.36,y+.252,s*.23),(-15.86,y+.252,s*.23)],color=c)
        m.tube((.5,2.02,s*20.12),(.5,2.02,s*20.25),.11,WHITE,12,material='Verde' if s>0 else 'Rojo')
        for i,c in enumerate((BLUE,WHITE,BLUE)):
            m.tube((3.36,.04,(1.956+i*.01)*s),(3.36,.04,(1.966+i*.01)*s),.65-.21*i,c,32)
        for z in (4.46,10.08):
            motor(m,z*s)
        m.part('Tanques',SKIN)
        m.box((.12,1.12,s*7.21),(2.8,1.04,.29),'ffffff')
        m.loft([(x,.06,r,r,s*7.21) for x,r in [(-4.55,.025),(-3.8,.32),(-2.35,.62),
                (-1,.69),(1.82,.69),(3.1,.59),(3.95,.36),(4.32,.05)]],n=20)
        pod(m,s)


def motor(m,z):
    m.part('Motores',SKIN)
    m.loft([(x,y,h,w,z) for x,y,h,w in [(-1.94,1.42,.19,.22),(-1.1,1.28,.68,.49),
            (1.,1.19,.92,.76),(3.9,1.11,.94,.75),(4.75,1.07,.86,.7),(5.09,1.18,.63,.63)]],n=24)
    m.part('Toberas','Pintura')
    m.tube((5.1,.98,z),(5.12,1.02,z),.54,BLACK,20)
    m.tube((5.1,1.28,z),(5.85,1.28,z),.35,STEEL,22,.29,'Acero')
    m.tube((5.84,1.28,z),(6.06,1.28,z),.29,'c2c3b7',20,.035,'Acero')
    m.tube((.92,.65,z),(-1.34,.53,z),.51,'696865',20,.39,'Acero')
    m.tube((-1.34,.53,z),(-1.365,.53,z),.343,BLACK,20)
    m.tube((-1.37,.53,z),(-1.53,.53,z),.138,'474a4d',14,.086,'Acero')


def pod(m,s):
    z=14.65*s
    m.part('Barquillas',SKIN)
    m.box((-.19,1.43,z),(2.23,.56,.27),'ffffff')
    m.loft([(x,.79,r,r,z) for x,r in [(-3.7,.33),(-3.4,.42),(-2.05,.45),
            (.85,.45),(1.85,.37),(2.49,.15),(2.54,.02)]],n=22)
    m.part('Salidas','Pintura')
    m.tube((-3.69,.79,z),(-3.73,.79,z),.335,'4a4c47',20)
    m.tube((-3.73,.79,z),(-3.78,.79,z),.195,BLACK,20)
    m.tube((-3.78,.79,z),(-3.83,.79,z),.09,STEEL,20)
    m.box((-3.49,1.14,z),(.62,.36,.84),BLACK)
    for dy in [-.17,0.,.17]:
        m.box((-3.81,.77+dy,z+.24*s),(.025,.06,.07),STEEL)


def basket():
    m=Jet()
    m.part('Corona','Pintura')
    def rim(x,r,a):
        return x,r*cos(a),r*sin(a)
    for i in range(36):
        a,b=i*pi/18,(i+1)*pi/18
        edge='c9bc93' if i%3==0 else 'eee4c0'
        m.tube(rim(.44,.10,a),rim(-.26,.50,a),.0095,STEEL,5,material='Acero')
        m.face([rim(-.26,.50,a),rim(-.26,.50,b),rim(-.10,.39,b),rim(-.10,.39,a)],color=edge)
        m.tube(rim(-.27,.504,a),rim(-.27,.504,b),.016,GOLD if i%6==0 else RUBBER,5)
        m.tube(rim(-.10,.39,a),rim(-.10,.39,b),.012,'888064',5)
        m.face([rim(.06,.14,a),rim(.06,.14,b),rim(.21,.09,b),rim(.21,.09,a)],color=RUBBER)
    m.tube((.02,0,0),(.66,0,0),.099,'62635c',24,.072,'Acero')
    for x,r,col in [(.0,.126,STEEL),(-.012,.092,BLACK),(.53,.1,GOLD),(.65,.09,STEEL)]:
        m.tube((x,0,0),(x+.021,0,0),r,col,24)
    m.write(OUT,'canasta',MATS,[])


if __name__=='__main__':
    plane=Jet()
    body(plane)
    wings(plane)
    plane.write(OUT,'kc130',MATS,[])
    basket()
