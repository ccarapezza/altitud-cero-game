"""ELMA Formosa, tipo Santa Fe 77. Metros, proa +X, flotación Y=0.
Perfil y dimensiones en docs/formosa.md. Ejecutar python3 tools/formosa.py.
"""
from math import cos, hypot, sin, tau
from modelos import Model, INK, FOAM

STEEL, RED, GRAY, DARK = '747f85', '823e32', 'a4aaa4', '343c40'
DECK, OCHRE, GLASS = RED, 'c19e62', '1e3542'
WHITE = 'e3e6e1'


def forecastle(m, side):
    # Coordenadas sobre la chapa plana entre las cuadernas de 64 y 72 m.
    def plate(u, y, out=.025):
        x = 68.5 + side*u
        return (x+.4*out, y, side*(7.7-.4*(x-64)+out))

    # Letras pintadas siguiendo el ángulo de la amura, en ambas bandas.
    letters = {
        'F': [[(4,6),(0,6),(0,0)], [(0,3),(3,3)]],
        'O': [[(1,0),(3,0),(4,1),(4,5),(3,6),(1,6),(0,5),(0,1),(1,0)]],
        'R': [[(0,0),(0,6),(3,6),(4,5),(4,4),(3,3),(0,3)], [(1.6,3),(4,0)]],
        'M': [[(0,0),(0,6),(2,2.5),(4,6),(4,0)]],
        'S': [[(4,5),(3,6),(1,6),(0,5),(0,4),(1,3),(3,3),(4,2),(4,1),(3,0),(1,0),(0,1)]],
        'A': [[(0,0),(1.8,6),(2.2,6),(4,0)], [(.6,2),(3.4,2)]],
    }
    for j, char in enumerate('FORMOSA'):
        for path in letters[char]:
            for (u,v),(x,y) in zip(path,path[1:]):
                f = .45/hypot(x-u,y-v)
                dx, dy = (x-u)*f, (y-v)*f
                corners = [(u-dx-dy,v-dy+dx),(u-dx+dy,v-dy-dx),
                           (x+dx+dy,y+dy-dx),(x+dx-dy,y+dy+dx)]
                m.face(FOAM, *(plate((6*j+a-20)*.087,8.58+b*.1) for a,b in corners))
    # Escobén, caña, cruz y uñas del ancla alojada en el costado.
    m.tube(DARK, plate(0,7.3,0), plate(0,7.3,.18), .78, 16)
    m.tube(INK, plate(0,7.3,.18), plate(0,7.3,.22), .55, 16)
    m.tube('43484a', plate(0,7.4,.24), plate(0,5.2,.34), .2)
    for d in [-1,1]:
        m.tube(INK, plate(0,5.2,.34), plate(d*.9,5.54,.36), .23)
        tip = plate(d*1.17,6.36,.34)
        base = [plate(d*u,5.43,h) for u,h in [(.56,.16),(1.14,.16),(1.14,.56),(.56,.56)]]
        for j in range(4):
            m.face(INK,base[j-1],base[j],tip)
    # Molinete, cadena, bitas dobles y acceso desde los pasillos de carga.
    m.box(DARK, (65,9.89,side*3.5), (2.6,.31,2.1))
    m.tube(STEEL,(65,10.58,side*2.5),(65,10.58,side*4.5),.61,12)
    for z in [2.65,3.48,4.36]:
        m.tube(DARK,(65,10.58,side*z),(65,10.58,side*(z+.1)),.77,12)
    m.tube(INK,(65,10.54,side*3.17),(68.5,9.91,side*4.38),.13)
    for x in [70,71.1]:
        m.tube(INK,(x,9.9,side*3.4),(x,10.86,side*3.4),.26)
        m.tube(DARK,(x,10.86,side*3.4),(x,10.98,side*3.4),.36)
    for j in range(9):
        m.box(STEEL,(59.45+j*.3,7.08+j*.29,side*7.83),(.34,.12,.82))
    for z in [7.42,8.24]:
        for h in [0.,.94]:
            m.tube(GRAY,(59.3,7.05+h,z*side),(62,9.6+h,z*side),.047,5)
        for x,y in [(59.3,7.05),(62,9.6)]:
            m.tube(GRAY,(x,y,side*z),(x,y+.94,side*z),.047,5)


