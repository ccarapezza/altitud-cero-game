"""Super Étendard de la Segunda Escuadrilla, 1982. +X adelante, +Z a estribor.
python3 tools/etendard.py regenera el avión limpio, el conjunto de vuelo y los mapas.
Las cuadernas están en metros y el origen queda entre ambas raíces alares.
"""
from math import pi, sin, cos, sqrt
import numpy as np
from scipy.interpolate import PchipInterpolator
from skyhawk import Jet, OUT, pilot, control, fixed_wing, moving_rows, slab
import etendard_paint as uv

BLUE, RIM, INK, ALLOY, IVORY = '515f71', '788391', '1c242b', 'abaeac', 'dddfd9'
SIDES = [(-1,'Babor'), (1,'Estribor')]


def stations(rows, n=2):
    rows = np.array(rows, dtype=float)
    x = np.linspace(rows[:-1,0],rows[1:,0],n,endpoint=False).T.ravel()
    return np.append(x,rows[-1,0]), PchipInterpolator(rows[:,0],rows[:,1:])


def decal(m, point, us, vs, tile, flip=False):
    # Cada calca acompaña las cuadernas de la chapa. Una fila por matrícula.
    x,y,w,h = uv.TILES[tile]
    def mapping(u,v):
        return (x+w*(u-us[0])/(us[-1]-us[0]))*2, (y+h*(v-vs[0])/(vs[-1]-vs[0]))*2
    m.part('Matriculas','Codigo')
    m.patch(us,vs,point,mapping,material='Codigo',flip=flip)


