"""Personal de tierra y sección de vuelo. Metros, frente +Z, manos a la altura de la carta.
python3 tools/personal.py. Proyecta UV sobre mallas, conserva los atlas de origen.
"""
from math import pi, sin, cos, exp, copysign
import numpy as np
from skyhawk import Jet, OUT, uv, _finish

IMAGES = ['../textures/personal.png', '../textures/equipo.png']
MATERIALS = {
    "Piel": _finish(.79, baseColorTexture=dict(index=0)),
    "Gabardina": _finish(.93, baseColorTexture=dict(index=1)),
    "Cuero": _finish(.52, baseColorTexture=dict(index=1)),
    "Detalles": _finish(.77),
    "Hebillas": _finish(.36, .72),
    "Fibra": _finish(.34),
    "Visor": _finish(.16)
}
# Centro de las facciones, pupilas, labios, ancho entre sienes y altura del mentón
# en píxeles de cada celda del atlas de 1254 x 1254.
LANDMARKS = [(323,260,423,345,538),(317,264,438,327,550),
             (323,264,429,327,535),(318,268,433,349,549)]
SKIN = ['97644d','a9775a','905b42','996a50']
BOOT = '211f1c'
METAL = 'a6997b'
DARK = '202427'
TAU = 2*pi


def clamp(a):
    return max(.016,min(.984,a))


