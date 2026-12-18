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


def smooth(x):
    t = np.clip(x,0.,1.)
    return t*t*(3.-2.*t)


def strap_x(y):
    """Centro del tirante. Sólo se recoge al entrar en la cintura."""
    return .124-.018*smooth((-y-.15)/.245)


def sleeve_weights(human, v, w, y):
    # En la ropa original el húmero arrastra incluso el centro del pecho.
    # El canesú acompaña la clavícula. La manga recupera el giro del brazo
    # al pasar la costura, antes del parche de la bandera.
    for side,sign in [('l',1),('r',-1)]:
        arm = human.bones.index('upperarm_'+side)
        clavicle = human.bones.index('clavicle_'+side)
        seam = sign*joint(human,'upperarm_'+side)[0]
        bodice = 1.-smooth((sign*v[:,0]-seam+.056)/.092)
        transfer = w[:,arm]*bodice*smooth((y+.185)/.114)
        w[:,arm] -= transfer
        w[:,clavicle] += transfer
        # El fuelle debe girar de forma progresiva. El traspaso original
        # llega a saltar del 35 al 99 % en un solo triángulo del codo.
        forearm = human.bones.index('lowerarm_'+side)
        span = joint(human,'hand_'+side)-human.joints[arm]
        along = (v-human.joints[forearm]) @ unit(span)
        sleeve = w[:,arm]+w[:,forearm]
        w[:,forearm] = sleeve*smooth((along+.095)/.19)
        w[:,arm] = sleeve-w[:,forearm]
    # La cabeza gira dentro de las prendas. El borde exterior del cuello
    # no debe girar como si estuviera pegado a la mandíbula.
    for name in ('neck_01','head'):
        bone = human.bones.index(name)
        transfer = w[:,bone]*smooth((abs(v[:,0])-.049)/.072)
        w[:,bone] -= transfer
        w[:,human.bones.index('spine_03')] += transfer


def leather_uv(uv, faces):
    """Conservar la forma de cada isla del molde, sin mezclar las proyecciones
    de manga y torso en los triángulos que cruzan el hombro."""
    neighbors = {}
    for face in faces:
        for i in face:
            neighbors.setdefault(i,set()).update(face)
    detail = np.zeros_like(uv)
    while neighbors:
        pending = {next(iter(neighbors))}
        island = []
        while pending:
            i = pending.pop()
            if i in neighbors:
                island.append(i)
                pending.update(neighbors.pop(i))
        panel = uv[island]
        midpoint = (panel.max(0)+panel.min(0))*.5
        scale = min(3.7,.98/np.ptp(panel,axis=0).max())
        detail[island] = .5+(panel-midpoint)*scale
    return np.stack(tex(LEATHER,*detail.T),axis=1)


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
        # Retirar la isla de solapas con muesca. La nueva pieza de cuero
        # cubre el escote del saco sin duplicar la superficie original.
        lapel = np.zeros(len(v),bool)
        lapel[:236] = lapel[1318:1359] = True
        assert np.all(lapel[f[:,:,0]].all(1)==lapel[f[:,:,0]].any(1))
        f = f[~lapel[f[:,0,0]]]
        leather[:1545] = True
        leather[2804:] = True  # Mangas
        # Acortar el faldón del saco y recogerlo sobre la cadera. La camisa
        # y el pantalón permanecen por debajo de la campera en la nueva pose.
        body = leather*(1.-sleeve)
        hem = body*np.clip((-y-.24)/.27,0,1)
        v[:,1] += .081*hem
        v[:,0] *= 1.-.085*hem**3
        v[:,2] += body*np.tanh(v[:,2]*18)*np.exp(-((y+.412)/.073)**2)*(.007+.006*np.cos(v[:,0]*75+y*79))
        # Recoger el escote en la base del cierre.
        v[:,0] *= 1.-.33*body*np.exp(-((y+.076)/.077)**2)*(v[:,2]>.08)*np.clip((.146-abs(v[:,0]))*18,0,1)
        # Evitar que la camisa asome al inclinarse sobre la mesa.
        shirt = slice(1545,1918)
        tucked = np.clip((.088-y[shirt])/.085,0,1)
        v[shirt,2] -= .038*tucked
        v[shirt,0] *= 1.-.10*tucked
    sleeve_weights(human,v,w,y)
    # El recorte del saco original conserva dos triángulos de piel sobre
    # cada clavícula que asoman al levantar el brazo. Los cubre el canesú.
    x = abs(human.points[:,0])
    dy = human.points[:,1]-height
    human.hide |= (x>.089)&(x<.15)&(dy>.025)&(dy<.107)
    # UV secundario para el color del material. El primero conserva el espacio
    # tangente de los mapas de normales y de oclusión que vienen con cada prenda.
    coords = uv[f[:,:,1]]
    def repeat(t):
        return 1.-abs(t%2.-1.)
    u,vv = repeat(coords*4.7+.07).transpose(2,0,1)
    fabric = np.stack(tex(CANVAS,u,vv),axis=-1)
    if chief:
        on_jacket = leather[f[:,0,0]]
        corners = f[on_jacket,:,1]
        fabric[on_jacket] = leather_uv(uv,corners)[corners]
    # Leve sombra al pie del arnés y las costuras. Sigue el cuerpo incluso en movimiento.
    light = 1.-.20*np.exp(-((y+.403)/.03)**2)
    if not chief:
        belt = strap_x(y)
        light *= 1.-.39*np.exp(-((abs(v[:,0])-belt)/.031)**4)*np.clip((y+.46)*22,0,1)
        light *= 1.-.32*np.exp(-(v[:,0]/.018)**2)*(v[:,2]>.06)*(y>-.4)
    else:
        light[1545:1918] *= .34  # Camisa interior
    tint = {'uno':[.77,.95,.81], 'dos':[.59,.81,.73], 'jefe':[.54,.61,.52]}[human.role]
    color = np.tile(tint,(len(v),1))
    color[leather] = [.79,.70,.65]
    if chief:
        color *= (1.-.54*body*np.clip((-y-.455)*48.,0,1))[:,None]
    return (v,uv,f,w,color*light[:,None]), fabric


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


