"""Equipo intercambiable, ajustado a las articulaciones de cada cuerpo hm08."""
from math import cos, sin, pi
import numpy as np
import casco_vuelo
from vestuario import Trim, CANVAS, joint, strap_frames, unit, smooth


def fixed(human, bone):
    w = np.zeros(len(human.bones))
    w[human.bones.index(bone)] = 1.
    return w


def tube(part, points, radii, weights, shade, sides=12):
    """Barrido con transporte del marco por el recorrido de una cinta o tubo."""
    axis = np.gradient(np.array(points),axis=0)
    x = np.eye(3)[np.argmin(abs(axis[0]))]
    frames = []
    for tangent in axis:
        z = unit(tangent)
        y = unit(np.cross(z,x))
        x = np.cross(y,z)
        frames.append((x,y))
    def sample(u,v,edge):
        i = round(v*(len(points)-1))
        x,y = frames[i]
        p = points[i]+radii[i]*(cos(2*pi*u)*x+sin(2*pi*u)*y)
        return p,weights[i]
    part.patch(sample,CANVAS,sides,len(points)-1,shade)


def scarf(human,base):
    """Dos vueltas al bies, con los extremos metidos bajo la gabardina."""
    silk = Trim()
    spine, neck = fixed(human,'spine_03'), fixed(human,'neck_01')
    # El cruce puede ir hacia cualquiera de los dos hombros. Ambos paños
    # siguen el mismo escote y comparten pesos donde se superponen.
    bias = -1 if human.role=='dos' else 1
    for layer,side in enumerate((-bias,bias)):
        def drape(u,v,edge):
            x = (u-.5)*.149
            across = side*x/.0745
            # Una vuelta hacia la clavícula y otra recogida en el escote.
            y = .062+.021*across-.034*v+.002*bias
            if layer==0:
                y += .014*v*across-.008*v*(1.-across*across)
            else:
                y -= .003+.005*v
            y += .0035*sin(6*u+2*v+layer)+.006*across**2
            # El punto interior se abre hacia el pecho. Separar los dos
            # dobleces en profundidad y volver hacia adentro en el borde.
            z = .103-6.6*x*x+.49*max(0.,.053-y)
            z += .006*layer+.0018*sin(3*pi*v+4*u)+.0012*sin(6*pi*v-5*u)
            z -= .024*smooth((abs(across)-.62)/.27)
            z -= .030*smooth((abs(x)-.029)/.021)*smooth((.062-y)/.03)
            z -= .008*smooth((v-.87)/.13)
            if edge:
                z -= .005
            move = np.clip((y+.005)*7.,0.,.66)
            return [x,base+y,z],spine*(1.-move)+neck*move
        start = len(silk.points)
        silk.patch(drape,CANVAS,32,12,rim=.031)
        for j in range(start,len(silk.points)):
            u,v = silk.detail[j]
            shade = (.48+.43*sin(pi*u))*(.85+.12*sin(3*pi*v+3*u))
            silk.colors[j] *= shade*(.86 if layer==0 else 1.)
    return silk


