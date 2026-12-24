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
TRIM = (293, 75, 336, 543)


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


def sleeve_detail(human, outfit):
    """Dividir sólo las aristas de las mangas que atraviesan el pliegue.
    El punto medio comparte posición y pesos a ambos lados de la costura UV.
    """
    v, uv, f, w = outfit
    select = np.zeros(len(v),bool)
    for side in ['l','r']:
        a,b,c = [joint(human,bone+'_'+side) for bone in ('upperarm','lowerarm','hand')]
        t = (v-b)@unit(c-a)
        select |= (abs(v[:,0])>.205)&(v[:,0]*b[0]>0)&(t>-.12)&(t<.208)
    if human.jacket:
        # En el patrón de la campera el brazo comienza en el índice 2804.
        # Los vértices que se agregan quedan en la misma isla de material.
        select[:2804] = False
    points, coords, weights, triangles = list(v), list(uv), list(w), []
    split, seam = {}, {}

    def midpoint(a,b):
        i,k = a
        j,l = b
        if not (select[i] and select[j]):
            return None
        edge = min(i,j),max(i,j)
        if edge not in split:
            if np.linalg.norm(v[i]-v[j])<.013:
                return None
            split[edge] = len(points)
            points.append(.5*(v[i]+v[j]))
            weights.append(.5*(w[i]+w[j]))
        texel = min(k,l),max(k,l)
        if texel not in seam:
            seam[texel] = len(coords)
            coords.append(.5*(uv[k]+uv[l]))
        return (split[edge],seam[texel])

    for face in f:
        mids = [midpoint(face[i],face[(i+1)%3]) for i in range(3)]
        n = 3-mids.count(None)
        if not n:
            triangles.append(face)
            continue
        start = next(i for i in range(3) if mids[i] and (n==3 or not mids[i-1]))
        a,b,c = [face[(start+i)%3] for i in range(3)]
        u,t,r = [mids[(start+i)%3] for i in range(3)]
        if n==3:
            triangles.extend([(a,u,r),(u,b,t),(r,t,c),(u,t,r)])
        elif n==2:
            triangles.extend([(a,u,c),(u,b,t),(u,t,c)])
        else:
            triangles.extend([(a,u,c),(u,b,c)])
    return np.array(points),np.array(coords),np.array(triangles),np.array(weights)


def drape_sleeve(v, faces, shoulder, a, b, c, jacket=False):
    """Dos estados de cada manga, con el puño y el bolsillo anclados.
    La relajación se calcula al exportar. En el juego sólo se interpola.
    """
    up, fore = unit(b-a), unit(c-b)
    axis = unit(c-a)
    plane = unit(np.cross(up,fore))
    along = (v-b)@axis
    free = shoulder*smooth((along+.133)/.075)*smooth((.217-along)/.048)
    # La tela cede hacia la cara interior de la articulación. La costura
    # exterior, bajo la insignia, queda tendida al doblar el brazo.
    center = b+np.outer(np.minimum(along,0),up)+np.outer(np.maximum(along,0),fore)
    radial = v-center
    radius = np.linalg.norm(radial,axis=1)
    normal = radial/np.maximum(.001,radius[:,None])
    inside = normal@np.cross(plane,axis)
    side = (normal@plane)*np.sign(a[0])
    # Holgura en el antebrazo y recogido al llegar al puño.
    width = np.interp(along,[-.14,-.05,.025,.072,.143,.18,.21],[.07,.064,.062,.06,.054,.051,.036])
    if jacket:
        width = np.interp(along,[-.14,-.055,.02,.095,.15,.213],[.08,.071,.068,.065,.062,.046])
    ease = .78*(width-radius) + .22*.012
    cloth = v + normal*(free*ease)[:,None]
    # Las crestas se apagan hacia los extremos y no ciñen el brazo en anillos.
    def fold(t, span):
        return np.exp(-(t/span)**2)-.68*np.exp(-((t-span*1.34)/(.76*span))**2)

    pinch = smooth((inside+.79)/1.43)
    gather = .005*fold(along-.157+.023*side,.018)*smooth(.58-.52*inside)
    gather += .0037*fold(along-.185-.012*inside,.011)*smooth(.55+.54*side)
    crease = .008*fold(along+.032+.038*side,.016) + .007*fold(along-.028-.027*side,.021)
    crease += .0047*fold(along-.078+.032*inside,.017)*smooth(.62-side)
    if jacket:
        # La manga de la campera se comprime en dos pliegues anchos y recupera espesor
        # en el lado externo. El puño de punto se calcula por separado.
        gather = .006*fold(along-.141+.016*side,.028)+.003*fold(along-.171-.013*side,.016)
        crease = .009*fold(along+.045+.032*side,.025)+.009*fold(along-.023-.031*side,.028)
        crease += .0045*fold(along-.083+.033*inside,.024)*smooth(.7-side)
    # Red de resortes sobre las aristas. Distribuir la tela sobrante entre
    # el codo y el puño sin estirar las caras ni mover el extremo del bolsillo.
    tri = faces[:,:,0]
    tri = tri[(free[tri]>0).any(1)]
    edges = np.stack([tri,np.roll(tri,-1,axis=1)],axis=2).reshape(-1,2)
    i,j = np.unique(np.sort(edges,axis=1),axis=0).T
    lengths = np.linalg.norm(cloth[j]-cloth[i],axis=1)
    degree = np.bincount(np.r_[i,j],minlength=len(v))
    step = (free/np.maximum(degree,1))[:,None]

    def drape(bend):
        shift = gather + pinch*crease*(.46+.94*bend)
        if jacket:
            shift += .0045*bend*(1.-pinch)*np.exp(-((along-.012)/.068)**2)
        rest = cloth + normal*(shift*free)[:,None]
        p = rest.copy()
        slack = 1.+.026*bend*(pinch[i]+pinch[j])
        for _ in range(9):
            edge = p[j]-p[i]
            strain = 1.-lengths*slack/np.maximum(1.e-6,np.linalg.norm(edge,axis=1))
            traction = edge*(.82*strain+.15)[:,None]
            force = np.zeros_like(p)
            np.add.at(force,i,traction)
            np.add.at(force,j,-traction)
            p += step*force+.17*(rest-p)
        return p
    rest = drape(0.)
    return rest,drape(1.)-rest


