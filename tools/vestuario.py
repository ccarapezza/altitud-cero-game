"""Vestuario de Trueno. El patronaje y los pesos se calculan sobre la pose de reposo.

Las medidas están en metros. Las regiones del atlas equipo.png se expresan en
píxeles (origen superior izquierdo). Las costuras finas se conservan en el UV.
"""
from math import cos, sin, pi
from pathlib import Path

import numpy as np


ATLAS = Path(__file__).resolve().parents[1] / 'assets/textures/equipo.png'
CANVAS = (26, 663, 598, 1216)
LEATHER = (639, 652, 904, 929)
TAPE = (669, 55, 754, 562)
WEBBING = (423, 703, 551, 1107)
WING = (406, 88, 556, 154)
HAWK = (86, 61, 229, 204)
FLAG = (795, 200, 1081, 406)
TRIM = (293, 75, 336, 543)
POCKET = (630, 956, 884, 1236)


def unit(vector):
    return vector / np.linalg.norm(vector)


def joint(human, name):
    return human.joints[human.bones.index(name)]


def tex(region, u, v):
    x, y, xx, yy = region
    return ((x+(xx-x)*u)/1254, 1-(y+(yy-y)*v)/1254)


def fit(human, outfit):
    """Holgura exterior. Las cabezas, las manos y las articulaciones no cambian."""
    v, uv, f, w = outfit
    chief = human.role == 'jefe'
    height = joint(human,'upperarm_l')[1]
    y = v[:,1] - height
    sleeve = np.zeros(len(v))
    # La coordenada longitudinal sigue el codo incluso en la pose inicial flexionada.
    for side in ['l','r']:
        a,b,c = [joint(human,bone+'_'+side) for bone in ('upperarm','lowerarm','hand')]
        arm = w[:,[human.bones.index(bone+'_'+side) for bone in ('upperarm','lowerarm','hand')]].sum(1)
        shoulder = np.clip((arm-.22)/.65,0.,1.)
        sleeve += shoulder
        along = (v-b) @ unit(c-a)
        axis = b+np.outer(np.minimum(0,along),unit(b-a))+np.outer(np.maximum(0,along),unit(c-b))
        radius = v-axis
        r = np.linalg.norm(radius,axis=1)
        t = along + .165*radius[:,2] + .14*radius[:,0]
        folds = np.exp(-((t-.015)/.072)**2) + .82*np.exp(-((t-.163)/.05)**2)
        puff = (.002 if chief else .011)+folds*(.004+.0048*np.sin(140*t+sin(a[0]*17)))
        puff *= shoulder * np.clip((.105-r)*30,0,1) * np.clip((.224-along)*36,0,1)
        v += radius*(puff/np.maximum(r,.01))[:,None]
        # Ajustar la bocamanga por debajo del tejido de punto. La campera
        # original se prolonga hasta 33 mm sobre la mano.
        forearm = unit(c-b)
        d = (v-c)@forearm
        radial = v-c-np.outer(d,forearm)
        width = np.linalg.norm(radial,axis=1)
        end = shoulder*np.clip((d+.083)/.08,0,1)
        reduce = np.clip(1.-.034/np.maximum(width,.001),0,1)
        v -= radial*(end*reduce)[:,None]
        if chief:
            v -= np.outer(np.maximum(d+.079,0)*shoulder*.376,forearm)
    # Recogido sobre la cintura del mameluco y mayor volumen de la pernera.
    if not chief:
        waist = np.exp(-((y+.33)/.075)**2)
        v[:,2] += (1.-sleeve)*np.tanh(v[:,2]*19)*waist*(.009+.006*np.cos(y*116+v[:,0]*22))
        leg = np.clip((.948-v[:,1])*8,0,1)*np.clip((v[:,1]-.106)*16,0,1)
        v[:,2] += leg*.009*np.sin(v[:,1]*67+v[:,0]*9)*np.tanh(v[:,2]*22)
    # La ropa de Operaciones tiene pantalón y camisa independientes de la campera.
    # Islas del OBJ male_casualsuit05, versión fijada en personal_mh.py.
    leather = np.zeros(len(v),bool)
    if chief:
        assert len(v)==3195
        leather[:1545] = True  # Campera y solapas
        leather[2804:] = True  # Mangas
        # Acortar el faldón del saco y recogerlo sobre la cadera. La camisa
        # y el pantalón permanecen por debajo de la campera en la nueva pose.
        body = leather*(1.-sleeve)
        hem = body*np.clip((-y-.24)/.27,0,1)
        v[:,1] += .081*hem
        v[:,0] *= 1.-.085*hem**3
        v[:,2] += body*np.tanh(v[:,2]*18)*np.exp(-((y+.412)/.073)**2)*(.007+.006*np.cos(v[:,0]*75+y*79))
        # Cerrar la punta inferior de las solapas.
        v[:,0] *= 1.-.33*body*np.exp(-((y+.076)/.077)**2)*(v[:,2]>.08)*np.clip((.146-abs(v[:,0]))*18,0,1)
        # Evitar que la camisa asome al inclinarse sobre la mesa.
        shirt = slice(1545,1918)
        tucked = np.clip((.088-y[shirt])/.085,0,1)
        v[shirt,2] -= .038*tucked
        v[shirt,0] *= 1.-.10*tucked
    # UV secundario para el color del material. El primero conserva el espacio
    # tangente de los mapas de normales y de oclusión que vienen con cada prenda.
    coords = uv[f[:,:,1]]
    def repeat(t):
        return 1.-abs(t%2.-1.)
    u,vv = repeat(coords*4.7+.07).transpose(2,0,1)
    denim = np.stack(tex(CANVAS,u,vv),axis=-1)
    # En el frente de cuero, usar las medidas de la prenda para conservar el
    # grano a ambos lados del cierre, incluso en el borde de las islas UV.
    if chief:
        torso = (sleeve<.5)[f[:,:,0]]
        x,z = v[f[:,:,0],0], v[f[:,:,0],2]
        u = np.where(torso,repeat(.45+3.6*x+1.5*z),u)
        vv = np.where(torso,repeat(.53-3.9*y[f[:,:,0]]),vv)
    hide = np.stack(tex(LEATHER,u,vv),axis=-1)
    fabric = np.where(leather[f[:,:,0],None],hide,denim)
    # Leve sombra al pie del arnés y las costuras. Sigue el cuerpo incluso en movimiento.
    light = 1.-.20*np.exp(-((y+.403)/.03)**2)
    if not chief:
        belt = .151-np.maximum(-.074-y,0)*.23
        light *= 1.-.39*np.exp(-((abs(v[:,0])-belt)/.031)**4)*np.clip((y+.46)*22,0,1)
        light *= 1.-.32*np.exp(-(v[:,0]/.018)**2)*(v[:,2]>.06)*(y>-.4)
    else:
        light[1545:1918] *= .34  # Camisa interior
    tint = {'uno':[.77,.95,.81], 'dos':[.59,.81,.73], 'jefe':[.54,.61,.52]}[human.role]
    color = np.tile(tint,(len(v),1))
    color[leather] = [.79,.70,.65]
    if chief:
        color *= (1.-.54*body*np.clip((-y-.455)*48.,0,1))[:,None]
    return (*outfit, color*light[:,None]), fabric


