"""Detalles del taller de Río Gallegos. El GLB agrupa las piezas por acabado."""
from math import cos, sin, pi

STEEL, EDGE, WIRE, BRASS = '3e5056','819390','242927','ac8851'


def run(model, color, points, radius, sides=6):
    for a,b in zip(points,points[1:]):
        model.tube(color,a,b,radius,sides)


def building(m):
    box,tube = m.box,m.tube
    m.part('Galpon')
    for s in [-1,1]:
        for k in range(12):
            x = -16.75+2.5*k
            box('32464b',(x,6.88,s*15.699),(2.51,.082,.169))
            for j in [-1,0,1]:
                box('293e43',(x+.794*j,6.88,s*15.729),(.055,2.35,.096))
        for y in [5.63,8.08]:
            box('243639',(-3,y,s*15.68),(30,.125,.39))
        for k in range(5):
            x = -17.57+k*5.89
            # Cruces de arriostramiento y riostras bajo cubierta.
            tube('243039',(x,7.96,15.18*s),(x+5.78,5.61,15.18*s),.042)
            tube('253841',(x+5.78,7.96,15.18*s),(x,5.61,15.18*s),.042)
            tube(STEEL,(x,8.,s*12.),(x+5.78,8.,s*6.),.064)
            for j in range(2):
                run(m,WIRE,[(x+i*.59,7.82-j*.21-.32*sin(i*pi/10),s*14.85)
                            for i in range(11)],.024)
            for y in [2.55,4.68]:
                box('526568',(x+2.79,y,15.72*s),(5.77,.07,.06))
        # Cañerías, zócalo de ladrillo y carriles corredizos.
        for k in range(3):
            y = 2.69+k*.119
            tube('85392a' if not k else STEEL,(-17.83,y,s*15.06),(11.77,y,s*15.06),.039)
        box('172529',(-3,.119,s*15.58),(29.85,.238,.24))
        for x in [-17.6,-12,-6,0,6,11.8]:
            for height in [1.16,2.93,5.52]:
                box('283539',(x,height,s*15.05),(.632,.26,.154))
                for dx in [-.20,.20]:
                    for dy in [-.081,.081]:
                        tube(EDGE,(x+dx,height+dy,s*14.92),(x+dx,height+dy,s*14.995),.028)
            box('54625e',(x+.37,1.32,15.19*s),(.15,.244,.225))
            tube(STEEL,(x+.37,.12,15.19*s),(x+.37,2.68,15.19*s),.03)
        for z in [10.26,10.49,12.16,13.73,15.29]:
            box('38484d',(11.69,4.59,z*s),(.17,9.19,.174))
        for y in [.51,2.86,5.18,7.60]:
            box('455659',(11.68,y,13.*s),(.19,.12,5.98))
        for i in range(3):
            box('3b4546',(12.01+i*.29,.009,s*12.27),(.057,.018,7.31))
        for k in range(4):
            tube('283537',(-17.43,8.09+.61*k, s*(14.5-3*k)),(11.83,8.09+.61*k,s*(14.5-3*k)),.063)
    # Placas en chapa. Cotas compartidas con los textos de hangar.gd.
    for x,y,z,w,h in [(-10.53,4.28,-15.02,9.72,1.44),(8.68,4.26,-15.03,3.92,2.12),
                      (9.42,4.26,15.03,3.92,2.12)]:
        s = 1 if z<0 else -1
        box('233841',(x,y,z),(w,h,.103))
        for dy in [-1,1]:
            box('899082',(x,y+dy*(h*.5-.069),z+.065*s),(w-.13,.038,.025))
        for dx in [-1,1]:
            box('899082',(x+dx*(w*.5-.088),y,z+.065*s),(.034,h-.131,.025))
    box('233841',(-17.44,5.73,-4.02),(.145,1.65,9.4))
    for h in [4.997,6.44]:
        box('929c91',(-17.35,h,-4.02),(.039,.029,9.22))
    for z in [-14,-8,-2,4,10,15]:
        box('28373c',(-17.64,4.52,z),(.29,9.,.29))
    # Frente del hangar. El hueco sigue dejando salida al avión.
    box('283639',(12.,8.94,0.),(.77,.54,30.))
    for x in [11.62,12.35]:
        box('162327',(x,8.94,0.),(.075,.87,30.8))
    # Placas y largueros de los tres galpones de la plataforma exterior.
    for i in range(3):
        x,z = 90+12*i,-57+55*i
        for j in range(13):
            box('586568',(x-10.76,1.97,z-12.+j*2.),(.16,3.97,.17))
        box('394746',(x-10.75,3.64,z),(.38,.315,26.93))


