"""Atlas UV del A-4B. Coordenadas en píxeles, origen arriba a la izquierda."""
from math import sin, cos, pi
from functools import partial
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import distance_transform_edt, gaussian_filter, label
import skyhawk_markings as markings

SIZE = 2048
FONT = Path(__file__).resolve().parents[1] / 'assets/fonts/NotoSans-SemiBold.ttf'


# Las islas se reservan por superficie. La costura del fuselaje va en el vientre.
def body(x, angle):
    return (1016 + 172*x, 435 + 131*angle)


def chord_x(z, fraction):
    """Coordenada longitudinal entre el borde de fuga (0) y el de ataque (1)."""
    tip = max(0, (z-3.95)/.24)**2
    back = -2.63 + .11*z + .24*tip
    front = 2.28 - .83*z - .22*tip
    return back + (front-back)*fraction


def wing(side, x, z):
    return (425 + 804*(side > 0) + 149*x, 857 + 141*z)


def fin(x, y):
    return (745 + 130*x, 1908 - 145*y)


def hinge(y):
    return -4.605 - .208*(y-1.32)


# Alturas de las costillas que limitan el timón.
RUDDER = (1.315,2.785)
RIBS = np.linspace(1.383,2.667,11)


def tail_x(z, fraction):
    return -5.015 - .28*z + (2.12 - .713*z)*fraction


def tail(x, z):
    return (1448 + 150*x, 1483 + 154*z)


def tail_lower(x, z):
    return (2410 + 172*x, 1846 + 86*z)


def tank(x, angle):
    return (1556 + 175*x, 1637 + 52*angle)


def inlet(side, x, angle):
    return (1745 + 126*x, 1012 + 285*(side > 0) + 38*angle)


def underside(x, z):
    return (181 + 60*x, 1849 + 42*z)


def spine(x, angle):
    return (695 + 172*x, 1946 + 27*angle)


def hood(x, angle):
    return (900 + 172*(x-1.38), 1946 + 53*angle)


def probe(x, angle):
    return (1116 + 172*(x-2.84), 1946 + 18*angle)