def panel(outfit, center, across, up):
    """Proyectar una pieza sobre la ropa e interpolar las influencias del esqueleto."""
    v, _, f, weights = outfit[:4]
    axes = np.array([across,up,np.cross(across,up)])
    tri = f[:,:,0]
    p = ((v-center)@axes.T)[tri]
    good = (p[:,:,2].max(1)>0) & (p[:,:,0].min(1)<.235) & (p[:,:,0].max(1)>-.235)
    xy, ids = p[good,:,:2], tri[good]
    low, high = xy.min(1)-1.e-6, xy.max(1)+1.e-6

    def cross(d,e):
        return d[:,0]*e[:,1]-e[:,0]*d[:,1]

    def surface(x,y,h):
        inside = (low[:,0]<x)&(low[:,1]<y)&(high[:,0]>x)&(high[:,1]>y)
        a,b,c = xy[inside].transpose(1,0,2)
        u,t,r = b-a,c-a,[x,y]-a
        den = cross(u,t)+1.e-16
        s,l = cross(r,t)/den,cross(u,r)/den
        valid = (s>=-1.e-6)&(l>=-1.e-6)&(s+l<=1.000001)
        bary = np.array([1.-s-l,s,l]).T[valid]
        indices = ids[inside][valid]
        points = np.einsum('ij,ijk->ik',bary,v[indices])
        if not len(points):
            raise ValueError(f'Pieza fuera de la prenda {center}, {(x,y)}')
        i = np.argmax(points@axes[2])
        return points[i]+h*axes[2],bary[i]@weights[indices[i]]
    return surface