def fuselage(m):
    # Altura del eje, semialtura y semiancho. El carenado de las tomas
    # continúa la sección de la célula hasta el estrechamiento de la cabina.
    xs, shape = stations([
        (-6.13,.008,.484,.493),(-5.83,.005,.548,.54),(-5.48,.006,.568,.57),
        (-4.85,0,.59,.612),(-4.18,-.005,.61,.667),(-3.27,-.015,.644,.72),
        (-2.75,-.024,.654,.793),(-2.11,-.03,.673,.88),(-1.32,-.032,.682,.93),
        (-.37,-.039,.69,.955),(.44,-.056,.701,.952),(1.04,-.075,.697,.941),
        (1.37,-.083,.689,.919),(1.76,-.097,.674,.838),(2.14,-.099,.627,.691),
        (2.65,-.108,.55,.52),(3.37,-.128,.468,.428),(3.77,-.146,.433,.407),
        (4.51,-.179,.397,.396),(5.04,-.224,.382,.375),(5.52,-.268,.363,.359),
        (6.14,-.336,.319,.318),(6.43,-.374,.287,.286)])
    def body(x,a,offset=0.):
        y,h,w = shape(x)
        return x,y+(h+offset)*cos(a),(w+offset)*sin(a)
    angles = np.linspace(-pi,pi,41)
    m.part('Fuselaje')
    m.patch(xs,angles,body,uv.body)
    # Radomo negro del Agave, aro y alojamiento de la pértiga retráctil.
    m.part('Radomo','Antirreflejo')
    m.loft([(6.4,-.37,.293,.292,0),(6.52,-.38,.273,.274,0),(6.71,-.397,.23,.235,0),
            (6.89,-.418,.175,.174,0),(7.05,-.451,.102,.106,0),(7.135,-.467,.036,.046,0),
            (7.15,-.47,.007,.008,0)],n=40,color='22242b')
    m.tube((7.14,-.468,0),(7.15,-.47,0),.03,INK,12,.008)
    m.tube((6.401,-.37,0),(6.442,-.373,0),.295,ALLOY,40,.291,'Aluminio')
    m.tube((6.378,-.367,0),(6.405,-.37,0),.298,INK,40,.295,'Caucho')
    m.loft([(5.16,.102,.033,.04,0),(5.4,.095,.071,.089,0),(6.27,-.025,.078,.094,0),
            (6.42,-.043,.067,.081,0),(6.47,-.057,.043,.068,0)],n=16,color=BLUE,material='Esmalte')
    m.tube((5.48,.153,0),(6.415,.023,0),.013,RIM,8,material='Aluminio')
    m.tube((6.421,-.044,0),(6.479,-.053,0),.065,'465361',16,.054,'Esmalte')
    # Tapas de rueda y pequeñas antenas de proa.
    m.part('Antenas')
    for s,_ in SIDES:
        m.tube((5.61,-.477,s*.283),(5.43,-.6,s*.45),.038,BLUE,9,.023)
        m.tube((5.43,-.6,s*.45),(5.62,-.605,s*.45),.023,ALLOY,8,.009,'Aluminio')
        m.tube((5.34,-.285,s*.36),(5.35,-.294,s*.422),.043,'8e9193',10,.022,'Aluminio')
        m.tube((5.35,-.294,s*.422),(5.505,-.312,s*.422),.012,ALLOY,8,.007,'Aluminio')
    # Carenado dorsal estrecho sobre el conducto. Se hunde bajo el parabrisas.
    m.part('Lomo')
    spine = [(-3.03,.565,.033,.07,0),(-2.4,.559,.092,.191,0),(-1.1,.563,.146,.225,0),
            (.64,.523,.228,.268,0),(2.16,.441,.359,.314,0),(2.87,.38,.435,.344,0),
            (3.21,.342,.469,.363,0)]
    m.loft(spine,n=24,color=BLUE)
    axis,base,height,width,_ = np.array(spine).T
    for x in [-2.37,-1.12,.65,1.62,2.05,2.79]:
        y,h,w = (np.interp(x,axis,rows) for rows in (base,height,width))
        m.patch([x-.004,x+.004],np.linspace(-pi/2,pi/2,13),
                lambda u,a:(u,y+(h+.002)*cos(a),(w+.002)*sin(a)),color='37475a')
    m.tube((1.5,.754,0),(1.49,.826,0),.073,INK,12,.052)
    m.tube((1.49,.819,0),(1.478,.873,0),.054,'e9b651',12,.026,'LenteClara')
    m.tube((-2.29,.625,0),(-2.33,.695,0),.074,INK,12,.049)
    m.tube((-2.33,.69,0),(-2.356,.734,0),.042,'dc3229',12,.03,'LenteRoja')
    for s,_ in SIDES:
        m.part("Lomo")
        for k in range(6):
            x = 2.09+k*.032
            m.tube((x,.77,.125*s),(x-.034,.684,.24*s),.009,INK,5)
        for x,mid,span,arc,tile in [(-.684,1.267,2.05,.458,'code'),(5.966,1.564,.508,.921,'nose')]:
            ux = sorted(set(np.linspace(x-span*.5,x+span*.5,14)) |
                        {i for i in xs if abs(i-x)<span*.5})
            va = sorted(set(np.linspace(mid-arc*.5,mid+arc*.5,10)) |
                        {i for i in angles if abs(i-mid)<arc*.5})
            decal(m,lambda u,a:body(u,s*a,.004),ux[::s],va,tile)


