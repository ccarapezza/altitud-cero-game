"""Plantillas del Grupo 5 para el A-4B. Las insignias son pintura plana."""
from math import cos, pi, sin
from PIL import Image, ImageDraw

# Trazos de 64 x 94. Las interrupciones son puentes de la plantilla,
# específicos de cada cifra. El guion queda a la altura del centro.
GLYPHS = {
    'C': [[(57,24),(57,16),(47,7),(18,7),(7,17),(7,77),(18,87),(47,87),(57,78),(57,70)]],
    '-': [[(12,47),(52,47)]],
    '0': [[(29,7),(18,7),(7,17),(7,77),(18,87),(29,87)],
          [(35,87),(46,87),(57,77),(57,17),(46,7),(35,7)]],
    '1': [[(13,24),(34,7),(37,7),(37,87)],[(15,87),(56,87)]],
    '2': [[(7,26),(7,17),(17,7),(47,7),(57,17),(57,35),(7,80),(7,87),(58,87)]],
    '4': [[(44,7),(7,57),(7,63),(38,63)],[(47,5),(47,94)],[(55,63),(64,63)]],
    '5': [[(58,7),(8,7),(8,42),(45,42),(57,53),(57,77),(47,87),(17,87),(7,78),(7,71)]],
}


def registrations(out):
    # Una misma fila viste proa y popa. Reservar aire alrededor de los
    # dos últimos dígitos para usarlos solos en la puerta del tren de nariz.
    for filename, codes in [('matriculas', ('C-215','C-212')), ('numerales', ('C-225','C-240'))]:
        scale = 4
        img = Image.new('RGBA', (512*scale,256*scale))
        d = ImageDraw.Draw(img)
        for row, code in enumerate(codes):
            for x, letter in zip((51,126,197,282,367),code):
                for path in GLYPHS[letter]:
                    points = [((x+u)*scale,(17+128*row+v)*scale) for u,v in path]
                    d.line(points,fill='#111619',width=scale*13,joint='curve')
        img.resize((512,256),Image.Resampling.LANCZOS).save(out/f'a4b_{filename}.png')


def _stamp(skin, center, size, painter, side=1):
    # Coordenadas del dibujo vistas desde fuera. En babor el atlas cilíndrico
    # invierte tanto la vertical como el sentido de lectura.
    w,h = size
    image = Image.new('RGBA',(320,320))
    painter(ImageDraw.Draw(image))
    image = image.resize(size,Image.Resampling.LANCZOS)
    if side < 0:
        image = image.transpose(Image.Transpose.ROTATE_180)
    u,v = center
    skin.paste(image,(round(u-w/2),round(v-h/2)),image)


def _hawk(d):
    # Escudo de proa, sin la leyenda de los parches de uniforme.
    black, gold, silver = '#1b1b1c','#edb534','#c4c9be'
    d.polygon([(55,5),(264,5),(313,260),(160,316),(6,260)],black)
    d.polygon([(64,15),(255,15),(295,225),(24,225)],gold)
    d.polygon([(60,270),(260,270),(160,305)],gold)
    d.polygon([(49,213),(54,183),(68,168),(79,147),(122,129),(197,77),
               (236,40),(243,66),(238,87),(247,81),(246,106),(243,116),(252,106),
               (258,137),(251,139),(262,145),(273,210),(219,197),(169,193),(111,193),
               (78,197)],silver)
    d.polygon([(72,166),(78,141),(101,122),(172,91),(211,62),(242,31),
               (238,60),(217,92),(188,115),(139,137),(109,159),(94,157)],'#303135')
    d.polygon([(50,211),(52,181),(71,158),(90,157),(99,172),(74,177)],'#68635a')
    d.line([(89,161),(103,169),(132,167),(161,185)],'#424543',4)
    for i in range(3):
        d.line([(125+i*18,151-i*10),(138+i*18,151-i*10),(151+i*18,161-i*10)],'#686d6d',3)
    d.ellipse((89,141,102,154),gold)
    d.ellipse((94,142,101,151),black)


def _flag(d):
    d.rectangle((0,0,319,319),'#5d9fbe')
    d.rectangle((0,107,319,212),'#dee2db')
    rays = []
    for i in range(64):
        r = 30 if i%2 else 48
        rays.append((160+.65*r*cos(i*pi/32),160+r*sin(i*pi/32)))
    d.polygon(rays,'#bf8131')
    d.ellipse((144,135,176,185),'#eab547')


def _danger(d):
    d.polygon([(2,4),(317,4),(160,315)],'#b2342c')
    d.line([(20,17),(299,17),(160,290),(20,17)],'#f3d9b3',6)
    for y,w in [(66,76),(96,60),(139,40)]:
        for x in range(160-w,160+w,16):
            d.rectangle((x,y,x+11,y+16),'#f4e9d6')


def _rescue(d):
    d.polygon([(5,243),(208,47),(173,21),(317,4),(288,141),(264,112),(65,313)],'#e4b737')
    for k in range(9):
        x,y = 52+k*18,241-k*17
        d.line([(x,y),(x+22,y+22)],'#443634',9)


def nose(skin, body, side):
    if side<0:
        _stamp(skin,body(4.43,-1.56),(54,94),_hawk,side)
    _stamp(skin,body(2.46,1.14*side),(47,40),_danger,side)
    _stamp(skin,body(2.49,1.59*side),(36,35),_rescue,side)


# Centro, ancho y alto físicos. El margen se comprueba contra la malla.
FLAG = (-4.165, 1.938, .397, .258)


def flag(skin, fin):
    x,y,w,h = FLAG
    u,v = fin(x,y)
    _stamp(skin,(u,v),(round(fin(x+w,y)[0]-u),round(v-fin(x,y+h)[1])),_flag)