def strap_frames(outfit, base, side):
    """Secciones del tirante desde la espalda, por la clavícula, hasta el cinto."""
    # Frente y dorso se unen con un barrido radial. Evita el quiebre que
    # dejaba el cambio de proyección justo en la cresta del hombro.
    height = np.linspace(-.41,-.01,33)
    arc = np.linspace(pi,0.,25)
    rows = [(y,pi) for y in height[:-1]]+[(-.01,a) for a in arc]+[(y,0.) for y in height[-2::-1]]
    points,weights = [],[]
    for y,a in rows:
        surface = panel(outfit,[0,base+y,0],[1,0,0],[0,cos(a),-sin(a)])
        samples = [surface(side*strap_x(y)+dx,0.,0.) for dx in (-.019,0.,.019)]
        points.append([p for p,w in samples])
        weights.append(samples[1][1])
    # La cinta tensada pasa sobre las arrugas. Conservar el ancho real aunque
    # la superficie del mameluco se incline hacia la axila.
    def soften(values):
        padded = np.pad(values,((2,2),(0,0)),mode='edge')
        return sum(k*padded[i:i+len(values)] for i,k in enumerate([1,4,6,4,1]))/16.
    left,middle,right = np.array(points).transpose(1,0,2)
    centers = soften((left+2*middle+right)/4.)
    across = soften(soften(right-left))
    down = np.gradient(centers,axis=0)
    normal = np.cross(down,across)
    normal /= np.linalg.norm(normal,axis=1,keepdims=True)
    across /= np.linalg.norm(across,axis=1,keepdims=True)
    weights = soften(np.array(weights))
    # Mantener la cara exterior por encima del pliegue más alto de cada sección.
    gap = np.einsum('ijk,ik->ij',np.array(points)-centers[:,None],normal).max(1)
    centers += np.maximum(gap,0.)[:,None]*normal
    # Tensión entre la hebilla y el cinto. El tirante salva las arrugas de
    # la cintura, en vez de copiar cada valle de la tela.
    for end in (centers[:23],centers[:-24:-1]):
        for i in range(5):
            mid = (end[2:,2]+end[:-2,2])*.5
            end[1:-1,2] = np.where(abs(mid)>abs(end[1:-1,2]),mid,end[1:-1,2])
    return centers,across,normal,weights,height