def intakes(m):
    # Semisección en D. El tabique entre conducto y fuselaje deja una ranura.
    for s,name in SIDES:
        m.part('Toma'+name)
        def curve(x,a,r=1.):
            y = np.interp(x,[1.05,2.1,3.68],[-.073,-.096,-.125])
            w = np.interp(x,[1.05,1.45,2.6,3.4,3.68],[.91,.932,.924,.903,.864])
            h = np.interp(x,[1.05,1.45,2.6,3.4,3.68],[.565,.612,.612,.571,.496])
            return (x-.07*(1-cos(a)),y+h*sin(a)*r,s*(.428+(w-.428)*cos(a)*r))
        arcs = np.linspace(-pi/2,pi/2,23)
        xs = [1.05,1.35,1.47,1.65,1.96,2.35,2.68,3.05,3.37,3.52,3.60,3.64]
        m.patch(xs,arcs,curve,uv.inlet,flip=s>0)
        for a,b in zip(xs,xs[1:]):
            m.face([curve(a,-pi/2),curve(a,pi/2),curve(b,pi/2),curve(b,-pi/2)],color=BLUE,flip=s>0)
        rings = [(3.64,1.),(3.677,1.006),(3.689,.973),(3.672,.934),(3.604,.904),
                 (3.43,.891),(3.21,.849),(2.89,.75)]
        for i,(a,b) in enumerate(zip(rings,rings[1:])):
            m.patch([a,b],arcs,lambda row,v:curve(row[0],v,row[1]),flip=s>0,
                    material='Aluminio' if i<3 else 'Antirreflejo',
                    color=[RIM,ALLOY,ALLOY,'696f73','393e45','1b2025','0f151a'][i])
        for a,b in zip(arcs,arcs[1:]):
            m.face([(2.88,-.1,s*.426),curve(2.89,a,.75),curve(2.89,b,.75)],color='0b1014',flip=s>0)
        m.tube((3.55,-.56,.428*s),(3.55,.31,.428*s),.018,ALLOY,8,material='Aluminio')
        for a in (-.38,.24):
            m.tube((3.46,a,.39*s),(3.46,a,.45*s),.022,INK,6)
        # La toma comparte pintura entre bandas. La leyenda se lee del lado exterior.
        decal(m,lambda x,a:curve(x,a,1.009),np.linspace(3.035,3.49,10)[::s],
              np.linspace(.435,.352,4),'warning')


def cockpit(m):
    m.part('Puesto','Antirreflejo')
    m.loft([(3.07,.216,.24,.366,0),(3.49,.209,.22,.387,0),(4.24,.18,.132,.365,0),
            (4.84,.131,.131,.358,0),(5.27,.079,.079,.252,0)],color='191f26',n=18)
    m.box((3.64,.46,0),(.246,.477,.47),INK)
    m.box((3.61,.676,0),(.242,.183,.332),'45463e',material='Tejido')
    m.box((3.745,.675,0),(.052,.162,.287),'292d27',material='Tejido')
    m.loft([(4.42,.202,.127,.273,0),(4.61,.192,.191,.291,0),(4.85,.169,.125,.282,0),
            (5.09,.088,.092,.221,0)],color=INK,n=16)
    for s,_ in SIDES:
        m.tube((3.645,.736,.138*s),(3.665,.802,.08*s),.012,'ecc14a',material='Tejido')
        m.tube((3.665,.802,.08*s),(3.683,.741,.029*s),.012,INK,material='Tejido')
        m.tube((4.54,.33,s*.105),(4.62,.515,s*.111),.014,INK,6)
    m.face([(4.551,.361,-.112),(4.551,.361,.112),(4.622,.514,.112),(4.622,.514,-.112)],color='59807b',material='Visor')
    # Reutilizar el doble de vuelo sin compartir el perfil de la cúpula.
    pilot(m)
    for faces in m.parts['Piloto'].values():
        for points,_,_,_ in faces:
            points[:] = np.array(points)+[1.082,-.411,0]
    m.part('Cabina')
    xs, profile = stations([(2.97,.265,.534,.363),(3.22,.244,.58,.382),(3.35,.233,.619,.399),
        (3.73,.209,.683,.405),(4.10,.18,.718,.41),(4.31,.161,.697,.401),
        (4.51,.14,.624,.386),(4.88,.126,.377,.348),(5.23,.106,.138,.306),(5.377,.094,.041,.245)],3)
    def glass(x,a):
        y,h,w = profile(x)
        return x,y+h*cos(a),w*sin(a)
    arcs = np.linspace(-pi/2,pi/2,25)
    m.patch(xs[:4],arcs,glass,color=BLUE)
    for i,x in enumerate([3.208,3.269,4.452,4.502,5.318]):
        for p,q in zip(arcs,arcs[1:]):
            m.tube(glass(x,p),glass(x,q),.035 if i in [0,2] else .022,BLUE if i!=3 else INK,6)
    for s,_ in SIDES:
        for a,b in zip(xs[::3],xs[3::3]):
            m.tube(glass(a,s*pi*.495),glass(b,s*pi*.495),.028,INK,8,material='Caucho')
            m.tube(glass(a,s*pi*.464),glass(b,s*pi*.464),.018,BLUE,6)
            if a>=4.51:
                m.tube(glass(a,s*.645),glass(b,s*.645),.021,INK,6)
    m.part('Cristal','Cristal')
    m.patch(xs[3:],arcs,glass,color='e3eef3')


