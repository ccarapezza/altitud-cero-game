"""Despliegue UV y mapas de la cisterna. +X hacia el radomo, +Z a estribor.

Todas las funciones de proyección devuelven píxeles del atlas de 2048.
Las usan tanto la malla como la pintura, incluido el corte de la deriva.
"""
from functools import partial
from math import pi, sin, cos

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter

from skyhawk_paint import SIZE, _line, _hatch, _rivets, _noise, _normal_map, _roundel, _margins
from etendard_paint import letters, paste

MAPS = ['kc130_'+suffix+'.png' for suffix in ('pintura', 'orm', 'matriculas', 'normal')]
# Estaciones de cada plano. Distancia, fuga, ataque, altura, semiespesor.
WING = [(0,-2.47,3.47,1.74,.59), (2.05,-2.47,3.47,1.74,.59),
        (4.46,-2.47,3.47,1.74,.58), (7,-2.47,3.47,1.74,.55),
        (10.08,-2.32,3.36,1.76,.49), (14.65,-2.04,2.785,1.86,.35),
        (16.3,-1.93,2.59,1.89,.30), (19.76,-1.685,2.09,2.02,.20),
        (20.06,-1.641,2.02,2.025,.17), (20.20,-1.54,1.89,2.025,.107)]
TAIL = [(0,-15.22,-10.82,2.16,.28), (2.2,-15.52,-11.44,2.25,.27),
        (4.3,-15.8,-12.02,2.36,.235), (7.86,-16.04,-12.97,2.54,.15),
        (8.06,-16.01,-13.08,2.55,.122), (8.14,-15.89,-13.22,2.55,.085)]
FIN = [(1.57,-14.95,-5.10,0,.34), (2.20,-15.09,-7.63,0,.36),
       (2.70,-15.18,-9.39,0,.39), (3.24,-15.34,-10.47,0,.37),
       (4.16,-15.55,-11.11,0,.34), (6.25,-16.05,-12.38,0,.25),
       (7.95,-16.43,-13.34,0,.185), (8.24,-16.46,-13.53,0,.165),
       (8.39,-16.36,-13.69,0,.139), (8.44,-16.18,-13.95,0,.105)]


def body(x, angle):
    return 1160+70*x, 372+112*angle


def wing(x, z, side):
    # Las dos caras superiores tienen marcas y desgaste independientes.
    return 22+54*z, (765 if side<0 else 1120 if side>0 else 1474)+54*(3.47-x)


def tail(x, z, lower):
    return 24+55*z+485*lower, 1834+36*(-10.82-x)


def fin(x, y):
    return 1149+72*(x+16.46), 758+70*(8.44-y)


def motor(x, a, outer):
    return 1153+58*(x+2)+451*outer, 1422+45*a


def tank(x, a):
    return 1150+45*(x+4.55), 1704+34*a


def fairing(x, a):
    return 1590+49*(x+4.93), 1704+34*a


def pod(x, a):
    return 1046+59*(x+3.7), 1932+30*a


def radar(x, a):
    return 1759+80*a, 1841+99*(x-11.94)


def chord(sections, d, u):
    dist, rear, front = np.array(sections).T[:3]
    a, b = np.interp(d,dist,rear), np.interp(d,dist,front)
    return a+(b-a)*u


PAPER = '#e3ddc7'
INK = '#28312f'
RED = '#a4422c'
ALUMINUM = '#919894'
YELLOW = '#d5a449'


