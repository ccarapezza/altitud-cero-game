"""Mechones y bigotes de los retratos de hangar. Guías en mm sobre hm08."""
import numpy as np

from vestuario import smooth, unit


def _curve(path, steps):
    """Catmull-Rom, manteniendo los extremos de cada guía."""
    path = np.array(path, float)
    knots = np.pad(path, ((1,1),(0,0)), mode='edge')
    line = []
    for a,b,c,d in zip(knots,knots[1:],knots[2:],knots[3:]):
        for t in np.arange(steps)/steps:
            line.append(b+.5*t*((c-a)+t*(2*a-5*b+4*c-d+t*(3*(b-c)+d-a))))
    return np.vstack([line,path[-1]])


def _waves(lock):
    # Raya corta y descentrada. Las ondas se superponen en diagonal y
    # se van acortando al rodear la sien, con puntas de distinto largo.
    for i in range(6):
        rise = 6.2*i
        back = 10.*i
        bend = np.sin(2.2*i)*5
        lock([[35,52+rise,122-back],[28,63+rise,139-back],
              [7+bend,59+rise,150-back],[-10+bend,54+rise,157-back],
              [-30,59+rise,148-back],[-45,54+rise,142-back],
              [-56,38+rise,132-back],[-71,29+rise,105-back]],
             13.8+np.sin(i*3.9),4.1+.2*bend,1.04+.035*bend)
    lock([[35,69,130],[25,59,147],[4,44,154],[-17,40,160],
          [-35,47,154],[-50,40,135],[-60,31,120]],10.,4.4,1.16)
    lock([[28,70,135],[14,54,153],[-8,39,162],[-19,36,161],
          [-33,42,149],[-39,49,140]],4.8,3.6,1.23)
    lock([[5,65,143],[-18,56,152],[-40,51,150],[-51,35,137],[-66,30,111]],5.6,4.1,.86)
    lock([[-16,68,132],[-36,54,147],[-45,48,143],[-46,37,143],[-57,30,133]],4.2,3.3,.94)
    # Las puntas finas cruzan los volúmenes principales sin cambiar el
    # perfil general del pelo corto al mirar hacia abajo.
    lock([[22,70,135],[16,55,158],[2,42,166],[-15,37,160],[-27,38,156],
          [-39,43,145]],3.4,4.5,1.34)
    lock([[-5,61,145],[-22,51,162],[-36,51,150],[-51,40,140],[-51,34,137]],
         3.9,4.1,1.13)
    lock([[33,71,134],[30,64,142],[18,58,157],[-1,49,163],[-11,49,160]],
         4.3,5.3,1.16)
    for i in range(5):
        b = 9.*i
        lock([[17,54+7*i,139-b],[36,59+8*i,145-b],[51,47+8*i,132-b],
              [60,39+7*i,124-b],[66,39+7*i,105-b],[73,23+7*i,82-b]],
             12.5,4.8+.7*np.cos(2.2*i),.96+.07*np.sin(2.1*i))
    lock([[19,59,146],[27,53,152],[44,39,146],[57,38,129],[61,46,114]],
         7.3,3.7,1.24)
    lock([[29,59,146],[21,51,154],[5,41,160],[-12,35,160],[-27,41,152]],
         2.1,4.9,1.48)
    lock([[32,60,139],[41,49,147],[53,37,134],[60,32,121],[68,21,114]],
         2.3,4.2,1.31)
    # Las dos sienes se separan en abanico y despejan la oreja.
    for side in (-1,1):
        for i in range(6):
            k = i*10
            bend = 4*np.sin(2.4*i+side)
            lock([[side*(36-i*3),82,111-k],[side*52,69,131-k],
                  [side*65,42+bend,121-k],[side*73,32-bend,102-k],
                  [side*76,39+bend,79-k],[side*78,25+bend,63-k],
                  [side*74,13+i*2,51-k]],10.,2.95+.09*bend,.84+.03*bend)
        lock([[side*40,64,117],[side*64,38,114],[side*72,23,94],
              [side*75,18,79],[side*72,14,70]],9.,2.8,.75)