def foil(z,u,s,sign,tail=False):
    chord = uv.tail_x if tail else uv.wing_x
    length = chord(z,1)-chord(z,0)
    # Perfil de raíz grueso, extradós convexo, borde de ataque redondeado.
    r = 1-u
    profile = (.2969*sqrt(r)-.126*r-.3516*r*r+.2843*r**3-.1036*r**4)
    thick = .008+length*profile*(.411 if tail else .472)
    if not tail:
        thick -= .006*sum(abs(u-v)<.002 for v in [.235,.852])
    y = .981+.022*z if tail else -.197-.059*z+.021*(u-.4)
    return chord(z,u), y+sign*thick, z*s


# El alerón termina antes de la articulación de plegado. El elevador deja fija la puntera.
AILERON = (2.97,3.74,.235)
ELEVATOR = (.045,1.698,.235)


def plane_surface(s,tail):
    def point(z,u,sign=1):
        return foil(z,u,s,sign,tail)
    spans = ([.045,.18,.23,.36,.61,.83,1.08,1.36,1.51,1.63,1.698,1.72,1.77,1.795] if tail else
             [.61,.89,1.05,1.27,1.45,1.66,1.83,1.92,2.14,2.4,2.64,2.86,2.97,3.12,3.48,3.71,3.74,3.8,3.86,4.13,4.46,4.61,4.69,4.75,4.8])
    cord = [0,.04,.11,.18,.23,.235,.24,.317,.43,.56,.68,.79,.846,.852,.858,.895,.937,.963,.984,.996,1.]
    def project(z,u,sign=1):
        return (uv.tail if tail else uv.wing)(point(z,u)[0],z,sign<0)
    return point,spans,cord,project


def planes(m,tail=False):
    for s,name in SIDES:
        m.part(('Estabilizador' if tail else 'Ala')+name)
        point,spans,cord,project = plane_surface(s,tail)
        fixed_wing(m,point,project,spans,cord,s,ELEVATOR if tail else AILERON,BLUE,(.235,.852))
        if tail:
            for z in (.46,1.46):
                x,y,t = point(z,.235)
                m.tube((x+.13,y-.075,t),(x,y-.068,t),.026,BLUE,7,.021)
            continue
        # Actuadores de flaps, articulación de plegado y luces de navegación.
        for z in (1.22,1.78,2.57,3.45,4.26):
            x,y,t = point(z,.235,-1)
            fairing = [(x-.36,y+.026,.016,.016,t),(x-.15,y,.051,.062,t),
                       (x+.03,y-.012,.049,.063,t),(x+.36,y+.047,.025,.032,t)]
            if AILERON[0]<z<AILERON[1]:
                # La cola del carenado acompaña al alerón. Ver movable.
                fairing[:2] = [(x,y-.01,.049,.063,t)]
            m.loft(fairing,color=IVORY,n=10)
        for u in (.13,.3,.72,.88):
            x,y,t = point(3.83,u)
            m.tube((x+.041,y-.012,t-.077),(x-.041,y-.012,t+.077),.026,RIM,8)
        lens = 'LenteRoja' if s<0 else 'LenteVerde'
        tint = 'eb392b' if s<0 else '22c69f'
        m.loft([(-3.32,-.47,.028,.045,4.755*s),(-3.115,-.47,.046,.055,4.745*s),
                (-2.99,-.47,.021,.034,4.74*s)],n=12,color=tint,material=lens)
        # Numeral visto desde el borde del ala. El pliegue no corta las cifras.
        def stamp(z,u):
            x,y,t = point(z,u)
            return x,y+.005,t
        decal(m,stamp,np.linspace(2.39,2.83,11)[::s],np.linspace(.214,.31,6)[::-1],'wing')
        def folded(x,z):
            a,b = uv.wing_x(z,0),uv.wing_x(z,1)
            _,y,t = point(z,(x-a)/(b-a),-1)
            return x,y-.005,t
        decal(m,folded,np.linspace(-3.99,-3.25,15)[::s],np.linspace(4.45,4.11,9),'fold')


