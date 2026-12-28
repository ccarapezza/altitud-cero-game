"""Plantillas de Aviación Naval. +X apunta al morro, +Z a estribor.
La escala de las islas proyectadas está en píxeles por metro.
"""
from math import cos, sin, pi
from functools import partial
from types import SimpleNamespace
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter
from skyhawk_paint import SIZE, FONT, _line, _hatch, _rivets, _noise, _margins, _normal_map

NAVAL, WHITE, PAPER = '#505e70', '#d2d6d5', '#ebecdf'
TILES = {'code':(12,12,994,176), 'nose':(12,214,297,218),
         'wing':(354,214,258,202), 'serial':(640,218,375,216),
         'fold':(48,445,147,56), 'warning':(342,449,600,48)}


def body(x,a):
    return 1025+153*x,354+104*a


def inlet(x,a):
    return 1298+165*x,1860-82*a


def wing(x,z,lower=False):
    return 741+143*x+1024*lower,650+139*z


def wing_x(z,u):
    front = 2.384-1.1*z-.243*max(0,(z-4.58)/.22)**2
    back = -2.49-.627*max(0,z-1.28)-.17*max(0,1.28-z)+.107*max(0,(z-4.68)/.12)**2
    return back+(front-back)*u


def tail(x,z,lower=False):
    return 1800+143*x+620*lower,1370+143*z


def tail_x(z,u):
    front = -4.149-1.09*z-.163*max(0,(z-1.54)/.255)**2
    back = -6.092-.617*z+.092*max(0,(z-1.676)/.119)**2
    return back+(front-back)*u


def fin(x,y):
    return 997+135*x,1770-150*y


def fin_x(y,u):
    front = np.interp(y,[.288,.53,.688,1.87,2.24,2.42,2.5],[-2.13,-2.25,-2.61,-5.109,-5.9,-6.29,-6.612])
    hinge = -5.556-.648*(y-1.12)
    back = np.interp(y,[.288,.53,.76,1.04,1.12,2.5],[-5.877,-5.901,-6.22,-6.336,-6.246,-7.15])
    return np.interp(u,[0,.263,1],[back,hinge,front])


def tank(x,a):
    return 417+141*x,1896+36*a


def missile(x,a):
    return 1103+120*x,1900+28*a


def letters(text, size, colour=PAPER):
    font = ImageFont.truetype(str(FONT),187)
    x,y,r,b = font.getbbox(text)
    label = Image.new('RGBA',(r-x+8,b-y+8))
    ImageDraw.Draw(label).text((4-x,4-y),text,font=font,fill=colour)
    return label.resize(size,Image.Resampling.LANCZOS)


def paste(skin,center,label,reverse=False):
    if reverse:
        label = label.transpose(Image.Transpose.ROTATE_180)
    x,y = center
    skin.paste(label,(round(x-label.width/2),round(y-label.height/2)),label)


def codes(out):
    # Cifras rectas con las cuatro esquinas recortadas, como en el 3-A-202.
    glyphs = {
        '3':[[(6,19),(16,7),(50,7),(61,18),(61,37),(50,47),(24,47)],
             [(50,47),(61,58),(61,82),(50,93),(16,93),(6,83)]],
        'A':[[(6,99),(30,6),(37,6),(61,99)],[(15,66),(53,66)]],
        '-':[[(7,48),(59,48)]],
        '2':[[(6,24),(6,18),(17,7),(50,7),(61,18),(61,36),(6,84),(6,93),(66,93)]],
        '0':[[(6,19),(17,7),(50,7),(61,19),(61,81),(50,93),(17,93),(6,81),(6,19),(17,7)]],
    }
    atlas = Image.new('RGBA',(2048,2048))
    d = ImageDraw.Draw(atlas)
    for i,code in enumerate(['02','03']):
        for tile,text in [('code','3-A-2'+code),('nose',code),('wing',code)]:
            x,y,w,h = TILES[tile]
            k = (w-12)/len(text)
            for n,char in enumerate(text):
                for path in glyphs[char]:
                    points = [(2*(x+6+k*(n+(a+12)/91)),2*(y+i*512+6+b*(h-12)/100)) for a,b in path]
                    d.line(points,fill=PAPER,width=round(h*.252),joint='curve')
        x,y,w,h = TILES['serial']
        for offset,text,size in [(58,'075'+code[-1],(402,153)),(157,'ARA  25 DE MAYO',(719,87))]:
            paste(atlas,(2*(x+w/2),2*(y+offset+i*512)),letters(text,size))
        for tile,text,ink in [('fold','2'+code,'#242930'),('warning','DANGER  ASPIRATION',PAPER)]:
            x,y,w,h = TILES[tile]
            paste(atlas,(2*(x+w/2),2*(y+h/2+i*512)),letters(text,(2*w-4,2*h-4),ink))
    atlas.resize((1024,1024),Image.Resampling.LANCZOS).save(out/'sue_matriculas.png')