def vest(outfit,base):
    vest = Trim()
    rear = []
    for s in (-1,1):
        centers,across,normal,weights,_ = strap_frames(outfit,base,s)
        # El cuello flotador recorre ambos hombros hasta debajo del esternón.
        sel = np.arange(26,len(centers)-12,2)
        points = centers[sel]+normal[sel]*.043
        points[:,0] *= .83
        rear.append((points[6],weights[sel[6]]))
        def lobe(u,v,edge):
            i = round(v*(len(sel)-1))
            j = sel[i]
            a = 2*pi*u
            size = .45+.55*smooth(min(v,1-v)*12.)
            r = (1.+.092*sin(73*v+2*a)-.19*abs(cos(4*pi*v))**42)*size
            p = points[i]+r*(.06*cos(a)*across[j]+.036*sin(a)*normal[j])
            return p,weights[j]
        start = len(vest.points)
        vest.patch(lobe,CANVAS,16,len(sel)-1,[.59,.64,.53])
        for j in range(start,len(vest.points)):
            u,v = vest.detail[j]
            vest.colors[j] *= .94+.21*sin(73*v+4*pi*u)-.21*abs(cos(4*pi*v))**12
        # Costura de unión de las cámaras y dos cinchas de ajuste.
        seam = [lobe(.04,i/(len(sel)-1),False)[0] for i in range(len(sel))]
        tube(vest,seam,[.0025]*len(seam),weights[sel],[.18,.18,.12],6)
        for i in (4,len(sel)-6):
            j = sel[i]
            def tape(u,v,edge):
                a = 2*pi*u
                p = points[i]+(.065*cos(a)*across[j]+.048*sin(a)*normal[j])
                return p+(.5-v)*.032*unit(points[i+1]-points[i-1]),weights[j]
            vest.patch(tape,CANVAS,16,2,[.23,.26,.20])
        pipe = points[-11:-2]+normal[sel[-11:-2]]*.043
        tube(vest,pipe,[.008]*len(pipe),weights[sel[-11:-2]],[.22,.23,.19],8)
    # Puente detrás de la nuca.
    (left,lw),(right,rw) = rear
    ts = np.linspace(0,1,15)
    arc = [left*(1-t)+right*t+[0,.014*sin(pi*t),-.013*sin(pi*t)] for t in ts]
    tube(vest,arc,[.039+.002*sin(22*t) for t in ts],[lw*(1-t)+rw*t for t in ts],[.5,.56,.44])
    return vest


def build(human,glb,outfit):
    base = joint(human,'upperarm_l')[1]
    silk = scarf(human,base)
    glb.mesh('Panuelo',silk.mesh(),None,0,(.52,.29,.025),rough=.83,detail_uv=silk.detail)
    glb.mesh('Chaleco',vest(outfit,base).mesh(),None,0,(.21,.193,.115),rough=.76)
    v,uv,faces,w = human.skin()
    hands = faces[(v[faces[:,:,0],1]<1.32).all(1)]
    # Los guantes sustituyen las manos. Retirar la piel evita el parpadeo
    # entre las dos superficies durante el cierre de los dedos.
    glb.mesh('Guantes',(v,uv,hands,w),None,0,(.06,.052,.037),rough=.76)
    helmet(human,glb)


def helmet(human,glb):
    head = fixed(human,'head')
    spine = fixed(human,'spine_03')
    center = joint(human,'head')+[0,.038,.002]
    casco_vuelo.build(glb,center,head)
    mask = Trim()
    for side in [-1,1]:
        for y in [-.048,-.01]:
            points = np.array([[side*.122,y,.017],[side*.112,y,.068],
                               [side*.092,y-.011,.098],[side*.053,y-.033,.124]])+center
            tube(mask,points,[.009]*4,[head]*4,[.54,.56,.51],8)
    rings = [(-.011,.015,.119,.008),(-.023,.026,.125,.017),(-.045,.043,.128,.023),
             (-.069,.061,.12,.036),(-.086,.054,.114,.038),(-.107,.041,.098,.038),
             (-.123,.027,.095,.021),(-.125,.006,.093,.01)]
    def cup(u,v,edge):
        y,w,z,r = rings[round(v*(len(rings)-1))]
        return center+[w*sin(2*pi*u),y,z+r*cos(2*pi*u)],head
    mask.patch(cup,CANVAS,24,len(rings)-1,[.81,.84,.73])
    path,weights,radii = [],[],[]
    for i,t in enumerate(np.linspace(0,1,77)):
        # El extremo inferior sigue al pecho. El superior acompaña la cabeza.
        path.append(center+[.11*t*t,-.078-.346*t,.148+.048*sin(pi*t)-.031*t])
        h = smooth((t-.12)/.74)
        weights.append(head*(1-h)+spine*h)
        radii.append(.03 if i<6 else .019+.003*(i%2))
    tube(mask,path,radii,weights,[.28,.3,.27],10)
    glb.mesh('Mascara',mask.mesh(),None,0,(.078,.087,.071),rough=.56)