def close_jacket_pockets(v,uv,f,w):
    """Cerrar los dos bolsillos bajos del saco antes de coser los de servicio.

    Cada tapa está unida al cuerpo por sus cuatro lados. Usamos el perímetro
    del OBJ fijado para distribuir de nuevo la tela y conservar la costura.
    """
    tri = f[:,:,0]
    rows = [
        (780,[339,338,345,344,715,716,1380,1378,1377,1370,1371,714,713,
              320,261,256,265,264,681,1406,762,763,766,1419,661,350]),
        (1314,[883,886,895,1199,1441,1299,1296,1297,1423,1217,813,812,807,
               809,865,1249,1248,1365,1366,1367,1382,1362,1251,1250,889,892])
    ]
    for seed,edge in rows:
        inside = np.zeros(len(v),bool)
        inside[seed] = True
        while True:
            expanded = inside.copy()
            expanded[tri[inside[tri].any(1)]] = True
            expanded[edge] = False
            if np.array_equal(inside,expanded):
                break
            inside = expanded
        panel = inside.copy()
        panel[edge] = True
        faces = panel[tri].all(1)
        assert inside.sum()==50 and faces.sum()==124
        # Relajar el paño en coordenadas cilíndricas. Un promedio cartesiano
        # hundiría el centro de la pieza hacia las costillas.
        ids,idx = np.unique(tri[faces],return_inverse=True)
        idx = idx.reshape(-1,3)
        adjacency = np.zeros((len(ids),len(ids)))
        adjacency[idx,np.roll(idx,1,axis=1)] = 1.
        adjacency = np.maximum(adjacency,adjacency.T)
        laplace = np.diag(adjacency.sum(1))-adjacency
        free = inside[ids]
        x,y,z = v[ids].T
        fabric = np.column_stack([np.arctan2(x,z),y,np.hypot(x,z),w[ids]])
        fabric[free] = np.linalg.solve(laplace[free][:,free],-laplace[free][:,~free]@fabric[~free])
        a,height,r = fabric[:,:3].T
        v[ids[free]] = np.column_stack([r*np.sin(a),height,r*np.cos(a)])[free]
        w[ids[free]] = fabric[free,3:]
        # Los mapas del saco incluyen la sombra y el relieve de la tapa.
        # Reutilizar la trama sin cortes de la espalda para ambos paños.
        coords = np.column_stack([a,height])
        coords = (coords-coords.min(0))/np.ptp(coords,axis=0)
        f[faces,:,1] = idx+len(uv)
        uv = np.vstack([uv,[.065,.524]+coords*[.073,.090]])
    return uv