def _noise(rng, h, w, sx, sy):
    small = rng.normal(0, 1, (max(2, h//sy), max(2, w//sx))).astype('f')
    return np.asarray(Image.fromarray(small).resize((w, h), Image.Resampling.BICUBIC))


def _camouflage(skin):
    # Una plantilla en metros para todas las islas superiores. En el
    # fuselaje, t es distancia desde el lomo, con signo por banda.
    def field(x,t):
        return (np.sin(2.14*x+.93*t+.95*np.sin(1.9*t+.62*x)+.4)
                + .61*np.cos(2.78*t-1.56*x-.35)
                + .21*np.sin(4.64*x-3.85*t) + .097*np.cos(7.82*x+5.3*t)
                + .026*np.sin(26*x+5*t)*np.sin(17*t-6*x))

    def cover(rect, mapping, distance):
        left,top,w,h = rect
        u,v = mapping(0,0)
        dx,dy = mapping(1,1)
        x = (np.arange(w,dtype='f')[None,:]+left+.5-u)/(dx-u)
        t = (np.arange(h,dtype='f')[:,None]+top+.5-v)/(dy-v)
        # Bordes de aerógrafo. Verde oliva y tierra, aclarados por el uso.
        mix = np.clip(.5+field(x,distance(t))*4.8,0.,1.)
        ratio = (mix*mix*(3.-2.*mix))[:,:,None]
        green = np.array([61,78,57],'f')
        brown = np.array([113,83,61],'f')
        skin.paste(Image.fromarray((green+(brown-green)*ratio).astype('uint8')),(left,top))

    cover((0,0,SIZE,870),body,lambda a:.72*a)
    for side in (-1,1):
        cover((1623,876+285*(side>0),421,272),partial(inlet,side),
              lambda a:side*(1.17-.53*np.cos(a)))
        cover((4+804*(side>0),875,800,609),partial(wing,side),
              lambda z:side*(.86+z))
    cover((0,1473,598,370),fin,lambda y:np.maximum(0,y-.77))
    cover((598,1473,467,370),tail,lambda z:.43+z)
    cover((353,1847,523,201),spine,lambda a:.225*np.sin(a))
    cover((876,1847,210,201),hood,lambda a:.41*np.sin(a))
    cover((1086,1847,307,201),probe,lambda a:1.16-.17*np.cos(a))


def _margins(jet, islands=13):
    # Rasterizar exactamente las UV emitidas, incluidos los cantos. Extender
    # el texel válido más próximo antes de que el importador genere mipmaps.
    mask = Image.new('1',(SIZE,SIZE))
    draw = ImageDraw.Draw(mask)
    for surfaces in jet.parts.values():
        for _,coords,_,_ in surfaces.get('Camuflaje',()):
            draw.polygon([(u*SIZE,v*SIZE) for u,v in coords],1)
    occupied = np.asarray(mask)
    _, count = label(occupied)
    # Cuerpo, dos tomas, dos alas y su reverso común, deriva, las dos
    # caras del estabilizador, depósito, lomo, cubierta y sonda.
    assert count==islands, f'Se esperaban {islands} islas UV, se detectaron {count}'
    distance, nearest = distance_transform_edt(~occupied,return_indices=True)
    margin = (distance>0) & (distance<=20)
    # Garantizar espacio incluso en los lados opuestos de la textura.
    padded = distance>12
    assert padded[[0,-1],:].all() and padded[:,[0,-1]].all()
    assert label(distance<=12)[1]==count, 'Falta espacio para los mipmaps'
    source = tuple(axis[margin] for axis in nearest)
    def save(data, path):
        data[margin] = data[source]
        Image.fromarray(data).save(path)
    return save


def _line(d, relief, points, width=1, color=(23, 28, 27, 121)):
    d.line([(u+1,v+1) for u,v in points], (205, 208, 184, 42), width)
    d.line(points, color, width)
    relief.line(points, 65 if width < 3 else 34, width)


def _hatch(d, relief, pos, size, radius=6):
    x, y = pos
    a, b = size
    for offset, fill in [(1, (223, 218, 198, 53)), (0, (24, 29, 25, 149))]:
        d.rounded_rectangle((x+offset,y+offset,x+a+offset,y+b+offset), radius, outline=fill, width=2)
    relief.rounded_rectangle((x,y,x+a,y+b), radius, fill=146, outline=47, width=2)
    for j in [x+5, x+a-5]:
        for k in [y+5, y+b-5]:
            d.ellipse((j-1,k-1,j+1,k+1), (13, 18, 19, 148))
            relief.ellipse((j-1,k-1,j+1,k+1), 183)


def _roundel(skin, center, rx, ry):
    # El borde se suaviza por cobertura, sin escalones en los primeros planos.
    x,y = center
    left,top = int(x-rx)-2,int(y-ry)-2
    dx = (left+.5+np.arange(int(rx*2)+6)-x)/rx
    dy = (top+.5+np.arange(int(ry*2)+6)-y)/ry
    radius = np.hypot(dx[None,:],dy[:,None])
    h,w = radius.shape
    for ratio, color in [(1,'#488fad'),(.66,'#d4dacf'),(.34,'#488fad')]:
        alpha = np.clip(.5+(ratio-radius)*min(rx,ry),0,1)
        mask = Image.fromarray((alpha*255).astype('uint8'))
        skin.paste(color,(left,top,left+w,top+h),mask)


def _wing_roundel(skin, project):
    # Centro sobre la cuerda real. Cada cara tiene su propia escala de UV
    # en X y Z, de modo que el círculo de un metro ocupa una elipse en el PNG.
    z, radius = 2.78, .50
    x = chord_x(z, .5)
    u,v = project(x,z)
    _roundel(skin, (u,v), project(x+radius,z)[0]-u, project(x,z+radius)[1]-v)


def _empennage(d, relief, roughness, line, hatch, belly):
    # El pie de la deriva y las bandas del timón comparten la misma plantilla
    # que la malla. Los pernos van pintados y las nervaduras se leen por luz.
    line([fin(-5.37,1.315),fin(-2.94,1.315)],2)
    line([fin(hinge(h),h) for h in RUDDER],3,(19,22,21,215))
    for h,end in [(1.03,-2.44),(1.59,-3.17),(2.155,-3.72),(2.693,-4.27)]:
        x = -5.36 if h<1.32 else hinge(h)+.034
        line([fin(x,h),fin(end,h)])
        _rivets(d,relief,fin(x,h+.025),fin(end,h+.025),8)
    line([fin(-4.75,2.736),fin(-2.91,.913),fin(-1.58,.66)])
    # Acceso a la antena de la deriva.
    hatch(fin(-4.735,2.49),(42,12),3)
    hatch(fin(-4.47,1.50),(45,16),4)
    hatch(fin(-3.34,.968),(63,22),5)
    for i,y in enumerate(RIBS):
        u,v = fin(hinge(y),y)
        d.line([(u-61,v+2),(u-6,v+2)],(28,27,24,46))
        roughness.line([(u-50,v),(u-6,v)],144,2)
        if i in (0,4,7,10):
            d.rectangle((u-4,v-2,u+4,v+2),(47,49,39,155))
            relief.rectangle((u-4,v-2,u+4,v+2),fill=187,outline=78)
    # El reverso ocupa su propia isla, lejos de la panza y del depósito.
    d.rectangle((1400,1834,2028,2046),belly)
    roughness.rectangle((1400,1834,2028,2046),148)
    for project in [tail,tail_lower]:
        def at(span,u):
            return project(tail_x(span,u),span)
        for z in [.25,.68,1.02,1.55,1.91]:
            line([at(z,0),at(z,1)])
            _rivets(d,relief,at(z+.024,.295),at(z+.024,.978),8)
        for chord in [.279,.69,.93]:
            line([at(.04,chord),at(2.04,chord)],3 if chord==.279 else 1)
        for z in [.34,.86,1.46,1.94]:
            u,v = at(z,.279)
            d.rectangle((u-4,v-2,u+4,v+2),(38,41,39,138))
            relief.rectangle((u-4,v-2,u+4,v+2),fill=169,outline=81)


def _rivets(d, relief, start, end, pitch):
    n = max(2,round(np.linalg.norm(np.subtract(start,end))/pitch))
    for x,y in np.linspace(start,end,n):
        d.point((x,y),(16,17,16,151))
        d.point((x+1,y+1),(206,202,184,78))
        relief.point((x,y),189)


def paint(out, jet):
    rng = np.random.default_rng(215)
    skin = Image.new('RGB', (SIZE, SIZE), '#555747')
    belly = '#a7b9bc'
    _camouflage(skin)
    save = _margins(jet)
    d = ImageDraw.Draw(skin, 'RGBA')
    # Registrar sólo el relieve físico. El camuflaje y las insignias son
    # pintura, sus contornos no deben proyectar una ranura en las normales.
    heights = Image.new('L', skin.size, 128)
    relief = ImageDraw.Draw(heights)
    line = partial(_line, d, relief)
    hatch = partial(_hatch, d, relief)
    finish = Image.new('L', skin.size, 136)
    roughness = ImageDraw.Draw(finish)
    # Demarcación difusa del celeste ventral, compartida por color y rugosidad.
    x = np.arange(SIZE,dtype='f')+.5
    edge = 281+12*np.sin(x/121)+5*np.cos(x/53)
    arc = np.abs(np.arange(870,dtype='f')[:,None]+.5-435)
    mask = Image.fromarray((255*np.clip(.5+(arc-edge)/3.,0.,1.)).astype('uint8'))
    skin.paste(belly,(0,0,SIZE,870),mask)
    finish.paste(148,(0,0,SIZE,870),mask)
    for s in (-1,1):
        for a in (.73, .925, 1.77, 2.08, 2.65, 2.99):
            line([body(-5.28,s*a),body(5.6,s*a)])
        # Frenos de aire, tapas circulares, ranuras de ventilación.
        for x, a, w, h in [(-3.17,1.56,121,75),(-2.31,1.47,84,59),(-1.68,1.5,70,58),
                             (-4.88,1.76,74,30),(.15,.6,109,46),(3.68,1.6,84,48),
                             (4.69,1.73,72,20),(-.2,2.83,112,67),(1.7,2.82,166,67)]:
            u,v = body(x,s*a)
            hatch((u,v-h/2),(w,h))
        for x, a in [(-.65,1.16),(.55,1.72),(-3.33,1.01),(4.63,1.25),(3.05,1.67)]:
            u,v = body(x,s*a)
            d.ellipse((u-11,v-11,u+11,v+11), outline='#373b31', width=2)
            d.ellipse((u-8,v-8,u+8,v+8), outline=(215,211,183,87))
            relief.ellipse((u-11,v-11,u+11,v+11), outline=61, width=2)
            relief.ellipse((u-8,v-8,u+8,v+8), fill=138)
        for j in range(7):
            u,v = body(-2.28+.058*j,1.48*s)
            line([(u,v-14),(u+4,v+14)],4,(29,29,21,214))
        # Tomas, alas superiores y sus bisagras.
        for x in (.48,1.32,1.79):
            line([inlet(s,x,-pi),inlet(s,x,pi)])
        for a in (-1.2,-.5,.45,1.3):
            line([inlet(s,-.8,a),inlet(s,2.1,a)])
        u,v = inlet(s,1.13,0)
        hatch((u,v-15),(53,30))
        u,v = inlet(s,1.59,1.01)
        d.rounded_rectangle((u-25,v-2,u+23,v+2),2,fill='#d1d1bc')
        for offset in range(-17,18,4):
            d.line((u+offset,v-1,u+offset,v+1),(62,60,52,174))
        # Refuerzo y banda antideslizante en la raíz.
        walkway = [wing(s,x,z) for x,z in [(-2.25,.58),(.98,.58),(.73,1.17),(-1.76,1.17)]]
        d.polygon(walkway, '#373b34')
        roughness.polygon(walkway, 223)
        for z in [.58,1.16,1.68,2.21,2.68,3.26,3.66,4.02]:
            line([wing(s,-2.68,z),wing(s,2.32,z)], 2)
            _rivets(d,relief,wing(s,chord_x(z,.21),z+.026),wing(s,chord_x(z,.84),z+.026),9)
        for u in (.1905,.24,.49,.71,.8615):
            width = 3 if u in (.1905,.8615) else 1
            line([wing(s,chord_x(z,u),z) for z in [.4,1.7,2.65,3.5,3.91,4.03,4.105,4.16,4.19]],width)
        for z in [1.57,2.48,3.42]:
            u,v = wing(s,-1.39,z)
            hatch((u,v),(42,27),3)
        for z in (1.31, 2.27, 3.82):
            d.text(wing(s,chord_x(z,.025),z),'NO PISAR',font=ImageFont.truetype(str(FONT),8),fill='#23271f')
        _wing_roundel(skin, partial(wing,s))
    # Revestimiento del fuselaje, hiladas de remaches y panel antirreflejo.
    for x in [-5.06,-4.16,-3.96,-3.25,-2.39,-1.77,-1.18,-.57,.10,.79,1.42,2.22,2.80,3.76,4.18,4.81,5.47]:
        a,b = body(x,-pi),body(x,pi)
        line([a,b],2)
        _rivets(d,relief,(a[0]+4,a[1]),(b[0]+4,b[1]),8)
    for side in (-1,1):
        markings.nose(skin,body,side)
        _roundel(skin,body(-3.665,1.614*side),40,46)
    antiglare = [body(3.87,-.68),body(5.50,-.27),body(5.60,0),body(5.50,.27),body(3.87,.68)]
    d.polygon(antiglare,'#30332e')
    roughness.polygon(antiglare, 216)
    _empennage(d,relief,roughness,line,hatch,belly)
    markings.flag(skin,fin)
    # Depósitos externos y reverso del ala.
    d.rectangle((1072,1450,2047,1820),'#acbab9')
    roughness.rectangle((1072,1450,2047,1820), 117)
    for x in (-2.33,-1.62,-.91,-.32,.37,1.28,2.06):
        line([tank(x,-pi),tank(x,pi)],2)
    for a in (-.75, .75, 2.40,-2.40):
        line([tank(-2.64,a),tank(2.67,a)],2)
    d.rectangle((0,1847,340,2047),belly)
    roughness.rectangle((0,1847,340,2047), 139)
    for z in (1.22,2.34,3.53):
        line([underside(-2.6,z),underside(2.15,z)])
    _wing_roundel(skin, underside)
    for mapping, limit, cuts in [(spine, pi, (-1.46, -.31, .67)),
                                 (hood, pi/2, (1.72, 2.14)),
                                 (probe, pi, (3.19, 3.75))]:
        for axis in cuts:
            line([mapping(axis,-limit),mapping(axis,limit)],2)
            u,v = mapping(axis,0)
            for offset in range(0,int(mapping(axis,limit)[1]-v),9):
                for side in (-1,1):
                    point = (u+4, v+side*offset)
                    d.point(point, (21,25,28,170))
                    relief.point(point, 202)
    hatch(spine(-1.27,-.47), (49,25), 5)
    surface = (np.asarray(heights,dtype='f') - 128.) / 128.
    _normal_map(surface, out, save)
    _weather(skin, surface, np.asarray(finish,dtype='f'), rng, out, save)
    markings.registrations(out)


def _normal_map(surface, out, save, filename='a4b_normal.png'):
    # Canal verde hacia arriba. Una junta fina y la leve curvatura de la
    # chapa alrededor de ella se leen a distintas distancias de la cámara.
    # La lámina se hunde un poco entre hileras de fijaciones. El grano de
    # la pintura no reemplaza la curvatura de las chapas ni rompe su reflejo.
    h,w = surface.shape
    rng = np.random.default_rng(1982)
    sheet = _noise(rng,h,w,36,21)*.064 + _noise(rng,h,w,7,8)*.012
    profile = .82 * gaussian_filter(surface, .64) + 1.28 * gaussian_filter(surface, 2.7) + sheet
    dy,dx = np.gradient(profile)
    normal = np.stack((-dx,dy,np.ones_like(dx)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    save(np.rint(127.5 * (normal+1)).astype('uint8'),out/filename)


def _weather(skin, surface, finish, rng, out, save):
    # Suciedad acumulada junto a las juntas y barrida hacia la cola (-X).
    a = np.asarray(skin).astype('f')
    h,w = a.shape[:2]
    grain = _noise(rng,h,w,1,1)
    grime = 3.3*_noise(rng,h,w,14,14) + 4.4*_noise(rng,h,w,61,59)
    drag = _noise(rng,h,w,67,3)
    seams = gaussian_filter(np.maximum(-surface, 0.), 3.)
    oil = np.zeros((h,w),'f')
    for x,y in [(600,185),(565,651),(740,252),(870,693),(1698,770),(584,759),
                (214,1103),(323,1087),(1010,1162),(1134,1181),(212,222),(225,610),
                (1448,1749),(1821,1550),(336,1413),(1024,1397)]:
        for i in range(15):
            length = rng.integers(32,181)
            start = rng.integers(y-13,y+14)
            oil[start:start+2,x-length:x] += np.linspace(0,.76,length)
    oil = np.minimum(1,gaussian_filter(oil,(1.75,2)))
    # Estelas cortas de lubricante que nacen en las articulaciones de cola.
    for project in [tail,tail_lower]:
        for z in [.34,.86,1.46,1.94]:
            u,v = (round(c) for c in project(tail_x(z,.279),z))
            oil[v-3:v+3,u-48:u] += np.outer([.04,.11,.33,.41,.16,.04],np.linspace(0,1,48))
    # Hollín, sombra en las raíces, pintura levantada en bordes de ataque.
    y,x = np.mgrid[0:h,0:w].astype('f')
    soot = np.clip((319-x+drag*20)/220,0,1)*(y<860)
    # Estelas de las rejillas. Se ensanchan y pierden intensidad hacia atrás.
    for side in (-1, 1):
        u,v = body(-2.12,1.48*side)
        aft = np.maximum(u-x,0)
        plume = np.exp(-aft/119 - ((y-v)/(13+.058*aft))**2)
        soot += plume * (x<u) * np.clip(.73+.24*drag,.16,1.)
    occlusion = np.clip(1-.38*seams-.44*soot-.14*oil, .41, 1.)
    occlusion *= 1-.53*np.exp(-((y-954)/46)**2)*(y>876)*(x<1612)
    # El desgaste es discontinuo. La chapa nunca forma una línea de
    # metal desnudo de punta a punta cuando se ve el avión de canto.
    worn = np.zeros((h,w),'f')
    z = (y-857)/141
    wear = .66*grain + .52*drag + _noise(rng,h,w,6,4)
    for side in [-1,1]:
        leading = wing(side, 2.28-.83*z-.22*np.maximum(0,(z-3.95)/.24)**2,z)[0]
        band = (np.abs(x-leading)<6) & (z>.77) & (z<4.17)
        worn[band] = np.clip((wear[band]-1.16)*.63,0,.73)
    # Óxido y restos de grasa en las uniones, pulido en los cierres.
    baked = gaussian_filter(np.maximum(surface,0.),1.2)
    patina = np.clip((wear-.3)*seams,0.,.46)
    a += (grime + 3*grain + 2.3*drag - 38*oil - 11*soot - 26*patina)[:,:,None]
    a = a*(1-worn[:,:,None]) + worn[:,:,None]*164
    # La pintura y el hollín son dieléctricos. Sólo el aluminio expuesto
    # por el desgaste responde como metal. El aceite pule y el hollín apaga.
    rough = np.clip(finish + 1.5*grime + 4*grain + 47*seams + 54*soot
                    - 61*oil - 47*worn - 88*baked + 27*patina, 66, 243)
    metal = np.minimum(255.,340.*worn)
    # La oclusión también queda en el albedo para la luz directa de la escena.
    save(np.clip(a * (.58+.42*occlusion[:,:,None]),0,255).astype('uint8'),out/'a4b_pintura.png')
    save(np.stack((255*occlusion,rough,metal),axis=2).astype('uint8'),out/'a4b_orm.png')
