"""Atlas UV del A-4B. Coordenadas en píxeles, origen arriba a la izquierda."""
from math import sin, cos, pi
from functools import partial
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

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
    return (700 + 122*x, 1881 - 134*y)


def tail(x, z):
    return (1448 + 150*x, 1460 + 153*z)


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


def _paint(rng, w, h, a, b, seed=0):
    y, x = np.mgrid[:h, :w].astype('f')
    # Manchas grandes, borde ligeramente difuminado y moteado más fino.
    field = (np.sin(.012*x + .008*y + seed + 1.0*np.sin(.014*y)) +
             .64*np.cos(.011*y - .007*x + seed) +
             .33*_noise(rng, h, w, 97, 74) + .09*_noise(rng, h, w, 32, 25))
    blend = np.clip(.5 + field*4.6, 0, 1)[:, :, None]
    rgb = np.array(a) + blend*(np.subtract(b, a))
    return Image.fromarray(rgb.astype('uint8'))


def _line(d, relief, points, width=1, color=(24, 29, 27, 154)):
    d.line([(u+1,v+1) for u,v in points], (238, 232, 212, 81), width)
    d.line(points, color, width)
    relief.line(points, 65 if width < 3 else 34, width)


def _hatch(d, relief, pos, size, radius=6):
    x, y = pos
    a, b = size
    for offset, fill in [(1, (235, 238, 217, 94)), (0, (26, 30, 27, 175))]:
        d.rounded_rectangle((x+offset,y+offset,x+a+offset,y+b+offset), radius, outline=fill, width=2)
    relief.rounded_rectangle((x,y,x+a,y+b), radius, fill=146, outline=47, width=2)
    for j in [x+5, x+a-5]:
        for k in [y+5, y+b-5]:
            d.ellipse((j-1,k-1,j+1,k+1), (13, 18, 19, 148))
            relief.ellipse((j-1,k-1,j+1,k+1), 183)


def _roundel(d, center, rx, ry):
    x,y = center
    for ratio, color in [(1,'#4b97b7'),(.66,'#e2e4d9'),(.34,'#4b97b7')]:
        a,b = rx*ratio, ry*ratio
        d.ellipse((x-a,y-b,x+a,y+b), color)


def _wing_roundel(d, project):
    # Centro sobre la cuerda real. Cada cara tiene su propia escala de UV
    # en X y Z, de modo que el círculo de un metro ocupa una elipse en el PNG.
    z, radius = 2.78, .50
    x = chord_x(z, .5)
    u,v = project(x,z)
    _roundel(d, (u,v), project(x+radius,z)[0]-u, project(x,z+radius)[1]-v)


def _markings(out, codes, filename):
    # UV superior en el original, inferior en la instancia del numeral.
    decal = Image.new('RGBA', (512, 256))
    d = ImageDraw.Draw(decal)
    font = ImageFont.truetype(str(FONT), 122)
    for i, code in enumerate(codes):
        v = 64+i*128
        d.text((256, v), code, font=font, anchor='mm', fill='#131a1c', stroke_width=2)
        for x in (187, 291, 355):
            d.line((x,v-50,x,v+53), (0,0,0,0), 4)
    decal.save(out/filename)