def fit(human, outfit):
    """Holgura exterior. Las cabezas, las manos y las articulaciones no cambian."""
    pilot = not human.jacket
    if human.jacket:
        assert len(outfit[0])==3195
        outfit = sleeve_detail(human,outfit)
    v, uv, f, w = sleeve_detail(human,outfit)
    shapes = {}
    chief = human.jacket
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
        v,shapes['Codo_'+side] = drape_sleeve(v,f,shoulder,a,b,c,jacket=chief)
        # Conservar el volumen del hombro hasta la unión con la manga.
        puff = (.006 if chief else .011)*(1.-smooth((along+.133)/.075))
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
        elif pilot:
            v -= np.outer(np.maximum(d+.042,0)*shoulder*.38,forearm)
    # Recogido sobre la cintura del mameluco y mayor volumen de la pernera.
    if not chief:
        waist = np.exp(-((y+.33)/.075)**2)
        v[:,2] += (1.-sleeve)*np.tanh(v[:,2]*19)*waist*(.009+.006*np.cos(y*116+v[:,0]*22))
        leg = np.clip((.948-v[:,1])*8,0,1)*np.clip((v[:,1]-.106)*16,0,1)
        v[:,2] += leg*.009*np.sin(v[:,1]*67+v[:,0]*9)*np.tanh(v[:,2]*22)
    # La ropa de Operaciones tiene pantalón y camisa independientes de la campera.
    # Islas del OBJ male_casualsuit05, versión fijada en personal_mh.py.
    jacket = np.zeros(len(v),bool)
    if chief:
        # La camisa y las dos solapas del traje base se reemplazan completas.
        # Conservar los índices hasta exportar para no desfasar pesos ni codos.
        replaced = np.zeros(len(v),bool)
        replaced[:236] = replaced[1318:1359] = replaced[1545:1918] = True
        removed = replaced[f[:,:,0]]
        assert np.array_equal(removed.all(1),removed.any(1))
        f = f[~removed.any(1)]
        uv = close_jacket_pockets(v,uv,f,w)
        y = v[:,1]-height
        jacket[:1545] = True
        jacket[2804:] = True  # Mangas
        # Acortar el faldón del saco y recogerlo sobre la cadera.
        body = jacket*(1.-sleeve)
        hem = body*np.clip((-y-.24)/.27,0,1)
        v[:,1] += .081*hem
        v[:,0] *= 1.-.085*hem**3
        v[:,2] += body*np.tanh(v[:,2]*18)*np.exp(-((y+.412)/.073)**2)*(.007+.006*np.cos(v[:,0]*75+y*79))
        # Recoger el escote en la base del cierre.
        v[:,0] *= 1.-.33*body*np.exp(-((y+.076)/.077)**2)*(v[:,2]>.08)*np.clip((.146-abs(v[:,0]))*18,0,1)
    # El paño se tensa en diagonal desde la sisa y se acumula sobre el
    # cinturón. Las vistas, los parches y los bolsillos se proyectan después.
    x = abs(v[:,0])
    chest = (body if chief else 1.-sleeve)*smooth((v[:,2]-.052)/.064)
    chest *= smooth((x-.053)/.077)*smooth((.235-x)/.066)
    crease = y+.134-.51*(x-.146)+.009*np.sin(v[:,0]*32.)
    tension = np.exp(-(crease/.031)**2)-.75*np.exp(-((crease-.034)/.022)**2)
    gather = y+.337+.037*np.cos(v[:,0]*21.-.4)
    folds = np.exp(-(gather/.06)**2)*np.sin(82.*gather+v[:,0]*14.)
    v[:,2] += chest*((.008 if chief else .006)*tension+.009*folds)
    sleeve_weights(human,v,w,y)
    # El recorte del saco original conserva dos triángulos de piel sobre
    # cada clavícula que asoman al levantar el brazo. Los cubre el canesú.
    x = abs(human.points[:,0])
    dy = human.points[:,1]-height
    human.hide |= (x>.089)&(x<.15)&(dy>.025)&(dy<.107)
    if pilot:
        # Bajo el canesú las clavículas se levantan con el brazo. Recortar
        # sólo la piel cubierta por el mameluco, fuera de la abertura en V.
        human.hide |= (x>.045)&(x<.117)&(dy>-.075)&(dy<.055)&(human.points[:,2]>.035)
    # UV secundario para el color del material. El primero conserva el espacio
    # tangente de los mapas de normales y de oclusión que vienen con cada prenda.
    coords = uv[f[:,:,1]]
    def repeat(t):
        return 1.-abs(t%2.-1.)
    u,vv = repeat(coords*4.7+.07).transpose(2,0,1)
    fabric = np.stack(tex(CANVAS,u,vv),axis=-1)
    # Leve sombra al pie del arnés y las costuras. Sigue el cuerpo incluso en movimiento.
    light = 1.-.20*np.exp(-((y+.403)/.03)**2)
    light *= 1.+chest*np.minimum(.045,.085*tension+.14*folds)
    if not chief:
        belt = strap_x(y)
        light *= 1.-.39*np.exp(-((abs(v[:,0])-belt)/.031)**4)*np.clip((y+.46)*22,0,1)
        light *= 1.-.32*np.exp(-(v[:,0]/.018)**2)*(v[:,2]>.06)*(y>-.4)
        light *= 1.-.24*np.exp(-((y-.016)/.047)**2-((abs(v[:,0])-.081)/.044)**2)*(v[:,2]>.06)
    tint = [.029,.044,.071] if chief else [.77,.95,.81]
    color = np.tile(tint,(len(v),1))
    color[jacket] = [.034,.053,.087]
    if chief:
        # Sombra bajo los hombros, las vistas y la identificación.
        occlusion = np.exp(-((y+.079)/.037)**4-((v[:,0]-.105)/.058)**4)*(v[:,2]>.09)
        light *= 1.-.38*occlusion
        light *= 1.-.24*np.exp(-(v[:,0]/.042)**4)*(v[:,2]>.06)
        # Marcar el borde debajo de las tapas de los bolsillos y el cuello.
        light *= 1.-.28*body*np.exp(-((y+.234)/.055)**2-((abs(v[:,0])-.111)/.065)**4)*(v[:,2]>.09)
        light *= 1.-.33*body*smooth((y-.018)/.08)*np.exp(-((abs(v[:,0])-.115)/.069)**2)
        color *= (1.-.33*body*np.clip((-y-.46)*48.,0,1))[:,None]
    return (v,uv,f,w,color*light[:,None]), fabric, shapes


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
        self.detail = []

    def patch(self, sample, region, nx, ny, tint=(1.,1.,1.), rim=0., kind=None):
        # UV2 conserva la posición local en el paño aunque varias piezas
        # compartan el mismo recorte de color. Ver equipo_trueno.gdshader.
        if kind is None:
            kind = {WEBBING:2, TAPE:2, TRIM:4}.get(region,0)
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
                self.detail.append((2*kind+x,y))
                self.colors.append(np.asarray(tint)*(.46 if edge else 1.))
                if i and j:
                    d = start+j*len(xs)+i
                    a = d-len(xs)-1
                    self.faces.extend([(a,d-1,d),(a,d,a+1)])

    def tab(self, surface, x,y,w,h, region=CANVAS, depth=.006, nx=4, ny=3,
            tint=(1.,1.,1.), rim=.055, slope=0., kind=None):
        def at(u,v,edge):
            return surface(x+(u-.5)*w,y+(.5-v)*h+(u-.5)*slope,
                           depth-.003 if edge else depth)
        self.patch(at,region,nx,ny,tint,rim,kind)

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
    wool = [.021,.032,.051] if human.jacket else [.29,.32,.29]
    if not human.jacket:
        # Presilla acanalada del cuello de punto. Cerrar el escote en el esternón.
        rows[:5] = [(.084,.059,.054,.026),(.086,.070,.068,.024),(.084,.075,.071,.024),
                    (.074,.076,.073,.023),(.070,.078,.073,.023)]
        start = len(cloth.points)
        cloth.patch(neck,CANVAS,56,len(rows)-1,wool,kind=5)
        for j,shade in enumerate([.36,.72,1.,1.,.52,.83]):
            for i in range(57):
                cloth.colors[start+57*j+i] *= shade
    for side in ('l','r'):
        elbow,wrist = 'lowerarm_'+side,'hand_'+side
        origin = joint(human,wrist)
        along = unit(origin-joint(human,elbow))
        x = unit(np.cross(along,[0,0,1]))
        y = np.cross(along,x)
        radius = .045 if human.jacket else .041
        def cuff(u,v,edge):
            a = 2*pi*u
            ring = [.92,1.16,1.10,1.06,1.035,1.025,.95,.71][round(v*7)]
            d = -.053+v*.069
            point = origin+along*d+(x*cos(a)+y*sin(a))*radius*ring
            return point,blend(elbow,wrist,.065+.43*v)
        cloth.patch(cuff,CANVAS,28 if human.jacket else 20,7,wool,kind=14 if human.jacket else 5)
        if human.jacket:
            continue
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
    webbing = [1.,.99,.86]
    cloth.tab(back,0,-.106,.278,.045,WEBBING,.006,24,4,webbing)
    for side in (-1,1):
        centers,across,normal,weights,height = strap_frames(outfit,base,side)
        def strap(u,v,edge):
            i = round(v*(len(centers)-1))
            p = centers[i]+across[i]*(u-.5)*.042
            depth = .002 if edge else .009+.0015*sin(pi*u)
            return p+normal[i]*depth,weights[i]
        start = len(cloth.points)
        cloth.patch(strap,WEBBING,8,len(centers)-3,webbing,1./(len(centers)-1),kind=1)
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
        # Marco de acero con radios de esquina y cinta doble en el centro.
        def frame(u,v,edge):
            a = 2*pi*u
            def rounded(x):
                return np.sign(x)*abs(x)**.36
            x,y = rounded(cos(a)),rounded(sin(a))
            b = 2*pi*v
            return pad(x*(.0215+.00265*cos(b)),y*(.019+.00265*cos(b)),.020+.003*sin(b))
        steel.patch(frame,CANVAS,48,8)
        steel.tab(pad,0,0,.043,.006,depth=.021,nx=5,ny=3)
        cloth.tab(pad,0,-.005,.030,.041,WEBBING,.023,5,4,webbing)
        cloth.tab(pad,0,-.023,.036,.008,TAPE,.025,5,3,[.77,.72,.54])