def anchor(ink=PAPER):
    im = Image.new('RGBA',(380,380))
    d = ImageDraw.Draw(im)
    d.line((192,65,192,339),ink,26)
    d.ellipse((161,12,223,74),outline=ink,width=18)
    d.line((99,103,285,103),ink,24)
    d.arc((27,56,355,348),3,177,fill=ink,width=25)
    for s in (-1,1):
        d.polygon([(192+s*x,y) for x,y in [(157,157),(110,244),(183,226)]],ink)
    d.polygon([(159,342),(225,342),(192,374)],ink)
    return im.transpose(Image.Transpose.ROTATE_270).resize((138,136),Image.Resampling.LANCZOS)


def insignia():
    # Gavilán con la clava de la Segunda Escuadrilla. Vista de babor.
    im = Image.new('RGBA',(280,280))
    d = ImageDraw.Draw(im)
    d.ellipse((4,4,276,276),fill='#dddbcb',outline='#151e25',width=6)
    d.ellipse((12,12,268,268),fill='#a7312b')
    d.polygon([(29,60),(136,94),(191,53),(230,73),(169,127),(189,213),(96,199),(73,124)],'#253925')
    d.polygon([(97,149),(21,93),(48,75),(108,110),(132,87),(174,95),(189,137),(224,214),(135,203)],'#141e24')
    d.polygon([(68,98),(139,134),(172,114),(159,164),(207,199),(126,193)],'#688361')
    d.polygon([(126,96),(166,96),(176,80),(166,113),(134,108)],PAPER)
    d.polygon([(132,105),(107,129),(113,96)],'#d49c35')
    d.line([(174,169),(230,102)],'#13161a',10)
    d.line([(225,112),(254,60)],'#12171a',23)
    return im.resize((43,80),Image.Resampling.LANCZOS)