def stern(m):
    # Eje longitudinal, hélice de bronce de cuatro palas y timón a popa.
    m.box(RED,(-75.5,-4.29,0),(2.56,5.91,.49))
    m.tube(DARK,(-75,-6.9,0),(-75,-1.23,0),.42)
    m.tube(DARK,(-71.8,-4.95,0),(-65,-4.95,0),.39,12)
    m.tube('997238',(-72.5,-4.95,0),(-70.95,-4.95,0),.54,16)
    for blade in range(4):
        angle = (blade+.5)*tau/4
        last = None
        for r, sweep, width, twist in [(.38,0,.3,.35),(1.1,.04,.57,.29),
                                        (1.8,.24,.63,.21),(2.28,.45,.39,.13),(2.47,.56,.09,.03)]:
            edge = []
            for sign, thick in [(-1,0),(0,.12),(1,0),(0,-.07)]:
                v = sweep+sign*width
                edge.append((-71.8+sign*twist+thick, -4.95+r*cos(angle)-v*sin(angle),
                             r*sin(angle)+v*cos(angle)))
            if last:
                for j in range(4):
                    m.face('ba904f', last[j-1],edge[j-1],edge[j],last[j])
            last = edge
        m.face('ba904f', *edge)


def hull(m):
    m.part('Casco')
    # Líneas de agua, pantoque, costado y arrufo. Calado estimado en lastre.
    stations = [(-79.5, 5, 1, -1), (-76, 8, .7, -1.45), (-69, 10.1, .3, -2.4),
                (-65, 10.8, .12, -7),
                (-59, 11.25, 0, -7), (-45, 11.42, 0, -7), (34, 11.42, 0, -7),
                (48, 10.9, .1, -7), (56, 9.7, .3, -7), (62, 8.3, .6, -7),
                (62, 8.3, 3.1, -7), (64, 7.7, 3.2, -7), (72, 4.5, 3.6, -7),
                (76, 2.32, 4., -6), (79.5, .08, 4.45, -4)]
    for side in [-1, 1]:
        last = None
        for x, w, rise, keel in stations:
            z = side*w
            rake = max(0, (x-72)/7.5)
            ring = [(x-4*rake, keel, 0), (x-4*rake, keel, z*.64),
                    (x-4*rake, keel*.8, z*.91), (x-4*rake, -.45, z*.98),
                    (x-3*rake, .72, z), (x-2.8*rake, 1., z),
                    (x, 6.3+rise, z), (x, 6.5+rise, z), (x, 6.5+rise, 0)]
            colors = [RED, RED, RED, RED, DARK, STEEL, GRAY, DECK]
            if last and last[7][0] == x:
                # Mamparo vertical del castillo. La cubierta baja termina aquí.
                m.face(STEEL, last[7], last[8], ring[8], ring[7])
                m.box(GRAY, (x, 8.85, z), (.09, 3.5, .09))
            elif last:
                for i, color in enumerate(colors):
                    pts = [last[i], ring[i], ring[i+1], last[i+1]]
                    m.face(color, *(pts if side == 1 else pts[::-1]))
                for h in [.45, 1.]:
                    a, b = last[7], ring[7]
                    m.tube(GRAY, (a[0], a[1]+h, a[2]), (b[0], b[1]+h, b[2]), .046, 4)
                for k in range(int((x-last[7][0])/2.5)+1):
                    t = k/(int((x-last[7][0])/2.5)+1)
                    a, b, c = [u+(v-u)*t for u, v in zip(last[7], ring[7])]
                    m.box(GRAY, (a, b+.5, c), (.075, 1, .075))
            if x in (-79.5, 79.5):
                for i in range(1, 7):
                    a, b = ring[i:i+2]
                    m.face(colors[i], a, b, (*b[:2], 0), (*a[:2], 0))
            last = ring
    # Pasillos de cubierta, ventiladores, guías de amarre y escobenes.
    for s in [-1, 1]:
        for x in range(-44, 46, 5):
            m.box(GRAY, (x, 6.76, s*9.2), (4.96, .14, .18))
            m.box(DARK, (x, 6.64, s*9.2), (.21, .35, .5))
        for x in [-44, -24, -2, 20, 42, 56]:
            m.tube(GRAY, (x, 6.5, 8.1*s), (x, 8.6, 8.1*s), .41)
            m.tube(DARK, (x, 8.5, 8.1*s), (x, 8.7, 8.1*s), .5)
            m.box(GRAY, (x, 8.8, 8.1*s), (1.15, .12, 1.15))
        for x in [-69, -64, 48, 54]:
            for u in [x, x+1]:
                m.tube(INK, (u, 6.55, 8.7*s), (u, 7.55, 8.7*s), .25)
        forecastle(m, s)
    stern(m)
    for x in [-73, -69, 58]:
        for s in [-1, 1]:
            m.tube(INK, (x, 6.8, s*4.7), (x, 8, s*4.7), .37)
    for i, x in enumerate([-35, -13, 9, 31, 52]):
        m.part('Bodega%d' % (i+1))
        m.box(STEEL, (x, 7.4, 0), (17.8, 2, 14))
        for j in range(6):
            u = x + (j-2.5)*3
            m.box(STEEL, (u, 8.5, 0), (2.92, .32, 14.5))
            for s in [-1, 1]:
                m.box(OCHRE, (u, 8.2, s*7.23), (.25, .45, .17))


