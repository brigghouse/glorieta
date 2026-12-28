"""Icono: una glorieta desde arriba con un coche rojo. Se dibuja a 1024 sin transparencia."""
import math
import sys
from pathlib import Path

import cairocffi as cairo

R = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(R / "Herramientas"))
import escenas as s

N = 1024


def icono(sal, fondo, asfalto, verde, linea):
    im = cairo.ImageSurface(cairo.FORMAT_RGB24, N, N)
    c = cairo.Context(im)
    s.rgb(c, fondo)
    c.paint()
    m = N / 2
    for a in range(4):
        c.save()
        c.translate(m, m)
        c.rotate(a * math.pi / 2)
        c.rectangle(-125, 0, 250, 700)
        s.rgb(c, asfalto)
        c.fill()
        c.rectangle(-9, 440, 18, 200)
        s.rgb(c, linea)
        c.fill()
        c.restore()
    c.arc(m, m, 400, 0, 7)
    s.rgb(c, asfalto)
    c.fill()
    c.arc(m, m, 172, 0, 7)
    s.rgb(c, linea)
    c.fill()
    c.arc(m, m, 148, 0, 7)
    s.rgb(c, verde)
    c.fill()
    g = -38
    rad = 286
    x, y = m + rad * math.cos(math.radians(g)), m - rad * math.sin(math.radians(g))
    c.set_line_width(20)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.arc(m, m, rad, math.radians(-g + 28), math.radians(-g + 28 + 250))
    c.set_dash([52, 58])
    s.rgb(c, linea)
    c.stroke()
    c.set_dash([])
    c.save()
    c.translate(x, y)
    c.rotate(math.radians(-g))
    c.scale(6.9, 6.9)
    ll = s.letra
    s.letra = lambda *a, **k: None
    s.vehiculo(c, {"id": "A"}, 0, 0, 0)
    s.letra = ll
    c.restore()
    im.write_to_png(str(sal))


d = R / "Glorieta/Recursos/Assets.xcassets/AppIcon.appiconset"
d.mkdir(parents=True, exist_ok=True)
icono(d / "claro.png", (.80, .87, .78), (.24, .26, .29), (.36, .66, .38), (1, 1, 1))
icono(d / "oscuro.png", (.07, .09, .08), (.20, .22, .25), (.22, .50, .27), (.93, .94, .95))
(d / "Contents.json").write_text("""{"images":[{"filename":"claro.png","idiom":"universal","platform":"ios","size":"1024x1024"},{"appearances":[{"appearance":"luminosity","value":"dark"}],"filename":"oscuro.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
""")