RUDDER = 1.12


def tail_surface():
    ys = [.288,.53,.599,.688,.76,.85,.93,1.04,1.12,1.21,1.29,1.48,1.68,1.87,2.07,2.24,2.33,2.42,2.476,2.50]
    fractions = [0,.04,.18,.255,.263,.271,.39,.59,.76,.86,.944,.983,1.]
    def surface(y,u,s):
        x = uv.fin_x(y,u)
        h = np.interp(y,[.28,.74,1.1,1.54,2.5],[.254,.148,.115,.086,.045])
        width = .008 + h*sin(pi*(u**1.26))**.57
        if u==.263:
            width -= .009
        return (x,y,s*width)
    return surface,ys,fractions,lambda y,u:uv.fin(uv.fin_x(y,u),y)


def fin(m):
    surface,ys,fractions,project = tail_surface()
    # Desde RUDDER hasta la punta, la parte de atrás de la bisagra es móvil.
    split,low = fractions.index(.263),ys.index(RUDDER)
    for s,_ in SIDES:
        m.part('Deriva')
        m.patch(ys,fractions[split:],lambda y,u:surface(y,u,s),project,flip=s<0)
        m.patch(ys[:low+1],fractions[:split+1],lambda y,u:surface(y,u,s),project,flip=s<0)
        # La posición del número de serie se mantiene delante del timón.
        def stamp(x,y):
            lo,hi = uv.fin_x(y,0),uv.fin_x(y,1)
            _,_,w = surface(y,(x-lo)/(hi-lo),s)
            return (x,y,w+s*.005)
        decal(m,stamp,np.linspace(-5.88,-5.42,10)[::s],np.linspace(1.811,1.56,7),'serial')
    m.part('Deriva')
    for a,b in zip(ys,ys[1:]):
        for u in (0,1) if b<=RUDDER else (1,):
            inner = .025 if not u else .975
            pairs = [(a,u),(b,u),(b,inner),(a,inner)]
            m.face([surface(a,u,1),surface(b,u,1),surface(b,u,-1),surface(a,u,-1)],
                   [uv.fin(uv.fin_x(y,v),y) for y,v in pairs],flip=bool(u))
    slab(m,surface,RUDDER,fractions[:split+1],BLUE)
    for a,b in zip(fractions[split:],fractions[split+1:]):
        m.face([surface(2.5,a,1),surface(2.5,b,1),surface(2.5,b,-1),surface(2.5,a,-1)],color='7bb7d8')
    m.loft([(-7.16,.99,.008,.006,0),(-6.57,.996,.068,.054,0),(-6.31,.99,.094,.097,0),
            (-5.01,1.0,.139,.135,0),(-4.818,.99,.08,.073,0)],n=18,color=BLUE)
    m.tube((-7.155,.99,0),(-7.16,.99,0),.012,'dfd9b0',10,material='LenteClara')
    for s,_ in SIDES:
        m.tube((-6.125,2.326,s*.054),(-5.407,2.333,s*.066),.042,BLUE,9,.013)
        m.tube((-5.95,2.348,s*.054),(-5.55,2.354,s*.07),.016,RIM,7)