def fittings(m):
    box,tube = m.box,m.tube
    m.part('Utillaje')
    # Banco de trabajo con tablero perforado y llaves colgadas. Queda en
    # segundo plano entre los pilotos, fuera del recorrido de los mecánicos.
    for x,z,w in [(5.35,14.21,1.54),(-3.44,14.81,3.5),(2.93,-14.32,3.94)]:
        sign = 1 if z<0 else -1
        box('575441',(x,1.19,z),(w,.095,.66))
        box('363d3e',(x,1.13,z),(w,.065,.65))
        box('485453',(x,1.76,z-sign*.23),(w,1.03,.071))
        for dx in [-1,1]:
            box('48575a',(x+dx*(w*.5-.06),.55,z),(.052,1.11,.53))
            box('343e3e',(x+dx*(w*.5-.04),1.8,z-.12*sign),(.058,1.18,.059))
        box('2f3734',(x,2.,z-.162*sign),(w-.07,.047,.048))
        box('303937',(x,2.34,z),(w+.062,.098,.55))
        for j in range(int((w-.2)/.123)):
            X = x-.5*w+.16+.123*j
            length = .18+.044*(j%6)
            tube(EDGE,(X,2.03,z-sign*.11),(X,2.03-length,z-sign*.11),.017)
            tube('78837f',(X,2.-length,z-sign*.133),(X,2.-length,z-sign*.088),.034)
        for j in range(int(w*4)):
            X = x-.5*w+.13+.24*j
            col = ['676850','975041','566e6c','b28a40'][j%4]
            h = .16+.07*(j%3)
            tube(col,(X,1.233,z),(X,1.23+h,z),.063,12)
            tube('b6ae99',(X,1.23+h,z),(X,1.25+h,z),.065,12)
            tube('393b3b',(X,1.25+h,z),(X,1.286+h,z),.019,8)
        m.part('Tubos')
        tube('e8e7d6',(x-w*.42,2.252,z+sign*.197),(x+w*.42,2.252,z+sign*.197),.027)
        m.part('Utillaje')
    for x,z in [(-12.,-14.91),(-.54,14.97),(10.96,14.94),(9.82,-14.61)]:
        s = 1 if z<0 else -1
        # Matafuegos, manómetro y manga de descarga.
        tube('a53926',(x,.1,z),(x,.792,z),.148,14)
        for h,r,col in [(.04,.156,'333737'),(.44,.152,'bcac7f'),(.755,.139,'8c2f1d'),(.817,.087,'9d3526')]:
            tube(col,(x,h,z),(x,h+.075,z),r,14)
        tube(BRASS,(x,.884,z),(x,.978,z),.049,10)
        box('35302b',(x+.08,.982,z),(.25,.044,.049))
        run(m,WIRE,[(x,.937,z), (x-.14,.966,z),(x-.22,.86,z),(x-.15,.43,z)],.025)
        box('d6c2a5',(x,.553,z+.147*s),(.116,.17,.01))
        box('8f3225',(x,1.31,z),(.295,.30,.01))
        box('eadcc8',(x,1.31,z+.01*s),(.20,.043,.015))
        box('eadcc8',(x,1.31,z+.011*s),(.043,.20,.015))
    # Cable recogido, conectores, manguera y manijas de los grupos de tierra.
    for x,z in [(-6,4),(-1,-5.1),(7,-9),(-10,-3)]:
        for k in range(3):
            run(m,WIRE,[(x-.5+.26*cos(i*pi/10),.728+.254*sin(i*pi/10),z+.49+k*.034)
                        for i in range(21)],.021)
        for dz in [-.39,.39]:
            tube(EDGE,(x+.52,1.124,z+dz),(x-.51,1.124,z+dz),.02)
            for dx in [-.5,.5]:
                tube(STEEL,(x+dx,1.09,z+dz),(x+dx,1.12,z+dz),.022)
        box('d9c89a',(x+.292,.96,z+.457),(.325,.091,.025))
        for j in range(4):
            tube('8a9182',(x-.748,.938-.122*j,z-.38),(x-.748,.938-.122*j,z+.38),.026)
    run(m,WIRE,[(-1.53,.024,-4.67),(-1.12,.023,-4.63),(-.44,.023,-4.82),
                (.34,.023,-5.07),(1.21,.023,-4.82),(1.63,.023,-3.94),(1.59,.023,-3.16),
                (1.2,.023,-2.66),(1.,.023,-2.1),(.92,.031,-1.4),(.92,.15,-.96),
                (.92,.93,-.71),(.93,1.75,-.66)],.021)