def tile(cell,x,y):
    return ((cell % 2 + clamp(x))*uv.SIZE*.5, (cell//2 + clamp(y))*uv.SIZE*.5)


def rings(m, rows, paint, n=16, surface=None, color='ffffff', material='Detalles', start=-pi, end=pi):
    # Filas de abajo arriba (altura, radio x, radio z, centro z, centro x).
    def at(i,a):
        y,w,d,z,x=rows[i]
        p=(x+w*sin(a),y,z+d*cos(a))
        return surface(p,a,i) if surface else p
    tex = (lambda i,a: paint(at(i,a),a,i)) if paint else None
    m.patch(range(len(rows)),np.linspace(start,end,n+1),at,tex,color=color,material=material)


def oval(m, center, radii, color=DARK, n=12, paint=None, material='Detalles'):
    x,y,z=center
    w,h,d=radii
    rows=[(y+h*sin(a),w*cos(a),d*cos(a),z,x) for a in np.linspace(-1.51,1.51,9)]
    rings(m,rows,paint,n,color=color,material=material)


def head(m,k):
    cx, eyes, mouth, span, chin = LANDMARKS[k]
    jaw=[1.055,.96,.932,1.006][k]
    levels=[(-.074,.012,.059,.086),(-.068,.035,.034,.098),(-.059,.049,.010,.102),
            (-.047,.059,-.031,.099),(-.034,.064,-.056,.097),(-.027,.065,-.065,.097),
            (-.023,.066,-.073,.099),(-.020,.067,-.077,.098),(-.018,.067,-.079,.096),
            (-.015,.068,-.082,.1),(-.011,.069,-.085,.099),(-.003,.071,-.091,.097),
            (.004,.072,-.094,.098),(.010,.073,-.097,.1),(.018,.075,-.1,.098),
            (.032,.078,-.103,.097),(.046,.078,-.105,.093),(.054,.077,-.106,.092),
            (.063,.076,-.106,.096),(.071,.076,-.105,.101),(.086,.077,-.103,.101),
            (.106,.078,-.097,.095),(.123,.073,-.086,.087),(.14,.061,-.069,.069),
            (.154,.044,-.051,.046),(.162,.024,-.035,.023),(.166,.001,-.009,-.006)]
    rows=[(y, w*(jaw if y<0 else 1), (front-back)/2, (front+back)/2,0) for y,w,back,front in levels]
    def project(p,a,i):
        x,y,z=p
        # Las facciones siguen el volumen de la nariz y la inserción del maxilar.
        u = cx + x * span/.16
        v = np.interp(y,[-.074,-.018,.052,.166],[chin,mouth,eyes,5])
        if cos(a)<.12 and y<.109:
            u=cx+123*sin(a)
            v=329+22*cos(y*28)
        if cos(a)<-.12 and y>.028:
            u = 253+20*sin(a)
            v = 53+6*cos(y*28)
        return tile(k,u/627,v/627)
    def sculpt(p,a,i):
        x,y,z=p
        if cos(a)<=0:
            return p
        # Frente amplia, pómulos, cuencas y tabique. La boca tiene anillos propios.
        z+=.012*sin(a)**2*cos(a)
        z+=.016*exp(-(x/.010)**2-((y-.034)/.035)**2)
        z+=.012*exp(-(x/.012)**2-((y-.012)/.010)**2)
        z+=.009*exp(-((abs(x)-.013)/.007)**2-((y-.007)/.006)**2)
        z-=.005*exp(-((abs(x)-.032)/.018)**2-((y-.052)/.008)**2)
        z+=.004*exp(-((abs(x)-.039)/.016)**2-((y-.029)/.015)**2)
        return x,y,z
    angles=np.array([-pi,-2.8,-2.46,-2.13,-1.82,-1.59,-1.4,-1.21,-1.04,-.90,-.76,
                     -.645,-.53,-.425,-.32,-.236,-.168,-.102,-.052,0.])
    def at(i,a):
        y,w,d,z,x=rows[i]
        return sculpt((x+w*sin(a),y,z+d*cos(a)),a,i)
    m.part('Cabeza','Piel')
    m.patch(range(len(rows)),np.r_[angles,-angles[-2::-1]],at,
            lambda i,a:project(at(i,a),a,i),material='Piel')
    for s in (-1,1):
        def ear(p,a,i):
            return tile(k,(cx+s*(158+9*s*sin(a)))/627,.54-.046*sin((p[1]-.021)*37))
        oval(m,(s*.078,.021,.002),(.011,.031,.018),paint=ear,material='Piel')
    # Cabellera separada, con las sienes despejadas y variación en la nuca.
    m.part('Pelo','Piel')
    def hair(i,a):
        c=cos(a)
        top = .137 if k==0 else .113 + .009*sin(4*a+.6*k)
        bottom=np.interp(abs(a),[0,.72,1.06,1.29,1.55,1.82,2.04,2.45,pi],
                         [top,top-.008,.077,.025,.048,.013,-.008,-.026,-.034])
        t=i/8
        y=bottom+(.175-bottom)*t
        w=(.084 if k==0 else .088)*max(.003,1-max(0,y-.083)**2/.092**2)**.46
        f=(.112 if c<0 else .109)*max(.005,1-max(0,y-.075)**2/.100**2)**.46
        wave=(.0035 if k in (1,2) else .0017)*sin(9*a+4*t)*sin(pi*t)
        taper = 1.-.17*max(0,1-y/.047)**1.25*(1-t)**6
        return ((w+wave)*sin(a)*taper-.003*sin(pi*t),y+wave,(f+wave)*c*taper-.002)
    def hair_uv(i,a):
        if k==0:
            return tile(k,.343+.052*sin(a*2+i*.13),.081+i*.003)
        return tile(k,.445+.087*sin(2*a+i*.08),.074+i*.005+.005*cos(a*3))
    m.patch(range(9),np.linspace(-pi,pi,33),hair,hair_uv,material='Piel')
    oval(m,(-.003,.168,-.007),(.035,.008,.041),paint=lambda p,a,i:tile(k,.37+.048*sin(a),.072+i*.003),material='Piel')


def canvas(p,a,i):
    return tile(2,.5+.39*sin(a),.48+.438*cos(6*p[1]+p[2]))


def suit(m,k):
    m.part('Equipo','Detalles')
    # Overol, bolsillos y borceguíes.
    for s in [-1,1]:
        x=.123*s
        z=.066*s
        legs=[(.12,.08,.078,z),(.2,.093,.085,z),(.25,.078,.074,z),(.32,.087,.081,z),
              (.454,.084,.092,.02+z),(.517,.093,.096,.031+z),(.553,.085,.083,.018+z),
              (.68,.108,.104,z*.5),(.84,.121,.124,0),(.94,.106,.119,0)]
        rings(m,[(h,w,d,p,x) for h,w,d,p in legs],canvas,14,material='Gabardina')
        m.box((x+s*.096,.672,.006+z*.5),(.028,.17,.136),'55533f')
        m.box((x+s*.111,.728,.008+z*.5),(.009,.045,.136),'454538')
        rings(m,[(.005,.077,.15,z+.046,x),(.038,.078,.152,z+.046,x),
                 (.082,.073,.149,z+.048,x),(.126,.073,.09,z+.01,x),
                 (.203,.072,.075,z,x)],None,color=BOOT)
    # Base de la ropa y cuello en el plano inclinado de la espalda.
    leaning=[.17,.121,.14,.025][k]
    def lean(y):
        return np.clip((y-.88)/.63,0,1)*leaning
    rows=[(.842,.161,.107),(.864,.18,.124),(.918,.183,.131),(.948,.179,.122),
          (1.01,.198,.149),(1.045,.194,.151),(1.107,.188,.146),(1.184,.193,.137),
          (1.245,.203,.135),(1.319,.218,.152),(1.391,.235,.145),(1.437,.234,.123),
          (1.472,.193,.098),(1.503,.119,.09),(1.511,.068,.063)]
    rows=[(y,w,d,lean(y),0) for y,w,d in rows]
    jacket = 'Cuero' if k==0 else 'Gabardina'
    def front(p,a,i):
        return tile(3 if k==0 else 0,.5+.49*sin(a),.026+.954*(1.469-p[1])/.568)
    def back(p,a,i):
        if k==0:
            return tile(3,.128-.075*sin(a),.1+.46*(1.511-p[1])/.68)
        return canvas(p,a,i)
    rings(m,rows,front,18,material=jacket,start=-pi/2,end=pi/2)
    rings(m,rows,back,16,material=jacket,start=pi/2,end=pi*1.5)
    rings(m,[(y,w,w*.85,leaning+off,0) for y,w,off in
             [(1.457,.092,-.018),(1.514,.084,.0),(1.552,.067,.012),(1.69,.062,.023)]],
          None,color=SKIN[k])
    # Cuello de punto, borde del abrigo y solapas rebatidas.
    rings(m,[(y,w,w*.82,leaning+.002,0) for y,w in
          [(1.478,.095),(1.49,.102),(1.532,.085),(1.539,.07)]],None,color='474033' if k==0 else '353831')
    collar='82735a' if k==0 else '55563f'
    for s in [-1,1]:
        edge=[(s*.064,1.456,leaning+.117),(s*.075,1.53,leaning+.024),
              (s*.152,1.463,leaning+.089),(s*.136,1.387,leaning+.121)]
        points=[tile(2,a,b) for a,b in ((.36,.73),(.44,.082),(.901,.586),(.667,.97))]
        m.face(edge,points,material='Gabardina')
        m.face([edge[1],(s*.108,1.481,leaning-.083),edge[2]],color=collar)
        for a,b in zip(edge[1:],edge[2:]):
            m.tube(a,b,.0038,'807455' if k==0 else '676951',6)
        m.tube((s*.095,1.494,leaning),(s*.199,1.463,leaning-.012),.017,'555347',7)
        if k in (1,2):
            # Correas cosidas del arnés, presillas y hebillas.
            web=[(s*.163,1.417,leaning-.098),(s*.149,1.49,leaning-.022),
                 (s*.152,1.474,leaning+.067),(s*.159,1.352,lean(1.352)+.118),
                 (s*.136,1.102,lean(1.102)+.123),(s*.111,.935,lean(.935)+.115)]
            for p,q in zip(web,web[1:]):
                m.tube(p,q,.022,'746c4d',8)
                m.tube(np.add(p,[s*.012,0,.015]),np.add(q,[s*.012,0,.015]),.003,'9a9372',5)
            m.box((s*.148,1.224,lean(1.224)+.13),(.064,.065,.026),METAL,material='Hebillas')
            m.box((s*.148,1.224,lean(1.224)+.145),(.043,.04,.01),'444234')
            m.box((s*.148,1.224,lean(1.224)+.152),(.048,.009,.009),METAL,material='Hebillas')
    return leaning


def arms(m,k,lean):
    for s in [-1,1]:
        # Hombros y mangas con los puños a la altura de la carta.
        pointing = k==0 and s==1
        idle = k==3
        z_elbow=.224 if not idle else .002
        x_elbow=s*.273
        y_elbow=1.172 if not idle else 1.116
        outer = [(y,w,w*1.12,z,x*s) for y,w,z,x in [
             (y_elbow-.054,.054,z_elbow,.277),(y_elbow,.084,z_elbow,.273),
             (y_elbow+.036,.077,z_elbow-.006,.264),(1.25,.082,lean*.58+.074*(not idle),.255),
             (1.351,.09,lean*.91,.246),(1.402,.092,lean,.231),(1.452,.062,lean,.208),
             (1.468,.03,lean,.182),(1.471,.005,lean,.173)]]
        def sleeve(p,a,i):
            if k==0:
                return tile(3,.13+.09*cos(a),.56*(1.48-p[1])/.39)
            if k==3 or s*sin(a)<-.12:
                return canvas(p,a,i)
            return tile(1,.5+.464*cos(a),.04+.92*(1.474-p[1])/.355)
        rings(m,outer,sleeve,16,material='Cuero' if k==0 else 'Gabardina')
        if idle:
            m.tube((s*.27,1.12,0),(s*.221,.928,.172),.077,'555847',10,.054)
            oval(m,(s*.21,.9,.187),(.043,.075,.04),SKIN[k])
            continue
        part = 'Indicador' if pointing else ('BrazoIzq' if s==1 else 'BrazoDer')
        m.part(part,'Detalles')
        # Eje local del antebrazo en el codo. La manga se pliega hacia la muñeca.
        def section(u,a):
            z,r=u
            x=-s*z*.271
            y=-.05*z if pointing else -.234*z
            return (x+r*sin(a),y+r*cos(a),z)
        def forearm(u,a):
            if not k:
                return tile(3,.116+.087*sin(a),.083+1.53*u[0])
            return tile(2,.5+.46*sin(a),.96-2.86*u[0])
        m.patch([(-.009,.077),(.046,.080),(.084,.074),(.16,.068),(.212,.063),(.231,.064),
                 (.252,.056),(.262,.061),(.277,.048)],np.linspace(-pi,pi,17),section,forearm,
                material='Gabardina' if k else 'Cuero')
        wrist=np.array([-s*.077,-.014 if pointing else -.065,.282])
        m.tube(wrist+[0,0,-.017],wrist+[0,-.004,.028],.051,'363027',12,.043)
        m.tube(wrist+[0,-.005,.02],wrist+[0,-.006,.026],.044,'726852',12)
        color=SKIN[k]
        palm=wrist+[-s*.018,-.002 if pointing else -.006,.061]
        oval(m,palm,(.044,.029,.065),color)
        for i in range(4):
            begin=palm+[(i-1.5)*s*.02,0,.038]
            middle=begin+[s*(i-3)*.004,-.013 if pointing else -.004,.043-.004*i]
            end=middle+[-.006*s,-.031 if pointing else -.005,.009 if pointing else .034-.005*abs(i-1)]
            m.tube(begin,middle,.012,color,8,.010)
            m.tube(middle,end,.0105,color,8,.008)
            oval(m,end,(.008,.008,.01),color,8)
        m.tube(palm+[-.026*s,0,-.017],palm+[-.057*s,-.014,.025],.017,color,9,.014)
        m.tube(palm+[-.057*s,-.014,.025],palm+[-.047*s,-.016,.058],.0145,color,8,.011)
        if pointing:
            # El puntero va de la mano al punto de reabastecimiento.
            m.tube((-.151,.009,.29),(-.006,-.079,1.237),.0065,'b88e58',8,.005)
            m.tube((-.006,-.079,1.237),(0,-.090,1.276),.006,'a53221',8)
        elif s<0:
            m.tube(wrist+[0,.002,.028],wrist+[0,.002,.046],.043,BOOT,12)
            m.tube(wrist+[0,.037,.036],wrist+[0,.048,.036],.022,METAL,12,material='Hebillas')
            m.tube(wrist+[0,.048,.036],wrist+[0,.05,.036],.018,'282a27',12)
        if k==2 and s==1:
            # Dos sostiene el casco. La muñeca compensa el ángulo del antebrazo.
            def bend(p):
                x,y,z = np.asarray(p)-wrist
                a = .87*min(1,max(0,(z-.012)/.053))
                return wrist+(x,y*cos(a)-z*sin(a),y*sin(a)+z*cos(a))
            for tris in m.parts[part].values():
                for i,(verts,tex,col,g) in enumerate(tris):
                    tris[i]=([bend(p) for p in verts],tex,col,g)
        m.part('Equipo','Detalles')


def helmet(m):
    m.part('Casco','Fibra')
    ivory='d9d6c9'
    rows=[(.0,.126,.13,-.013,0),(.02,.146,.137,-.01,0),(.096,.156,.158,0,0),
          (.146,.156,.17,0,0),(.191,.142,.162,-.016,0),(.238,.114,.135,-.011,0),
          (.274,.06,.071,-.014,0),(.283,.004,.006,-.01,0)]
    rings(m,rows,None,28,color=ivory,material='Fibra')
    rings(m,[(.022,.148,.168,0,0),(.109,.16,.181,0,0),(.159,.155,.182,0,0)],
          None,18,color='1a2022',material='Visor',start=-1.11,end=1.11)
    rings(m,[(.152,.162,.192,0,0),(.169,.16,.194,0,0),(.196,.15,.177,-.007,0),
             (.241,.109,.13,-.004,0)],None,20,color=ivory,material='Fibra',start=-1.15,end=1.15)
    for s in (-1,1):
        m.tube((s*.117,.084,.016),(s*.162,.084,.016),.086,ivory,16,.069,'Fibra')
        m.tube((s*.158,.102,.037),(s*.168,.102,.037),.019,'656456',12,material='Hebillas')
        m.tube((s*.127,.037,.086),(s*.151,.151,.08),.009,BOOT)
    for j,col in enumerate(['6393b1','e4e0ce','6393b1']):
        m.box((0,.158+.013*j,-.183+j*.0025),(.072,.013,.003),col)
    m.tube((0,.173,-.180),(0,.173,-.185),.005,'b48a2d')
    m.tube((0,.277,-.022),(0,.286,-.022),.015,'99938a',10)


if __name__=='__main__':
    for k,name in enumerate(['jefe','uno','dos','mecanico']):
        m=Jet()
        lean=suit(m,k)
        arms(m,k,lean)
        head(m,k)
        # Leve caída de los hombros, sin escalar la cabeza o las manos.
        for mat,triangles in m.parts['Equipo'].items():
            for i,(verts,tex,col,g) in enumerate(triangles):
                points = [(x*(.87 if k!=0 else .88),y-.012*min(1,max(0,(y-1.19)*6)),z) for x,y,z in verts]
                triangles[i]=(points,tex,col,g)
        m.write(OUT,'personal_'+name,MATERIALS,IMAGES)
    m=Jet()
    helmet(m)
    m.write(OUT,'casco',{k:v for k,v in MATERIALS.items() if k not in ('Piel','Gabardina','Cuero')},[])
