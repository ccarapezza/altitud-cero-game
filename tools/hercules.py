"""KC-130H y canasta. Metros, +X proa, +Y arriba, +Z estribor.
python3 tools/hercules.py genera el avión, los cuatro mapas y la canasta.
"""
from math import pi, sin, cos, acos
import numpy as np
from scipy.interpolate import PchipInterpolator

from skyhawk import Jet, OUT, FINISHES, _finish, _lens
import hercules_paint as uv

BLACK, RUBBER, STEEL = '172125', '343733', '9a9c94'
GOLD, WHITE = 'e2ae38', 'f8f7df'
SKIN = 'Camuflaje'
MATS = {SKIN: FINISHES[SKIN], 'Codigo': dict(FINISHES['Codigo'], alphaCutoff=.27),
        'Pintura': _finish(.59), 'Vidrio': _finish(.13,.42),
        'Acero': _finish(.39,.83), 'Pavonado': _finish(.46,.69),
        'Caucho': _finish(.83), 'Verde': FINISHES['LenteVerde'],
        'Rojo': FINISHES['LenteRoja'], 'Faro': FINISHES['LenteClara']}

# Sección del casco en X, centro vertical, radios vertical y transversal.
SECTIONS = [(-16.22,1.75,.04,.06),(-15.65,1.8,.30,.38),(-14.2,1.82,.51,.76),
            (-12.4,1.7,.67,.96),(-10,1.42,.91,1.30),(-8,.96,1.23,1.63),
            (-6,.53,1.62,1.82),(-4.3,.12,1.97,1.91),(-3.6,0,2.03,1.95),
            (5.9,0,2.03,1.95),(8.85,.01,2.02,1.95),(9.55,.03,1.99,1.91),
            (10.27,.01,1.9,1.779),(10.79,-.051,1.73,1.635),
            (11.25,-.268,1.478,1.512),(11.66,-.478,1.213,1.386),(11.98,-.62,1.02,1.23)]
PROFILE = PchipInterpolator(np.array(SECTIONS)[:,0], np.array(SECTIONS)[:,1:])


def shell(x, angle, offset=0.):
    y,h,w = PROFILE(x)
    c = cos(angle)
    # Redondear las esquinas superiores de la cabina con una sección más ancha.
    fullness = np.clip((x-8.4)*.8,0,1)*np.clip((11.98-x)*1.4,0,1)
    return np.array([x, y+(h+offset)*c, (w+offset)*sin(angle)*(1.+.25*max(c,0.)**2*fullness)])


def cap(m, section, segments, aft, color):
    """Cerrar el extremo de un barrido, con normal propia para el canto."""
    x,y,h,w,z = section
    m.face([(x,y+h*cos(a),z+w*sin(a)) for a in np.arange(segments)*2*pi/segments],
           color=color,material='Pintura',flip=aft)


def cockpit(m, side):
    # Las coordenadas de los marcos y paños de vidrio se interpolan sobre
    # la misma sección que la chapa. Los de abajo son las ventanas del mentón.
    rails = [((10.79,0.),(11.879,0.)), ((10.72,.386),(11.81,.482)),
             ((10.53,.662),(11.51,.826)), ((10.245,.83),(10.86,1.266)),
             ((9.79,.873),(9.95,1.335)), ((9.16,.88),(9.15,1.345))]
    def panel(a,b,c,d,small=False):
        def at(u,v):
            x,angle = ((1-u)*((1-v)*a+v*b)+u*((1-v)*c+v*d))
            return shell(x,side*angle,.036)
        grid = np.linspace(0,1,5)
        m.part('Cristales','Vidrio')
        m.patch(grid,grid,at,flip=side>0,color='294050')
        m.part('Montantes','Pintura')
        def rail(points):
            for p,q in zip(points,points[1:]):
                m.tube(p,q,.019 if small else .027,'49544d',5)
        rail([at(u,0) for u in grid])
        rail([at(u,1) for u in grid])
        rail([at(0,v) for v in grid])
        if small or d[0]<9.2:
            rail([at(1,v) for v in grid])
        if d[0]<11.7 and not small:
            rail([at(u,.24) for u in grid])
    for left,right in zip(rails,rails[1:]):
        panel(*np.array([*left,*right]))
    panel(*np.array([(11.54,.946),(11.54,1.304),(11.12,1.223),(11.16,1.48)]),small=True)
    # Calca bajo la ventanilla. La fila inferior de la hoja corresponde al TC-69.
    m.part('Matriculas','Codigo')
    def position(u,v):
        x = 10.46+side*(u-.5)*1.35
        y,h,_ = PROFILE(x)
        # El eje de la sección cae hacia el morro. Mantener la línea de base
        # de las letras en metros, no a un ángulo fijo del eje.
        angle = acos((-.61+(.5-v)*.446-y)/h)
        return shell(x,side*angle,.018)
    def mapping(u,v):
        return uv.SIZE*(.02+.96*u), uv.SIZE*(.025+.45*v)
    m.patch(np.linspace(0,1,11),np.linspace(0,1,5),position,mapping,material='Codigo')