def pockets(human, outfit, cloth, steel, patches):
    """Portaútiles lateral, bolsillos de muslo y parches bordados."""
    for side,s in [('l',1),('r',-1)]:
        shoulder = joint(human,'upperarm_'+side)
        delta = joint(human,'lowerarm_'+side)-shoulder
        up = -unit(delta)
        normal = np.cross([0,0,-s],up)
        tangent = unit(np.cross(up,.884*normal+np.array([0,0,.48])))
        sleeve = panel(outfit,shoulder+delta*.36,tangent,up)
        # La base y el dibujo pertenecen a la misma pieza desmontable.
        mount = Trim()
        mount.tab(sleeve,0,.025,.079,.083 if s<0 else .051,CANVAS,.006,9,9,rim=0.)
        patches['MangaDerecha' if s<0 else 'MangaIzquierda'] = mount
        if human.jacket:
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
        [[ 0,128,-58],[  0, 47,-108]],
        [[33,126,-52],[ 54, 53,-107]],
        [[61,122,-37],[ 91, 70, -91]],
        [[77,111, -7],[107,104, -41]],
        [[80,106, 24],[110,101,   7]],
        [[79,100, 56],[108, 86,  58]],
        [[71, 82, 85],[106, 58,  93]],
        [[57, 60,116],[103, 29, 118]],
        [[46, 38,135],[102,  2, 136]],
        [[37,  9,149],[ 97,-21, 147]],
    ])*.001
    pilot = not human.jacket
    if pilot:
        # Cuello de gabardina más corto. El borde termina por dentro del arnés.
        pattern = np.array([
            [[ 0,119,-54],[  0, 59,-84]],
            [[40,118,-40],[ 53, 64,-77]],
            [[66,115,-12],[ 88, 71,-42]],
            [[73,110, 31],[101, 78, 20]],
            [[73, 99, 62],[105, 69, 78]],
            [[68, 82, 90],[103, 51,106]],
            [[60, 61,109],[ 96, 25,118]],
            [[49, 36,118],[ 87,  6,120]],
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
    def roll(u,v,edge):
        i = round(u*(len(fold)-1))
        t,d = rows[round(v*(len(rows)-1))]
        p = (1.-t)*fold[i]+t*hem[i]+d*normals[i]
        if not pilot:
            # Doble vuelta entallada. Costado más bajo en el lado del cierre.
            p[1] += .004*np.tanh(p[0]*17.)*smooth((p[2]-.035)/.072)
            taper = (1.-t)*smooth((.103-p[2])/.073)
            p[0] *= 1.-.105*taper
            p[1] -= .008*taper
            if v==0.:
                p[0] *= .76
                p[1] -= .014
            # El reverso vuelve hacia dentro en las esquinas libres.
            if v>10./12.:
                p[0] *= 1.-.055*smooth((p[2]-.084)/.045)
                p[1] += .005*smooth((p[2]-.084)/.045)
        weights = np.zeros(len(human.bones))
        neck = .16*(1.-t)*smooth((p[1]-.055)/.073)
        weights[human.bones.index('neck_01')] = neck
        weights[human.bones.index('spine_03')] = 1.-neck
        return p+[0,base,0],weights
    start = len(cloth.points)
    region = CANVAS
    tint = [.76,.94,.82] if pilot else [.033,.052,.086]
    cloth.patch(roll,region,len(fold)-1,len(rows)-1,tint,kind=6 if pilot else 15)
    for j,shade in enumerate([.33,.56,.88,1.,1.,1.,1.,.96,.66,1.,.91,.48,.31]):
        for i in range(len(fold)):
            idx = start+j*len(fold)+i
            cloth.colors[idx] *= shade
            # La costura de la nuca divide el corte en dos mitades.
            cloth.coords[idx] = tex(region,abs(2*i/(len(fold)-1)-1.),.37+.24*rows[j][0])


def flightsuit(human, base, cloth):
    """Las ramas del cierre abierto suben por debajo del cuello vuelto."""
    collar(human,base,cloth)
    weights = np.zeros(len(human.bones))
    weights[human.bones.index('spine_03')] = 1.
    for side in [-1,1]:
        def facing(u,v,edge):
            x = side*(.058-.046*v+.019*(u-.5))
            y = .057-.093*v
            z = .118+.019*v*v-.002*u+.003*sin(pi*u)-(.005 if edge else 0.)
            return np.array([x,base+y,z]),weights
        start = len(cloth.points)
        cloth.patch(facing,CANVAS,6,10,[.64,.78,.68],.043)
        for i in range(start,len(cloth.points)):
            u,v = (i-start)%9/8, (i-start)//9/12
            cloth.coords[i] = tex(CANVAS,.65+.064*u,.3+.31*v)
            if u<.26:
                cloth.colors[i] *= .55
        def teeth(u,v,edge):
            point,w = facing(.13+.18*u,.12+.88*v,False)
            point[2] += .0012
            return point,w
        cloth.patch(teeth,(306,77,318,190),2,10,[.81,.81,.77])


def chest_pockets(front,cloth,metal):
    """Fuelles a ambos lados del cierre. El borde superior de cada bolsa
    comparte inclinación, curvatura y pesos con su cremallera."""
    for side in (-1,1):
        def point(u,v,depth):
            across = (u-.5)*(.076-.011*smooth((v-.86)/.14))
            y = -.133+.148*across-.105*v+.005*(2.*u-1.)**6*v**3
            return front(side*(.059+across),y,depth)

        def pouch(u,v,edge):
            # Una carga ligera tira del centro y arruga el borde cosido.
            fullness = sin(pi*u)*sin(pi*v)
            gather = .0018*sin(5.*pi*u+3.*v+side)*sin(pi*v)
            h = .004+.008*fullness+gather-(.004 if edge else 0.)
            return point(u,v,h)
        cloth.patch(pouch,(365,303,592,557),12,12,[.94,.94,.88],.026)

        def welt(u,v,edge):
            return point(u,.219*(v-.48),.009+.002*sin(pi*v)-(.004 if edge else 0.))
        cloth.patch(welt,(369,213,595,261),12,5,rim=.047)

        def pull(u,v,edge):
            return point(.13+.116*(u-.5)+.016*side*v,.052+.212*v,
                         .014+.0022*sin(pi*v)-(.003 if edge else 0.))
        cloth.patch(pull,(378,234,403,292),4,6,rim=.064)
        def buckle(u,v,edge):
            p,w = pull(.22+.56*u,.08+.45*v,False)
            p[2] += .0017*sin(pi*u)
            return p,w
        metal.patch(buckle,CANVAS,4,3)


def tailor(human, outfit):
    cloth,steel = Trim(),Trim()
    base = joint(human,'upperarm_l')[1]
    front = panel(outfit,[0,base,0],[1,0,0],[0,1,0])
    bindings(human,cloth)
    patches = {'Pecho':Trim()}
    patches['Pecho'].tab(front,.059,-.076,.087,.031,CANVAS,.009,9,4,rim=0.)
    pockets(human,outfit,cloth,steel,patches)
    layers = {}
    layers['Mameluco'] = Trim()
    layers['Tiradores'] = Trim()
    flightsuit(human,base,layers['Mameluco'])
    layers['Correaje'],layers['Hebillas'] = Trim(),Trim()
    harness(outfit,base,layers['Correaje'],layers['Hebillas'])
    belt(outfit,base,layers['Correaje'],layers['Hebillas'])
    layers['Proteccion'] = immersion(front)
    # Frente del mameluco, costuras, huecos con cremallera y tiradores.
    layers['Mameluco'].tab(front,0,-.228,.026,.395,TRIM,.006,4,26)
    layers['Mameluco'].tab(front,0,-.054,.018,.041,(302,4,329,70),.010,3,4)
    layers['Tiradores'].tab(front,0,-.056,.009,.018,depth=.015,nx=2,ny=2)
    chest_pockets(front,layers['Mameluco'],layers['Tiradores'])
    return cloth,steel,layers,patches


def boots(human, mesh):
    """Meter la caña dentro de la pernera sin hundir la puntera o la suela."""
    if human.jacket:
        return
    v = mesh[0]
    for side,sign in [('l',1),('r',-1)]:
        ankle, knee = [joint(human,bone+'_'+side) for bone in ('foot','calf')]
        axis = (knee-ankle)/(knee[1]-ankle[1])
        center = ankle + np.outer(v[:,1]-ankle[1],axis)
        amount = smooth((v[:,1]-.132)/.05)*(v[:,0]*sign>0)
        v -= (v-center)*amount[:,None]*.26
        v[:,2] -= amount*.005


def belt(outfit, base, cloth, steel):
    """Cinto continuo, con cuatro pasadores y cierre central."""
    v,uv,f,w = outfit[:4]
    core = v,uv,f[np.abs(v[f[:,:,0],0]).max(1)<.26],w
    # Proyectar cada generatriz sobre el mismo torso que el tirante.
    sections = []
    for a in np.linspace(-pi,pi,65):
        sections.append(panel(core,[0,base,0],[cos(a),0,-sin(a)],[0,1,0]))
    def strip(u,v,edge):
        at = sections[round(u*64)]
        return at(0.,-.405+(.5-v)*.057,.012+.003*sin(pi*v))
    cloth.patch(strip,WEBBING,64,5,[.71,.72,.59])
    for s in (-1,1):
        surface = panel(core,[0,base,0],[s,0,0],[0,1,0])
        for x in (-.106,.106):
            cloth.tab(surface,x,-.399,.044,.082,TAPE,.022,4,6,[.65,.66,.53])
            for d in (-.021,.021):
                steel.tab(surface,x+d,-.399,.005,.044,depth=.026,nx=1,ny=2)
            for d in (-.02,.02):
                steel.tab(surface,x,-.399+d,.047,.005,depth=.026,nx=2,ny=1)
    front = panel(core,[0,base,0],[1,0,0],[0,1,0])
    steel.tab(front,0,-.405,.079,.055,depth=.024,nx=6,ny=3)
    cloth.tab(front,0,-.405,.062,.039,LEATHER,.027,5,3,[.37,.35,.29])
    steel.tab(front,.003,-.405,.036,.026,depth=.031,nx=3,ny=2)


def immersion(front):
    """Solapa estanca diagonal y aro de cierre del traje de protección."""
    cover = Trim()
    # Plastrón y puño alto que cubren el escote abierto del mameluco.
    cover.tab(front,.0,-.079,.154,.098,CANVAS,.008,12,8,[.79,.82,.8])
    for side in (-1,1):
        cover.tab(front,side*.063,-.196,.079,.106,TAPE,.008,7,5,[.63,.68,.66])
    def seam(u,v,edge):
        x = .064-.152*v
        return front(x+(u-.5)*.041,-.034-.32*v,.021+.005*sin(pi*u)-.008*edge)
    def zipper(u,v,edge):
        x = .064-.152*v
        return front(x+(u-.5)*.013,-.034-.32*v,.028+.002*sin(pi*u))
    cover.patch(seam,LEATHER,6,24,[.27,.29,.28],.046)
    cover.patch(zipper,TRIM,3,24,kind=4)
    cover.tab(front,-.085,-.353,.03,.036,TAPE,.032)
    return cover
