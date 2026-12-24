"""Retratos del reparto. Cabeza hm08, medidas en metros y mirada neutra hacia +Z."""
import numpy as np

import pelo_tripulacion

from vestuario import smooth, unit

# Variaciones del retrato ficticio del hangar. Se aplican antes de vestir al piloto.
FEATURES = {
    'head-rectangular': .25, 'head-square': .23, 'head-age-incr': .18,
    'neck-scale-horiz-incr': .20, 'neck-scale-depth-incr': .11,
    'chin-width-incr': .36, 'chin-prominent-incr': .23, 'chin-bones-incr': .14,
    'nose-curve-convex': .21, 'nose-hump-incr': .18, 'nose-point-down': .09,
    'nose-scale-horiz-incr': .12, 'eyebrows-trans-forward': .22,
    'mouth-scale-horiz-incr': .14, 'mouth-lowerlip-height-decr': .18,
    'cheek/l-cheek-bones-incr': .25, 'cheek/r-cheek-bones-incr': .22,
    'cheek/l-cheek-volume-decr': .13, 'cheek/r-cheek-volume-decr': .15,
}


# El numeral tiene un arco superciliar bajo, pómulos altos, nariz recta y
# mandíbula más estrecha. Los dos perfiles comparten las órbitas de hm08.
NUMERAL = {
    'head-oval': .30, 'head-diamond': .085, 'head-fat-decr': .05,
    'chin-height-incr': .07, 'chin-prominent-incr': .29, 'chin-width-incr': .07,
    'chin-cleft-incr': .16, 'chin-bones-incr': .31,
    'nose-greek-incr': .34, 'nose-scale-depth-incr': .16, 'nose-width1-decr': .19,
    'nose-point-down': .16, 'nose-scale-horiz-decr': .08, 'nose-nostrils-width-incr': .22,
    'mouth-scale-horiz-decr': .08, 'mouth-lowerlip-volume-incr': .19,
    'cheek/l-cheek-bones-incr': .51, 'cheek/r-cheek-bones-incr': .47,
    'cheek/l-cheek-volume-decr': .47, 'cheek/r-cheek-volume-decr': .42,
    'eyebrows-trans-forward': .27, 'eyebrows-angle-down': .04,
    'forehead-temple-decr': .21, 'neck-scale-horiz-incr': .06,
}


# Operaciones. Rostro afeitado, con el mentón adelantado y pómulos asimétricos.
OFICIAL = {
    'head-oval': .29, 'head-diamond': .17, 'head-age-incr': .65, 'head-fat-decr': .10,
    'neck-scale-horiz-incr': .44, 'neck-scale-depth-incr': .16, 'neck-double-incr': .18,
    'chin-prominent-incr': .42, 'chin-width-incr': .25, 'chin-cleft-incr': .26,
    'chin-bones-incr': .47, 'chin-height-incr': .21,
    'nose-curve-convex': .21, 'nose-greek-incr': .22, 'nose-hump-incr': .26,
    'nose-point-down': .12, 'nose-scale-depth-incr': .25, 'nose-width1-decr': .09,
    'cheek/l-cheek-bones-incr': .51, 'cheek/r-cheek-bones-incr': .54,
    'cheek/l-cheek-volume-decr': .37, 'cheek/r-cheek-volume-decr': .33,
    'mouth-scale-horiz-incr': .12, 'mouth-lowerlip-height-decr': .12,
    'forehead-temple-decr': .34, 'eyebrows-angle-down': .07, 'eyebrows-trans-forward': .26,
}


def load_target(folder, human, name):
    delta = np.zeros_like(human.points)
    entries = np.loadtxt(folder / (name + '.target'))
    delta[entries[:, 0].astype(int)] = entries[:, 1:] * human.scale
    return delta