def airfield(m):
    """Segunda y tercera línea del paisaje visible desde el portón."""
    box,tube = m.box,m.tube
    m.part('Playa')
    # Dos hileras bajas de lomas y pasto ralo. Las caras miran a la plataforma.
    for k in range(2):
        prev = None
        for i in range(151):
            a = .14+i*.019
            r = 153.-38*k+4.*sin(a*11.)
            x,z = r*sin(a),r*cos(a)
            h = 5.8-3.*k+1.3*sin(a*15.+k)+.45*sin(a*39.)+.17*cos(a*89.-k)
            if prev:
                px,pz,ph = prev
                m.face('667579' if k==0 else '867451',
                       (px,-.15,pz),(px,ph,pz),(x,h,z),(x,-.15,z))
            prev = x,z,h
    # Cobertizos de mantenimiento, techos a dos aguas, alero y ventanas en sombra.
    for x,z,w in [(63,22,17),(74,42,16),(61,-47,25),(52,-77,28),(84,-24,14)]:
        box('696862',(x,2.41,z),(17.,4.82,w))
        for side in [-1,1]:
            e = z+side*(.5*w+.56)
            m.face('494e51',(x-9,4.82,e),(x-9,6.37,z),(x+9,6.37,z),(x+9,4.82,e))
            m.face('676a64',(x-8.51,4.82,e),(x-8.51,6.37,z),(x-8.51,4.82,z))
            box('313c40',(x,4.75,e),(18.,.21,.13))
        for j in range(-3,4):
            Z = z+j*w*.135
            box('36404a',(x-8.55,2.14,Z),(.21,4.27,w*.123))
            box('859a9c',(x-8.67,3.42,Z),(.12,.88,w*.108))
    for x,z in [(36,18),(64,7),(42,-65)]:
        for n in range(7):
            tube('aa493b' if n%2==0 else 'e0ded3',(x,1.31*n,z),(x,1.31*(n+1),z),.135,9)
        tube(STEEL,(x,9.16,z-1.7),(x,9.16,z+1.7),.083)
        for dz in [-1.43,-.53,.53,1.43]:
            box('273435',(x,9.04,z+dz),(.4,.76,.78))
            box('ddc39c',(x-.215,9.013,z+dz),(.071,.58,.61))
    # Vehículo de servicio al fondo. Chasis, caja de lona y cabina.
    for x,z in [(30.5,9.8),(35,-44)]:
        box('303334',(x,.71,z),(2.29,.37,6.14))
        box('484739',(x,1.71,z+1.),(2.37,1.99,4.15))
        for a in [-1.,1.]:
            X = x+a*1.17
            for j in range(4):
                box('585441',(X,1.94,z-.86+j*1.19),(.08,1.6,.11))
            for dz in [-1.94,1.26,2.32]:
                tube('232628',(X-.19,.51,z+dz),(X+.19,.51,z+dz),.51,16)
                tube('595d56',(X-.22,.51,z+dz),(X+.22,.51,z+dz),.276,12)
        box('53564c',(x,1.2,z-2.13),(2.25,.74,2.2))
        box('28404a',(x,1.97,z-1.83),(2.2,.78,1.48))
        box('4d554d',(x,2.38,z-1.85),(2.33,.18,1.64))
        for a in [-1.,1.]:
            for dz in [-1.12,-2.54]:
                box('5a6051',(x+1.09*a,1.96,z+dz),(.09,.82,.14))
    # Marcas discontinuas del acceso a los rodajes.
    for x in [21.,48.]:
        for j in range(-12,13):
            box('c9ba85',(x,.008,j*5.),(.203,.016,2.94))