def camouflage(skin):
    # Valores de taller, sin sombras de iluminación. Los campos cambian en
    # metros, de modo que el tamaño de las manchas no dependa de la isla.
    olive = np.array([80,91,70],'f')
    forest = np.array([42,59,49],'f')
    earth = np.array([138,111,87],'f')
    gray = np.array([164,172,168],'f')
    rubber = np.array([40,44,45],'f')

    def mix(a,b,t):
        f = np.clip(t,0,1)[...,None]
        return a+(b-a)*f*f*(3.-2.*f)

    def field(x,t):
        X = x-.69*np.sin(1.11*t+.37*x)-.33*np.sin(2.18*t-.8*x)
        T = t+.91*np.cos(.89*x-.13*t)+.14*np.sin(2.5*x+.5*t)
        a = np.cos(.677*X+.397*T)+.67*np.sin(.52*T-.301*X)+.16*np.sin(2*T+.34*X)
        b = np.cos(.411*X-.785*T+1.9)+.73*np.cos(.84*X+.41*T+.11)+.16*np.cos(.54*X+1.85*T)
        return mix(mix(olive,forest,.5+4.6*(a-.12)),earth,.5+5.5*(b-.62))

    def cover(project, xlim, ylim, color):
        # Invertir la proyección afín, incluidas las islas rotadas 90°.
        origin = np.array(project(0,0))
        a,b = np.array([project(1,0),project(0,1)])-origin
        p,q = np.array([project(xlim[0],ylim[0]),project(xlim[1],ylim[1])])
        x0,y0 = np.floor(np.minimum(p,q)).astype(int)-4
        x1,y1 = np.ceil(np.maximum(p,q)).astype(int)+4
        u = (np.arange(x0,x1,dtype='f')[None,:]+.5-origin[0])
        v = (np.arange(y0,y1,dtype='f')[:,None]+.5-origin[1])
        pixels = color((u*a[0]+v*a[1])/a.dot(a),(u*b[0]+v*b[1])/b.dot(b))
        skin.paste(Image.fromarray(np.round(pixels).astype('uint8')),(x0,y0))

    def hull(x,a):
        # La separación ondulada del intradós sube hacia la rampa de carga.
        edge = 2.37+.037*np.sin(3.54*x)+.029*np.cos(6*x)+.12*np.tanh((x+7)*.8)
        paint = field(x,a*1.97)
        nose = mix(olive,forest,.5+4*np.sin((x-9.08)*1.24+abs(a)*.54-1.29))
        nose = mix(nose,earth,.5+10*(.82-abs(a-.23)-.094*(x-6.17)**2+.12*np.cos(2.7*abs(a)+x)))
        paint = mix(paint,nose,(x-4.7+1.16*np.sin(abs(a)*2.96+x*.4))*.68)
        return mix(paint,gray,.5+(abs(a)-edge)*29)

    cover(body,(-16.22,11.98),(-pi,pi),hull)
    for lower in (0,1):
        def aero(x,z):
            u = (x-chord(TAIL,z,0))/(chord(TAIL,z,1)-chord(TAIL,z,0))
            c = field(x,z+1.)
            if lower:
                c = mix(c,gray,np.minimum(u-.055,.929-u)*35)
            return mix(c,rubber,(u-.956)*62)
        cover(partial(tail,lower=lower),(-16.04,-10.82),(0,8.14),aero)
    for side in (-1,1,0):
        def plane(x,z):
            u = (x-chord(WING,z,0))/(chord(WING,z,1)-chord(WING,z,0))
            c = field(x,z*(side or 1))
            if not side:
                c = mix(c,gray,np.minimum(u-.044,.944-u)*45)
            return mix(c,rubber,(u-.944)*68*(z>2.45))
        cover(partial(wing,side=side),(-2.47,3.47),(0,20.2),plane)

    def rudder(x,y):
        c = field(x,1.82-y)
        return mix(c,rubber,(x-chord(FIN,y,1)+.176)*24*(y>3.05))
    cover(fin,(-16.46,-5.1),(1.57,8.44),rudder)
    for surface,extent,position,dip in [
            (partial(motor,outer=False),(-1.94,5.09),4.46,1.45),
            (partial(motor,outer=True),(-1.94,5.09),10.08,1.46),
            (tank,(-4.55,4.32),7.21,1.38), (pod,(-3.70,2.54),14.65,1.615),
            (fairing,(-4.93,3.7),3.5,1.94)]:
        def cylinder(x,a):
            c = field(x,position+.75*np.sin(a))
            c = mix(c,gray,.5+(abs(a)-dip+.132*np.cos(x*2.4)-.07*np.sin(4*x))*23)
            if surface in (tank,pod):
                c = mix(c,gray*.87,1.05-np.minimum(x-extent[0],extent[1]-x)*1.48)
            return c
        cover(surface,extent,(-pi,pi),cylinder)
    cover(radar,(11.98,13.56),(-pi,pi),lambda x,a:mix(rubber,INK_RGB,(abs(a)-2.4+x*0.)*.78))


INK_RGB = np.array([27,31,37],'f')