def expressions(human, pack):
    """Canales independientes para poder hablar, mirar y fruncir el ceño a la vez."""
    def pair(name):
        return sum(load_target(pack/'targets/faceunits', human, name + side)
                   for side in ('Left', 'Right'))

    def unit(name):
        return human.scale * human.delta('expression/units/caucasian/' + name)

    blink = unit('eye-left-closure') + unit('eye-right-closure')
    brow = load_target(pack/'targets/faceunits', human, 'browInnerUp')
    # Al pedir confirmación levanta una ceja y acerca la opuesta al entrecejo.
    # La misma forma desplaza el pelo de la ceja y la frente que hay debajo.
    def side(name):
        return load_target(pack/'targets/faceunits', human, name)

    x,y,z = human.points.T
    outer = side('browOuterUpLeft')*.71 - side('browOuterUpRight')*.14
    doubt = outer + brow*np.tanh(x[:,None]/.014)*.31 + .23*side('browDownRight')
    cheek = .27*pair('cheekSquint') + .13*pair('mouthDimple')
    # Aislar la mejilla de los párpados y del sello de los labios en M/P.
    cheek *= (smooth((1.677-y)/.027)*smooth((abs(x)-.020)/.018))[:,None]
    cheek[:,2] += .0015*np.exp(-((abs(x)-.041)/.018)**2-((y-1.648)/.020)**2)*smooth((z-.10)/.022)
    press = .20*pair('mouthPress') + .12*side('mouthDimpleRight')
    shapes = {
        'Habla': .37*unit('mouth-open') + .13*unit('mouth-parling'),
        'Parpadeo': blink,
        'Pregunta': .77*brow + .50*pair('browOuterUp'),
        'Atencion': .63*pair('browDown') + .20*pair('cheekSquint'),
        'Entrecerrar': .55*pair('eyeSquint') + .16*pair('cheekSquint'),
        'Leer': .84*pair('eyeLookDown'),
        'Alzar': .50*pair('eyeLookUp')+.54*pair('eyeWide'),
        'Duda': doubt*smooth((y-1.687)/.012)[:,None],
        'Mejillas': cheek,
        'Presion': press,
    }
    for letter, phoneme, gain in [
            ('A','aa',.63), ('E','E',.73), ('I','I',.64), ('O','O',.94),
            ('U','U',.78), ('M','PP',.80), ('S','SS',.52), ('F','FF',.67), ('L','DD',.57)]:
        shapes['Boca_' + letter] = gain*load_target(pack/'targets/visemes', human, 'viseme_'+phoneme)
    # Al pronunciar M/P el labio superior se apoya sobre los incisivos.
    # Limitar la retracción para que el esmalte no atraviese el labio.
    shapes['Boca_M'][:,2] *= .66
    assert all(np.isfinite(d).all() for d in shapes.values())
    return shapes


def eyelids(points, shapes):
    """Párpados de hm08. El canto, el pliegue y la cara interior viajan juntos.

    Las filas del ojo izquierdo están ordenadas del lagrimal a la sien. En el
    otro lado se busca el vértice homólogo antes de esculpir los dos a la vez.
    Los índices corresponden al OBJ fijado en personal_mh.py.
    """
    x, y, z = points.T
    other = np.flatnonzero((x<-.012)&(x>-.052)&(y>1.67)&(y<1.697)&(z>.13))
    reference = points[other]*[-1,1,1]

    def pair(indices):
        d = np.linalg.norm(points[indices,None]-reference,axis=2)
        assert d.min(1).max() < .00005, 'Cambió la topología de los párpados'
        return np.r_[indices,other[d.argmin(1)]]

    upper = pair([6847,6886,6844,6841,6838,6785,6784,6790,6793,6796,6799,6802,6805])
    lower = pair([6856,6837,6834,6831,6828,6825,6820,6817,6814,6811,6808])
    roll = pair([11486,11485,11484,11483,11465,11466,11467,11468,11469,11470,11471])
    crease = pair([6846,6843,6840,6789,6788,6792,6795,6798,6801])
    rim = pair([11482,11481,11480,11479,11478,11477,11476,11475])
    lining = pair([13363,13364,13369,13371,13359,13352,13353,13358,13357,13356,13355,13354])
    lining_low = pair([13362,13367,13368,13370,13372,13373,13374,13366,13379])
    # El borde es fino y el pliegue queda bajo el arco de la ceja.
    radius = np.abs(x)*1000
    bell = smooth((radius-17)/9)*smooth((45-radius)/9)
    z[crease] -= .00059*bell[crease]
    z[roll] += .00028*bell[roll]
    z[rim] += .00024*bell[rim]
    y[upper] -= .00030*bell[upper]
    # Línea común de contacto en mm. La cara interna queda detrás del
    # reborde para que el ojo no asome en el cierre visto de tres cuartos.
    seam = 1.68 + .001*np.interp(radius,[17,19,23,30,35,39,42,44.6],
                                      [2.35,1.81,1.1,.51,.65,1.1,1.84,3.12])
    closed = shapes['Parpadeo']
    closed *= .62
    middle = np.zeros_like(closed)
    shapes['Arco'] = middle
    for row, height, depth, arc in [
            (upper,-.21,-.54,.75), (lining,-.29,-.12,.64), (roll,.93,-.28,.71),
            (lower,.17,.36,.07), (lining_low,.25,.19,.06), (rim,-1.08,.14,.05)]:
        # El arco conserva la curvatura del globo a mitad de recorrido.
        closed[row,1] = seam[row]+.001*height-y[row]
        closed[row,2] = .001*depth*bell[row]
        middle[row,1] = .001*arc*bell[row]
        middle[row,2] = .00062*arc*bell[row]
    # Elevar el párpado inferior con el pómulo, sin arrastrar el superior.
    lid = np.zeros_like(closed)
    mask = smooth((y-1.651)/.024)*smooth((1.681-y)/.004)*smooth((z-.112)/.018)
    lid[:,1] = .00125*mask*bell
    lid[:,2] = .0007*mask*bell
    for row in (lower,lining_low,rim):
        lid[row,1] = .00155*bell[row]
        lid[row,2] = .00027*bell[row]
    lid[np.r_[upper,lining,roll,crease]] = 0
    shapes['ParpadoInferior'] = lid
    # Las dos filas tienen cantidades distintas de vértices. Medir la
    # separación a la misma distancia del tabique, en metros, en ambos ojos.
    samples = np.arange(20.,43.)
    for top, bottom in zip(np.split(upper,2),np.split(lower,2)):
        def gap(height):
            return (np.interp(samples,radius[top],height[top]) -
                    np.interp(samples,radius[bottom],height[bottom]))
        halfway = gap(y+.5*closed[:,1]+middle[:,1])
        shut = gap(y+closed[:,1])
        assert np.all((halfway>0)&(halfway<gap(y))), 'Arco de párpados invertido'
        assert np.all((shut<0)&(shut>-.00065)), 'Cierre incompleto o excesivo'
    # Pigmento del nacimiento de las pestañas y borde húmedo inferior.
    tint = np.ones_like(points)
    tint[upper] = [.12,.085,.067]
    tint[roll] = [.70,.62,.59]
    tint[lining] = [.32,.24,.21]
    tint[crease] = [.78,.72,.70]
    tint[lower] = [.95,.76,.69]
    tint[lining_low] = [.77,.55,.51]
    return tint


