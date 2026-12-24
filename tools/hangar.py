"""Escenografía de Río Gallegos para el plan de vuelo. Metros, salida al este (+X)."""
from math import sin, cos, pi
from modelos import Model, FOAM
from taller_hangar import airfield, building, fittings

m = Model()
box, tube = m.box, m.tube
STEEL, CHROME, TYRE, YELLOW, RED = '394a50', 'a8aeaa', '222629', 'df9c32', 'a43325'


def wheel(x, y, z, r, axle, high=False):
    """Cubierta con hombros redondos, canales, llanta embutida y bulones."""
    if not high:
        for k,color,size in [(1,TYRE,1),(1.03,CHROME,.55),(1.06,STEEL,.34),(1.09,'dad2b2',.15)]:
            half = k*axle*.5
            tube(color,(x,y,z-half),(x,y,z+half),r*size,14)
        return
    sidewall = '252629'
    profile = [(0,1,TYRE),(.26,1,'151a1b'),(.29,.977,'151a1b'),(.36,.977,TYRE),
               (.39,.998,TYRE),(.62,.99,'1d2021'),(.79,.961,sidewall),
               (.98,.887,sidewall),(1.04,.74,'16191c'),(1.02,.72,sidewall),
               (.99,.65,'181918'),(.92,.594,'16191c'),(.8,.57,'87877c'),
               (.87,.55,'c4c4b1'),(.87,.51,'77786f'),(.73,.46,'939b91'),
               (.63,.39,'a7aaa0'),(.68,.255,'525751'),(.82,.23,'868b7f')]
    for sign in (-1,1):
        prev = None
        for width,radius,col in profile:
            ring = [(x+r*radius*cos(i*pi/18),max(.001,y+r*radius*sin(i*pi/18)),
                     z+sign*width*axle*.5) for i in range(36)]
            if prev:
                for i in range(36):
                    m.face(paint,prev[i-1],prev[i],ring[i],ring[i-1])
            prev,paint = ring,col
        for i in range(8):
            a = i*pi/4
            for offset,dist,rad,color in [(0,.369,.074,'3a4141'),(.19,.292,.027,'ced4c7')]:
                X,Y = x+r*dist*cos(a+offset),y+r*dist*sin(a+offset)
                tube(color,(X,Y,z+sign*axle*.313),(X,Y,z+sign*axle*.381),r*rad,8)
    for rad,d,shade in [(.234,.42,STEEL),(.163,.445,CHROME),(.102,.47,'525b55')]:
        tube(shade,(x,y,z-axle*d),(x,y,z+axle*d),r*rad,18)


