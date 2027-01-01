"""Construtor de peças do mundo: malha com um material só. UV.x = superfície (ver kit.gdshader), UV.y = sorteio, COLOR = cor.
Blender: X = direita de quem olha da rua, -Y = rua, Z = cima. Frente da peça em y = 0, no chão."""
import bpy, math, random, json
from mathutils import Vector

OWN, PAREDE, PORTAO, VIDRO, TIJOLO, TELHA, LAMPADA, METAL, LETREIRO, FIO, LOJA, CONCRETO, ACESO = range(13)
FONTE = "D:/pmsp/jogo/comum/fontes/Overpass.ttf"


def hexa(h):
    if not isinstance(h, str):
        return h
    v = [int(h.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in v)


BRANCO, CINZA, ESCURO = "#dedbd2", "#8f8d87", "#26282a"
TELHA_COR, FIBRO, AZUL_CAIXA = "#80503c", "#86847d", "#3f6a90"
MADEIRA, FERRO, ALUMINIO = "#5a3a24", "#2b2e31", "#a9abab"
TRONCO = "#5b4a3a"


class Peca:
    def __init__(s, nome, semente=1):
        s.nome, s.v, s.f, s.info, s.colisores, s.extra, s.folhas = nome, [], [], [], [], {}, []
        s.o, s.ang = (0, 0, 0), 0.0
        s.r = random.Random(semente)

    # --- posição local: u = direita, w = para fora (rua), v = cima
    def em(s, x=0, y=0, z=0, graus=0):
        s.o, s.ang = (x, y, z), math.radians(graus)
        return s

    def p(s, u, w, v):
        x, y = u, -w
        c, n = math.cos(s.ang), math.sin(s.ang)
        return (s.o[0] + x * c - y * n, s.o[1] + x * n + y * c, s.o[2] + v)

    def face(s, pts, cor=BRANCO, tipo=OWN, fora=None, sorte=0.0, bruto=False):
        """fora = direção local (u, w, v) para onde a face olha; acerta a ordem dos pontos."""
        q = [pt if bruto else s.p(*pt) for pt in pts]
        if fora is not None:
            n = (Vector(q[1]) - Vector(q[0])).cross(Vector(q[2]) - Vector(q[0]))
            if n.dot(Vector(s.p(*fora)) - Vector(s.p(0, 0, 0))) < 0:
                q.reverse()
        k = len(s.v)
        s.v += q
        s.f.append(tuple(range(k, k + len(q))))
        s.info.append((hexa(cor), tipo, sorte, False))

    def caixa(s, u0, u1, w0, w1, v0, v1, cor=BRANCO, tipo=OWN, ch=0.0, sem=""):
        """sem: faces omitidas entre f(rente) t(rás) e(squerda) d(ireita) b(aixo) c(ima). ch = chanfro."""
        if u0 > u1: u0, u1 = u1, u0
        if w0 > w1: w0, w1 = w1, w0
        if v0 > v1: v0, v1 = v1, v0
        c = max(0, min(ch, (u1 - u0) / 2.2, (w1 - w0) / 2.2, (v1 - v0) / 2.2))
        lim = ((u0, u1), (w0, w1), (v0, v1))

        def P(idx, eixo):
            q = [lim[e][idx[e]] for e in range(3)]
            for e in range(3):
                if e != eixo:
                    q[e] += c if idx[e] == 0 else -c
            return tuple(q)

        nomes = ("ed", "tf", "bc")
        for eixo in range(3):
            for lado in (0, 1):
                if nomes[eixo][lado] in sem:
                    continue
                q = []
                for a, b in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    idx = [a, b]; idx.insert(eixo, lado)
                    q.append(P(idx, eixo))
                fora = [0, 0, 0]; fora[eixo] = 1 if lado else -1
                s.face(q, cor, tipo, fora)
        if not c:
            return
        for e1, e2, e3 in ((0, 1, 2), (0, 2, 1), (1, 2, 0)):
            for a in (0, 1):
                for b in (0, 1):
                    if nomes[e1][a] in sem or nomes[e2][b] in sem:
                        continue
                    q = []
                    for t, eixo in ((0, e1), (0, e2), (1, e2), (1, e1)):
                        idx = [0, 0, 0]; idx[e1] = a; idx[e2] = b; idx[e3] = t
                        q.append(P(idx, eixo))
                    fora = [0, 0, 0]; fora[e1] = 1 if a else -1; fora[e2] = 1 if b else -1
                    s.face(q, cor, tipo, fora)
        for i in (0, 1):
            for j in (0, 1):
                for k in (0, 1):
                    if nomes[0][i] in sem or nomes[1][j] in sem or nomes[2][k] in sem:
                        continue
                    idx = [i, j, k]
                    s.face([P(idx, 0), P(idx, 1), P(idx, 2)], cor, tipo, (1 if i else -1, 1 if j else -1, 1 if k else -1))

    def tubo(s, pts, raio, lados=8, cor=CINZA, tipo=OWN, tampa=True, raios=None, liso=True, giro=0.0):
        """Tubo por pontos locais. raios: um por ponto. giro: fração de lado que o contorno roda."""
        P = [Vector(s.p(*q)) for q in pts]
        aneis, ref = [], None
        for i, q in enumerate(P):
            d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
            if ref is None:
                ref = Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))
            a = d.cross(ref).normalized(); b = d.cross(a).normalized()
            r = raios[i] if raios else raio
            aneis.append(len(s.v))
            s.v += [tuple(q + a * math.cos((t + giro) * math.tau / lados) * r + b * math.sin((t + giro) * math.tau / lados) * r) for t in range(lados)]
        for a, b in zip(aneis, aneis[1:]):
            for t in range(lados):
                n = (t + 1) % lados
                s.f.append((a + t, a + n, b + n, b + t)); s.info.append((hexa(cor), tipo, 0.0, liso))
        if tampa:
            for k, inverte in ((aneis[0], True), (aneis[-1], False)):
                b = len(s.v); s.v += [s.v[k + t] for t in range(lados)]
                f = tuple(b + t for t in range(lados))
                s.f.append(f[::-1] if inverte else f); s.info.append((hexa(cor), tipo, 0.0, False))

    # --- arquitetura
    def parede(s, u0, u1, v0, v1, w=0.0, furos=(), tipo=PAREDE, cor=BRANCO):
        """Parede vertical com furos (u0, u1, v0, v1), repartida em poucos retângulos."""
        vs = sorted({v0, v1, *[x for f in furos for x in f[2:4] if v0 < x < v1]})
        for a, b in zip(vs, vs[1:]):
            m = (a + b) / 2
            u = u0
            for f in sorted(f for f in furos if f[2] < m < f[3]):
                if f[0] - u > 1e-4:
                    s.face([(u, w, a), (f[0], w, a), (f[0], w, b), (u, w, b)], cor, tipo, (0, 1, 0))
                u = f[1]
            if u1 - u > 1e-4:
                s.face([(u, w, a), (u1, w, a), (u1, w, b), (u, w, b)], cor, tipo, (0, 1, 0))

    def vao(s, f, w, prof, tipo=PAREDE, cor=BRANCO, chao=True):
        a, b, c, d = f; t = w - prof
        s.face([(a, w, c), (a, t, c), (a, t, d), (a, w, d)], cor, tipo, (1, 0, 0))
        s.face([(b, w, c), (b, t, c), (b, t, d), (b, w, d)], cor, tipo, (-1, 0, 0))
        s.face([(a, w, d), (b, w, d), (b, t, d), (a, t, d)], cor, tipo, (0, 0, -1))
        if chao:
            s.face([(a, w, c), (b, w, c), (b, t, c), (a, t, c)], cor, tipo, (0, 0, 1))

    def janela(s, f, w=0.0, folhas=2, prof=.13, moldura=BRANCO, simples=False, grade=False, peitoril=True, parede=PAREDE):
        a, b, c, d = f; t = w - prof
        s.vao(f, w, prof, parede)
        passo = (b - a) / folhas
        for i in range(folhas):
            x0, x1 = a + i * passo, a + (i + 1) * passo
            s.face([(x0, t, c), (x1, t, c), (x1, t, d), (x0, t, d)], ESCURO, VIDRO, (0, 1, 0), s.r.random())
            if not simples and i:
                s.caixa(x0 - .025, x0 + .025, t, t + .04, c, d, moldura, sem="tbc")
        if not simples:
            for z0, z1 in ((c, c + .05), (d - .05, d)):
                s.caixa(a, b, t, t + .05, z0, z1, moldura, sem="ted")
            for x0, x1 in ((a, a + .05), (b - .05, b)):
                s.caixa(x0, x1, t, t + .05, c, d, moldura, sem="tbc")
        if peitoril:
            s.caixa(a - .06, b + .06, w - .02, w + .07, c - .07, c, CINZA, CONCRETO, ch=0 if simples else .015, sem="t")
        if grade:
            n = max(3, int((b - a) / .16))
            for i in range(n + 1):
                x = a + (b - a) * i / n
                s.caixa(x - .009, x + .009, w + .01, w + .03, c + .02, d - .02, FERRO, PORTAO, sem="tbc")
            for z in (c + .12, (c + d) / 2, d - .12):
                s.caixa(a - .04, b + .04, w + .005, w + .02, z - .012, z + .012, FERRO, PORTAO, sem="t")

    def veneziana(s, f, w=0.0):
        """Janela de alumínio com uma folha de veneziana e uma de vidro."""
        a, b, c, d = f; m = (a + b) / 2
        s.janela(f, w, 2, moldura="#c9c9c4")
        n = 9; h = (d - c - .12) / n
        for i in range(n):
            z = c + .06 + i * h
            s.face([(a + .06, w - .06, z), (m, w - .06, z), (m, w - .09, z + h), (a + .06, w - .09, z + h)], "#c9c9c4", METAL, (0, 1, .2))

    def porta(s, f, w=0.0, tipo=PORTAO, cor=MADEIRA, prof=.12, vidro=True, parede=PAREDE):
        a, b, c, d = f; t = w - prof
        s.vao(f, w, prof, parede, chao=False)
        s.face([(a, t, c), (b, t, c), (b, t, d), (a, t, d)], cor, tipo, (0, 1, 0))
        for z0, z1, vi in ((c + .15, c + .95, False), (c + 1.08, d - .15, vidro)):
            s.caixa(a + .12, b - .12, t, t + .025, z0, z1, cor, VIDRO if vi else tipo, ch=.02, sem="t")
        s.caixa(b - .1, b - .06, t, t + .06, c + .95, c + 1.12, ALUMINIO, METAL, sem="t")

    def rolo(s, f, w=0.0, aberto=0.0, prof=.12, cor=CINZA, tipo=METAL):
        """Porta de enrolar canelada; aberto de 0 a 1."""
        a, b, c, d = f; t = w - prof
        base = c + (d - c) * aberto
        n = max(2, int((d - base) / .16)); h = (d - base) / n
        s.vao(f, w, prof, chao=False)
        for i in range(n):
            z = base + i * h
            s.face([(a, t, z), (b, t, z), (b, t + .03, z + h * .5), (a, t + .03, z + h * .5)], cor, tipo, (0, 1, 0))
            s.face([(a, t + .03, z + h * .5), (b, t + .03, z + h * .5), (b, t, z + h), (a, t, z + h)], cor, tipo, (0, 1, 0))
        s.caixa(a, b, t - .02, t + .05, base - .06, base + .02, ESCURO, METAL, sem="ed")

    def portao(s, u0, u1, v0, v1, w=0.0, cheio=True):
        """Portão de ferro: chapa frisada ou barras."""
        for z0, z1 in ((v1 - .06, v1), (v0, v0 + .08)):
            s.caixa(u0, u1, w - .05, w, z0, z1, FERRO, PORTAO)
        for x in (u0, u1 - .06):
            s.caixa(x, x + .06, w - .05, w, v0, v1, FERRO, PORTAO, sem="bc")
        n = max(2, int((u1 - u0) / (.3 if cheio else .13)))
        if cheio:
            s.face([(u0, w - .035, v0), (u1, w - .035, v0), (u1, w - .035, v1), (u0, w - .035, v1)], FERRO, PORTAO, (0, 1, 0))
            s.face([(u0, w - .04, v0), (u1, w - .04, v0), (u1, w - .04, v1), (u0, w - .04, v1)], FERRO, PORTAO, (0, -1, 0))
        for i in range(1, n):
            x = u0 + (u1 - u0) * i / n
            s.caixa(x - .012, x + .012, w - .035, w - .01, v0, v1, FERRO, PORTAO, sem="tbc" if cheio else "bc")

    def vitrine(s, f, w=0.0, prof=2.4, tema=("#c9b48a", "#b0563c", "#d8d2c2", "#6b7f5b")):
        """Loja aberta: fundo iluminado, prateleiras e balcão."""
        a, b, c, d = f; t = w - prof
        s.vao(f, w, prof, LOJA, "#cfc8b8", chao=False)
        s.face([(a, w, c + .02), (b, w, c + .02), (b, t, c + .02), (a, t, c + .02)], "#8a7d6c", LOJA, (0, 0, 1))
        s.face([(a, t, c), (b, t, c), (b, t, d), (a, t, d)], "#c3b9a4", LOJA, (0, 1, 0))
        for z in (c + .7, c + 1.25, c + 1.8):
            s.caixa(a + .3, b - .3, t, t + .35, z, z + .04, "#7a6a55", LOJA, sem="t")
            x = a + .35
            while x < b - .6:
                l = s.r.uniform(.18, .5); h = s.r.uniform(.2, .42)
                s.caixa(x, min(x + l, b - .32), t + .04, t + .28, z + .04, z + .04 + h, s.r.choice(tema), LOJA, sem="tb")
                x += l + s.r.uniform(.02, .12)
        s.caixa(a + (b - a) * .45, b - .4, t + 1.0, t + 1.5, c, c + 1.0, "#6d543c", LOJA, ch=.03, sem="b")

    def toldo(s, u0, u1, v, w=0.0, avanco=1.3, cores=("#a83a2e", BRANCO), queda=.55, listra=.45):
        n = max(2, round((u1 - u0) / listra))
        perfil = [(0, 0), (avanco * .55, -queda * .42), (avanco, -queda)]
        zb = v - queda
        for i in range(n):
            a = u0 + (u1 - u0) * i / n; b = u0 + (u1 - u0) * (i + 1) / n; cor = cores[i % len(cores)]; m = (a + b) / 2
            for (w0, z0), (w1, z1) in zip(perfil, perfil[1:]):
                q = [(a, w + w0, v + z0), (b, w + w0, v + z0), (b, w + w1, v + z1), (a, w + w1, v + z1)]
                s.face(q, cor, OWN, (0, .4, 1))
                s.face([(x, y, z - .012) for x, y, z in q], cor, OWN, (0, -.4, -1))
            for dw, fora in ((0, (0, 1, 0)), (-.01, (0, -1, 0))):
                k = w + avanco + dw
                s.face([(a, k, zb), (a, k, zb - .16), (m, k, zb - .25), (b, k, zb - .16), (b, k, zb)], cor, OWN, fora)
        for x in (u0 + .05, u1 - .05):
            s.tubo([(x, w, v - queda - .3), (x, w + avanco - .03, v - queda - .02)], .015, 5, ALUMINIO, METAL, False)

    def marquise(s, u0, u1, v, avanco=1.2, esp=.18, w=0.0):
        s.caixa(u0, u1, w, w + avanco, v, v + esp, CINZA, CONCRETO, ch=.03, sem="t")

    def telhado(s, x0, x1, y0, y1, z, alt=1.5, beiral=.45, cor=TELHA_COR, tipo=TELHA, quatro=False, oitao=PAREDE):
        """Cumeeira ao longo de X. Coordenadas da peça (y cresce para o fundo)."""
        s.em()
        a, b, c, d = x0 - beiral, x1 + beiral, y0 - beiral, y1 + beiral; m = (y0 + y1) / 2
        z0 = z - beiral * alt / ((y1 - y0) / 2); topo = z + alt
        r = (d - c) / 2 if quatro else 0
        if quatro and b - a < 2 * r + .4:
            r = (b - a) / 2 - .2
        ea, eb = a + r, b - r

        def f(pts, cr=cor, tp=tipo):
            s.face(pts, cr, tp, bruto=True)
        f([(a, c, z0), (b, c, z0), (eb, m, topo), (ea, m, topo)])
        f([(b, d, z0), (a, d, z0), (ea, m, topo), (eb, m, topo)])
        if quatro:
            f([(b, c, z0), (b, d, z0), (eb, m, topo)])
            f([(a, d, z0), (a, c, z0), (ea, m, topo)])
        else:
            f([(x1, y0, z), (x1, y1, z), (x1, m, topo - .02)], BRANCO, oitao)
            f([(x0, y1, z), (x0, y0, z), (x0, m, topo - .02)], BRANCO, oitao)
        f([(a, d, z0 - .02), (b, d, z0 - .02), (b, c, z0 - .02), (a, c, z0 - .02)], MADEIRA, OWN)
        s.caixa(a, b, -c - .02, -c + .03, z0 - .14, z0 + .01, MADEIRA)
        s.caixa(a, b, -d - .03, -d + .02, z0 - .14, z0 + .01, MADEIRA)
        s.tubo([(ea, -m, topo + .01), (eb, -m, topo + .01)], .11, 6, cor, tipo)

    def laje(s, x0, x1, y0, y1, z, platibanda=.7, esp=.15, tipo=PAREDE):
        """Cobertura plana com platibanda e rufo."""
        s.em()
        s.face([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], "#7c7972", CONCRETO, bruto=True)
        if platibanda <= 0:
            return
        for a, b, c, d in ((x0, x1, y0, y0 + esp), (x0, x1, y1 - esp, y1), (x0, x0 + esp, y0 + esp, y1 - esp), (x1 - esp, x1, y0 + esp, y1 - esp)):
            s.caixa(a, b, -d, -c, z, z + platibanda, BRANCO, tipo, sem="bc")
            s.caixa(a - .03, b + .03, -d - .03, -c + .03, z + platibanda, z + platibanda + .05, CINZA, CONCRETO, ch=.012)

    def corpo(s, x0, x1, y0, y1, z0, z1, frente=(), fundo=(), lados=(), tipo=PAREDE, cega=None, chanfro=.05):
        """Volume com janelas: listas de furos por face. As da frente ficam por conta de quem chama; as outras saem simples.
        Termina com a posição local na frente do volume."""
        cega = tipo if cega is None else cega
        c = chanfro
        s.em(0, y0); s.parede(x0 + c, x1 - c, z0, z1, 0, frente, tipo)
        s.em(0, y1, 0, 180); s.parede(-x1, -x0, z0, z1, 0, fundo, cega)
        for f in fundo:
            s.janela(f, 0, 1, simples=True, parede=cega)
        for x, g in ((x1, 90), (x0, -90)):
            s.em(x, 0, 0, g)
            u0, u1 = (y0 + c, y1) if g == 90 else (-y1, -y0 - c)
            fs = [f if g == 90 else (-f[1], -f[0], f[2], f[3]) for f in lados]
            s.parede(u0, u1, z0, z1, 0, fs, cega)
            for f in fs:
                s.janela(f, 0, 1, simples=True, parede=cega)
        s.em()
        s.face([(x0, y0 + c, z0), (x0 + c, y0, z0), (x0 + c, y0, z1), (x0, y0 + c, z1)], BRANCO, tipo, bruto=True)
        s.face([(x1 - c, y0, z0), (x1, y0 + c, z0), (x1, y0 + c, z1), (x1 - c, y0, z1)], BRANCO, tipo, bruto=True)
        s.em(0, y0)

    def caixa_dagua(s, x, y, z, r=.62):
        s.em()
        s.caixa(x - r, x + r, -y - r, -y + r, z, z + .5, CINZA, CONCRETO, ch=.02, sem="b"); z += .5
        s.tubo([(x, -y, z + a) for a in (0, .75, .76, .86, 1.0)], 0, 12, AZUL_CAIXA, OWN, True, [r * .84, r, r * 1.08, r * 1.06, r * .3])

    def antena(s, x, y, z):
        s.em()
        s.tubo([(x, -y, z), (x, -y, z + 1.9)], .016, 4, ALUMINIO, METAL, False)
        s.tubo([(x - .5, -y, z + 1.75), (x + .5, -y, z + 1.75)], .01, 3, ALUMINIO, METAL, False)
        for i in range(6):
            u = x - .5 + i * .2; l = .38 - i * .035
            s.tubo([(u, -y - l, z + 1.75), (u, -y + l, z + 1.75)], .007, 3, ALUMINIO, METAL, False)

    def parabolica(s, x, y, z):
        s.em()
        s.tubo([(x, -y, z), (x, -y, z + .5)], .025, 5, CINZA, METAL, False)
        s.tubo([(x, -y, z + .5), (x, -y + .07, z + .55), (x, -y + .16, z + .62)], 0, 12, "#b9b7b0", OWN, True, [.05, .27, .38])

    def ar(s, u, v, w=0.0):
        """Condensadora de ar na fachada (posição local)."""
        s.caixa(u - .4, u + .4, w + .05, w + .33, v, v + .55, "#cfcfca", OWN, ch=.02)
        s.tubo([(u - .08, w + .33, v + .28), (u - .08, w + .345, v + .28)], .21, 12, ESCURO, METAL)

    def relogio(s, u, w=0.0):
        s.caixa(u - .2, u + .2, w, w + .1, 1.1, 1.7, CINZA, METAL, ch=.015, sem="t")
        s.caixa(u - .1, u + .1, w + .1, w + .105, 1.3, 1.5, ESCURO, VIDRO, sem="t")

    def cano(s, u, v0, v1, w=0.0):
        s.tubo([(u, w + .05, v0), (u, w + .05, v1)], .045, 6, "#a7a49b", OWN, False)

    def arvore(s, x, y, alt=5.5, copa=2.2, n=46, z=0.0, tronco=.14):
        """Tronco com galhos; as folhas são cartões num material à parte."""
        s.em(); r = s.r
        t = (x + r.uniform(-.3, .3), -y + r.uniform(-.3, .3), z + alt * .5)
        s.tubo([(x, -y, z - .1), (x, -y, z + .25), ((x + t[0]) / 2, (-y + t[1]) / 2, z + alt * .28), t], 0, 7, TRONCO, OWN, False,
               [tronco * 1.6, tronco, tronco * .85, tronco * .6])
        # Copa em cinco tufos desiguais na ponta dos galhos e um no alto: silhueta de árvore, não de bola.
        for i in range(5):
            a = i * math.tau / 5 + r.uniform(-.35, .35); d = copa * r.uniform(.5, .72); h = z + alt * r.uniform(.66, .84)
            q = (t[0] + math.cos(a) * d, t[1] + math.sin(a) * d, h)
            s.tubo([t, q], 0, 5, TRONCO, OWN, False, [tronco * .5, tronco * .18])
            k = r.uniform(.44, .62)
            s.folhas.append((q[0], -q[1], h + .1, copa * k, copa * k * .72, n // 6))
        s.folhas.append((t[0], -t[1], z + alt * .9, copa * .62, copa * .42, n // 5))

    def texto(s, txt, u, v, w, alt, cor=BRANCO, tipo=LETREIRO, prof=.05, peso=0.0, chapada=False):
        """Letra em relevo (Overpass), centrada em u, com a base em v. chapada: só a face da frente, para letra miúda."""
        c = bpy.data.curves.new("t", "FONT"); c.body = txt; c.font = bpy.data.fonts.load(FONTE, check_existing=True)
        c.size = alt * 1.4; c.extrude = prof / 2; c.resolution_u = 2; c.align_x = "CENTER"; c.offset = peso
        o = bpy.data.objects.new("t", c); bpy.context.collection.objects.link(o)
        dg = bpy.context.evaluated_depsgraph_get(); av = o.evaluated_get(dg); me = av.to_mesh()
        k = len(s.v)
        s.v += [s.p(u + q.co.x, w + prof / 2 + q.co.z, v + q.co.y) for q in me.vertices]
        for f in me.polygons:
            if f.normal.z > (.9 if chapada else -.9):
                s.f.append(tuple(k + i for i in f.vertices)); s.info.append((hexa(cor), tipo, 0.0, False))
        av.to_mesh_clear(); bpy.data.objects.remove(o)

    def col(s, x0, x1, y0, y1, z0, z1):
        s.colisores.append([round(q, 3) for q in ((x0 + x1) / 2, (z0 + z1) / 2, -(y0 + y1) / 2, x1 - x0, z1 - z0, y1 - y0)])

    def objetos(s):
        me = bpy.data.meshes.new(s.nome)
        me.from_pydata([tuple(q) for q in s.v], [], s.f)
        uv = me.uv_layers.new(name="UVMap"); cor = me.color_attributes.new("Cor", "FLOAT_COLOR", "CORNER")
        for f, (c, t, r, liso) in zip(me.polygons, s.info):
            f.use_smooth = liso
            for i in f.loop_indices:
                uv.data[i].uv = (t, 1.0 - r)  # o glTF inverte V
                cor.data[i].color = (*c, 1.0)
        me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0
        o = bpy.data.objects.new(s.nome, me); bpy.context.collection.objects.link(o)
        return [o, s._folhagem()] if s.folhas else [o]

    def _folhagem(s):
        """Cartões com normal esférica: a copa recebe luz como volume, não como papel."""
        V, F, N, U, r = [], [], [], [], s.r
        for x, y, z, raio, meia, n in s.folhas:
            c = Vector((x, y, z))
            for i in range(n):
                h = 1 - 2 * (i + .5) / n; a = i * 2.39996
                e = math.sqrt(1 - h * h); k = r.uniform(.55, 1.0)
                d = Vector((math.cos(a) * e * raio * k, math.sin(a) * e * raio * k, h * meia * k))
                t = r.uniform(.5, .72) * raio
                nr = (Vector((d.x, d.y, d.z * raio / meia)).normalized() + Vector((r.uniform(-.5, .5), r.uniform(-.5, .5), r.uniform(0, .5)))).normalized()
                u = nr.cross(Vector((0, 0, 1)) if abs(nr.z) < .9 else Vector((1, 0, 0))).normalized(); w = nr.cross(u)
                g = r.random() * math.tau
                u, w = u * math.cos(g) + w * math.sin(g), w * math.cos(g) - u * math.sin(g)
                b = len(V); p = c + d
                V += [p - u * t - w * t, p + u * t - w * t, p + u * t + w * t, p - u * t + w * t]
                F.append((b, b + 1, b + 2, b + 3)); U += [(0, 0), (1, 0), (1, 1), (0, 1)]
                N += [(d.normalized() + Vector((0, 0, .35))).normalized()] * 4
        me = bpy.data.meshes.new(s.nome + "_folhas"); me.from_pydata(V, [], F)
        uv = me.uv_layers.new(name="UVMap")
        for i, q in enumerate(U):
            uv.data[i].uv = q
        for f in me.polygons:
            f.use_smooth = True
        me.normals_split_custom_set_from_vertices(N)
        o = bpy.data.objects.new(s.nome + "_folhas", me); bpy.context.collection.objects.link(o)
        return o


def limpar():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def exportar(pecas, arquivo, medidas):
    """Grava o .glb e o .json de medidas (já em eixos do Godot: x, cima, -y)."""
    dados, total = {}, 0
    for p in pecas:
        for o in p.objetos():
            o.data.calc_loop_triangles(); n = len(o.data.loop_triangles); total += n
            print("  %-24s %5d tri" % (o.name, n))
        xs, ys, zs = zip(*p.v)
        d = {"l": round(max(xs) - min(xs), 3), "p": round(max(ys), 3), "h": round(max(zs), 3), "colisores": p.colisores}
        d.update(p.extra); dados[p.nome] = d
    bpy.ops.export_scene.gltf(filepath=arquivo, export_format="GLB", export_yup=True, export_animations=False, export_skins=False,
                              export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    json.dump(dados, open(medidas, "w", encoding="utf8"), indent=1, ensure_ascii=False)
    print("TOTAL", total, "tri em", len(pecas), "peças")