def body(m):
    m.part('Casco',SKIN)
    stops = [x for x,*_ in SECTIONS]
    stations = sorted(set(stops + [-13.3,-11.2,-9,-7,-5,-2.3,0.,2.,4.,7.4]
                          + list(np.round(np.arange(9,11.98,.15),2))))
    m.patch(stations,np.linspace(-pi,pi,57),shell,uv.body)
    cap(m,(*SECTIONS[0],0.),56,True,'4b5146')
    m.part('Radomo',SKIN)
    m.loft([(11.98,-.62,1.02,1.23,0),(12.29,-.628,.998,1.20,0),
            (12.62,-.637,.925,1.107,0),(12.91,-.629,.819,.98,0),
            (13.16,-.60,.672,.79,0),(13.37,-.565,.477,.57,0),
            (13.51,-.54,.259,.306,0),(13.558,-.53,.039,.043,0)],uv.radar,n=56)
    m.tube((13.539,-.53,0),(13.57,-.53,0),.088,'24272b',12,.015,'Caucho')
    for s in [-1,1]:
        cockpit(m,s)
        m.part('Ventanillas','Pavonado')
        for x in [-5.09,-3.97,2.83,3.73,4.63]:
            y = .48 if x<0 else -.14
            cy,h,w = PROFILE(x)
            z = s*w*(1.-((y-cy)/h)**2)**.5
            m.tube((x,y,z-.057*s),(x,y,z+.016*s),.183,'383e3a',16)
            m.tube((x,y,z+.016*s),(x,y,z+.025*s),.142,'14232b',16)
        m.part('Carenados',SKIN)
        m.loft([(x,y,h,w,1.76*s) for x,y,h,w in
                [(-4.93,-.77,.04,.05),(-4.62,-.82,.36,.28),(-4.27,-.89,.571,.446),
                 (-3.4,-1.,.69,.56),(-2.65,-1.,.70,.573),(.98,-1.,.69,.57),
                 (2.4,-1.,.554,.495),(3.25,-.938,.324,.32),(3.70,-.87,.04,.06)]],
               uv.fairing,n=24)
        m.part('Detalles','Pintura')
        m.box((-.90,-1.676,1.784*s),(3.63,.049,.275),'535952')
        for x in (1.18,1.34,1.50,1.66):
            m.box((x,-.95,2.305*s),(.064,.285,.027),RUBBER,'Caucho')
        # Puntos de giro de la rampa y cerraduras bajo la cola.
        for x in (-9.75,-8.35,-7.28,-6.35,-5.36):
            base = shell(x,s*2.43)
            m.tube(base,base+[.13,.0,0],.057,'757367',7,material='Acero')
        for x in (-4.76,-4.38):
            m.box((x,-1.7,.64*s),(.22,.072,.14),'474944','Pavonado')
        for x in (8.44,9.06):
            p = shell(x,s*2.21)
            m.tube(p,p+[0,-.04,.045*s],.066,'c2c1b4',10,material='Faro')
        m.tube((11.87,-.8,1.15*s),(12.36,-.84,1.3*s),.019,STEEL,6,.010,'Acero')
    m.part('Antenas','Pintura')
    m.tube((-15.64,1.8,0),(-16.5,1.95,0),.093,STEEL,10,.025,'Acero')
    for x in [-5.6,3.95,8.11]:
        h = shell(x,0)[1]-.036
        m.face([(x,h,0),(x-.21,h+.445,0),(x-.36,h+.438,0),(x-.52,h,0)],color='505743')
    m.tube((-2.85,2.,0),(-2.85,2.19,0),.111,'494b42',10)
    m.tube((-2.85,2.19,0),(-2.85,2.312,0),.094,'f33f29',10,.077,'Rojo')