def gear(x, z):
    m.part('Trenes')
    for side in [-1, 1]:
        w = z+side*1.18
        upper,lower = (x-.41,1.68,w),(x-.74,.31,w)
        tube('9eaa9f',upper,lower,.075,20)
        tube(CHROME,(x+.23,1.51,w),(x-.69,.57,w),.042,16)
        tube('869289',(x-.68,.65,w),(x-.76,.28,w),.093,16)
        for y in [.57,.76,1.16,1.29,1.47]:
            X = x-.74+.24*(y-.31)
            tube('636d68',(X,y,w),(X+.009,y+.041,w),.087,16)
        # Tijera, línea de freno y refuerzos interiores de las dos puertas.
        for dz in [-.047,.047]:
            tube(STEEL,(x-.69,.51,w+dz),(x-.44,.645,w+dz),.021)
            tube('c4cbbf',(x-.44,.645,w+dz),(x-.63,.829,w+dz),.022)
        tube('778583',(x-.44,.645,w-.084),(x-.44,.645,w+.084),.044,12)
        line = [(x-.85,.32,w),(x-.91,.58,w),(x-.818,.83,w),(x-.69,1.14,w),(x-.61,1.54,w)]
        for a,b in zip(line,line[1:]):
            tube('292729',a,b,.014)
        box('a6afa6',(x-.49,1.24,w+side*.18),(.55,.73,.056))
        for k in range(4):
            box('858f88',(x-.49,.945+k*.19,w+side*.146),(.48,.032,.026))
        wheel(x-.74,.325,w,.325,.22,True)
        for dx in [-.35,.35]:
            # Cuña de sección triangular con asa.
            X = x-.74+dx
            slope = -.085 if dx>0. else .085
            profile = [(X+slope,.002),(X-slope,.002),(X-slope,.123),(X-slope*.19,.123)]
            for k in range(4):
                a,b = profile[k-1],profile[k]
                m.face('cea042',(*a,w-.18),(*b,w-.18),(*b,w+.18),(*a,w+.18))
            for end in [-.18,.18]:
                m.face('b88632',*[(X0,Y,w+end) for X0,Y in profile])
                tube(STEEL,(X,.044,w+end),(X,.044,w+end*1.16),.021)
        last = None
        for i in range(13):
            point = (x-.74+.35*cos(i*pi/12),.014+.032*abs(cos(i*pi/12))**8,
                     w+side*(.20+.235*sin(i*pi/12)))
            if last:
                tube('8c7854',last,point,.01,6)
            last = point
    tube(CHROME,(x+3.23,1.49,z),(x+3.44,.235,z),.065,18)
    tube('cacec4',(x+2.45,1.53,z),(x+3.41,.5,z),.04,12)
    tube('cacec4',(x+3.39,.54,z),(x+3.46,.24,z),.074,14)
    for h in [.59,.68,.96,1.24]:
        X = x+3.44-(h-.235)*.168
        tube('737d79',(X,h,z),(X-.006,h+.036,z),.084,16)
    for side in [-1,1]:
        wheel(x+3.46,.229,z+side*.095,.229,.119,True)
        box('bfc3b6',(x+3.19,1.17,z+side*.14),(.73,.4,.029))
        for k in range(3):
            box('858f88',(x+3.19,1.+k*.156,z+side*.157),(.69,.014,.015))
    m.part('Plataforma')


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
        m.part('Banderolas')
        for k in range(12):
            for j in range(2):
                box('96b4b6' if k%4 else '798d90',(-16.75+k*2.5,6.29+j*1.18,s*15.82),(2.38,1.08,.087))
        m.part('Galpon')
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
            box('475d61',(x+j*.76,1.2,-14.62),(.66,2.12,.042))
            for k in range(3):
                box('2c3941',(x+j*.76,1.87+k*.07,-14.59),(.34,.029,.02))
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