class Trim:
    """Un grupo de superficies por material. El borde puede replegarse hacia la tela."""
    def __init__(self):
        self.points, self.coords, self.faces, self.weights, self.colors = [],[],[],[],[]

    def patch(self, sample, region, nx, ny, tint=(1.,1.,1.), rim=0.):
        start = len(self.points)
        def grid(n):
            return [0.,*np.linspace(rim,1.-rim,n+1),1.] if rim else np.linspace(0.,1.,n+1)
        xs,ys = grid(nx),grid(ny)
        for j,y in enumerate(ys):
            for i,x in enumerate(xs):
                edge = bool(rim and (i in (0,len(xs)-1) or j in (0,len(ys)-1)))
                point, weights = sample(x,y,edge)
                self.points.append(point)
                self.weights.append(weights)
                self.coords.append(tex(region,x,y))
                self.colors.append(np.asarray(tint)*(.46 if edge else 1.))
                if i and j:
                    d = start+j*len(xs)+i
                    a = d-len(xs)-1
                    self.faces.extend([(a,d-1,d),(a,d,a+1)])

    def tab(self, surface, x,y,w,h, region=CANVAS, depth=.006, nx=4, ny=3,
            tint=(1.,1.,1.), rim=.055, slope=0.):
        def at(u,v,edge):
            return surface(x+(u-.5)*w,y+(.5-v)*h+(u-.5)*slope,
                           depth-.003 if edge else depth)
        self.patch(at,region,nx,ny,tint,rim)

    def mesh(self):
        faces = np.array(self.faces)
        return (np.array(self.points),np.array(self.coords),np.stack([faces,faces],axis=2),
                np.array(self.weights),np.array(self.colors))


def bindings(human, cloth):
    """Prenda interior de cuello alto y puños de punto que acompañan la muñeca."""
    def blend(a,b,t):
        weights = np.zeros(len(human.bones))
        weights[human.bones.index(a)] = 1-t
        weights[human.bones.index(b)] = t
        return weights
    # Volumen interior, con un dobladillo que vuelve hacia el cuello.
    base = joint(human,'upperarm_l')[1]
    rows = [(.084,.058,.053,.026),(.088,.071,.065,.021),(.08,.078,.072,.019),
            (.066,.077,.072,.018),(.061,.08,.075,.018),(.053,.084,.077,.014),
            (.04,.093,.083,.012),(.022,.11,.096,.007),(-.028,.118,.119,.004),
            (-.072,.128,.134,.001)]
    def neck(u,v,edge):
        y,x,r,z = rows[round(v*(len(rows)-1))]
        a = (u-.5)*2*pi
        # La parte de atrás del cuello termina entre los omóplatos.
        rear = max(0.,-cos(a))
        point = np.array([x*sin(a),base+y+.009*(1-cos(a)),z+r*cos(a)+.041*rear*v])
        return point,blend('spine_03','neck_01',np.clip((y+.005)*7.,0,.66))
    wool = [.225,.214,.19] if human.role=='jefe' else [.29,.32,.29]
    cloth.patch(neck,CANVAS,32,len(rows)-1,wool)
    for side in ('l','r'):
        elbow,wrist = 'lowerarm_'+side,'hand_'+side
        origin = joint(human,wrist)
        along = unit(origin-joint(human,elbow))
        x = unit(np.cross(along,[0,0,1]))
        y = np.cross(along,x)
        radius = .045 if human.role=='jefe' else .041
        def cuff(u,v,edge):
            a = 2*pi*u
            ring = [.92,1.16,1.10,1.06,1.035,1.025,.95,.71][round(v*7)]
            d = -.053+v*.069
            point = origin+along*d+(x*cos(a)+y*sin(a))*radius*ring
            return point,blend(elbow,wrist,.065+.43*v)
        cloth.patch(cuff,CANVAS,20,7,wool)
        # Faja de cierre del puño.
        def fastening(u,v,edge):
            a = 2*pi*u
            point = origin+along*(-.031+v*.017)+(x*cos(a)+y*sin(a))*radius*(1.01 if edge else 1.16)
            return point,blend(elbow,wrist,.21+.13*v)
        cloth.patch(fastening,TAPE,20,2,[.42,.42,.39],.08)