def skin_detail(im,d,relief,seam,hatch):
    # Separación del gris azulado y el vientre claro. Sigue la sección,
    # no una línea plana sobre la imagen de perfil.
    for s in [-1,1]:
        edge = [body(x,s*a) for x,a in [(-6.18,2.32),(-4.84,2.13),(-1.12,2.07),
                                        (2.51,2.17),(3.52,2.31),(6.47,2.5)]]
        d.polygon(edge+[body(6.5,s*pi),body(-6.2,s*pi)],WHITE)
        for a in [.482,.952,1.775,2.45,2.91]:
            seam([body(-5.924,a*s),body(6.42,a*s)])
        for x in [-5.906,-5.23,-4.166,-3.593,-2.799,-2.004,-1.764,-.24,.64,1.28,1.93,2.8,3.41,3.9,4.654,5.246,5.67,6.29]:
            seam([body(x,0),body(x,s*pi)],2 if x in [-2.004,3.41,5.246] else 1)
            _rivets(d,relief,body(x+.028,.02*s),body(x+.028,pi*s),6)
        for x,a,w,h in [(-5.37,1.45,.28,.24),(-4.97,.62,.488,.47),(-4.1,.67,.315,.36),
                        (-3.43,.608,.443,.29),(-2.81,1.23,.364,.33),(-2.216,1.23,.26,.34),
                        (-1.758,.49,.66,.428),(-.954,.645,.27,.29),(.04,.64,.434,.36),
                        (.92,.859,.424,.741),(.988,1.814,.225,.303),(1.915,2.74,.668,.45),
                        (-1.45,2.534,.652,.324),(4.246,2.483,.415,.571),(5.48,.545,.575,.314),
                        (4.975,1.943,.22,.24),(5.912,2.631,.42,.34),(-.465,2.575,.128,.16)]:
            hatch(body(x,s*a-h*.5),(w*153,h*104),5)
        for x,a in [(-5.743,.809),(-2.449,.723),(1.82,.556),(2.213,.74),(-2.607,2.314),(-4.23,2.57)]:
            for i in range(9):
                v,w = body(x+i*.031,s*a)
                d.line([(v,w),(v+3,w+s*16)],(14,19,23,211),2)
                relief.line([(v,w),(v+3,w+s*16)],39,2)
        # Puertas del tren y bandas de pisada.
        for x,x2,a in [(3.128,5.209,2.71),(-1.91,-.381,2.408)]:
            seam([body(x,s*pi),body(x,s*(a+.14)),body(x+.154,s*a),body(x2,s*a),body(x2,s*pi)],2)
        paste(im,body(-3.635,s*1.498),letters('ARMADA',(239,46)),s<0)
        x,y = body(4.021,s*1.46)
        tri = [(x-19,y-27*s),(x+19,y-27*s),(x,y+29*s)]
        d.polygon(tri,'#ad3431')
        d.line(tri+[tri[0]],PAPER,3)
        for x0 in [4.424,5.383]:
            x,y = body(x0,s*1.214)
            d.line([(x-9,y),(x+9,y)],'#c49a47',2)
            d.polygon([(x-8,y),(x+1,y-5),(x+1,y+5)],'#cc9e49')
        for x0 in [4.45,5.39,.643,-1.62,-2.573,-5.222]:
            x,y = body(x0,s*1.652)
            d.line([(x-8,y),(x+8,y)],'#acb3b4',2)
            d.line([(x-6,y+4),(x+4,y+4)],'#9ba2a7',1)
    paste(im,body(4.658,-1.452),insignia())
    # Sobre la sonda plegada, la línea longitudinal de apertura.
    for t in [-.199,.199]:
        seam([body(5.256,t),body(6.38,t)],2)
    # Conducto de entrada. El ángulo positivo mira hacia el lomo.
    d.rectangle((1450,1939,1930,2009),WHITE)
    for x in [1.38,1.998,2.926,3.487,3.589]:
        seam([inlet(x,-1.57),inlet(x,1.57)])
        _rivets(d,relief,inlet(x-.026,-1.57),inlet(x-.026,1.57),6)
    for a in [-.963,-.35,.65,1.24]:
        seam([inlet(1.05,a),inlet(3.63,a)])
    hatch(inlet(1.599,.783),(51,55))
    x,y = inlet(2.209,.292)
    d.rectangle((x,y,x+36,y+34),outline='#b25541',width=2)
    d.line((x,y,x+36,y+34),'#b25541',2)
    d.line((x+36,y,x,y+34),'#b25541',2)
    d.rectangle((*inlet(3.008,.518),*inlet(3.52,.274)),outline='#a6b0b1')