def funnel(m):
    # En la maqueta la envolvente sube desde la terraza del puente.
    # Secciones ovaladas con caras laterales aplanadas y leve caída hacia popa.
    m.part('Chimenea')
    def ring(y, scale):
        cx = -58.4 - .115*(y-18)
        def curve(v):
            return (1 if v >= 0 else -1)*abs(v)**.63
        return [(cx+3.23*scale*curve(cos(tau*j/24)), y,
                 2.22*scale*curve(sin(tau*j/24))) for j in range(24)]

    blue = '468cb4'
    lower = ring(17.6, 1.06)
    for y, size, color in [(18.25, 1.04, WHITE), (20.12, 1., DARK),
                           (20.42, .99, blue), (22.75, .91, WHITE),
                           (23.05, .90, blue), (23.65, .87, INK)]:
        upper = ring(y, size)
        for j in range(24):
            m.face(color, lower[j-1], upper[j-1], upper[j], lower[j])
        lower = upper
    for j in range(24):
        m.face(INK, (-59,23.65,0), upper[j], upper[j-1])
    for x in [-60., -58.1]:
        m.tube('15191b', (x,23.6,0), (x,23.93,0), .64, 12)
    for d in [-1,1]:
        # Insignia de la naviera, simplificada para la vista en vuelo.
        m.box('86bdd4', (-58.82,21.58,2.14*d), (1.55,1.55,.08))
        for sign in [-1,1]:
            m.tube('245073',(-58.82,21.22,2.2*d),(-58.82+sign*.55,21.91,2.2*d),.105,5)
        m.tube('245073',(-58.82,21.,2.2*d),(-58.82,21.94,2.2*d),.075,5)