def markings(out):
    # Dos filas con el mismo rectángulo útil. Esquinas cortadas y trazos
    # uniformes para no perder los caracteres al reducir la matrícula.
    strokes = {
        'T': [[(1,4),(65,4)],[(33,4),(33,98)]],
        'C': [[(61,27),(61,15),(50,4),(16,4),(5,15),(5,85),(16,96),(50,96),(61,85),(61,73)]],
        '-': [[(7,50),(56,50)]],
        '7': [[(3,4),(61,4),(61,13),(20,94),(20,100)]],
        '0': [[(15,4),(51,4),(61,14),(61,86),(51,96),(15,96),(5,86),(5,14),(15,4),(24,4)]],
        '6': [[(60,23),(60,14),(50,4),(16,4),(5,15),(5,85),(16,96),(50,96),(61,85),
               (61,57),(50,46),(16,46),(5,54)]],
        '9': [[(5,76),(5,85),(16,96),(50,96),(61,85),(61,14),(51,4),(16,4),(5,15),
               (5,43),(16,54),(50,54),(61,46)]]}
    sheet = Image.new('RGBA',(2048,1024))
    d = ImageDraw.Draw(sheet)
    for i,text in enumerate(('TC-70','TC-69')):
        for j,c in enumerate(text):
            for line in strokes[c]:
                d.line([(96+j*394+4.42*x,64+i*512+3.88*y) for x,y in line],PAPER,57,joint='curve')
    sheet.resize((1024,512),Image.Resampling.LANCZOS).save(out/MAPS[2])


def badge():
    # Escudo simplificado de la I Brigada. Se pinta debajo del parabrisas.
    tile = Image.new('RGBA',(200,225))
    d = ImageDraw.Draw(tile)
    for ink,inset in [(PAPER,0),(INK,9),('#ce983b',16),('#688c9d',23)]:
        d.polygon([(20+inset,10+inset),(180-inset,10+inset),(197-inset,126),
                   (175-inset,174-inset),(100,216-inset),(25+inset,174-inset),(3+inset,126)],ink)
    d.polygon([(34,84),(101,129),(166,84),(146,149),(100,178),(54,149)],'#aa4431')
    d.polygon([(16,59),(79,79),(98,45),(115,78),(184,59),(118,113),(101,151),(80,110)],'#efe0a5')
    return tile.resize((43,39),Image.Resampling.LANCZOS)


