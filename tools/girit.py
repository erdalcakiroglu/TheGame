"""Build the offline Crete atlas from the supplied Turkish SVG. Python 3, stdlib only."""
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from html import escape

root = Path(__file__).resolve().parents[1]
source = Path(sys.argv[1])
layers = {g.get('id'): g for g in ET.parse(source).getroot()}
out = root / 'docs' / 'girit'
out.mkdir(parents=True, exist_ok=True)
sea = ['318888','236d78','195869','144c61','113f55','10374e','0d3046','0b293e','09243a','081f33']
land = ['b6be80','99ad6b','839d5c','657f4c','62734b','888054','a38b60','bd9e75','d4b897','eee0ca']
bounds = [0,50,100,250,500,750,1000,1250,1500,2000,2500]
parts = []
def draw(ids, colors, heights=False):
    for i, (n, color) in enumerate(zip(ids, colors)):
        tag = f'data-band="{bounds[i]}–{bounds[i+1]} m" ' if heights else ''
        parts.append(f'<g {tag}fill="#{color}">')
        for item in layers['layer'+str(n)]:
            if item.get('d'):
                transform = escape(item.get('transform',''))
                parts.append(f'<path transform="{transform}" d="{item.get("d")}"/>')
        parts.append('</g>')

def relief(n, opacity):
    obj = layers['layer'+str(n)][0]
    data = ''.join(obj.get('{http://www.w3.org/1999/xlink}href').split())
    assert data.startswith('data:image/png;base64,')
    parts.append(f'<image class="shade" pointer-events="none" opacity="{opacity}" width="3370" height="{obj.get("height")}" href="{data}"/>')

parts.append(f'<rect width="3370" height="1600" fill="#{sea[0]}"/>')
draw([17,20,30,34,35,37,38,39,40],sea[1:])
relief(41,0.28)
draw([11,1,2,3,4,18,5,6,8,15],land,True)
relief(16,1)
draw([7],sea)
parts.append(f'<path pointer-events="none" fill="none" stroke="#bce5c4" stroke-width="1.5" d="{layers["layer11"][0].get("d")}"/>')
key = ''.join(f'<rect x="{i*95}" width="95" height="17" fill="#{c}"/><text x="{i*95}" y="46">{bounds[i]}</text>' for i,c in enumerate(land))
template = Path(__file__).with_name('girit.html.in').read_text(encoding='utf8')
(out / 'girit.html').write_text(template.replace('@LAYERS@',''.join(parts)).replace('@KEY@',key), encoding='utf8')