def bridge(m):
    m.part('Puente')
    # Frente continuo con terrazas hacia popa y alerones a ambos lados del timón.
    for i, (aft, front, w) in enumerate([(-68,-46,17),(-68,-46,17),(-67,-46,17),
                                          (-62,-46,16.4),(-55.25,-45.6,12.4)]):
        y = 7.9+i*2.8
        x, length = (front+aft)/2, front-aft
        m.box(WHITE, (x,y,0), (length,2.8,w))
        m.box(WHITE, (x,y+1.36,0), (length+.46,.16,w+.48))
        m.box(DECK, (x,y+1.46,0), (length+.25,.06,w+.26))
        for d in [-1,1]:
            # Ojos de buey en alojamientos y ventanales en la timonera.
            for j in range(6 if i < 4 else 5):
                u = aft+1.45+j*(length-2.9)/(5 if i < 4 else 4)
                if i != 3 or u > -55:
                    m.box(GLASS, (u,y+.29,d*w*.5), (.5,.72,.11) if i<4 else (1.19,1.05,.12))
            for j in range(9):
                if d == 1 or i < 3:
                    m.box(GLASS, ((front if d==1 else aft),y+.29,(j-4)*w/10),
                          (.12,.72,.55) if i<4 else (.12,1.08,1.03))
            if i >= 2:
                edge = d*(w*.5+.16)
                for h in [1.96,2.42]:
                    m.box(WHITE, (x,y+h,edge), (length,.055,.055))
                for j in range(8):
                    m.box(WHITE,(aft+j*length/7,y+1.96,edge),(.05,1.,.05))
    m.box(WHITE, (-48.6,17.68,0), (6.6,.36,22))
    for d in [-1,1]:
        m.box(WHITE, (-45.41,18.36,8.65*d), (.2,1.1,4.7))
        m.box(WHITE, (-48.6,18.36,10.9*d), (6.5,1.1,.2))
        for x in [-51,-46]:
            m.tube(WHITE, (x,15.25,8.1*d), (x,17.58,10.7*d), .13)
        for x in [-55,-48]:
            m.tube(WHITE, (x,9.4,8.5*d), (x,13.7,10*d), .15)
        m.loft([(x,11.7,h,w,9.64*d) for x,h,w in
                [(-56,.12,.12),(-54,.75,1.08),(-49,.75,1.08),(-47,.12,.12)]],
               lambda i,j,p: 'cf6b28' if 3 < j < 9 else WHITE, 12)
        # Rejillas y conductos de ventilación a popa de la chimenea.
        for x in [-65.9,-63.8]:
            m.tube(WHITE,(x,14.8,4.7*d),(x,18.4,4.7*d),.48)
            m.tube(GRAY,(x,18.4,4.7*d),(x,18.65,4.7*d),.64)
        for j in range(5):
            m.box(STEEL,(-59.,15.84+j*.2,8.23*d),(3.9,.095,.09))
    funnel(m)
    m.part('Antenas')
    m.tube(GRAY, (-51, 20, 0), (-51, 33, 0), .24)
    for y in [24, 27, 31]:
        m.box(FOAM, (-51, y, 0), (.28, .21, 7))
        m.box(INK, (-51, y+.69, 0), (.44, .49, 3))
    for s in [-1, 1]:
        m.tube(DARK, (-51, 31, 0), (-54, 21, 5*s), .045, 4)


def gear(m):
    # Dos estaciones dobles, plumas auxiliares en los extremos.
    for x in [-24, 20]:
        for d in [-1, 1]:
            u, v = x+d*2.1, x+d*19
            m.part('Grua%d' % u)
            m.tube(GRAY, (u, 6.5, 0), (u, 13, 0), 1.72, 12)
            m.tube(DARK, (u, 12.8, 0), (u, 13.5, 0), 1.92, 12)
            m.box(OCHRE, (u, 15.6, 0), (3.6, 4.2, 3.4))
            m.box(GRAY, (u, 18.3, 0), (2.8, 1.6, 3.6))
            m.box(GLASS, (u, 18.4, 0), (2.91, .85, 3.68))
            for s in [-1, 1]:
                m.tube(OCHRE, (u, 14, s), (v, 24, s*.38), .29, 6)
                m.tube(INK, (u, 20, s), (v, 24, s*.38), .062, 4)
                m.tube(OCHRE, (u, 17, s), (u, 20, s), .15)
            for j in range(9):
                t = j/9
                m.tube(OCHRE, (u+(v-u)*t, 14+10*t, 1-.62*t),
                       (u+(v-u)*(t+1/9), 14+10*(t+1/9), -.95+.62*t), .09, 4)
            m.tube(INK, (v, 24, 0), (v, 15, 0), .052, 4)
            m.box(DARK, (v, 15, 0), (.34, .74, .38))
    for x, d in [(-71, -1), (42, 1)]:
        m.part('Palo%d' % x)
        m.tube(GRAY, (x, 7, 0), (x, 26, 0), .34)
        m.box(GRAY, (x, 25, 0), (.5, .35, 9))
        for s in [-1, 1]:
            tip = (x+d*(13 if d>0 else 6), 22, 4*s)
            m.tube(OCHRE, (x, 12, 0), tip, .18)
            m.tube(INK, (x, 25, s*4), tip, .05, 4)
            m.tube(INK, tip, (tip[0], 14, tip[2]), .05, 4)
    m.part('Antenas')
    m.tube(INK, (-71, 26, 0), (-51, 30, 0), .05, 4)
    m.tube(GRAY, (67, 9.8, 0), (67, 14, 0), .15)


def build():
    m = Model()
    hull(m)
    bridge(m)
    gear(m)
    m.write('formosa')


if __name__ == '__main__':
    build()