def harness(outfit, base, cloth, steel):
    back = panel(outfit,[0,base,0],[-1,0,0],[0,1,0])
    webbing = [1.,.94,.75]
    cloth.tab(back,0,-.106,.278,.045,WEBBING,.006,24,4,webbing)
    for side in (-1,1):
        centers,across,normal,weights,height = strap_frames(outfit,base,side)
        def strap(u,v,edge):
            i = round(v*(len(centers)-1))
            p = centers[i]+across[i]*(u-.5)*.042
            depth = .002 if edge else .009+.0015*sin(pi*u)
            return p+normal[i]*depth,weights[i]
        start = len(cloth.points)
        cloth.patch(strap,WEBBING,8,len(centers)-3,webbing,1./(len(centers)-1))
        for i in range(start,len(cloth.points),11):
            for j in (1,9):
                cloth.colors[i+j] *= .71
        # Los herrajes son rígidos. Cada hebilla se orienta en la tangente
        # de la cinta y todos sus vértices comparten un solo juego de pesos.
        def attachment(y, rear=False):
            row = np.argmin(abs(height-y))
            i = row if rear else len(centers)-1-row
            up = np.cross(normal[i],across[i])
            def at(x,y,z):
                return centers[i]+x*across[i]+y*up+z*normal[i],weights[i]
            return at
        cloth.tab(attachment(-.11,rear=True),0,0,.047,.056,TAPE,.015,5,5,webbing)
        buckle = attachment(-.235)
        cloth.tab(buckle,0,0,.045,.052,CANVAS,.014,5,4,[.24,.24,.22])
        for s in (-1,1):
            steel.tab(buckle,s*.021,0,.005,.053,depth=.019,nx=2,ny=5)
        for h in (-.024,0.,.024):
            steel.tab(buckle,0,h,.044,.005,depth=.020,nx=6,ny=2)
        for y in (-.185,-.272):
            cloth.tab(attachment(y),0,0,.047,.017,TAPE,.015,5,2,webbing)
        # Refuerzo de clavícula y pasadores.
        pad = attachment(-.06)
        cloth.tab(pad,0,0,.047,.082,TAPE,.016,6,8,[.88,.80,.63])
        for h in (-.018,.018):
            steel.tab(pad,0,h,.040,.008,depth=.021,nx=5,ny=2)
        cloth.tab(pad,0,0,.027,.029,WEBBING,.019,4,3,webbing)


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