def paint(out):
    rng = np.random.default_rng(215)
    skin = Image.new('RGB', (SIZE, SIZE), '#555747')
    green, brown = (72, 82, 55), (118, 91, 62)
    belly = '#b6bdb8'
    skin.paste(_paint(rng, SIZE, 870, green, brown), (0,0))
    d = ImageDraw.Draw(skin, 'RGBA')
    # Registrar sólo el relieve físico. El camuflaje y las insignias son
    # pintura, sus contornos no deben proyectar una ranura en las normales.
    heights = Image.new('L', skin.size, 128)
    relief = ImageDraw.Draw(heights)
    line = partial(_line, d, relief)
    hatch = partial(_hatch, d, relief)
    finish = Image.new('L', skin.size, 123)
    roughness = ImageDraw.Draw(finish)
    for s in (-1,1):
        # Panza gris, bordes de pintura irregulares. El costado de babor se
        # dibuja invertido porque se lee desde el lado opuesto del atlas.
        edge = [(x, 435 + s*(257+9*sin(x/121)+5*cos(x/53))) for x in range(0,2051,5)]
        belly_area = edge + [(2048,435+s*440),(0,435+s*440)]
        d.polygon(belly_area, belly)
        roughness.polygon(belly_area, 139)
        for a in (.73, 1.2, 1.77, 2.08, 2.65, 2.99):
            line([body(-5.28,s*a),body(5.6,s*a)])
        # Frenos de aire, tapas circulares, ranuras de ventilación.
        for x, a, w, h in [(-3.28,1.67,138,64),(-2.31,1.47,84,59),(-1.68,1.5,70,58),
                             (-4.88,1.6,70,38),(.15,.6,109,46),(3.6,1.6,93,48),
                             (4.2,1.6,80,42),(-.2,2.83,112,67),(1.7,2.82,166,67)]:
            u,v = body(x,s*a)
            hatch((u,v-h/2),(w,h))
        for x, a in [(-.65,1.16),(.55,1.72),(-3.66,1.5),(4.65,1.25),(3.05,1.67)]:
            u,v = body(x,s*a)
            d.ellipse((u-11,v-11,u+11,v+11), outline='#373b31', width=2)
            d.ellipse((u-8,v-8,u+8,v+8), outline=(215,211,183,87))
            relief.ellipse((u-11,v-11,u+11,v+11), outline=61, width=2)
            relief.ellipse((u-8,v-8,u+8,v+8), fill=138)
        for j in range(7):
            u,v = body(-2.28+.058*j,1.48*s)
            line([(u,v-14),(u+4,v+14)],4,(29,29,21,214))
        _roundel(d, body(-3.81, 1.42*s), 50, 50)
        # Escudo del Grupo 5, triángulo de precaución y flecha de rescate.
        u,v = body(4.17,1.45*s)
        d.polygon([(u+x*s,v+y*s) for x,y in [(-34,30),(-29,-36),(29,-36),(34,30),(0,44)]], '#242523')
        d.polygon([(u+x*s,v+y*s) for x,y in [(-30,20),(-26,-33),(26,-33),(30,20),(0,37)]], '#e4b22f')
        d.polygon([(u+x*s,v+y*s) for x,y in [(-25,11),(-9,-7),(18,-30),(7,0),(22,12)]], '#e2ded2')
        d.line((u-29,v+23*s,u+29,v+23*s),'#202322',6)
        u,v = body(2.48,1.07*s)
        d.polygon([(u-29,v-15*s),(u+29,v-15*s),(u,v+30*s)], '#be4138')
        d.line((u-18,v-8*s,u+18,v-8*s),'#f5efcf',3)
        d.polygon([(u+s*x,v+s*y) for x,y in [(-47,80),(1,47),(-5,41),(23,38),(6,61),(3,55),(-43,89)]], '#e9ba37')
        # Tomas, alas superiores y sus bisagras.
        f = 285*(s>0)
        skin.paste(_paint(rng,421,272,green,brown,1.8), (1623,876+f))
        for x in (.48,1.32,1.79):
            line([inlet(s,x,-pi),inlet(s,x,pi)])
        for a in (-1.2,-.5,.45,1.3):
            line([inlet(s,-.8,a),inlet(s,2.1,a)])
        u,v = inlet(s,1.13,0)
        hatch((u,v-15),(53,30))
        base = 804*(s>0)
        skin.paste(_paint(rng,800,609,green,brown,seed=1.4*s),(base+4,875))
        # Refuerzo y banda antideslizante en la raíz.
        walkway = [wing(s,x,z) for x,z in [(-2.25,.58),(.98,.58),(.73,1.17),(-1.76,1.17)]]
        d.polygon(walkway, '#373b34')
        roughness.polygon(walkway, 223)
        for z in [.58,1.16,1.68,2.21,2.68,3.26,3.66,4.02]:
            line([wing(s,-2.68,z),wing(s,2.32,z)], 2)
        for u in (.19,.24,.49,.71,.87):
            line([wing(s,chord_x(z,u),z) for z in [.55,1.7,2.65,3.5,3.95,4.09,4.19]], 2)
        for z in [1.57,2.48,3.42]:
            u,v = wing(s,-1.39,z)
            hatch((u,v),(42,27),3)
        for z in (1.31, 2.56, 3.9):
            d.text(wing(s,-2.22,z),'NO PISAR',font=ImageFont.truetype(str(FONT),10),fill='#20241e')
        _wing_roundel(d, lambda x,z: wing(s,x,z))
    # Revestimiento del fuselaje, hiladas de remaches y panel antirreflejo.
    for x in [-5.06,-4.65,-4.12,-3.35,-2.39,-1.77,-1.18,-.57,.10,.79,1.42,2.30,2.97,3.54,4.13,4.81,5.47]:
        a,b = body(x,-pi),body(x,pi)
        line([a,b],2)
        for y in range(24,850,8):
            d.point((a[0]+4,y), (10,12,13,190))
            d.point((a[0]+5,y), (229,210,186,120))
            relief.point((a[0]+4,y), 202)
    antiglare = [body(3.87,-.68),body(5.50,-.27),body(5.60,0),body(5.50,.27),body(3.87,.68)]
    d.polygon(antiglare,'#30332e')
    roughness.polygon(antiglare, 216)
    # Deriva y estabilizadores.
    skin.paste(_paint(rng, 1065, 355, brown,green,1.7), (0,1490))
    line([fin(-4.77,.62),fin(-4.56,2.85)], 3)
    for h in [1.1,1.3,1.66,2.13,2.42,2.74]:
        line([fin(-5.44,h),fin(-1.26,h)])
    u,v = fin(-4.02,1.95)
    for i,col in enumerate(['#6da6c5','#e5e6d7','#6da6c5']):
        d.rectangle((u-39,v-25+i*17,u+39,v-9+i*17),col)
    d.ellipse((u-5,v-5,u+5,v+5),'#e5b542')
    for z in [.31,.87,1.48,1.95]:
        line([tail(-5.61,z),tail(-2.7,z)])
    line([tail(-4.74,0),tail(-5.30,2.05)], 3)
    # Depósitos externos y reverso del ala.
    d.rectangle((1072,1450,2047,1841),'#aeb6b1')
    roughness.rectangle((1072,1450,2047,1841), 109)
    for x in (-2.33,-1.62,-.91,-.32,.37,1.28,2.06):
        line([tank(x,-pi),tank(x,pi)],2)
    for a in (-.75, .75, 2.40,-2.40):
        line([tank(-2.64,a),tank(2.67,a)],2)
    d.rectangle((0,1847,340,2047),belly)
    roughness.rectangle((0,1847,340,2047), 139)
    for z in (1.22,2.34,3.53):
        line([underside(-2.6,z),underside(2.15,z)])
    _wing_roundel(d, underside)
    # Piezas sobre el fuselaje en la franja libre al pie del atlas. Una
    # semilla aparte conserva el patrón de desgaste ya pintado en las alas.
    fairings = _paint(np.random.default_rng(207), 1040, 201, green, brown, seed=3.8)
    skin.paste(fairings, (353,1847))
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
    _normal_map(surface, out)
    _weather(skin, surface, np.asarray(finish,dtype='f'), rng, out)
    _markings(out, ['C-215','C-212'], 'a4b_matriculas.png')
    _markings(out, ['C-225','C-240'], 'a4b_numerales.png')