def _swept(lock):
    # Peinado hacia atrás. Los primeros mechones nacen detrás de las
    # entradas, sin formar un borde recto de sien a sien.
    for i in range(11):
        x = (i-5)*9. + 1.6*np.sin(4.76*i)
        t = abs(x/46)
        shift = 4.*np.sin(2.32*i)
        lock([[x,57+19*t+shift,137-15*t],[x+9+shift,73+10*t,134-17*t],
              [x+9,90-t*10,115],[x+5,105-20*t,81],
              [x-3,106-21*t,35],[x-10+shift,87-15*t,0],
              [x-9+shift,71-9*t,-22]],10.1+.4*shift,2.74-.54*t+.29*shift,.84+.03*shift)
    # Haces finos, de diferente largo, que se apartan de la línea del peine.
    for i in range(-4,5):
        bend = 3.*np.sin(4.1*i+.8)
        x = i*10.3+bend
        y = 51.+abs(x)*.35
        lock([[x,y,143],[x+6,y+12,139],[x+10+bend,84,118],
              [x+3+bend,99-.008*x*x,91],[x-8,98-.012*x*x,58]],
             2.35+.22*bend,3.3+.17*bend,1.15+.065*bend)
    for side in (-1,1):
        for i in range(7):
            # Cada capa deja asomar una tira más clara cerca de la oreja.
            top = 9.*i
            lock([[side*(69-3*i),18+top,89+i*3],[side*(75-3*i),21+top,80],
                  [side*(76-3*i),21+top,55],[side*(74-2*i),18+top,26],
                  [side*(65-2*i),8+top,1],[side*(44-2*i),-19+top,-24]],
                 7.8,2.22+.31*np.cos(i*2.1),.82+.16*np.sin(i*1.6))
        for i in range(3):
            lock([[side*(62-4*i),38+9*i,109],[side*(68-3*i),44+8*i,86],
                  [side*(73-4*i),39+10*i,56],[side*(70-4*i),38+8*i,22],
                  [side*(59-3*i),29+9*i,-9]],4.8,2.46,1.16)


def _crown(lock):
    for s in (-1,1):
        for i in range(6):
            turn = np.sin(3.81*i+1.2*s)
            lock([[s*(4+6*i),87,71],[s*(6+10*i),100-1.45*i*i,37],
                  [s*(11+10*i),92-1.5*i*i,11],[s*(3+13*i),73-i*i,-25+i*3],
                  [s*(2+13*i)+turn*6,41-i*i,-46+i*4],
                  [s*(5+10*i),11+turn*9,-55+i*4],[s*(3+8*i),-17+turn*9,-50+i*3]],
                 11.+turn,2.92+.51*turn,.87+.07*turn)
            lock([[s*56,35+i*7,120-i*7],[s*72,18+i*10,90-i*6],
                  [s*78,14+i*9,56-i*6],[s*71,18+i*7,26-i*7],
                  [s*62,3+i*5+turn*4,3-i*6],[s*(45-i*3),-26+i*6,-20-i*5]],
                 10.6+i*.5,2.38+.36*turn,.83+.05*turn)


def style(human,glb,cut,surface,scalp,weights,project):
    vertices,heights,uv,faces,colors = [],[],[],[],[]
    base = np.array([.024,.017,.013])

    def lock(guide,width,rise,tone):
        path = _curve(guide,3)
        start = len(vertices)
        n = 8
        # Un lomo curvo y dos bordes hundidos en el volumen del corte.
        # El perfil no necesita caras interiores ni tarjetas transparentes.
        for i,(pos,delta) in enumerate(zip(path,np.gradient(path,axis=0))):
            t = i/(len(path)-1)
            if cut=='swept':
                pos = pos.copy()
                pos[1] += 11.*smooth((pos[2]-74)/24)*smooth((abs(pos[0])-50)/13)
            across = unit(np.cross(pos-[0.,-5.,48.],delta))
            fall = np.sin(np.pi*t)
            for j in range(n+1):
                r = 1.-2.*j/n
                width_at = width*(.12+.88*fall**.54)
                vertices.append(pos+across*width_at*r)
                relief = 1.-1.35*r*r+.09*np.sin(8.*r+5.*t+tone)
                heights.append((rise*relief+1.85)*fall**.59-1.85)
                uv.append([j/n*.42,t])
                colors.append(base*tone*(.79+.26*relief)*(.84+.16*fall**.65))
                if i and j:
                    k = start+i*(n+1)+j
                    faces.extend([(k-n-2,k-n-1,k),(k-n-2,k,k-1)])

    if cut=='waves':
        _waves(lock)
    elif cut=='swept':
        _swept(lock)
    else:
        raise ValueError(cut)
    _crown(lock)
    fitted,skin = project(surface,scalp,weights,np.array(vertices),heights)
    colors = np.asarray(colors)
    if cut=='swept':
        x,y,z = fitted.T
        temple = smooth((abs(x)-49)/23)*smooth((85-y)/57)
        across,t = np.asarray(uv).T
        streak = .55+.27*np.sin(69.*across+2.*t)+.18*np.cos(48.*across-4.*t)
        colors += np.outer(temple*streak,[.065,.069,.074])
        colors += np.outer(.24+.76*streak,[.031,.034,.038])
    mesh = fitted*.001+[0,1.70,0],np.array(uv),np.stack([faces,faces],axis=2),skin,colors
    glb.mesh('Mechones',mesh,None,0,rough=.73)