def collar(human, base, cloth):
    """Cuello vuelto de una sola pieza. Pares de puntos del doblez y el borde
    libre en milímetros, desde la nuca hasta la punta sobre el pecho."""
    pattern = np.array([
        [[ 0,137,-55],[  0, 58,-106]],
        [[37,136,-49],[ 53, 63,-101]],
        [[66,134,-31],[ 96, 79, -83]],
        [[83,130, -3],[130,100, -42]],
        [[85,122, 24],[139,106,   7]],
        [[81,107, 54],[135, 94,  54]],
        [[72, 84, 82],[126, 64,  94]],
        [[60, 58,104],[108, 29, 131]],
        [[45, 27,127],[ 93, -9, 151]],
    ])*.001
    # Una curva continua a través de la nuca. La tela tiene una pequeña
    # panza entre los dos bordes y remata en un canto cosido.
    control = np.concatenate([pattern[:0:-1],pattern*[-1,1,1]])
    curve = []
    extended = np.pad(control,((1,1),(0,0),(0,0)),mode='edge')
    for a,b,c,d in zip(extended,extended[1:],extended[2:],extended[3:]):
        for t in (0.,.25,.5,.75):
            curve.append(b+.5*t*((c-a)+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
    curve.append(control[-1])
    fold,hem = np.array(curve).transpose(1,0,2)
    normals = np.cross(hem-fold,np.gradient(fold+hem,axis=0))
    normals /= np.linalg.norm(normals,axis=1,keepdims=True)
    rows = [(0.,-.026),(-.03,-.009),(0.,0.),(.065,.004),(.25,.007),
            (.56,.008),(.82,.004),(.91,.002),(.94,.001),(.97,.001),(1.,0.),(1.,-.004),(.94,-.009)]
    def leather(u,v,edge):
        i = round(u*(len(fold)-1))
        t,d = rows[round(v*(len(rows)-1))]
        p = (1.-t)*fold[i]+t*hem[i]+d*normals[i]
        weights = np.zeros(len(human.bones))
        neck = .16*(1.-t)*smooth((p[1]-.055)/.073)
        weights[human.bones.index('neck_01')] = neck
        weights[human.bones.index('spine_03')] = 1.-neck
        return p+[0,base,0],weights
    start = len(cloth.points)
    cloth.patch(leather,LEATHER,len(fold)-1,len(rows)-1,[.80,.69,.61])
    for j,shade in enumerate([.33,.56,.88,1.,1.,1.,1.,.96,.66,1.,.91,.48,.31]):
        for i in range(len(fold)):
            idx = start+j*len(fold)+i
            cloth.colors[idx] *= shade
            # La costura de la nuca divide el corte en dos mitades.
            cloth.coords[idx] = tex(LEATHER,abs(2*i/(len(fold)-1)-1.),.37+.24*rows[j][0])


def jacket(front, cloth, steel):
    """Tapeta de cuero y las dos ramas abiertas del cierre."""
    def placket(x, y, depth):
        left, wl = front(-.046,y,0.)
        right, wr = front(.046,y,0.)
        t = x/.092+.5
        point = (1-t)*left+t*right
        point[2] += depth + .004*sin(pi*t)
        point[0] *= 1.-.45*smooth((y+.12)/.08)
        point[1] += .007*(2*t-1)**2*np.clip((y+.1)/.06,0,1)
        return point,(1-t)*wl+t*wr
    cloth.tab(placket,0,-.232,.092,.383,LEATHER,.009,9,28,[.84,.79,.73],.02)
    cloth.tab(placket,0,-.237,.029,.373,(917,705,965,1224),.013,4,26,rim=.018)
    cloth.tab(placket,0,-.058,.028,.039,(917,626,965,702),.015,4,4)
    steel.tab(placket,0,-.066,.009,.018,depth=.018,nx=2,ny=2)
    cloth.tab(front,.093,-.057,.082,.037,WING,.008,8,4,slope=-.005)
    for s in [-1,1]:
        def facing(u,v,edge):
            # Ocultar la unión de la cara interna con el cuello de punto.
            x = .064-.053*v
            y = .066-.121*v
            p,w = front(s*(x+.022),y,0.)
            p[0] = s*x+.021*(u-.5)
            p[2] += .008-(.009 if edge else 0.)
            return p,w
        cloth.patch(facing,LEATHER,4,12,[.66,.58,.52],.04)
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
        collar(human,base,cloth)
        jacket(front,cloth,steel)
        return cloth.mesh(),steel.mesh()
    harness(outfit,base,cloth,steel)
    # Frente del mameluco, costuras, huecos con cremallera y tiradores.
    cloth.tab(front,0,-.228,.026,.395,TRIM,.006,4,26)
    cloth.tab(front,0,-.054,.018,.041,(302,4,329,70),.010,3,4)
    steel.tab(front,0,-.056,.009,.018,depth=.015,nx=2,ny=2)
    for s in (-1,1):
        x = s*.059
        cloth.tab(front,x,-.181,.072,.115,(365,303,592,557),.006,7,8,[.94,.94,.88])
        cloth.tab(front,x,-.132,.074,.023,(369,213,595,261),.011,9,3,slope=.011*s)
        cloth.tab(front,x-.025*s,-.150,.009,.023,(378,234,403,292),.015,2,3)
        steel.tab(front,x-.025*s,-.146,.005,.011,depth=.018,nx=1,ny=2)
    cloth.tab(front,.061,-.077,.073,.034,WING,.007,8,4)
    def roundel(u,v,edge):
        a = 2*pi*u
        radius = .032*(.002+v)
        return front(-.061+radius*cos(a),-.074+radius*sin(a),.007-.003*(v**10))
    first = len(cloth.coords)
    cloth.patch(roundel,HAWK,24,4)
    for i in range(first,len(cloth.coords)):
        v,u = divmod(i-first,25)
        cloth.coords[i] = tex(HAWK,.5+.48*v/4*cos(pi*u/12),.5-.48*v/4*sin(pi*u/12))
    return cloth.mesh(),steel.mesh()