def brows(human, glb, shapes, cut):
    """Cada vértice sigue el mismo triángulo de la frente en todas las expresiones."""
    brow, uv, faces, weights = human.garment('eyebrows/eyebrow005')
    u = np.clip((abs(brow[:,0])-.014)/.045, 0, 1)
    brow[:,1] += .0043*(1-u) + .0017*np.sin(3.9*u) - .0025*u**4
    brow[:,1] += .32*(brow[:,1]-(1.697+.005*u))
    brow[:,1] += .00068*np.sign(brow[:,0])*np.sin(np.pi*u)
    if cut == 'waves':
        # Ceja larga, más recta y poblada hacia el entrecejo.
        brow[:,0] *= 1.-.24*(1.-u)**2
        brow[:,1] += .45*(brow[:,1]-1.702) + .0016*(1.-u) - .0022*np.sin(np.pi*u)
    elif cut == 'swept':
        # El arco exterior cae sobre la sien. Asimetría leve en reposo.
        brow[:,0] *= 1.-.19*(1.-u)**2
        brow[:,1] += .26*(brow[:,1]-1.701) - .0032*np.sin(np.pi*u)
        brow[:,1] -= .0016*u + .0012*(brow[:,0]<0)*u
    triangles = human.faces[:,:,0]
    points = human.points[triangles]
    triangles = triangles[((points[:,:,2]>.10) & (points[:,:,1]>1.668) & (points[:,:,1]<1.76)).all(1)]
    xy = human.points[triangles,:2]
    basis = np.concatenate([xy, np.ones((*xy.shape[:2],1))], axis=2).transpose(0,2,1)
    bary = np.einsum('ijk,lk->lij', np.linalg.pinv(basis), np.c_[brow[:,:2],np.ones(len(brow))])
    z = (bary*human.points[triangles,2]).sum(2)
    z[bary.min(2)<-1.e-5] = -np.inf
    assert np.isfinite(z.max(1)).all(), 'Ceja fuera del rostro'
    hit = z.argmax(1)
    coeff = bary[np.arange(len(brow)),hit]

    def follow(v):
        return np.einsum('ij,ijk->ik',coeff,v[triangles[hit]])
    brow = follow(human.points)
    brow[:,2] += .00074+.0006*u
    keys = {k:follow(shapes[k]) for k in ('Pregunta','Atencion','Entrecerrar','Leer','Duda','Alzar')}
    glb.mesh('Cejas',(brow,uv,faces,weights),'eyebrows/eyebrow005/eyebrow005.png',256,
             (.34,.25,.18),.22,shapes=keys)


def eyes(human, glb):
    """Casquetes esféricos con el iris en la misma posición de UV en ambos ojos."""
    # El centro de la órbita procede del ayudante de ojos de hm08.
    orbit = human.garment('eyes/low-poly')[0]
    vertices, coords, centers, faces = [], [], [], []
    for side in [-1,1]:
        eye = orbit[orbit[:,0]*side>0]
        center = np.linalg.lstsq(np.c_[2*eye,np.ones(len(eye))],(eye*eye).sum(1),rcond=None)[0][:3]
        center += [side*.0003,-.00165,.00032]
        start = len(vertices)
        n = 32
        for ring, angle in enumerate(np.linspace(0.,1.67,14)):
            for j in range(n if ring else 1):
                a = j*2*np.pi/n
                ray = np.array([np.cos(a)*np.sin(angle),np.sin(a)*np.sin(angle),np.cos(angle)])
                vertices.append(center + .01494*ray)
                centers.append(center)
                coords.append(.5 + .29*angle*np.array([np.cos(a),np.sin(a)]))
                if ring:
                    i, k = start+1+(ring-1)*n+j, start+1+(ring-1)*n+(j+1)%n
                    if ring == 1:
                        faces.append((start,i,k))
                    else:
                        faces.extend([(i-n,i,k), (i-n,k,k-n)])
    vertices = np.asarray(vertices)
    shifts = {}
    for name, axis, angle in [('OjoIzq',1,23), ('OjoDer',1,-23), ('OjoArriba',0,-18), ('OjoAbajo',0,22)]:
        pole = np.eye(3)[axis]
        a = np.deg2rad(angle)
        r = vertices-centers
        shifts[name] = np.sin(a)*np.cross(pole,r)+(np.cos(a)-1)*(r-np.outer(r@pole,pole))
    glb.mesh('Ojos',rigid(human,vertices,coords,faces),None,0,(.5,.42,.31),rough=.16,shapes=shifts)