def harness(outfit, base, cloth, steel):
    front = panel(outfit,[0,base,0],[1,0,0],[0,1,0])
    back = panel(outfit,[0,base,0],[-1,0,0],[0,1,0])
    top = panel(outfit,[0,base,0],[1,0,0],[0,0,-1])
    # Un travesaño mantiene la separación entre los tirantes en la espalda.
    webbing = [1.,.94,.75]
    cloth.tab(back,0,-.106,.302,.049,WEBBING,.008,24,4,webbing)
    # Una tira continua con grosor, incluso sobre la parte superior del hombro.
    for side in (-1,1):
        def strap(u,v,edge):
            k = abs(v-.5)*2.
            x = side*(.153-.078*max(0.,(k-.37)/.63))+(u-.5)*.044
            d = .005 if edge else .013+.002*sin(pi*u)
            if k<.121:
                return top(x,(v-.5)*.97-.014,d)
            surface = front if v<.5 else back
            return surface(x if v<.5 else -x,.043-(k-.121)*.513,d)
        cloth.patch(strap,WEBBING,5,62,webbing,.028)
        cloth.tab(back,side*.144,-.106,.049,.06,TAPE,.021,5,5,webbing)
        # Dos presillas de lona, una hebilla con corredera y un refuerzo en la clavícula.
        for h in (-.14,-.23):
            x = side*(.133+(h+.14)*.155)
            cloth.tab(front,x,h,.051,.018,TAPE,.02,5,2,webbing)
        x = side*.126
        cloth.tab(front,x,-.181,.050,.056,CANVAS,.017,5,4,[.24,.24,.22])
        for s in (-1,1):
            steel.tab(front,x+s*.022,-.181,.006,.056,depth=.023,nx=2,ny=5)
        for h in (-.206,-.181,-.156):
            steel.tab(front,x,h,.049,.006,depth=.024,nx=6,ny=2)
        cloth.tab(front,.152*side,-.026,.052,.103,TAPE,.016,6,8,[.88,.80,.63])
        steel.tab(front,.152*side,-.051,.041,.011,depth=.021,nx=5,ny=2)
        steel.tab(front,.152*side,-.011,.041,.008,depth=.021,nx=5,ny=2)
        cloth.tab(front,.152*side,-.030,.026,.029,WEBBING,.020,4,3,webbing)


def pockets(human, outfit, cloth, steel):
    """Portaútiles lateral, bolsillos de muslo y parches bordados."""
    for side,s in [('l',1),('r',-1)]:
        shoulder = joint(human,'upperarm_'+side)
        delta = joint(human,'lowerarm_'+side)-shoulder
        up = -unit(delta)
        normal = np.cross([0,0,-s],up)
        tangent = unit(np.cross(up,.884*normal+np.array([0,0,.48])))
        sleeve = panel(outfit,shoulder+delta*.36,tangent,up)
        cloth.tab(sleeve,0,.014,.087,.059,FLAG,.007,9,6)
        if human.role=='jefe':
            continue
        # Bolsillo del brazo con fuelle, cierre lateral y dos trabas.
        cloth.tab(sleeve,0,-.073,.091,.101,CANVAS,.008,8,8,[.72,.74,.69])
        cloth.tab(sleeve,0,-.068,.083,.095,TAPE,.012,7,6,[.87,.9,.78])
        cloth.tab(sleeve,0,-.035,.091,.026,CANVAS,.016,9,3)
        cloth.tab(sleeve,-.027,-.079,.011,.064,TRIM,.016,2,6)
        steel.tab(sleeve,-.027,-.056,.006,.014,depth=.019,nx=1,ny=2)
        # El bolsillo de la pierna va centrado sobre el muslo, no sobre la pelvis.
        thigh = joint(human,'thigh_'+side)
        knee = joint(human,'calf_'+side)
        center = thigh*.41 + knee*.59
        up = unit(thigh-knee)
        across = unit(np.cross(up,[s*.63,0,.78]))
        leg = panel(outfit,center,across,up)
        cloth.tab(leg,-.009*s,0,.113,.18,CANVAS,.009,9,10,[.75,.77,.74])
        cloth.tab(leg,-.009*s,.063,.115,.054,TAPE,.014,10,4)
        cloth.tab(leg,-.009*s,.068,.107,.011,(41,225,215,242),.017,8,2)