def _normal_map(surface, out):
    # Canal verde hacia arriba. Una junta fina y la leve curvatura de la
    # chapa alrededor de ella se leen a distintas distancias de la cámara.
    profile = .86 * gaussian_filter(surface, .68) + 1.65 * gaussian_filter(surface, 3.)
    dy,dx = np.gradient(profile)
    normal = np.stack((-dx,dy,np.ones_like(dx)), axis=2)
    normal /= np.linalg.norm(normal, axis=2, keepdims=True)
    Image.fromarray(np.rint(127.5 * (normal+1)).astype('uint8')).save(out/'a4b_normal.png')


def _weather(skin, surface, finish, rng, out):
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
    worn = np.zeros((h,w),'f')
    z = (y-857)/141
    for side in [-1,1]:
        leading = wing(side, 2.28-.83*z,z)[0]
        exposed = (abs(x-leading)<10) & (z>.77) & (z<4.17)
        worn[exposed & (grain+drag>.87)] = .74
    a += (grime + 4*grain + 2.9*drag - 41*oil - 11*soot)[:,:,None]
    a = a*(1-worn[:,:,None]) + worn[:,:,None]*184
    # La pintura y el hollín son dieléctricos. Sólo el aluminio expuesto
    # por el desgaste responde como metal. El aceite pule y el hollín apaga.
    rough = np.clip(finish + grime + 4*grain + 37*seams + 49*soot - 56*oil - 47*worn, 59, 243)
    metal = np.where(worn > 0., 255., 0.).astype('f')
    # La oclusión también queda en el albedo para la luz directa de la escena.
    Image.fromarray(np.clip(a * (.34+.66*occlusion[:,:,None]),0,255).astype('uint8')).save(out/'a4b_pintura.png')
    Image.fromarray(np.stack((255*occlusion,rough,metal),axis=2).astype('uint8')).save(out/'a4b_orm.png')