def movable(m):
    surface,ys,fractions,project = tail_surface()
    control(m,'Timon',surface,moving_rows(ys,RUDDER,ys[-1]),fractions[:fractions.index(.263)+1],
            lambda y,u,s:project(y,u),BLUE,top='7bb7d8')
    for s,name in SIDES:
        for tail,(start,end,hinge) in [(False,AILERON),(True,ELEVATOR)]:
            point,spans,cord,paint = plane_surface(s,tail)
            control(m,('Elevador' if tail else 'Aleron')+name,point,moving_rows(spans,start,end),
                    [u for u in cord if u<=hinge],paint,BLUE,s)
            if tail:
                for z in (.46,1.46):
                    x,y,t = point(z,hinge)
                    m.tube((x,y-.068,t),(x-.14,y-.06,t),.021,BLUE,7,.015)
            else:
                x,y,t = point(3.45,hinge,-1)
                m.loft([(x-.36,y+.026,.016,.016,t),(x-.15,y,.051,.062,t),(x,y-.01,.049,.063,t)],color=IVORY,n=10)


def atar(m):
    m.part('Tobera','AceroTermico')
    rings = [(-6.015,.53),(-6.158,.524),(-6.23,.501),(-6.27,.487),(-6.27,.442),
             (-6.223,.434),(-5.89,.405),(-5.78,.362)]
    for (x,r),(b,t),c in zip(rings,rings[1:],('898580','6b6862','514f4b','aba48e','726553','343331','201f20')):
        m.loft([(x,0,r,r,0),(b,0,t,t,0)],n=40,color=c,flip=True)
    m.tube((-5.761,0,0),(-5.784,0,0),.379,'131416',40)
    m.tube((-5.787,0,0),(-5.934,0,0),.119,'504438',18,.049)
    for a in np.arange(28)*2*pi/28:
        def p(x,r,t=0.):
            return (x,r*cos(a+t),r*sin(a+t))
        m.face([p(-5.798,.104),p(-5.812,.365,.023),p(-5.813,.365,.17),p(-5.8,.108,.073)],color='302d2a')
        m.face([p(-6.146,.529),p(-6.257,.493),p(-6.257,.493,.178),p(-6.146,.529,.186)],color='938678')
        m.tube(p(-6.15,.526),p(-6.244,.498),.008,'38383b',5)
    m.part('Gancho')
    for i in range(10):
        x,y = -4.076-.204*i,-.645+.013*i
        m.tube((x,y,0),(x-.204,y+.013,0),.042,'222428' if i%2 else 'ceccc2',10)
    m.tube((-6.106,-.514,0),(-6.209,-.472,0),.063,'5c6165',10,.043,'AceroPavonado')
    m.tube((-6.21,-.472,0),(-6.143,-.425,0),.047,'84898a',10,.029,'Aluminio')
    for s,_ in SIDES:
        m.tube((-4.52,-.592,.077*s),(-3.31,-.649,.169*s),.038,IVORY,8,.073)
        m.tube((-5.94,.524,.049*s),(-6.58,.593,.047*s),.061,BLUE,10,.021)
        m.tube((-5.32,-.39,.363*s),(-4.81,-.452,.427*s),.021,RIM,7,.039)