def jacket(front, cloth, steel):
    """Tapeta de cuero que une las dos solapas. El cierre sigue sus bordes."""
    def placket(x, y, depth):
        left, wl = front(-.046,y,0.)
        right, wr = front(.046,y,0.)
        t = x/.092+.5
        point = (1-t)*left+t*right
        point[2] += depth + .004*sin(pi*t)
        point[1] += .021*(2*t-1)**2*np.clip((y+.1)/.06,0,1)
        return point,(1-t)*wl+t*wr
    cloth.tab(placket,0,-.232,.092,.383,LEATHER,.009,9,28,[.84,.79,.73],.02)
    cloth.tab(placket,0,-.237,.029,.373,(917,705,965,1224),.013,4,26,rim=.018)
    cloth.tab(placket,0,-.058,.028,.039,(917,626,965,702),.015,4,4)
    steel.tab(placket,0,-.066,.009,.018,depth=.018,nx=2,ny=2)
    cloth.tab(front,.075,-.018,.081,.036,WING,.009,8,4,slope=-.024)
    for s in [-1,1]:
        cloth.tab(front,s*.098,-.249,.114,.142,POCKET,.012,10,10)
        cloth.tab(front,s*.098,-.197,.117,.050,(630,955,884,1077),.018,10,4)
        steel.tab(front,s*.098,-.204,.009,.009,depth=.021,nx=2,ny=2)


def tailor(human, outfit):
    cloth,steel = Trim(),Trim()
    base = joint(human,'upperarm_l')[1]
    front = panel(outfit,[0,base,0],[1,0,0],[0,1,0])
    bindings(human,cloth)
    chief = human.role=='jefe'
    pockets(human,outfit,cloth,steel)
    if chief:
        jacket(front,cloth,steel)
        return cloth.mesh(),steel.mesh()
    harness(outfit,base,cloth,steel)
    # Frente del mameluco, costuras, huecos con cremallera y tiradores.
    cloth.tab(front,0,-.228,.026,.395,TRIM,.006,4,26)
    cloth.tab(front,0,-.054,.018,.041,(302,4,329,70),.010,3,4)
    steel.tab(front,0,-.056,.009,.018,depth=.015,nx=2,ny=2)
    for s in (-1,1):
        x = s*.077
        cloth.tab(front,x,-.183,.107,.128,(365,303,592,557),.006,7,8,[.94,.94,.88])
        cloth.tab(front,x,-.132,.111,.026,(369,213,595,261),.011,9,3,slope=.020*s)
        cloth.tab(front,x-.038*s,-.151,.011,.025,(378,234,403,292),.015,2,3)
        steel.tab(front,x-.038*s,-.146,.006,.011,depth=.018,nx=1,ny=2)
    cloth.tab(front,.076,-.075,.085,.039,WING,.007,8,4)
    def roundel(u,v,edge):
        a = 2*pi*u
        radius = .035*(.002+v)
        return front(-.078+radius*cos(a),-.069+radius*sin(a),.007-.003*(v**10))
    first = len(cloth.coords)
    cloth.patch(roundel,HAWK,24,4)
    for i in range(first,len(cloth.coords)):
        v,u = divmod(i-first,25)
        cloth.coords[i] = tex(HAWK,.5+.48*v/4*cos(pi*u/12),.5-.48*v/4*sin(pi*u/12))
    return cloth.mesh(),steel.mesh()