def foil(m, sections, side):
    fin, tail = sections is uv.FIN, sections is uv.TAIL
    # Las caras comparten las normales del borde de ataque, con islas UV separadas.
    # El quiebre de la superficie móvil corta el grupo de suavizado.
    fractions = [0,.065,.137,.228,.267,.31,.44,.58,.702,.8,.878,.93,.969,.991,1]
    heights = [0,.173,.329,.539,.612,.691,.86,.968,1.,.945,.797,.628,.437,.251,0.]
    flex, fixed = m.new_group(), m.new_group()
    def at(i,j,lower):
        z,x0,x1,y,h = sections[i]
        x = x0+(x1-x0)*fractions[j]
        t = h*heights[j]*(-1 if lower else 1.)
        if fin:
            return (x,z,t), uv.fin(x,z)
        tex = uv.tail(x,z,lower) if tail else uv.wing(x,z,0 if lower else side)
        return (x,y+t*(.75 if lower and not tail else 1),side*z), tex
    for lower in (False,True):
        for i in range(len(sections)-1):
            for j in range(len(heights)-1):
                points, coords = zip(*(at(a,b,lower) for a,b in
                                       [(i,j),(i,j+1),(i+1,j+1),(i+1,j)]))
                m.face(points,coords,flip=lower if fin else lower!=(side>0),
                       group=flex if j<4 else fixed)
    # Cerrar el canto sin reutilizar una franja de otra cara del atlas.
    outline = [at(-1,j,False)[0] for j in range(len(heights))]
    outline += [at(-1,j,True)[0] for j in range(len(heights)-2,0,-1)]
    m.face(outline,color='343a39' if fin else '50594b',material='Pintura',flip=not fin and side>0)


def wings(m):
    m.part('Deriva',SKIN)
    foil(m,uv.FIN,1)
    for s in [-1,1]:
        m.part('Estabilizadores',SKIN)
        foil(m,uv.TAIL,s)
        m.part('Alas',SKIN)
        foil(m,uv.WING,s)
        m.part('Bisagras','Pintura')
        for z in (3.,5.6,8.4,11.,13.,15.6):
            x = uv.chord(uv.WING,z,0.)
            y = np.interp(z,*np.asarray(uv.WING).T[[0,3]])
            m.loft([(x-.42,y-.08,.025,.035,z*s),(x+.31,y-.19,.155,.125,z*s),
                    (x+.56,y-.19,.163,.133,z*s),(x+1.51,y-.15,.112,.102,z*s)],
                   color='747969',n=10)
        for x,z in [(2.82,12.7),(2.74,13.14)]:
            m.tube((x-.16,1.865,z*s),(x+.118,1.865,z*s),.116,BLACK,10)
            m.tube((x+.114,1.865,z*s),(x+.134,1.865,z*s),.092,'e8e0ba',10,.074,'Faro')
        m.tube((.52,2.02,s*20.11),(.52,2.02,s*20.25),.096,WHITE,12,.053,
               'Verde' if s>0 else 'Rojo')
        for z in (4.46,10.08):
            motor(m,z*s)
        m.part('Tanques',SKIN)
        m.box((.12,1.12,s*7.21),(2.8,1.04,.29),'787d70','Pintura')
        tank = [(x,.06,r,r,s*7.21) for x,r in [(-4.55,.025),(-4.22,.196),(-3.8,.32),
                (-3.12,.482),(-2.35,.606),(-1.57,.668),(-1,.69),(1.82,.69),
                (2.49,.654),(3.1,.582),(3.61,.482),(3.95,.341),(4.22,.179),(4.32,.04)]]
        m.loft(tank,uv.tank,n=24)
        cap(m,tank[0],24,True,'8c9085')
        cap(m,tank[-1],24,False,'8c9085')
        pod(m,s)
    m.part('Detalles','Pintura')
    for s in (-1,1):
        m.tube((-16.32,8.365,s*.035),(-16.53,8.37,s*.035),.052,'babfb7',8,material='Faro')
        m.tube((-16.225,7.99,s*.055),(-16.54,7.98,s*.055),.022,STEEL,6,.015,'Acero')