def controls(im,d,relief,seam,hatch):
    for main,project,chord,lo,hi in [(True,wing,wing_x,.61,4.8),(False,tail,tail_x,.045,1.795)]:
        for lower in (False,True):
            def pos(z,u):
                return project(chord(z,u),z,lower)
            if lower:
                d.rectangle((1034,697,2047,1332) if main else (1367,1348,1930,1686),WHITE)
            spans = np.linspace(lo,hi,72)
            for u in [.057,.235,.438,.703,.852,.977]:
                seam([pos(z,u) for z in spans],2 if u in [.235,.852] else 1)
                if u==.235:
                    for a,b in zip(spans[::8],spans[8::8]):
                        _rivets(d,relief,pos(a,.25),pos(b,.25),6)
            folds = [1.,1.278,1.706,2.3,2.73,3.196,3.83,4.35,4.667] if main else [.24,.545,1.006,1.495,1.698]
            for z in folds:
                seam([pos(z,.004),pos(z,.997)],3 if z==3.83 else 1)
                _rivets(d,relief,pos(z+.027,.009),pos(z+.027,.991),6)
            if not main:
                continue
            for z in (1.07,1.95,2.97,3.514,4.04,4.555):
                seam([pos(z,0),pos(z,.235)],2)
            if lower:
                d.polygon([pos(z,.909) for z in spans]+[pos(z,1.) for z in spans[::-1]],NAVAL)
                d.polygon([pos(z,.142) for z in spans]+[pos(z,0.) for z in spans[::-1]],NAVAL)
                hatch(pos(1.17,.266),(135,61))
                paste(im,pos(3.38,.535),anchor('#242930'))
            else:
                for z in (1.239,1.816,2.086,2.477,2.882,4.153,4.50):
                    x,y = pos(z,.667)
                    hatch((x-10,y-9),(20,18),6)
                paste(im,pos(3.44,.535),anchor())
                a,b = pos(1.26,.272),pos(2.75,.272)
                d.line([a,b],(36,44,52,142),12)
                for i in range(23):
                    x,y = np.asarray(a)+(np.asarray(b)-a)*i/23
                    d.line([(x-3,y-2),(x+4,y+3)],(175,177,170,92),2)
            for z in (1.38,2.063,2.815,3.315,4.131,4.485):
                hatch(pos(z,.764),(19,9),3)
            for z in (1.108,1.55,3.211,3.703,4.003,4.526):
                x,y = pos(z,.112)
                d.rectangle((x-4,y-3,x+5,y+3),fill='#393f43')
                relief.rectangle((x-4,y-3,x+5,y+3),outline=155,fill=50)
    # Timón celeste y blanco. La bisagra sigue la misma curva que la geometría.
    def point(y,u):
        return fin(fin_x(y,u),y)
    for a,b,c in [(1.12,1.58,'#559dcc'),(1.58,2.04,PAPER),(2.04,2.5,'#5aa6d4')]:
        d.polygon([point(a,0),point(a,.263),point(b,.263),point(b,0)],c)
    d.polygon([point(2.37,0),point(2.37,1),point(2.50,1),point(2.50,0)],'#619fc8')
    x,y = point(1.81,.1315)
    d.polygon([(x+(9 if i%2 else 15)*cos(i*pi/24),y+(9 if i%2 else 15)*sin(i*pi/24)) for i in range(48)],'#be8b38')
    d.ellipse((x-7,y-7,x+7,y+7),'#e4b144')
    for u in (.036,.263,.31,.585,.804,.947):
        seam([point(y,u) for y in np.linspace(.28,2.5,43)],3 if u==.263 else 1)
    for y in [.645,.903,1.107,1.29,1.942,2.256,2.384]:
        seam([point(y,0),point(y,1)])
        _rivets(d,relief,point(y-.025,.263),point(y-.025,.993),6)
    for y in [1.289,1.91,2.241]:
        x,v = point(y,.263)
        d.rectangle((x-4,v-6,x+8,v+6),'#343f49')
        relief.rectangle((x-4,v-6,x+8,v+6),outline=170,fill=55)
    hatch(point(.978,.68),(38,33))
    hatch(point(1.458,.542),(20,14))