def moustache(human,glb,v,shapes,style):
    """Dos mitades de vello corto. Proyectar sobre los triángulos del labio
    en reposo y transportar esos puntos en todas las formas de la boca."""
    center = v[493,1]
    points,tex,faces,colors,relief = [],[],[],[],[]
    full = style=='full'
    radius = 28.6 if full else 23.
    nx,ny = 36,10
    for sign in [-1,1]:
        start = len(points)
        for i,u in enumerate(np.linspace(0,1,nx+1)):
            phase = i*3.51+sign*.71
            top = 15.85-12.*u**2.45 if full else 13.9-6.5*u**1.92
            top -= (2.15 if full else 1.8)*np.exp(-(u/.14)**2)
            bottom = 1.7-8.25*u**3.3 if full else 3.08-2.85*u**2.3
            # Mantener el espacio del surco central y una línea de labio visible.
            y0 = bottom+.40*np.sin(phase)+.17*np.cos(phase*4)
            top += .23*np.sin(phase*1.7)
            for j,t in enumerate(np.linspace(0,1,ny+1)):
                x = radius*u + (1.-t)*(.03+2.3*np.sin(u*1.96)) - 2.3*t*u
                y = y0+(top-y0)*t
                x += .16*np.sin(phase+t*3.7) - .48*(1.-u)**3
                points.append([sign*x*.001,center+.001*y])
                edge = np.sin(np.pi*t)
                taper = smooth(u/.17)*smooth((1-u)/.28)
                h = (4.42 if full else 2.75)*(.70+.30*taper)*(.36+.64*edge**.63)
                h += .25*np.sin(phase)+.095*np.cos(phase*3.1+t*3)
                h -= 1.78*(t**6+(1.-t)**9+u**22)+.41*(1.-u)**7
                relief.append(h*.001)
                tex.append([u,t])
                tint = np.array([.022,.014,.010])*(.73+.31*edge+.12*np.sin(phase))
                if full:
                    tint += np.array([.015,.014,.013])*(.35+.24*np.sin(phase)+.6*u**3)
                colors.append(tint)
                if i and j:
                    k = start+i*(ny+1)+j
                    faces.extend([(k-ny-2,k-1,k),(k-ny-2,k,k-ny-1)])
        if sign<0:
            faces = [tri[::-1] for tri in faces]
    xy = np.array(points)
    # Hacia el extremo, prolongar el pelo por debajo de la comisura
    # conservando el anclaje en la parte superior, fuera de la mandíbula.
    sample = xy.copy()
    sample[:,1] = np.maximum(sample[:,1],center+.0024)
    tri = human.skin()[2][:,:,0]
    pos = v[tri]
    tri = tri[((pos[:,:,2]>.108)&(abs(pos[:,:,0])<.054)
               &(abs(pos[:,:,1]-center)<.034)).all(1)]
    basis = np.concatenate([v[tri,:2],np.ones((*tri.shape,1))],axis=2).transpose(0,2,1)
    bary = np.einsum('ijk,lk->lij',np.linalg.pinv(basis),np.c_[sample,np.ones(len(sample))])
    depth = (bary*v[tri,2]).sum(2)
    depth[bary.min(2)<-1.e-5] = -np.inf
    assert np.isfinite(depth.max(1)).all(), 'Bigote fuera del labio'
    hit = depth.argmax(1)
    weights = bary[np.arange(len(sample)),hit]
    rows = tri[hit]
    vertices = np.c_[xy,depth.max(1)+relief]
    # La comisura sigue al labio también al pronunciar vocales cerradas.
    keys = {name:np.einsum('ij,ijk->ik',weights,d[rows])
            for name,d in shapes.items() if name.startswith('Boca_') or name in ('Habla','Presion','Mejillas')}
    bones = np.zeros((len(xy),len(human.bones)))
    bones[:,human.bones.index('head')] = 1.
    mesh = vertices,np.asarray(tex),np.stack([faces,faces],axis=2),bones,np.asarray(colors)
    glb.mesh('Bigote',mesh,None,0,rough=.72,shapes=keys)