def propeller(m,z):
    # Hélices de cuatro palas en reposo. En vuelo se sustituyen por el barrido
    # continuo del mismo diámetro para que no giren al revés a pocos cuadros.
    m.part('Helices','Pintura')
    center = np.array([5.49,1.28,z])
    phase = z*.31
    profile = [(.22,.061,.052,.0),(.42,.12,.074,.002),(.63,.187,.083,.012),
               (.744,.199,.082,.015),(1.12,.215,.062,.013),(1.64,.195,.04,0.),
               (1.922,.179,.024,-.021),(2.036,.164,.015,-.036),(2.056,.146,.007,-.042)]
    for blade in range(4):
        a = phase+blade*pi*.5
        radial = np.array([0,cos(a),sin(a)])
        tangent = np.array([0,-sin(a),cos(a)])
        def point(i,angle):
            r,width,pitch,sweep = profile[i]
            depth = .023*sin(angle)+pitch*cos(angle)
            return center+radial*r+tangent*(sweep+width*cos(angle))+[depth,0,0]
        group = m.new_group()
        for i in range(len(profile)-1):
            color = 'd6a42d' if i>=6 else 'a4a798' if i>=3 else '272b2b'
            for j in range(8):
                corners = [(i,j),(i,j+1),(i+1,j+1),(i+1,j)]
                m.face([point(u,v*pi/4) for u,v in corners],color=color,group=group)
        m.face([point(-1,j*pi/4) for j in range(8)],color='cc9225')