def lockers():
    # Contra el fondo de los pilotos. Chapa plegada, persianas, manijas y zócalo.
    m.part('Vestuario')
    for bank in [0.,6.6]:
        box('283637',(bank+2.025,1.09,15.02),(4.8,2.,.73))
        box('202c31',(bank+2.025,.058,15.037),(4.72,.116,.647))
        for j in range(9):
            x = bank-.08+.526*j
            c = ['4e6563','435960','536967','40565a'][(2*int(bank)+j*3+j//3)%4]
            box(c,(x,1.084,14.615),(.507,1.945,.089))
            box('6a7972',(x,2.05,14.566),(.506,.018,.015))
            for z in [.227,1.84]:
                for k in range(4):
                    y = z+k*.036
                    box('232f31',(x,y,14.563),(.254,.022,.019))
                    box('687b73',(x,y+.011,14.553),(.258,.008,.017))
            for y in [.36,1.14,1.86]:
                box('7e8d81',(x-.244,y,14.56),(.015,.084,.024))
            box('283335',(x,1.667,14.559),(.177,.085,.025))
            box('c1b18e',(x,1.667,14.544),(.143,.049,.011))
            box('212d31',(x+.17,1.052,14.555),(.078,.191,.032))
            for y in [1.004,1.099]:
                box('909786',(x+.174,y,14.526),(.023,.019,.073))
            box('b6b6a1',(x+.174,1.051,14.493),(.024,.111,.024))
            if j in (1,3,6):
                box('a68b52',(x+.184,.96,14.486),(.054,.059,.035))
        box('344444',(bank+2.025,2.092,15.),(4.82,.045,.78))
    # Cajas bajas entre las hileras, con listones, pestillos y asas embutidas.
    for x,z,first,count in [(5.34,14.36,0.,2),(1.,14.96,2.117,1),(8.,14.96,2.117,1)]:
        for i in range(count):
            y = first+.179+i*.367
            wood = ['726049','78674d','615744'][i]
            box(wood,(x,y,z),(1.07,.349,.67))
            for dx in [-.44,.44]:
                box('948360',(x+dx,y,z-.354),(.081,.363,.044))
                box('393b34',(x+dx,y+.073,z-.38),(.067,.115,.02))
            box('413d2e',(x,y+.07,z-.341),(1.072,.018,.016))
            box('443c30',(x,y-.019,z-.342),(.225,.065,.015))
            box('9f906b',(x,y,z-.356),(.194,.019,.016))


def flag():
    # Una sola tela de algodón. El sol y las franjas se estampan en el mismo
    # plano de la tela para acompañar tanto los valles como las crestas.
    m.part('Bandera')
    def point(u,v):
        a = 2*pi*u
        y = 7.76-4.51*v
        z = -14.77+(.122+.043*v)*sin(4.*a+.63*v)+.053*sin(8.*a-1.48*v)+.024*cos(15.*a+.22*v)
        return (-5.4+8.4*u,y,z)
    for i in range(96):
        for j in range(12):
            m.face('fffdf4',*[point((i+a)/96,(j+b)/12) for a,b in [(0,0),(0,1),(1,1),(1,0)]])
    m.part('Galpon')
    tube('939791',(-5.65,7.798,-14.77),(3.25,7.798,-14.77),.046,12)
    for i in range(9):
        x,y,z = point(i/8,0.)
        tube('948460',(x,7.697,z),(x,7.84,-14.77),.027)


def board():
    """Tablero de 58 mm con esquinas redondeadas. La cara superior sigue a 1,06 m."""
    m.part('Tablero')
    def rim(y, inset):
        points = []
        for i,(sx,sz) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
            for j in range(7):
                a = (i+j/6)*pi/2
                points.append((6.4+sx*1.784+(.036-inset)*cos(a),y,
                               6.3+sz*1.054+(.036-inset)*sin(a)))
        return points
    prev = None
    for y,d in [(1.002,.006),(1.005,.001),(1.009,0),(1.05,0),
                (1.055,.001),(1.059,.005),(1.06,.01)]:
        ring = rim(y,d)
        for i in range(len(ring)):
            if prev:
                m.face('785139',prev[i-1],ring[i-1],ring[i],prev[i])
            if y==1.06:
                m.face('855e42',(6.4,y,6.3),ring[i],ring[i-1])
            if y==1.002:
                m.face('573e30',(6.4,y,6.3),ring[i-1],ring[i])
        prev = ring


def turn(x,z,profile,n=32):
    # Perfil de revolución. Cada color corresponde al tramo que empieza ahí.
    for (y,r,c),(h,R,_) in zip(profile,profile[1:]):
        for i in range(n):
            a,b = 2*pi*i/n,2*pi*(i+1)/n
            m.face(c,(x+r*cos(a),y,z+r*sin(a)),(x+R*cos(a),h,z+R*sin(a)),
                   (x+R*cos(b),h,z+R*sin(b)),(x+r*cos(b),y,z+r*sin(b)))


def lamp():
    # Base esmaltada, articulaciones de latón y pantalla de chapa estampada.
    green,edge,brass = '254441','496358','b89858'
    turn(5.,5.63,[(1.06,.123,TYRE),(1.067,.124,green),(1.081,.123,edge),
                  (1.085,.118,green),(1.094,.064,green),(1.108,.041,brass),
                  (1.111,.041,green),(1.119,.019,green)])
    tube(green,(5.,1.11,5.63),(5.,1.655,5.63),.016,14)
    tube(brass,(5.,1.12,5.63),(5.,1.165,5.63),.021,16)
    for z in [-.037,.037]:
        tube(green,(5.,1.655,5.63+z),(5.401,1.9,5.763+z),.009)
    for x,y,z in [(5.,1.655,5.63),(5.401,1.9,5.763)]:
        tube(green,(x,y,z-.052),(x,y,z+.052),.032,14)
        tube(brass,(x,y,z-.057),(x,y,z+.057),.013,10)
    tube(green,(5.4,1.9,5.763),(5.4,1.8,5.763),.027,16)
    turn(5.4,5.763,[(1.717,.169,edge),(1.725,.171,green),(1.743,.159,green),
                     (1.821,.063,edge),(1.829,.055,green),(1.837,.026,brass),
                     (1.882,.026,brass),(1.882,.016,brass)])
    tube('dfd4ae',(5.4,1.718,5.763),(5.4,1.724,5.763),.167,32)
    tube('fff0c6',(5.4,1.686,5.763),(5.4,1.718,5.763),.037,16)
    tube(TYRE,(4.93,1.084,5.60),(4.93,1.104,5.60),.014,12)
    tube(RED,(4.93,1.1,5.60),(4.93,1.11,5.60),.009,12)


def stationery():
    # Legajos A4, separadores, remaches de la pinza y renglones del parte superior.
    for j,c in enumerate(['8e6546','a58e68','626953']):
        x,z = 4.86+.04*j,6.39+.036*j
        y = 1.06+j*.023
        box(c,(x,y+.001,z),(.349,.002,.482))
        for i in range(5):
            box(['beb194','c3b397','dbcaad'][i%3],(x+.007,y+.004+i*.004,z),(.319,.004,.463))
        box(c,(x,y+.022,z),(.349,.002,.482))
        box(c,(x-.168,y+.012,z),(.013,.021,.482))
        box(c,(x+.17,y+.002,z+.13-.126*j),(.052,.004,.105))
    box('cec7a9',(.04*2+4.86,1.130,6.465),(.301,.002,.433))
    for i in range(12):
        z = 6.362+i*.023
        box('948e75',(4.94,1.1316,z),(.257,.0006,.0019))
        if i not in [4,10]:
            box('8d826a',(4.855,1.1316,z-.009),(.063,.0006,.004))
    for x in [4.87,4.99]:
        box('918769',(x,1.1316,6.489),(.0016,.0007,.254))
    box('404948',(4.94,1.132,6.323),(.244,.002,.015))
    box('7b4931',(5.022,1.132,6.603),(.07,.002,.022))
    box('303934',(4.94,1.136,6.259),(.126,.01,.057))
    box('8e937e',(4.94,1.144,6.264),(.103,.008,.031))
    for x in [4.90,4.98]:
        tube('d0caac',(x,1.148,6.264),(x,1.15,6.264),.005,10)
    # Dos lápices independientes y una regla de navegación.
    for x,z,d,c in [(7.967,6.12,.028,'993728'),(7.925,6.17,-.019,'1c313b')]:
        def point(t):
            return x+d*t,1.065,z+.212*t
        for a,b,r,col in [(0.,.022,.0014,'22262b'),(.022,.095,.0034,'d5ac6d'),
                          (.095,.94,.005,c),(.94,.98,.0053,'b39c67'),(.98,1.,.005,TYRE)]:
            tube(col,point(a),point(b),r,6)
    box('ba995c',(7.87,1.063,6.26),(.039,.006,.44))
    for i in range(43):
        box('594631',(7.856,1.0664,6.05+.01*i),(.018 if i%5==0 else .009,.0006,.0015))


def coffee():
    # Jarro de enlozado con pared, fondo de café y asa hueca.
    rim,cup = '203344','c5c5b6'
    x,z = 7.948,5.709
    turn(x,z,[(1.06,.044,rim),(1.064,.049,cup),(1.071,.051,cup),(1.163,.053,rim),
              (1.166,.056,rim),(1.17,.056,rim),(1.172,.052,rim),
              (1.17,.049,'95948b'),(1.119,.046,cup)])
    tube('34241b',(x,1.12,z),(x,1.145,z),.048,32)
    tube('67503a',(x,1.144,z),(x,1.1452,z),.047,32)
    tube('32251d',(x,1.1452,z),(x,1.1456,z),.045,32)
    path = [(x+.049+.036*sin(i*pi/16),1.119+.034*cos(i*pi/16),z+.008) for i in range(17)]
    for a,b in zip(path,path[1:]):
        tube(cup,a,b,.0068,8)


def table():
    board()
    m.part('Operaciones')
    for x in [4.8,8.]:
        for z in [5.5,7.1]:
            box('374544',(x,.501,z),(.078,1.,.078))
            box('223131',(x,.032,z),(.085,.064,.086))
            box('525d52',(x,.957,z),(.099,.09,.098))
            tube('9a9886',(x,.964,z-.052),(x,.964,z+.052),.011,8)
        box('354340',(x,.957,6.3),(.056,.084,1.59))
        box('3a4945',(x,.237,6.3),(.056,.045,1.59))
    for z in [5.5,7.1]:
        box('303b39',(6.4,.957,z),(3.16,.084,.058))
    lamp()
    stationery()
    m.part('Jarro')
    coffee()


if __name__ == '__main__':
    structure()
    building(m)
    fittings(m)
    airfield(m)
    lockers()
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