def rigid(human, vertices, uv, faces, colors=None):
    weights = np.zeros((len(vertices),len(human.bones)))
    weights[:,human.bones.index('head')] = 1.
    mesh = np.asarray(vertices), np.asarray(uv), np.stack([faces,faces],axis=2), weights
    return mesh if colors is None else (*mesh,np.asarray(colors))


def teeth(human, glb):
    """Dos arcadas en mm, relativas al labio. Sólo la inferior sigue al mentón."""
    vertices, faces, colors = [], [], []
    # Ancho, desnivel del borde incisal y relieve de la cúspide. La sección
    # de los incisivos es aplanada y pasa a ovalada al llegar a los caninos.
    upper = [(8.45,0.,.10),(6.65,.68,.32),(6.15,.24,1.15),(5.8,.67,.64)]
    lower = [(5.65,0.,.14),(6.03,.25,.26),(6.06,.16,.86),(5.8,.57,.59)]
    # Altura, ancho, espesor y luz desde el borde hasta la encía.
    rings = [(0.,.70,.18,.76),(.26,.92,.49,.94),(.90,.992,.77,1.),
             (3.3,1.,1.,.85),(6.1,.97,.96,.63),(8.9,.88,.84,.37),(11.,.71,.74,.16)]
    wear = {'uno':.15,'dos':-.12,'jefe':.31}[human.role]
    count = 16
    for bottom,arch in enumerate((upper,lower)):
        for side in (-1,1):
            start = .015
            for i,(width,step,cusp) in enumerate(arch):
                first = len(vertices)
                tilt = .12*np.sin(i*2.6+side)+wear*side
                for ring,(h,r,d,shade) in enumerate(rings):
                    for k in range(count):
                        a = 2*np.pi*k/count
                        c,s = np.cos(a),np.sin(a)
                        power = .60+.10*i
                        w = np.sign(c)*abs(c)**power
                        u = start+width*(.5+.51*w*r)+.035*tilt*h
                        edge = step+tilt*w+cusp*abs(w-.08)**1.75
                        y = h+edge*np.exp(-h*.41)+side*.32*wear
                        z = 150.41-.016*u*u+1.49*d*np.sign(s)*abs(s)**power
                        z += .23*np.sin(i*2.49+side+wear)+.24*tilt*w
                        if bottom:
                            y,z = 1608.35-.76*y,z-3.55-.46*h
                        else:
                            y += 1610.47
                        vertices.append([side*u,y,z])
                        light = shade*(1.-.145*i)*(.65+.35*max(0.,s)**.48)
                        colors.append(np.array([.46,.412-.018*wear,.356-.046*wear])*light)
                        if ring:
                            j = first+ring*count+k
                            l = first+ring*count+(k+1)%count
                            if bottom != (side<0):
                                l,j = j,l
                            faces.extend([(j-count,j,l),(j-count,l,l-count)])
                # Cerrar el filo visible cuando la cámara está debajo de la boca.
                for k in range(1,count-1):
                    tri = (first,first+k,first+k+1)
                    faces.append(tri[::-1] if bottom != (side<0) else tri)
                start += width
    v = np.asarray(vertices)*.001
    down = np.zeros_like(v)
    down[len(v)//2:] = [0,-.018,-.006]
    v += human.points[493]-[0,1.61252821,.15678774]
    glb.mesh('Dientes',rigid(human,v,np.zeros((len(v),2)),faces,colors),None,0,
             rough=.46,shapes={'Mandibula':down})


class PortraitFrame:
    """Trasladar la cara a la cota de los párpados del patrón, conservando la
    anatomía. Al escribir se devuelve cada pieza a su esqueleto original."""
    def __init__(self, human, glb):
        self.glb = glb
        eye = human.garment('eyes/low-poly')[0].mean(0)
        self.offset = [0.,1.68566872,.138081607]-eye
        self.offset[0] = 0.
        human.points = human.points+self.offset

    def mesh(self, name, geom, *args, **kwargs):
        self.glb.mesh(name,(geom[0]-self.offset,*geom[1:]),*args,**kwargs)


def portrait(human, glb, pack, skin, hairstyle=None, whiskers=None, color=(.79,.66,.555)):
    glb = PortraitFrame(human,glb)
    shapes = expressions(human,pack)
    brows(human,glb,shapes,hairstyle)
    eyes(human,glb)
    teeth(human,glb)
    if hairstyle:
        surface,scalp,weights = crop(human,glb,hairstyle)
        pelo_tripulacion.style(human,glb,hairstyle,surface,scalp,weights,follow_scalp)
    else:
        hair(human,glb)
    image = next((pack/'skins'/skin).glob('*diffuse*.png')).relative_to(pack)
    v, uv, f, w = human.skin()
    # Las manos son islas independientes. Mantenerlas fuera de los canales faciales.
    head = (v[f[:,:,0],1] > 1.34).all(axis=1)
    assert not np.intersect1d(f[head,:,0], f[~head,:,0]).size
    # Sellar los labios en reposo. Las formas de habla se miden desde
    # ese cierre, sin desplazar dientes, nariz ni mandíbula dos veces.
    rest = .63*shapes['Boca_M']
    # Corrección del contacto central. El labio inferior sube hacia el
    # superior en reposo y conserva la forma de cada vocal al separarse.
    x,y,z = v.T
    seal = np.exp(-(x/.014)**2-((y-1.611)/.0042)**2)*smooth((z-.150)/.005)
    rest[:,1] += seal*.00115
    shapes['Boca_M'][:,1] += .00115*seal
    for name in ('Boca_E','Boca_I','Boca_O','Boca_U','Boca_L'):
        shapes[name] += .145*shapes['Habla']
    for name in shapes:
        if name.startswith('Boca_') or name == 'Habla':
            shapes[name] -= rest
    v = v+rest
    tint = eyelids(v,shapes)
    # Asimetrías de reposo. El desplazamiento de la comisura es común
    # a los dos labios para mantener la articulación de las bilabiales.
    x,y,z = v.T
    front = smooth((z-.110)/.024)
    v[:,1] -= .00092*front*np.exp(-((x-.024)/.013)**2-((y-1.614)/.017)**2)
    v[:,2] += .00122*front*np.exp(-((x+.042)/.020)**2-((y-1.647)/.019)**2)
    v[:,0] += .00065*front*np.exp(-(x/.013)**2-((y-1.655)/.020)**2)
    # El degradado de la nuca y la patilla viaja con la propia piel.
    # La capa de volumen emerge cuando ya se ve sólo pelo corto.
    _,flow = crop_profile(v*1000-[0,1700,0],hairstyle)
    if whiskers:
        pelo_tripulacion.moustache(human,glb,v,shapes,whiskers)
    glb.mesh('Manos',(v,uv,f[~head],w),image,2048,color)
    glb.mesh('Piel',(v,uv,f[head],w,tint),image,2048,color,shapes=shapes,detail_uv=flow)
    human.points -= glb.offset


def crop_profile(points, cut=None):
    """Distancia firmada al corte y UV de los pelos cortos del guía."""
    x,y,z = points.T
    angle = np.degrees(np.arctan2(x,48-z))
    # Del centro de la nuca hacia la oreja, la patilla y la entrada de la frente.
    outline = np.array([[0,-80],[14,-81],[29,-80],[39,-78],[48,-70],[55,-56],
                        [62,-32],[67,-17],[74,-9],[84,-5],[96,-6],[102,-12],
                        [106,-24],[109,-40],[114,-42],[118,-40],[122,-15],
                        [128,6],[138,17],[147,31],[159,46],[171,48],[180,44]])
    if cut == 'waves':
        outline = np.array([[0,-85],[24,-83],[42,-75],[55,-55],[65,-20],[76,-6],
                            [86,-4],[99,-10],[106,-30],[109,-41],[114,-41],[117,-17],
                            [121,1],[128,9],[135,16],[147,33],[156,37],[169,36],[180,32]])
        y = y + 1.2*np.sin(angle*.23)+.7*np.cos(angle*.47)
    elif cut == 'swept':
        # Entrada en cada sien, con algo más de retroceso a la derecha.
        outline = np.array([[0,-68],[24,-66],[45,-55],[55,-40],[65,-17],[76,-5],
                            [87,-3],[98,-7],[104,-26],[109,-33],[114,-30],[117,-10],
                            [121,8],[127,20],[133,30],[139,47],[146,61],[152,67],
                            [159,65],[166,60],[174,56],[180,55]])
        y = y+1.35*np.sin(.24*angle)+.63*np.cos(.37*angle)+1.85*np.sign(angle)
    a = np.abs(angle)
    p = np.stack([a,y],axis=1)
    start = outline[:-1]
    lines = np.diff(outline,axis=0)
    offset = p[:,None]-start
    u = np.clip((offset*lines).sum(2)/(lines*lines).sum(1),0.,1.)
    distance = np.linalg.norm(offset-u[:,:,None]*lines,axis=2).min(1)
    distance *= np.where(y<np.interp(a,*outline.T),-1.,1.)
    # Irregularidad suave de la implantación. El mismo contorno se usa en
    # la base pintada sobre la piel y al construir el volumen de pelo corto.
    distance += smooth((a-104.)/23.)*(1.28*np.sin(.58*x+.31*y)+.65*np.cos(.8*y-.49*x))
    # El borde superior del pabellón de la oreja se proyecta en el
    # mismo ángulo que la sien, pero queda unos milímetros más afuera.
    distance[np.abs(x)>78.] = -5.
    temple = smooth((a-72)/30)
    length = (10.+6.*smooth((7-y)/62))*(1.-.53*temple)
    cover = (distance+2.5)/length
    # El salto entre -180° y 180° cruzaría ambas sienes al interpolar
    # las canas en los triángulos que comparten el centro de la frente.
    flow_angle = a if cut=='swept' else angle
    u = 1.26*flow_angle + y*(.085+.54*np.sin(np.radians(flow_angle)))
    return distance,np.stack([u*.001,cover],axis=1)


def crop(human,glb,cut=None):
    """Base del peinado obtenida de la superficie y los pesos de la cabeza hm08."""
    v,_,faces,w = human.skin()
    points = v*1000 - [0,1700,0]
    d,flow = crop_profile(points,cut)
    tri = faces[:,:,0]
    # Una franja adicional de frente sostiene las puntas de los rulos.
    # Sirve para proyectar las guías y queda fuera de la malla de pelo corto.
    margin = (points[:,2]>91)&(points[:,1]>6) if cut else np.zeros(len(d),bool)
    # Las guías de la raya también cruzan la sien del oficial.
    if cut=='swept':
        margin |= (points[:,1]>-9)&(np.abs(points[:,0])>46)
    tri = tri[((d[tri]>-4)|margin[tri]).any(1)]
    # Sólo se subdivide la zona del pelo. Los pesos y las coordenadas
    # de peinado se interpolan sobre las mismas aristas de la cabeza.
    used,remap = np.unique(tri,return_inverse=True)
    tri = remap.reshape(tri.shape)
    edges = np.stack((tri,np.roll(tri,-1,axis=1)),axis=2)
    pairs,idx = np.unique(np.sort(edges.reshape(-1,2),axis=1),axis=0,return_inverse=True)
    ab,bc,ca = (idx.reshape(tri.shape)+len(used)).T
    a,b,c = tri.T
    ids = np.vstack([np.column_stack(block) for block in
                     [(a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)]])
    def divided(data):
        selected = data[used]
        return np.vstack([selected,selected[pairs].mean(1)])
    p = divided(points)
    weights = divided(w)
    density = divided(flow)[:,1]
    x,y,z = p.T
    distance,uv = crop_profile(p,cut)
    keep = (distance[ids]>-1.).any(1)&(np.abs(x[ids]).max(1)<77.)
    faces = np.stack([ids[keep],ids[keep]],axis=2)
    # Rebajar a tijera detrás de la oreja, dejar algo más de largo sobre
    # el occipital. El borde se hunde bajo la piel al llegar a la línea.
    thickness = np.interp(y,[-82,-62,-42,-18,4,27,55,77,95],
                          [1.2,1.9,3.2,4.6,6.,7.2,9.,9.,7.])
    thickness += 2.8*smooth((y-55)/39)*(1.-smooth((np.abs(x)-4.)/42.))
    thickness *= 1.-.34*smooth((z-57)/48)
    if cut == 'waves':
        thickness *= 1.+.48*smooth((y+15)/58)
    elif cut == 'swept':
        thickness *= .69+.16*smooth((y-30)/50)
    lift = (thickness+1.3)*smooth((distance-3.)/18.)*smooth((density-.5)/.8)-1.3
    normal = (p-[0,0,47])*[1.28,1.,1.]
    normal[:,1] *= smooth((y+12)/52)
    normal /= np.linalg.norm(normal,axis=1,keepdims=True)
    surface = p + normal*lift[:,None]
    # Suavizar el volumen entre los anillos de hm08 sin mover el contorno.
    a,b = np.stack((ids,np.roll(ids,-1,axis=1)),axis=2).reshape(-1,2).T
    degree = np.bincount(a)
    for _ in range(3):
        total = np.zeros_like(p)
        np.add.at(total,a,surface[b])
        surface += (total/degree[:,None]-surface)*(.48*smooth((distance-4)/20))[:,None]
    uv[:,1] = -y*.001
    pos = (surface+[0,1700,0])*.001
    glb.mesh('Cabello',(pos,uv,faces,weights),None,0,(.027,.016,.010),rough=.74)
    # La nuca se deforma con el cuello, la coronilla sólo con la cabeza.
    head = weights[:,human.bones.index('head')]
    assert (head[y<-62]<.85).any() and (head[y>45]>.999).all()
    support = keep | ((z[ids]>95)&(y[ids]>5)).all(1) if cut else keep
    if cut=='swept':
        support |= ((y[ids]>-12)&(abs(x[ids])>43)).all(1)
    return surface,ids[support],weights


def follow_scalp(surface,triangles,weights,points,heights):
    """Proyectar cada sección sobre la superficie de pelo corto antes de
    darle relieve. Los radios parten del interior del cráneo de hm08."""
    origin = np.array([0.,-5.,48.])
    inverse = np.linalg.inv(surface[triangles]-origin)
    rays = points-origin
    rays /= np.linalg.norm(rays,axis=1,keepdims=True)
    lengths = np.zeros(len(rays))
    hit = np.zeros(len(rays),int)
    for start in range(0,len(rays),128):
        # Coordenadas baricéntricas positivas. Elegir la cara exterior
        # minimizando la inversa de la distancia en la dirección del rayo.
        sl = slice(start,start+128)
        u,v,w = (rays[sl] @ m.T for m in inverse.transpose(2,0,1))
        inv_dist = np.where((u>=-1.e-9)&(v>=-1.e-9)&(w>=-1.e-9),u+v+w,np.inf)
        hit[sl] = inv_dist.argmin(1)
        lengths[sl] = 1./inv_dist[np.arange(len(u)),hit[sl]]
    assert np.all(lengths>0), 'Guía fuera de la superficie del peinado'
    # Las puntas deben conservar los mismos pesos que la base al girar.
    bary = np.einsum('ij,ijk->ik',rays*lengths[:,None],inverse[hit])
    skin = np.einsum('ij,ijk->ik',bary,weights[triangles[hit]])
    projected = origin+rays*lengths[:,None]
    clearance = smooth((projected[:,1]+11.)/46.)
    heights = (np.asarray(heights)+1.8)*clearance-1.8
    return projected+rays*heights[:,None], np.maximum(0.,skin)


def hair(human,glb):
    surface,scalp,weights = crop(human,glb)
    # Mechones de volumen elíptico, peinados desde la raya hacia ambas sienes.
    # Guías de raíz a punta en mm, Y relativa a la cota 1,70 m.
    vertices, uv, faces, colors = [], [], [], []
    heights = []

    def lock(guide, width, depth, tone, follow=False):
        path = np.array(guide,float)
        knots = np.pad(path, ((1,1),(0,0)), mode='edge')
        line = []
        for a,b,c,d in zip(knots,knots[1:],knots[2:],knots[3:]):
            for t in [0.,.333,.667]:
                line.append(b+.5*t*((c-a)+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
        line.append(path[-1])
        begin = len(vertices)
        count = 9 if follow else 12
        wave = np.sin(path[-1,0]*.61+path[1,2])
        for i,(pos,delta) in enumerate(zip(line,np.gradient(line,axis=0))):
            t = i/(len(line)-1)
            tangent = unit(delta)
            across = unit(np.cross(pos-[0,-10,50],tangent))
            up = np.cross(tangent,across)
            # Sección de cinta curvada sobre el cráneo. Ambos extremos
            # entran por debajo del pelo corto, sin escalones entre capas.
            power = .86 if follow else .52
            envelope = .015+.985*np.sin(np.pi*(.15+.85*t))**power
            root = .55*smooth((.24-t)/.24) + 1.12*smooth((t-.62)/.38)
            if not follow:
                pos = pos-up*width*root
            for k in range(count+1):
                a = 2*np.pi*k/count
                u = np.cos(a)
                ridge = .68*np.sin(a) - .65*u*u + .10*np.sin(a*4.+t*6.+wave)
                p = pos+envelope*(across*width*u+up*depth*ridge)
                vertices.append(p)
                if follow:
                    taper = .55+.16*wave
                    lift = depth*(ridge+.1)*envelope
                    lift -= 2.4*smooth((.19-t)/.19) + 1.16*smooth((t-taper)/(1.-taper))
                    heights.append(lift)
                uv.append([k/count,t])
                light = (.74+.26*max(0,np.sin(a)))*(.81+.19*np.sin(np.pi*t)**.65)
                colors.append(np.array([.045,.027,.017])*light*tone)
                if i and k:
                    j = begin+i*(count+1)+k
                    faces.extend([(j-count-2,j-count-1,j),(j-count-2,j,j-1)])
    # Raya a la derecha del piloto, onda de distinta amplitud en cada lado.
    # Alternar el punto de inflexión y el espesor de cada capa. La onda
    # del frente se aplana antes de llegar a la sien.
    for i,(bend,fall,width,depth) in enumerate([
            (-4,1,14.8,5.8), (3,-2,16.1,6.2), (6,1,13.7,5.1),
            (-2,2,16.,5.9), (1,-1,14.5,5.2), (-5,0,15.,5.6)]):
        lock([[-29,64+i*6,131-i*11],[-14,73+i*5,150-i*10],
              [17+bend,59+i*8+fall,160-i*10],[46+bend*.5,55+i*7-fall,148-i*11],
              [62,51+i*5,125-i*12+fall],[73,28+i*7+bend,87-i*11]],width,depth,1.06-.025*i)
    lock([[-26,68,147],[-6,55,158],[22,47,158],[49,53,146],[70,41,117]],7,3.5,1.11)
    lock([[-26,74,151],[-8,59,160],[14,53,162],[39,58,154],[60,64,129]],3.5,2.5,1.26)
    lock([[-23,76,149],[0,62,162],[30,61,162],[53,65,146]],2.6,1.7,1.12)
    # Cubrir la entrada por debajo de la onda al mirar la carta desde arriba.
    lock([[36,54,135],[51,42,137],[62,34,123],[68,31,106],[72,20,84]],10.,3.4,.82)
    lock([[29,53,144],[55,41,141],[68,24,119],[75,2,87]],10,5,.91)
    for i in range(5):
        lock([[-22,60+i*7,133-i*14],[-42,63+i*7,143-i*13],
              [-59,41+i*9,126-i*12],[-68,29+i*8,101-i*12],[-74+i,20+i*8,72-i*9],
              [-72+i,14+i*7,43-i*8]],12.3+1.3*np.sin(i*2.7),5.1,.94-.024*i)
    # Unir la raya con la sien sin terminar todas las puntas sobre la
    # misma vertical. La primera guía enmarca la frente al girar hacia Dos.
    lock([[-34,59,136],[-48,48,139],[-61,32,126],[-71,21,105],
          [-75,16,83],[-77,17,60],[-73,19,41]],6.5,3.3,.87)
    lock([[-37,70,129],[-54,55,129],[-63,44,119],[-70,36,101],
          [-76,34,76],[-77,34,49],[-70,27,26]],7.8,3.3,.88)
    # Pelo fino que afloja el borde de la raya y de la frente.
    lock([[-17,75,137],[-31,59,149],[-42,55,150],[-52,41,140],[-65,31,117]],5,2,.95)
    lock([[-28,67,137],[-17,57,155],[-2,47,159],[19,45,158],[48,53,142]],2.4,1.5,1.21)
    lock([[33,51,149],[54,42,141],[64,30,124],[71,12,104]],5,2,1.12)
    # Puntas cortas por delante del volumen principal. Sus extremos nacen
    # dentro del jopo y vuelven a él, sin transparencias sobre la frente.
    lock([[-26,64,135],[-16,56,157],[3,45,160],[21,45,158],[34,49,143]],1.7,1.2,1.24)
    lock([[-23,64,141],[-30,56,152],[-45,45,148],[-55,35,135],[-62,33,115]],2.1,1.7,1.22)
    lock([[7,58,153],[22,53,162],[43,53,150],[59,41,135],[66,34,112]],2.2,1.6,1.18)
    # El nacimiento del flequillo queda cubierto por la capa que arranca
    # en la raya y se abre hacia la frente. La primera guía queda debajo.
    for i in range(4):
        lock([[-38,72,104-i*12],[-23,85+3*i,128-13*i],[4,88+4*i,135-13*i],
              [33,81+4*i,130-13*i],[57,65+3*i,106-12*i],[69,38+4*i,81-10*i]],
             16,6,.78+.055*i)
    # Todas las guías siguientes se ajustan a la superficie de pelo corto.
    # Los costados se acortan por encima de la oreja.
    first = len(vertices)
    for s in (-1,1):
        for i in range(6):
            wave = np.sin(2.9*i+s)
            lock([[s*52,34+i*7,124-i*7],[s*67,19+i*10,107-i*6],
                  [s*74,13+i*10,78-i*7],[s*76,13+i*9,51-i*6],
                  [s*72,9+i*7,23-i*7],[s*63,2+i*5+wave*4,3-i*6],
                  [s*(45-i*3),-25+i*6+wave*7,-18-i*5]],
                 10.4+i*.6,2.36+.34*wave,.80+.045*wave,True)
        # La raya descentrada continúa en un abanico de mechones curvos.
        for i in range(6):
            turn = np.sin(i*3.91+s*1.18)
            drop = i*i
            lock([[-21+s*6,92,89-i*5],[-14+s*(6+8*i),98-drop,77-i*6],
                  [s*(7+10*i)-3,103-1.6*drop,48-i*4],
                  [s*(7+11*i)+5,97-1.95*drop,12-i*2],
                  [s*(4+11*i)+9+turn,71-1.35*drop,-29+i*2],
                  [s*(5+11*i)+7+turn*2,39-drop+turn*5,-47+i*4],
                  [s*(4+10*i)+4+turn*3,6-.4*drop+turn*14,-53+i*4],
                  [s*(4+8*i)+turn*5,-14-.3*drop+turn*16,-46+i*4]],
                  12.+turn,2.55+.49*turn,.81+.07*turn,True)

    vertices = np.array(vertices)
    assert len(heights)==len(vertices)-first
    vertices[first:],attached = follow_scalp(surface,scalp,weights,vertices[first:],heights)
    bones = np.zeros((len(vertices),len(human.bones)))
    bones[:first,human.bones.index('head')] = 1.
    bones[first:] = attached
    mesh = vertices*.001+[0,1.70,0],np.asarray(uv),np.stack([faces,faces],axis=2),bones,np.asarray(colors)
    glb.mesh('Mechones',mesh,None,0,rough=.69)