def stores(im,d,relief,seam,hatch):
    d.rectangle((25,1904,798,2026),WHITE)
    d.rectangle((43,1777,782,1904),NAVAL)
    for x in [-2.,-1.466,-1.052,-.042,.604,1.53,2.092]:
        seam([tank(x,-pi),tank(x,pi)],2)
        _rivets(d,relief,tank(x+.034,-pi),tank(x+.034,pi),6)
    for a in [1.58,-1.58]:
        hatch(tank(-.65,a-.195),(49,17))
    d.rectangle((794,1794,1416,2018),'#e1e1d8')
    for a,b,c in [(-2.4,-2.209,'#888c8a'),(.956,1.,'#d2a538'),(1.012,1.076,INK),
                  (1.40,1.648,INK),(1.68,2.38,'#92a4ad')]:
        d.rectangle((*missile(a,-pi),*missile(b,pi)),c)
    for x in [-2.215,-1.885,-1.302,-1.01,-.556,.051,.598,.893,1.315,1.694]:
        seam([missile(x,-pi),missile(x,pi)])
    for s in (-1,1):
        paste(im,missile(.206,1.54*s),letters('AM 39   EXOCET',(91,12),INK),s<0)


INK = '#282831'


def patina(im, surface, out, save):
    rng = np.random.default_rng(752)
    h,w = surface.shape
    y,x = np.mgrid[0:h,0:w].astype('f')
    grain = _noise(rng,h,w,1,1)
    spots = _noise(rng,h,w,24,13)*2.4 + _noise(rng,h,w,78,71)*3.7
    airflow = _noise(rng,h,w,53,2)
    seams = gaussian_filter(np.maximum(-surface,0),2.6)
    soot = np.clip((284-x+airflow*17)/198,0,1)*(y<690)
    oil = np.zeros_like(soot)
    for s in (-1,1):
        for pos in [body(-2.248,.782*s),body(.95,1.84*s),body(-4.094,2.586*s),
                    body(-1.371,2.498*s),body(4.56,2.941*s)]:
            u,v = pos
            dx = np.maximum(u-x,0)
            oil += (x<u)*np.exp(-dx/94-((y-v)/(9+.057*dx))**2)*np.clip(.47+.18*airflow,.1,1.)
    worn = np.zeros_like(oil)
    wear = .68*grain+.65*airflow+_noise(rng,h,w,6,3)
    for i in (False,True):
        z = (y-650)/139
        front = 741+1024*i+143*(2.384-1.1*z-.243*np.maximum(0,(z-4.58)/.22)**2)
        band = (z>.91)&(z<4.8)&(abs(x-front)<5)
        worn[band] = np.clip((wear[band]-.94)*.52,0,.77)
        for z in [1.279,1.883,2.731,3.456,3.83,4.303]:
            u,v = (round(c) for c in wing(wing_x(z,.235),z,i))
            oil[v-3:v+3,u-59:u] += np.outer([.07,.19,.32,.306,.128,.04],np.linspace(0,1,59))
    ao = np.clip(1-.44*seams-.36*soot-.25*oil,.38,1.)
    ao *= 1-.45*np.exp(-((y-748)/55)**2)*(y>690)*(y<1349)
    tone = np.asarray(im).astype('f')
    tone += (spots+grain*2.38+airflow*1.64-36*oil-11*soot-12*seams)[:,:,None]
    tone = (tone*(1-worn[:,:,None])+164*worn[:,:,None])*(.59+.41*ao[:,:,None])
    rough = np.clip(126+spots*1.53+grain*4.3+seams*57+soot*56-oil*43-worn*48,63,244)
    save(tone.clip(0,255).astype('uint8'),out/'sue_pintura.png')
    save(np.stack((255*ao,rough,255*worn),axis=2).astype('uint8'),out/'sue_orm.png')


def paint(out,plane,kit):
    save = _margins(SimpleNamespace(parts={**plane.parts,**kit.parts}),9)
    im = Image.new('RGB',(SIZE,SIZE),NAVAL)
    d = ImageDraw.Draw(im,'RGBA')
    heights = Image.new('L',im.size,128)
    relief = ImageDraw.Draw(heights)
    for painter in [skin_detail,controls,stores]:
        painter(im,d,relief,partial(_line,d,relief),partial(_hatch,d,relief))
    surface = (np.asarray(heights,dtype='f')-128.)/128.
    _normal_map(surface,out,save,'sue_normal.png')
    patina(im,surface,out,save)
    codes(out)
