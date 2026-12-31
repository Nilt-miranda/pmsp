"""Confere sem abrir o Godot: ponto livre (raio 0,28), alcançável a pé e olhando para algo. uso: python conferir.py [ids]"""
import json, math, pathlib, sys
from plantas import PLANTAS
A = pathlib.Path(__file__).resolve().parent
R, P = .28, .1
for id in sys.argv[1:] or PLANTAS:
    p = PLANTAS[id]
    cs = [(c, t, math.radians(g)) for c, t, g in json.loads((A / "colisoes" / f"{id}.json").read_text("utf8"))["colisoes"]
          if c[1] - t[1] / 2 < 1.8 and c[1] + t[1] / 2 > .06]

    def dist(x, z, corpo=cs):
        m, q = 9, None
        for c, t, g in corpo:
            dx, dz = x - c[0], z - c[2]
            lx, lz = dx * math.cos(g) - dz * math.sin(g), dx * math.sin(g) + dz * math.cos(g)
            d = math.hypot(max(0, abs(lx) - t[0] / 2), max(0, abs(lz) - t[2] / 2))
            if d < m:
                m, q = d, (c, t)
        return m, q
    ex, ez = p["entrada"]
    vis, fila = {(0, 0)}, [(0, 0)]
    while fila:
        i, j = fila.pop()
        for a, b in ((i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)):
            if (a, b) not in vis and abs(a) < 300 and abs(b) < 300 and dist(ex + a * P, ez + b * P)[0] > R:
                vis.add((a, b))
                fila.append((a, b))
    for n, (x, z, g) in {**p["pontos"], **p.get("extras", {})}.items():
        d, q = dist(x, z)
        if d < R:
            print(f"{id}/{n}: apertado ({d:.2f} m) por {q}")
        elif n in p["pontos"]:
            if (round((x - ex) / P), round((z - ez) / P)) not in vis:
                print(f"{id}/{n}: não se chega a pé")
            s, c = math.sin(math.radians(g)), math.cos(math.radians(g))
            f = next((k * .05 for k in range(36) if dist(x - s * k * .05, z - c * k * .05)[0] < .01), None)
            if f is None or f < .4 or f > 1.0:
                print(f"{id}/{n}: objeto a {f} m")
print("conferido")