def motor(m,z):
    m.part('Motores',SKIN)
    rings = [(-2.,1.615,.042,.071),(-1.82,1.446,.24,.286),(-1.42,1.313,.51,.417),(-.95,1.262,.66,.547),
             (.12,1.189,.84,.695),(1.24,1.155,.91,.759),(2.97,1.076,.963,.747),
             (3.94,1.066,.973,.741),(4.65,1.058,.931,.707),(4.95,1.069,.87,.67),
             (5.09,1.094,.795,.634)]
    stations = [(*p,z) for p in rings]
    m.loft(stations,lambda x,a:uv.motor(x,a,abs(z)>6),n=28)
    cap(m,stations[0],28,True,'787f76')
    # Labio redondeado, toma de aire bajo el eje y reductor del T56.
    m.part('Gondolas','Pintura')
    m.loft([(5.09,1.094,.795,.634,z),(5.15,1.092,.747,.582,z),
            (5.18,1.088,.642,.512,z)],color='6f756b',n=28)
    m.tube((5.13,1.08,z),(5.185,1.08,z),.548,'393e39',22,.526)
    m.tube((5.14,1.265,z),(5.221,1.265,z),.466,'323938',20,.429,'Pavonado')
    m.loft([(5.139,.628,.257,.441,z),(5.219,.628,.236,.416,z),
            (5.228,.628,.201,.374,z)],color='95998c',n=22)
    m.tube((5.19,.627,z),(5.222,.627,z),.22,BLACK,16,.21)
    for i in range(22):
        a,b = i*pi/11,(i+1)*pi/11
        m.face([(5.226,.628,z),(5.229,.628+.205*cos(a),z+.38*sin(a)),
                (5.229,.628+.205*cos(b),z+.38*sin(b))],color='10181b')
    m.box((5.237,.626,z),(.022,.399,.018),'575d54')
    m.tube((5.21,1.28,z),(5.37,1.28,z),.345,'83867e',20,.319,'Acero')
    m.tube((5.35,1.28,z),(5.64,1.28,z),.318,'23282a',20,.282,'Pavonado')
    m.loft([(x,1.28,r,r,z) for x,r in [(5.64,.282),(5.75,.268),(5.86,.201),
            (5.932,.119),(5.96,.012)]],n=20,color='24292b',material='Pavonado')
    m.tube((5.95,1.28,z),(5.97,1.28,z),.043,'525650',12,.023,'Acero')
    m.part('Toberas','Acero')
    m.loft([(.98,.635,.441,.496,z),(-.4,.564,.443,.471,z),
            (-1.36,.502,.385,.421,z),(-1.51,.477,.383,.422,z)],n=20,flip=True,color='736d62')
    m.loft([(-1.49,.477,.384,.423,z),(-1.58,.469,.392,.429,z),
            (-1.605,.469,.347,.391,z)],n=20,flip=True,color='968576')
    m.loft([(-1.605,.469,.347,.391,z),(-1.356,.49,.313,.352,z)],n=20,flip=True,color='454240')
    cap(m,(-1.356,.49,.313,.352,z),20,True,'171c1e')
    m.tube((-1.351,.49,z),(-1.51,.479,z),.124,'61594f',14,.067)
    propeller(m,z)


def pod(m,s):
    z=14.65*s
    m.part('Barquillas',SKIN)
    m.box((-.19,1.43,z),(2.23,.56,.27),'636d60','Pintura')
    m.loft([(x,.79,r,r,z) for x,r in [(-3.7,.33),(-3.4,.42),(-2.05,.45),
            (.85,.45),(1.85,.37),(2.18,.284),(2.42,.19),(2.52,.102),(2.54,.013)]],
           uv.pod,n=24)
    cap(m,(2.54,.79,.013,.013,z),24,False,'737c71')
    m.part('Salidas','Pintura')
    # Conservar el punto de salida de RefuelProfile.socket_m y la altura de
    # las luces. Los dos conjuntos necesitan verse de frente desde la sonda.
    m.tube((-3.69,.79,z),(-3.739,.79,z),.335,'696962',24,material='Acero')
    m.tube((-3.74,.79,z),(-3.761,.79,z),.251,'343735',24)
    m.tube((-3.762,.79,z),(-3.794,.79,z),.167,'171e20',20)
    m.tube((-3.79,.79,z),(-3.83,.79,z),.091,STEEL,20,material='Acero')
    m.box((-3.49,1.14,z),(.62,.298,.806),BLACK)
    for k in (-1,0,1):
        m.tube((-3.786,1.145,z+.237*k),(-3.832,1.145,z+.237*k),.115,'444840',14)
    for i in range(12):
        a=i*pi/6
        m.tube((-3.731,.79+.294*cos(a),z+.294*sin(a)),
               (-3.758,.79+.294*cos(a),z+.294*sin(a)),.019,STEEL,5,material='Acero')


BASKET = {'Chapa':_finish(.52,.14),'Pintura':_finish(.61),'Vidrio':_finish(.15,.53),
          'Acero':_finish(.38,.73),'Verde':_lens([.1,.85,.27]),'Rojo':_lens([.97,.05,.02])}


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
    m.write(OUT,'canasta',BASKET,[])


def build():
    plane = Jet()
    body(plane)
    wings(plane)
    uv.paint(OUT,plane)
    plane.write(OUT,'kc130',MATS,uv.MAPS)
    basket()


if __name__=='__main__':
    build()