def stores(m):
    # Mallas desmontables. Los dos soportes quedan dentro de la línea de plegado.
    m.part('Pilones')
    for s,_ in SIDES:
        z = s*1.925
        m.loft([(-1.79,-.404,.04,.015,z),(-1.415,-.467,.155,.062,z),
                (.08,-.479,.194,.084,z),(.31,-.473,.142,.041,z),(.41,-.437,.046,.01,z)],color='c9cdc9',n=10)
        m.box((-.61,-.635,z),(1.767,.078,.156),INK)
        for x in (-1.16,-.05):
            m.tube((x,-.534,z-.106),(x,-.534,z+.106),.041,ALLOY,10,material='AceroPavonado')
            for t in (-1,1):
                m.tube((x,-.534,z+t*.093),(x,-.708,z+t*.148),.025,ALLOY,10,material='AceroPavonado')
    m.part('TanqueBabor')
    y,z = -.959,-1.925
    sections = [(-2.57,.011),(-2.37,.071),(-1.98,.139),(-1.47,.225),(-1.07,.263),
                (-.59,.296),(.62,.311),(1.19,.308),(1.64,.278),(2.,.221),
                (2.26,.152),(2.44,.072),(2.51,.009)]
    m.loft([(x,y,r,r,z) for x,r in sections],uv.tank,n=28)
    m.tube((-2.53,y,z),(-2.58,y,z),.022,'7c8185',8,.011)
    m.tube((2.49,y,z),(2.51,y,z),.023,'bd8239',8,.01)
    for x in (-1.045,.61,1.525):
        r = np.interp(x,*zip(*sections))+.003
        m.tube((x,y,z),(x+.017,y,z),r,'a3a69d',28)
    for side in (-1,1):
        m.face([(-1.48,y,z+side*.185),(-1.96,y+.168,z+side*.445),(-2.38,y+.183,z+side*.474),
                (-2.3,y,z+side*.065)],color='c1c2b9')
    # AM39, dos cruces de cuatro aletas y bandas de identificación.
    m.part('AM39Estribor')
    y,z = -.843,1.925
    sections = [(-2.345,.126),(-2.29,.166),(-2.17,.175),(-1.92,.175),(-1.45,.175),
                (-1.067,.175),(-.51,.175),(.493,.175),(.96,.175),(1.31,.175),
                (1.677,.175),(1.831,.17),(1.98,.152),(2.124,.122),(2.245,.075),(2.319,.03),(2.345,.007)]
    m.loft([(x-.134,y,r,r,z) for x,r in sections],lambda x,a:uv.missile(x+.134,a),n=24)
    m.tube((2.18,y,z),(2.211,y,z),.033,'99a2a6',9,.007)
    m.tube((-2.443,y,z),(-2.491,y,z),.155,INK,24,.133,'AceroPavonado')
    m.tube((-2.491,y,z),(-2.5,y,z),.082,'080b0c',22,.106,'Caucho')
    for x in (-2.031,-1.275,.584,1.336):
        m.tube((x,y,z),(x+.018,y,z),.178,'b4b4ab',24)
    for k in range(4):
        a = pi*.25+k*pi*.5
        def at(x,r,t):
            return (x-.134,y+r*cos(a)-t*sin(a),z+r*sin(a)+t*cos(a))
        for shape in [[(-.98,.167),(-.65,.55),(-.344,.55),(.382,.167)],
                      [(-2.307,.145),(-2.273,.479),(-2.014,.479),(-1.707,.167)]]:
            for d in [-1,1]:
                m.face([at(x,r,d*(.015 if r<.2 else .006)) for x,r in shape],color=IVORY,flip=d<0)
            for (x,r),(b,t) in zip(shape,shape[1:]+shape[:1]):
                i,j = .015 if r<.2 else .006,.015 if t<.2 else .006
                m.face([at(x,r,-i),at(b,t,-j),at(b,t,j),at(x,r,i)],color='a4aaac')
        m.tube(at(-1.415,.176,0),at(.73,.176,0),.015,'d4d4ca',6)


def build(out=OUT):
    plane, kit = Jet(), Jet()
    for part in [fuselage,intakes,cockpit,planes,fin,atar]:
        part(plane)
    planes(plane,True)
    movable(plane)
    stores(kit)
    maps = ['sue_'+k+'.png' for k in ('pintura','orm','matriculas','normal')]
    uv.paint(out,plane,kit)
    plane.write(out,'sue',images=maps)
    kit.write(out,'sue_carga',images=maps)
    print('Orden GLB:',list(plane.parts))


if __name__ == '__main__':
    build()
