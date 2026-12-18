"""Carátulas fijas del A-4B de campaña. Se hornean fuera del juego con Pillow."""
from pathlib import Path
from math import radians, sin, cos
from PIL import Image, ImageDraw, ImageFont
import random

assets = Path(__file__).resolve().parents[1] / 'assets'
s = 2
rng = random.Random(82)
ivory = '#f7efda'
plate = Image.new('RGBA', (1152*s, 264*s))
d = ImageDraw.Draw(plate)
points = [(0,265),(0,136),(8,94),(26,73),(159,52),(246,21),(437,21),(470,0),
          (682,0),(715,21),(906,21),(993,52),(1126,73),(1144,94),(1152,136),(1152,265)]
d.polygon([(x*s,y*s) for x,y in points], '#24282a', '#818379', 4*s)
for i in range(57000):
    p = (rng.randrange(1152*s),rng.randrange(264*s))
    if plate.getpixel(p)[3]:
        v = rng.randrange(19,61)
        d.point(p, (v,v+4,v+5))

def text(x,y,t,n,angle=0):
    f=ImageFont.truetype(str(assets/'fonts/NotoSans-SemiBold.ttf'), round(n*s))
    if angle:
        tile=Image.new('RGBA',(s*50,s*50))
        ImageDraw.Draw(tile).text((s*25,s*25),str(t),font=f,anchor='mm',fill=ivory)
        rose.alpha_composite(tile.rotate(-angle,resample=Image.Resampling.BICUBIC),(round(x*s)-25*s,round(y*s)-25*s))
    else:
        d.text((x*s,y*s),str(t),font=f,anchor='mm',fill=ivory)

def disc(x,y,r,color):
    d.ellipse([(x-r)*s,(y-r)*s,(x+r)*s,(y+r)*s],color)

def point(a,r):
    return cx+sin(radians(a))*r, cy-cos(radians(a))*r

def tick(a,r,t,w,color=ivory):
    d.line([tuple(c*s for c in point(a,k)) for k in (r,t)],color,round(w*s))

for i,(cx,cy,r) in enumerate([(128,166,94),(334,143,113),(576,131,122),(818,143,113),(1024,166,94)]):
    for k,col in [(0,'#101216'),(2,'#888980'),(4,'#1e2428'),(10,'#0b0e10'),(13,'#686961'),(15,'#111418')]:
        disc(cx,cy,r-k,col)
    for k in range(r-17,0,-1):
        v=16+int((1-k/r)**.42*15)
        disc(cx,cy,k,(v,v+3,v+5))
    for a in (45,135,225,315):
        x,y=point(a,r+6)
        if y<47: continue
        disc(x,y,5,'#111417')
        disc(x,y,3.5,'#818078')
        d.line([(x*s-5,y*s+2),(x*s+5,y*s-2)],'#101110',3)
    if i==0:
        for k in range(21):
            a=k*13.5-135
            tick(a,76,59 if k%5==0 else 67,3 if k%5==0 else 1.5,'#ee9059' if k<4 else ivory)
            if k%5==0: text(*point(a,47),k*5,14)
        text(cx,cy+23,"FUEL",14)
        text(cx,cy+47,"%",14)
    if i==1:
        for k in range(61):
            a=k*5-150
            tick(a,94,75 if k%5==0 else 84,3 if k%5==0 else 1.5)
            if k%10==0: text(*point(a,60),k*10,17)
        text(cx,cy+34,"KNOTS",16)
    if i==3:
        for k in range(50):
            a=k*7.2
            tick(a,94,74 if k%5==0 else 84,3 if k%5==0 else 1.6)
            if k%5==0: text(*point(a,61),k//5,21)
        text(cx,cy-28,'ALT',15)
        text(cx,cy+44,'FT',12)
        d.rectangle([(cx-35)*s,(cy+9)*s,(cx+35)*s,(cy+33)*s],'#080809','#88857a',2)
plate.save(assets/'textures/panel.png')
rose = Image.new('RGBA',(160*s,160*s))
d = ImageDraw.Draw(rose)
cx=cy=80
for k in range(72):
    tick(k*5,76,60 if k%2==0 else 68,2.4 if k%2==0 else 1.2)
    if k%6==0:
        text(*point(k*5,47),['N',3,6,'E',12,15,'S',21,24,'W',30,33][k//6],17,k*5)
rose.save(assets/'textures/rumbo.png')
