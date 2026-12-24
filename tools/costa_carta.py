"""Vector de la carta. python3 tools/costa_carta.py /ruta/ne_10m_land.zip
Natural Earth, land 1:10m v5.1.1. Dominio público. Requiere Shapely 2.
https://www.naturalearthdata.com/downloads/10m-physical-vectors/10m-land/
"""
import struct
import sys
import zipfile
from pathlib import Path

from shapely import Polygon, box, union_all
from shapely.affinity import affine_transform

# Croquis regional de 1432 x 702. El encuadre coincide con planning_chart.gd.
FRAME = box(-72.8, -54.55, -55.3, -49.2)
WIDTH, HEIGHT = 1432, 702


def edges(source):
    # SHP poligonal. Sólo interesan los contornos exteriores de esta ventana.
    with zipfile.ZipFile(source) as archive:
        data = archive.read('ne_10m_land.shp')
    start = 100
    while start < len(data):
        words, = struct.unpack_from('>i', data, start + 4)
        pos = start + 8
        start = pos + words * 2
        kind, l, b, r, t, count, size = struct.unpack_from('<i4d2i', data, pos)
        if kind != 5 or not FRAME.intersects(box(l, b, r, t)):
            continue
        offsets = list(struct.unpack_from(f'<{count}i', data, pos+44)) + [size]
        xy = pos + 44 + 4*count
        for a, z in zip(offsets, offsets[1:]):
            points = list(struct.iter_unpack('<dd', data[xy+a*16:xy+z*16]))
            if any(-73 < x < -55 and -55 < y < -49 for x, y in points):
                polygon = Polygon(points)
                if not polygon.exterior.is_ccw and polygon.area > 0.00014:
                    yield polygon.intersection(FRAME)


def main(source):
    x, y, u, v = FRAME.bounds
    sx, sy = WIDTH/(u-x), HEIGHT/(y-v)
    land = affine_transform(union_all(list(edges(source))), [sx, 0, 0, sy, -x*sx, -v*sy])
    paths = []
    for poly in land.simplify(.56).geoms:
        if poly.area > 1.8:
            pts = ' '.join(f'{a:.1f},{b:.1f}' for a, b in poly.exterior.coords[:-1])
            paths.append(f'M{pts}Z')
    svg = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH*2}" height="{HEIGHT*2}" viewBox="0 0 {WIDTH} {HEIGHT}">',
           '<!-- Made with Natural Earth. Croquis de instrucción, sin escala. -->']
    # Franjas de tinta alrededor de la costa. No representan profundidades.
    for width, color, fill in [(32,'#a7bdba','none'), (25,'#ced5c3','none'),
                               (18,'#9bb5b3','none'), (11,'#85a3a6','none'),
                               (2.3,'#394b48','#abaf82')]:
        svg.append(f'<path stroke="{color}" stroke-width="{width}" stroke-linejoin="round" fill="{fill}" d="' +
                   '\n'.join(paths) + '"/>')
    svg.append('</svg>')
    Path('assets/textures/hangar/costa.svg').write_text('\n'.join(svg)+'\n')
    print(len(paths), 'contornos')


if __name__ == '__main__':
    main(sys.argv[1])