def fuselage(im,d,relief,seam,hatch):
    for s in (-1,1):
        def at(x,a):
            return body(x,a*s)
        for a in (.295,.674,1.29,1.739,2.21,2.819):
            seam([at(-15.74,a),at(11.96,a)],color=(35,36,32,89))
        for x in [-15.54,-14.3,-13.06,-11.89,-10.75,-9.56,-8.18,-7.12,-6.21,-5.49,
                  -4.56,-3.54,-2.37,-1.26,-.17,1.08,2.21,3.24,4.20,5.23,6.91,7.86,
                  8.89,9.61,10.15,10.82,11.26,11.787,11.951]:
            seam([at(x,0),at(x,pi)],2 if x in (-9.56,-3.54,11.951) else 1)
            _rivets(d,relief,at(x+.048,0),at(x+.048,pi),5)
        # Topes y cierres, escotillas de inspección, rampa y puertas de tren.
        for x,a,w,h in [(-13.6,1.4,34,56),(-11.52,1.91,50,31),(-10.32,1.48,32,24),
                        (-9.11,.97,47,51),(-7.64,.46,42,29),(-6.81,1.68,56,39),
                        (-5.1,1.44,52,111),(-2.9,1.68,41,16),(2.89,.519,24,28),
                        (4.8,.413,43,32),(5.93,.14,49,24),(7.35,2.15,41,34),
                        (8.38,2.44,36,27),(9.41,2.204,28,19),(10.34,2.225,32,29)]:
            u,v=at(x,a)
            hatch((u-w/2,v-h/2),(w,h),min(8,h//4))
        outline = [at(-10.04,pi),at(-9.85,2.174),at(-9.11,1.968),at(-6.4,2.03),
                   at(-4.48,2.14),at(-3.64,2.334),at(-3.64,pi)]
        seam(outline,3)
        seam([at(-8.81,1.993),at(-8.69,pi)],3)
        seam([at(7.37,pi),at(7.37,2.828),at(7.56,2.776),at(9.71,2.776),at(9.85,pi)],2)
        for x in (-9.47,-8.14,-7.39,-6.32,-5.19,-4.36):
            u,v=at(x,2.31)
            d.rectangle((u-5,v-2,u+4,v+2),INK)
        # Advertencia del disco de la hélice, salida y escalera.
        d.line((at(5.49,1.217),at(5.49,2.47)),RED,6)
        u,v = at(6.237,1.997)
        d.rounded_rectangle((u-32,v-48,u+32,v+48),4,outline=YELLOW,width=4)
        hatch((u-29,v-45),(58,90),4)
        d.line((u+9,v-11*s,u+22,v-11*s),PAPER,3)
        d.line((u-26,v+37*s,u+26,v+37*s),INK,3)
        for x in (2.83,3.73,4.63):
            a,b=at(x,1.64)
            d.ellipse((a-15,b-12,a+15,b+12),outline='#aba88b',width=2)
        for x in (7.,7.17,7.34,7.51,7.68):
            u,v=at(x,1.91)
            d.line((u,v,u-2,v+11*s),INK,3)
            relief.line((u,v,u-2,v+11*s),55,3)
        # Letras orientadas hacia la cola a babor y a la proa a estribor.
        paste(im,at(5.755,.967),letters("FUERZA AEREA ARGENTINA",(445,22)),s<0)
        paste(im,at(5.625,1.149),letters("I BRIGADA AEREA",(124,9)),s<0)
        paste(im,at(8.11,1.458),badge(),s<0)
        _roundel(im,at(7.365,1.458),22,18)
        for x,a in [(10.92,2.11),(9.74,2.11),(8.,1.91),(7.04,2.27),(4.74,1.432),
                    (-5.8,1.521),(-9.91,1.66),(-11.2,1.92)]:
            u,v = at(x,a)
            d.line((u-6,v-2,u+6,v-2),PAPER,2)
            d.line((u-4,v+2,u+4,v+2),'#c2c2ae',1)
        u,v=at(9.72,1.563)
        d.polygon([(u-11,v-2),(u+4,v-2),(u+4,v-6),(u+13,v),(u+4,v+6),(u+4,v+2),(u-11,v+2)],YELLOW)
        for x in (9.293, 11.634):
            d.line((at(x,1.842),at(x,2.44)),RED,3)
    for x in [-3.06,4.91,8.362]:
        u,v=body(x,0)
        hatch((u-20,v-16),(40,32),9)
    for x in (12.065,12.238):
        seam([radar(x,-pi),radar(x,pi)])
    for i in range(-5,6):
        seam([radar(12.06,i*pi/6),radar(13.35,i*pi/6)],color=(11,13,16,83))


def planes(im,d,relief,seam,hatch):
    for spec,project in [(WING,partial(wing,side=-1)),(WING,partial(wing,side=1)),
                         (WING,partial(wing,side=0)),(TAIL,partial(tail,lower=False)),
                         (TAIL,partial(tail,lower=True)),(FIN,fin)]:
        z0,z1 = spec[0][0],spec[-1][0]
        stations = np.linspace(z0,z1,100)
        def at(z,u):
            return project(chord(spec,z,u),z)

        for u in (.055,.157,.267,.305,.462,.666,.804,.939):
            seam([at(z,u) for z in stations],3 if u==.267 else 1)
            if u in (.267,.804):
                for a,b in zip(spec,spec[1:]):
                    _rivets(d,relief,at(a[0],u+.018),at(b[0],u+.018),6)
        spacing = .85 if spec is FIN else 1.228
        for z in np.arange(z0+.686,z1-.08,spacing):
            seam([at(z,0),at(z,1)])
            _rivets(d,relief,at(z+.06,.06),at(z+.06,.939),5)
        for z in np.linspace(z0+.75,z1-.6,9 if spec is WING else 4):
            x,y=at(z,.267)
            d.rectangle((x-4,y-3,x+4,y+3),fill=INK)
            relief.rectangle((x-4,y-3,x+4,y+3),fill=57,outline=167)
        if spec is FIN:
            for z in (3.26,4.69,6.29,7.76):
                seam([at(z,.024),at(z,.267)],2)
            hatch(at(4.274,.41),(58,38))
            hatch(at(5.41,.354),(24,17))
            # Paño de la bandera sobre la deriva, separado de la bisagra.
            x,y=at(6.012,.537)
            for i,c in enumerate(('#72b3cb',PAPER,'#72b3cb')):
                d.rectangle((x-33,y-22+14*i,x+33,y-8+14*i),c)
            d.ellipse((x-5,y-6,x+5,y+4),fill='#e8b444')
            a,b=at(8.206,.1)
            d.rectangle((a-25,b-27,a+18,b+6),'#242e31')
        if spec is TAIL:
            for z in (1.56,4.68,6.33):
                seam([at(z,0),at(z,.267)],2)
                hatch(at(z,.49),(22,13),3)
        if spec is not WING:
            continue
        lower = project.keywords['side']==0
        for z in (2.18,4.49,7.13,10.833,12.16,14.35,16.71,19.63):
            seam([at(z,0),at(z,.267)],2)
        for z in (2.61,3.553,5.98,7.17,8.28,9.15,11.44,12.86,13.56,14.708,18.22,19.127):
            x,y=at(z,.434)
            hatch((x-11,y-10),(22,19),6)
            if not lower:
                x,y=at(z,.671)
                d.ellipse((x-5,y-5,x+5,y+5),fill=RED,outline=INK,width=2)
                relief.ellipse((x-5,y-5,x+5,y+5),fill=147,outline=52)
        if not lower:
            for u in (.323,.757):
                d.line([at(z,u) for z in np.linspace(1.35,14.74,60)],INK,3)
            for z in (1.95,5.39,9.496,11.817,14.675):
                d.line([at(z,.323),at(z,.757)],INK,3)
            for z in np.arange(1.77,14.44,.443):
                d.line([at(z,.307),at(z+.121,.307)],'#c0bc94',2)
        # En cada ala la escarapela se centra en la cuerda útil.
        _roundel(im,at(16.721,.521),58,58)
        for z in (19.33,19.62):
            seam([at(z,0),at(z,1)],2)


def fittings(im,d,relief,seam,hatch):
    for project,x0,x1,cuts in [
            (partial(motor,outer=False),-1.94,5.09,[-1.13,-.5,.39,1.32,2.41,3.4,4.05,4.61,4.944]),
            (partial(motor,outer=True),-1.94,5.09,[-1.13,-.5,.39,1.32,2.41,3.4,4.05,4.61,4.944]),
            (fairing,-4.93,3.7,[-4.19,-3.27,-2.77,-1.77,-.88,.13,1.08,2.14,3.18]),
            (tank,-4.55,4.32,[-3.79,-2.83,-1.97,-1.58,-1.32,-.17,.99,1.41,1.67,2.75,3.669]),
            (pod,-3.70,2.54,[-3.51,-2.86,-2.02,-1.54,-.92,-.11,.84,1.44,2.16])]:
        for i,x in enumerate(cuts):
            seam([project(x,-pi),project(x,pi)],2 if i%3==0 else 1)
            _rivets(d,relief,project(x+.076,-pi),project(x+.076,pi),5)
        for s in [-1,1]:
            for a in [1.02,1.81,2.612]:
                seam([project(x0,s*a),project(x1,s*a)])
            if project is tank:
                hatch(project(-1.2,1.37*s),(32,14),4)
                for x in (-1.59,1.594):
                    d.line([project(x,0),project(x,s*pi)],(41,42,39,136),7)
            elif project is pod:
                hatch(project(-2.65,1.57*s),(26,15),4)
                hatch(project(.004,1.4*s),(31,11),3)
                d.line([project(-3.39,0),project(-3.39,s*pi)],'#333a3c',7)
                d.line([project(-3.27,0),project(-3.27,s*pi)],YELLOW,2)
                d.line([project(1.30,0),project(1.30,s*pi)],RED,3)
            elif project is fairing:
                hatch(project(-2.47,1.48*s),(47,22))
                d.line([project(-2.739,2.515*s),project(.967,2.515*s)],INK,3)
            else:
                for i in range(7):
                    x,y=project(1.87+.079*i,1.057*s)
                    d.line((x,y,x-1,y+13*s),INK,2)
                    relief.line((x,y,x-1,y+13*s),32,2)
                hatch(project(.62,1.521*s),(27,21),4)
                hatch(project(2.71,1.217*s),(29,42),4)
                d.line([project(4.599,0),project(4.599,s*pi)],RED,3)
                d.line([project(4.982,0),project(4.982,s*pi)],'#424644',11)
        if project is fairing:
            d.line((project(.794,-pi),project(.794,pi)),RED,5)


def weather(im,surface,out,save):
    rng = np.random.default_rng(6970)
    h,w = surface.shape
    y,x = np.mgrid[:h,:w].astype('f')
    grain = _noise(rng,h,w,1,1)
    dust = _noise(rng,h,w,12,7)*1.94+_noise(rng,h,w,63,54)*3.26
    wing_area = (x<1127)&(y>734)
    streak = np.where(wing_area,_noise(rng,h,w,2,32),_noise(rng,h,w,30,2))
    seams = gaussian_filter(np.maximum(-surface,0),1.84)
    # Suciedad orientada en el sentido del flujo y sombra de las uniones.
    occlusion = np.zeros_like(grain)
    oil = np.zeros_like(grain)
    def patch(pos,rx,ry,amount,tail=False):
        u,v=pos
        dx,dy=x-u,y-v
        if tail:
            return amount*np.where(dx<0,np.exp(np.minimum(0,dx)/rx-(dy/(ry+.044*abs(dx)))**2),0)
        return amount*np.exp(-(dx/rx)**2-(dy/ry)**2)
    for s in (-1,1):
        occlusion += patch(body(.12,.76*s),222,33,.61)
        occlusion += patch(body(-.69,2.038*s),245,25,.53)
        occlusion += patch(body(-13.642,.931*s),133,29,.38)
        oil += patch(body(-4.218,2.123*s),107,7,.85,True)
        oil += patch(body(-7.65,1.94*s),122,5,.54,True)
        oil += patch(body(8.334,2.4*s),53,5,.65,True)
        oil += patch(fairing(-1.742,2.29*s),74,4,.7,True)
        oil += patch(pod(-2.44,1.729*s),35,4,.61,True)
    for project in (pod,tank):
        occlusion += patch(project(0,0),82,26,.54)
    for outer in [False,True]:
        occlusion += patch(motor(.051,0,outer),148,47,.62)
        for s in (-1,1):
            oil += patch(motor(2.4,s*1.32,outer),59,10,.72,True)
            oil += patch(motor(.93,s*2.352,outer),106,25,.84,True)
    for side in (-1,1,0):
        occlusion += patch(wing(.45,1.342,side),55,126,.52)
    for z in [4.46,10.08]:
        occlusion += patch(wing(1.,z,0),46,99,.69)
        oil += patch(wing(-1.93,z,0),39,85,1.21)
    for z in [7.21,14.65]:
        occlusion += patch(wing(.6,z,0),21,108,.77)
    occlusion += patch(fin(-12.11,2.081),205,43,.47)
    oil = np.clip(oil*(.97+.21*streak+.037*dust),0,1.37)
    # Desgaste localizado en registros, cantos de ataque y la rampa.
    edge = np.maximum(surface,0)*1.5
    z = (x-22)/54
    for top in [765,1120,1474]:
        front = top+54*(3.47-chord(WING,z,1))
        edge += ((z>=2.3)&(z<19.9)&(abs(y-front)<3))*.19
    wear = np.clip(edge*(.42*grain+.11*dust+.22*streak+.19),0,.81)
    ao = np.clip(1.-occlusion-.58*seams-.13*oil,.31,1)
    paint = np.asarray(im,dtype='f')+(dust+grain*2.3+streak*2.1-35*oil-12*seams)[:,:,None]
    paint = (paint*(1.-wear[:,:,None])+158*wear[:,:,None])*(.66+.34*ao[:,:,None])
    rough = np.clip(148+1.84*dust+grain*3.6+streak*2.36+53*seams-31*oil-61*wear,64,246)
    # Radomo dieléctrico, más satinado que la pintura.
    r = (x>1494)&(y>1821)
    rough[r] *= .824
    wear[r] = 0
    save(paint.clip(0,255).astype('uint8'),out/MAPS[0])
    save(np.stack((ao*255,rough,wear*255),axis=2).astype('uint8'),out/MAPS[1])


def paint(out,plane):
    # 13 islas. Las góndolas, los depósitos y el intradós se reutilizan.
    save = _margins(plane,13)
    im = Image.new('RGB',(SIZE,SIZE),'#515d4e')
    camouflage(im)
    heights = Image.new('L',im.size,128)
    d = ImageDraw.Draw(im,'RGBA')
    relief = ImageDraw.Draw(heights)
    for draw in (fuselage,planes,fittings):
        draw(im,d,relief,partial(_line,d,relief),partial(_hatch,d,relief))
    front = (np.asarray(heights,dtype='f')-128.)/128.
    _normal_map(front,out,save,MAPS[3])
    weather(im,front,out,save)
    markings(out)
