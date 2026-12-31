"""Kit repetido da cidade: casas, sobrados, prédios, galpões, barracos, rua. Uso: jogo.py blender kit.py"""
import sys, math, random
sys.path.insert(0, "D:/pmsp/fontes_3d/mundo")
sys.dont_write_bytecode = True
from pecas import *

limpar()
TODAS = []


def peca(nome, larg, semente=1, **extra):
    p = Peca(nome, semente); p.extra = dict(l=larg, **extra); TODAS.append(p); return p


def muro_frente(p, L, portoes, h=2.3, cheio=True, grade=False):
    """Muro na testada com pilares; portoes = [(u0, u1, cheio)]."""
    p.em()
    u = -L / 2
    for a, b, ch in sorted(portoes) + [(L / 2, L / 2, None)]:
        if a - u > .05:
            hm = .8 if grade else h
            p.caixa(u, a, -.16, 0, 0, hm, BRANCO, PAREDE, sem="bed")
            p.caixa(u - .02, a + .02, -.19, .03, hm, hm + .06, CINZA, CONCRETO, ch=.015)
            if grade:
                p.portao(u, a, hm + .06, h, -.05, cheio=False)
        if ch is None:
            break
        for x in (a - .22, b):
            p.caixa(x, x + .22, -.2, .04, 0, h + .12, BRANCO, PAREDE, ch=.02, sem="b")
        p.portao(a, b, .05, h - .05, -.05, ch)
        u = b
    p.col(-L / 2, L / 2, 0, .2, 0, max(h, 2.4))


def divisas(p, L, y0, y1, h=2.1):
    """Muros laterais do recuo e piso do quintal da frente."""
    p.em()
    for x in (-L / 2, L / 2 - .12):
        p.caixa(x, x + .12, -y1, -y0, 0, h, CINZA, CONCRETO, sem="btf")
    p.face([(-L / 2, -y0, .02), (L / 2, -y0, .02), (L / 2, -y1, .02), (-L / 2, -y1, .02)], "#8f8778", OWN, (0, 0, 1))


def planta(p, u, w, v=0.0, r=.35, cor="#4a6b34"):
    """Vaso ou moita de folhas largas."""
    p.tubo([(u, w, v), (u, w, v + .3)], 0, 8, "#a0563a", OWN, True, [r * .42, r * .6])
    for i in range(9):
        a = i * 2.4; k = r * (1.1 if i % 2 else .75); c, s = math.cos(a), math.sin(a)
        q = [(u - s * .05, w + c * .05, v + .28), (u + s * .05, w - c * .05, v + .28), (u + c * k + s * .07, w + s * k - c * .07, v + .3 + r * 1.3), (u + c * k * 1.5, w + s * k * 1.5, v + .3 + r), ]
        p.face(q, cor, OWN); p.face(q[::-1], cor, OWN)


# ------------------------------------------------------------------ casas térreas
def terrea_a():
    p = peca("terrea_a", 9, 11, garagem=[2.6, 3.0])
    muro_frente(p, 9, [(1.1, 4.1, True), (-1.2, -.2, True)])
    divisas(p, 9, .2, 5)
    f = [(-3.7, -1.9, 1.0, 2.2), (-.9, 0, .1, 2.2), (1.3, 3.3, 1.0, 2.2)]
    p.corpo(-4.5, 4.5, 5, 15, 0, 3.1, f, [(-2.5, -1.3, 1, 2.1), (1, 2.2, 1, 2.1)])
    p.veneziana(f[0]); p.porta(f[1]); p.janela(f[2], 0, 3, grade=True)
    p.caixa(1.0, 4.4, 0, 4.6, 2.62, 2.74, CINZA, CONCRETO, ch=.03)
    for u in (1.15, 4.2): p.caixa(u - .1, u + .1, 4.3, 4.5, 0, 2.62, BRANCO, PAREDE, ch=.02, sem="bc")
    planta(p, -3.9, 3.8); planta(p, -1.6, .5, r=.3)
    p.telhado(-4.5, 4.5, 5, 15, 3.1, 1.6)
    p.antena(-2.5, 10, 4.5); p.col(-4.5, 4.5, 5, 15, 0, 3.4)


def terrea_b():
    p = peca("terrea_b", 10, 12, garagem=[-2.9, 3.0])
    muro_frente(p, 10, [(-4.4, -1.4, False), (.2, 1.2, False)], h=2.1, grade=True)
    divisas(p, 10, .2, 5.5)
    f = [(-4.2, -2.2, 1.0, 2.2), (.3, 1.2, .1, 2.2), (2.2, 4.2, .9, 2.2)]
    p.corpo(-5, 5, 5.5, 15.5, 0, 3.0, f, [(-3, -1.8, 1, 2.1), (1.5, 2.7, 1, 2.1)])
    p.janela(f[0], 0, 2, grade=True); p.porta(f[1]); p.veneziana(f[2])
    p.caixa(-.5, 5.0, 0, 1.7, 2.5, 2.6, MADEIRA, OWN, ch=.02)
    for i in range(10):
        a = -.5 + .55 * i
        p.face([(a, 0, 2.95), (a + .55, 0, 2.95), (a + .55, 1.9, 2.55), (a, 1.9, 2.55)], TELHA_COR, TELHA, (0, .3, 1))
    for u in (-.4, 2.0, 4.85): p.tubo([(u, 1.6, 0), (u, 1.6, 2.5)], .07, 8, BRANCO, OWN, False)
    for u, w in ((2.6, 4.4), (3.6, 3.9), (4.3, 4.6), (-.4, 4.6)): planta(p, u, w, r=.45, cor="#55783a")
    p.telhado(-5, 5, 5.5, 15.5, 3.0, 1.9, quatro=True)
    p.caixa_dagua(3.4, 14.6, 3.0, .55); p.col(-5, 5, 5.5, 15.5, 0, 3.4)


def terrea_c():
    p = peca("terrea_c", 8, 13, garagem=[2.2, 2.8])
    muro_frente(p, 8, [(.8, 3.6, True), (-.6, .3, True)], h=2.0)
    divisas(p, 8, .2, 3)
    f = [(-3.4, -2.0, 1.0, 2.2), (-1.2, -.3, .1, 2.2), (.9, 3.5, .05, 2.4)]
    p.corpo(-4, 4, 3, 14, 0, 3.0, f, [(-2.5, -1.3, 1, 2.1)], cega=TIJOLO)
    p.janela(f[0], 0, 2, grade=True); p.porta(f[1], vidro=False); p.rolo(f[2], cor="#7d7f80")
    p.laje(-4, 4, 3, 14, 3.0, .9)
    p.em(0, 3); p.caixa(-4.05, 4.05, 0, .06, 2.92, 3.04, CINZA, CONCRETO, ch=.02, sem="t")
    p.caixa_dagua(-2.4, 11, 3.0); p.parabolica(2.5, 6, 3.0); p.col(-4, 4, 3, 14, 0, 3.9)
    p.em(); planta(p, -3.3, -.6 - .4, r=.4)


# ------------------------------------------------------------------ sobrados
def sobrado_a():
    p = peca("sobrado_a", 7, 21, garagem=[1.5, 2.9])
    muro_frente(p, 7, [(0.05, 2.95, True), (-1.9, -1.0, True)], h=2.3)
    divisas(p, 7, .2, 3.5)
    a = [(-3.0, -1.6, 1.0, 2.2), (-1.1, -.2, .1, 2.2), (.3, 3.1, .05, 2.45)]
    b = [(-2.9, -1.1, 3.9, 5.1), (.5, 2.7, 3.1, 5.2)]
    p.corpo(-3.5, 3.5, 3.5, 14, 0, 6.0, a + b, [(-2.2, -1, 1, 2.1), (-2.2, -1, 4, 5.1), (1, 2.2, 4, 5.1)], [(8, 9, 4, 5)])
    p.janela(a[0], 0, 2, grade=True); p.porta(a[1])
    p.vao(a[2], 0, 2.5); p.em(0, 6.0); p.face([(.3, 0, .05), (3.1, 0, .05), (3.1, 0, 2.45), (.3, 0, 2.45)], ESCURO, OWN, (0, 1, 0)); p.em(0, 3.5)
    p.veneziana(b[0]); p.janela(b[1], 0, 3, peitoril=False)
    p.caixa(.1, 3.45, 0, 1.2, 2.9, 3.06, CINZA, CONCRETO, ch=.03, sem="t"); p.portao(.15, 3.4, 3.1, 4.05, 1.17, False)
    for u in (.12, 3.38): p.caixa(u - .02, u + .02, 0, 1.17, 3.98, 4.05, FERRO, PORTAO, sem="t")
    p.caixa(-3.52, 3.52, 0, .05, 2.86, 2.98, CINZA, CONCRETO, sem="t")
    p.telhado(-3.5, 3.5, 3.5, 14, 6.0, 1.5, .4)
    p.antena(1.5, 9, 7.3); p.col(-3.5, 3.5, 3.5, 14, 0, 6.6)


def sobrado_b():
    p = peca("sobrado_b", 8, 22, garagem=[-2.0, 3.0])
    muro_frente(p, 8, [(-3.5, -.5, False), (1.0, 1.9, False)], h=2.2)
    divisas(p, 8, .2, 3)
    a = [(-3.6, -.4, .05, 2.5), (.9, 1.8, .1, 2.2), (2.4, 3.6, 1.0, 2.2)]
    b = [(-3.3, -.9, 3.9, 5.2), (1.2, 3.3, 3.9, 5.2)]
    p.corpo(-4, 4, 3, 14, 0, 6.2, a + b, [(-2.2, -1, 4, 5.1), (1, 2.2, 4, 5.1)], [(8, 9, 4, 5)])
    p.vao(a[0], 0, 3); p.em(0, 6); p.face([(-3.6, 0, .05), (-.4, 0, .05), (-.4, 0, 2.5), (-3.6, 0, 2.5)], "#6d675d", OWN, (0, 1, 0)); p.em(0, 3)
    p.porta(a[1]); p.janela(a[2], 0, 2, grade=True); p.janela(b[0], 0, 3); p.veneziana(b[1])
    p.caixa(-4.1, 4.1, 0, .8, 2.85, 3.0, CINZA, CONCRETO, ch=.03, sem="t")
    p.caixa(-.2, .2, 0, .12, 3.0, 6.2, "#7a4a36", TIJOLO, sem="tb")
    p.laje(-4, 4, 3, 14, 6.2, .75); p.caixa_dagua(2.4, 12, 6.2); p.caixa_dagua(.8, 12, 6.2); p.parabolica(-2.8, 5, 6.2)
    p.em(0, 3); p.ar(3.1, 3.05); p.col(-4, 4, 3, 14, 0, 6.9)


def sobrado_loja_a():
    p = peca("sobrado_loja_a", 8, 23, letreiro=[-1.0, 3.3, .1, 4.4])
    a = [(-3.6, 1.6, .02, 2.7), (2.4, 3.3, .05, 2.3)]
    b = [(-3.2, -1.6, 4.3, 5.6), (-.8, .8, 4.3, 5.6), (1.6, 3.2, 4.3, 5.6)]
    p.corpo(-4, 4, 0, 15, 0, 6.7, a + b, [(-2.2, -1, 1, 2.1), (1, 2.2, 4.4, 5.4)], cega=TIJOLO)
    p.vitrine(a[0]); p.porta(a[1], vidro=False)
    for f in b: p.janela(f, 0, 2)
    p.toldo(-3.8, 1.8, 2.98, .02, 1.25, ("#2f5a3f", BRANCO), .5)
    p.caixa(-4, 4, 0, .07, 3.6, 3.74, CINZA, CONCRETO, ch=.02, sem="t"); p.caixa(-4.04, 4.04, 0, .16, 6.2, 6.45, CINZA, CONCRETO, ch=.04, sem="t")
    p.ar(2.4, 3.8); p.cano(3.85, 0, 6.2); p.relogio(1.98)
    p.laje(-4, 4, 0, 15, 6.7, .5); p.caixa_dagua(-2, 12, 6.7); p.antena(2.6, 10, 6.7); p.col(-4, 4, 0, 15, 0, 7.2)


def sobrado_loja_b():
    p = peca("sobrado_loja_b", 10, 24, letreiro=[-3.1, 3.27, .1, 3.2])
    a = [(-4.6, -.5, .02, 2.7), (.9, 3.4, .02, 2.7), (3.85, 4.7, .05, 2.3)]
    b = [(-4.2, -2.0, 4.2, 5.5), (-1.0, 1.0, 3.6, 5.6), (2.0, 4.2, 4.2, 5.5)]
    c = [(-4.2, -2.0, 7.2, 8.5), (-1.0, 1.0, 7.2, 8.5), (2.0, 4.2, 7.2, 8.5)]
    p.corpo(-5, 5, 0, 15, 0, 9.4, a + b + c, [(-3, -1.8, 4, 5.1), (1, 2.2, 4, 5.1), (1, 2.2, 7, 8.1)], cega=CONCRETO)
    p.vitrine(a[0], tema=("#3f5f7a", "#b0563c", "#c9b48a", "#d8d2c2")); p.rolo(a[1], cor="#6f7678"); p.porta(a[2], vidro=False)
    for f in b[::2] + c: p.janela(f, 0, 2 if f[1] - f[0] < 2.1 else 3)
    p.janela(b[1], 0, 2, peitoril=False)
    p.caixa(-1.3, 1.3, 0, .9, 3.42, 3.56, CINZA, CONCRETO, ch=.03, sem="t"); p.portao(-1.25, 1.25, 3.56, 4.5, .87, False)
    p.marquise(-5, 5, 2.82, .9, .14)
    p.caixa(-5, 5, 0, .06, 6.4, 6.5, CINZA, CONCRETO, sem="t")
    p.ar(3.2, 6.55); p.cano(-4.85, 2.96, 9.4); p.relogio(3.62)
    p.laje(-5, 5, 0, 15, 9.4, .8); p.caixa_dagua(3, 12, 9.4, .7); p.caixa_dagua(1.2, 12, 9.4, .7); p.parabolica(-3, 4, 9.4); p.col(-5, 5, 0, 15, 0, 10)


# ------------------------------------------------------------------ prédios
def predio(nome, L, prof, andares, semente, colunas, varanda=(), terreo="loja", friso=None, tipo_frente=PAREDE):
    pd = 3.0; base = 4.2; H = base + andares * pd
    p = peca(nome, L, semente, **({"letreiro": [-L * .22, 3.4, 1.53, 4.2]} if terreo == "loja" else {}))
    m = L / 2; passo = (L - 1.0) / colunas
    jan = []
    for a in range(andares):
        z = base + a * pd
        for c in range(colunas):
            u = -m + .5 + passo * c
            alto = c in varanda
            jan.append((u + passo * .16, u + passo * .84, z + (.05 if alto else .95), z + 2.3, alto))
    if terreo == "loja":
        t = [(-m + .5, -m + .5 + (L - 3.6) * .48, .02, 2.9), (-m + .8 + (L - 3.6) * .48, m - 3.0, .02, 2.9), (m - 2.4, m - .7, .05, 2.6)]
    else:
        t = [(-1.6, 1.6, .05, 2.8), (-m + .8, -2.4, .9, 2.6), (2.4, m - .8, .9, 2.6)]
    lat = [(y, y + 1.1, base + a * pd + 1.0, base + a * pd + 2.2) for a in range(andares) for y in (prof * .3, prof * .66)]
    fundo = [(-m + .5 + passo * c + passo * .25, -m + .5 + passo * c + passo * .75, base + a * pd + 1.0, base + a * pd + 2.2) for a in range(andares) for c in range(0, colunas, 2)]
    p.corpo(-m, m, 0, prof, 0, H, t + [j[:4] for j in jan], fundo, lat, tipo=tipo_frente, cega=PAREDE, chanfro=.08)
    for j in jan:
        p.janela(j[:4], 0, 2, simples=True, prof=.2, peitoril=not j[4], parede=tipo_frente)
        if j[4]:
            a, b = j[0] - .25, j[1] + .25
            p.caixa(a, b, 0, 1.1, j[2] - .17, j[2] - .02, CINZA, CONCRETO, sem="t")
            p.caixa(a, b, 1.02, 1.1, j[2] - .02, j[2] + .95, BRANCO, PAREDE, sem="b")
            for u in (a, b - .06): p.caixa(u, u + .06, 0, 1.04, j[2] - .02, j[2] + .95, BRANCO, PAREDE, sem="bt")
    if terreo == "loja":
        p.vitrine(t[0], tema=("#d8d2c2", "#41617d", "#b04c3a", "#d9b24c")); p.rolo(t[1], cor="#74797b"); p.porta(t[2], cor="#22262a", tipo=OWN)
        p.marquise(-m, m, 3.5, 1.5, .22)
    else:
        p.porta(t[0], cor="#22262a", tipo=OWN)
        for f in t[1:]: p.janela(f, 0, 3)
        p.marquise(-2.4, 2.4, 3.1, 1.8, .2)
        for u in (-2.2, 2.2): p.tubo([(u, 1.6, 0), (u, 1.6, 3.1)], .11, 10, CINZA, CONCRETO, False)
    if friso:
        for a in range(andares + 1):
            p.caixa(-m, m, 0, .1, base + a * pd - .16, base + a * pd + .06, friso, OWN if isinstance(friso, str) else PAREDE, sem="t")
    for i in range(3):
        a = p.r.randrange(andares); c = p.r.randrange(colunas)
        if c not in varanda: p.ar(-m + .5 + passo * (c + .5), base + a * pd + .15)
    p.laje(-m, m, 0, prof, H, 1.1, .2)
    p.caixa(-2, 2, -prof * .72, -prof * .4, H, H + 3.4, BRANCO, PAREDE, ch=.05, sem="b")
    p.tubo([(1.4, -prof * .5, H + 3.4), (1.4, -prof * .5, H + 8)], .05, 6, "#b3202a", METAL)
    p.caixa(-m + 1, -m + 2.8, -3.4, -1.8, H, H + 1.2, ALUMINIO, METAL, ch=.04, sem="b")
    p.col(-m, m, 0, prof, 0, H)


def predinho():
    """Predinho de três andares sobre garagem, típico dos anos 70."""
    p = peca("predinho", 12, 31, garagem=[-3.5, 3.4])
    muro_frente(p, 12, [(-5.2, -1.8, False), (.5, 1.6, False)], h=2.1, grade=True)
    divisas(p, 12, .2, 4)
    t = [(-5.4, -1.2, .05, 2.5), (.4, 1.7, .05, 2.4)]
    j = [(u, v, 2.9 + a * 2.9 + 1.0, 2.9 + a * 2.9 + 2.2) for a in range(3) for u, v in ((-5.2, -3.4), (-2.6, -1.4), (2.4, 3.4), (3.9, 5.5))]
    e = [(.6, 1.5, 2.9 + a * 2.9 + .6, 2.9 + a * 2.9 + 2.4) for a in range(3)]
    p.corpo(-6, 6, 4, 17, 0, 11.7, t + j + e, [(u, u + 1.3, 3.9 + a * 2.9, 5.1 + a * 2.9) for a in range(3) for u in (-4.5, -1, 2.5)], [(8, 9, 3.9 + a * 2.9, 5 + a * 2.9) for a in range(3)])
    p.vao(t[0], 0, 4); p.em(0, 8); p.face([(-5.4, 0, .05), (-1.2, 0, .05), (-1.2, 0, 2.5), (-5.4, 0, 2.5)], "#4b4842", OWN, (0, 1, 0)); p.em(0, 4)
    p.porta(t[1], cor="#22262a", tipo=OWN)
    for f in j: p.janela(f, 0, 2, simples=f[1] - f[0] < 1.5, prof=.14)
    for f in e: p.janela(f, 0, 1, simples=True, peitoril=False)
    for a in range(4): p.caixa(-6.03, 6.03, 0, .06, 2.72 + a * 2.9, 2.88 + a * 2.9, CINZA, CONCRETO, sem="t")
    p.marquise(.1, 2.0, 2.55, 1.1, .12)
    p.ar(-4.3, 2.95); p.ar(4.7, 8.75)
    p.laje(-6, 6, 4, 17, 11.7, .8); p.caixa(-1.5, 1.5, -13, -9.5, 11.7, 14.2, BRANCO, PAREDE, ch=.04, sem="b"); p.antena(3.5, 12, 11.7); p.antena(-3.5, 9, 11.7)
    p.col(-6, 6, 4, 17, 0, 12.4)


def banco():
    p = peca("banco", 16, 34)
    f = [(-7.2, -3.0, .5, 4.2), (-2.6, 2.6, .05, 4.2), (3.0, 7.2, .5, 4.2)]
    p.corpo(-8, 8, 0, 19, 0, 7.5, f, cega=CONCRETO)
    for q, n in zip(f, (3, 4, 3)): p.janela(q, 0, n, moldura="#3a3f44", peitoril=False)
    for i in range(3): p.caixa(-2.9 + 0, 2.9, 0, .35 * (3 - i) * .6, .0 + i * .05, .05 + i * .05, CINZA, CONCRETO, sem="tb")
    p.caixa(-8.1, 8.1, 0, .5, 4.6, 6.4, "#1f4e79", OWN, ch=.06, sem="t")
    p.texto("BANCO AURORA", 1.0, 5.2, .5, .72, "#f2efe6"); p.tubo([(-5.2, .5, 5.5), (-5.2, .62, 5.5)], .55, 20, "#e3b23c", LETREIRO)
    p.texto("24h", 5.6, 3.3, .02, .3, "#e3b23c")
    p.laje(-8, 8, 0, 19, 7.5, .8); p.caixa(2, 6, -12, -9, 7.5, 9, ALUMINIO, METAL, ch=.05, sem="b"); p.col(-8, 8, 0, 19, 0, 8.2)


# ------------------------------------------------------------------ galpões
def galpao_a():
    p = peca("galpao_a", 20, 41, garagem=[4.5, 5.2], letreiro=[-4.4, 5.0, .08, 6.0])
    f = [(2.0, 7.0, .02, 4.4), (-8.6, -7.6, .05, 2.2), (-6.6, -4.4, 1.2, 2.3), (-3.6, -1.4, 1.2, 2.3)]
    alto = [(-9 + i * 3.0, -7.4 + i * 3.0, 6.0, 6.8) for i in range(6)]
    p.corpo(-10, 10, 0, 22, 0, 7.4, f + alto, [], [], cega=TIJOLO)
    p.rolo(f[0], cor="#5d6c74"); p.porta(f[1], vidro=False)
    for q in f[2:]: p.janela(q, 0, 2, grade=True)
    for q in alto: p.janela(q, 0, 2, simples=True, peitoril=False)
    for u in (-9.9, -.4, 7.6, 9.6): p.caixa(u, u + .3, 0, .14, 0, 7.4, BRANCO, CONCRETO, ch=.02, sem="tb")
    p.em()
    # Telhado de duas águas em fibrocimento, com lanternim.
    for y0, y1, z0, z1 in ((-.2, 11, 7.4, 9.6), (22.2, 11, 7.4, 9.6)):
        p.face([(-10.2, y0, z0), (10.2, y0, z0), (10.2, y1, z1), (-10.2, y1, z1)] if y0 < y1 else [(10.2, y0, z0), (-10.2, y0, z0), (-10.2, y1, z1), (10.2, y1, z1)], FIBRO, TELHA, bruto=True)
    for x, s in ((10, 1), (-10, -1)):
        q = [(x, 0, 7.4), (x, 22, 7.4), (x, 11, 9.55)]; p.face(q if s > 0 else q[::-1], BRANCO, TIJOLO, bruto=True)
    p.caixa(-7, 7, -11.7, -10.3, 9.3, 10.2, FIBRO, METAL, ch=.04, sem="b")
    p.em(); p.caixa(-10, 10, -.15, .05, 7.3, 8.1, BRANCO, PAREDE, ch=.03, sem="b"); p.cano(9.85, 0, 7.3, .14); p.relogio(-9.3)
    p.col(-10, 10, 0, 22, 0, 8)


def galpao_b():
    p = peca("galpao_b", 16, 42, garagem=[-3.0, 5.0], letreiro=[4.0, 3.5, .08, 5.0])
    f = [(-5.5, -.5, .02, 4.0), (2.2, 3.1, .05, 2.2), (4.2, 6.8, 1.1, 2.3)]
    p.corpo(-8, 8, 0, 20, 0, 5.6, f, [], [], tipo=TIJOLO, cega=TIJOLO)
    p.vitrine(f[0], prof=4.5, tema=("#26282a", "#54585a", "#7c3b2a", "#36516b")); p.porta(f[1], vidro=False, parede=TIJOLO); p.janela(f[2], 0, 3, grade=True, parede=TIJOLO)
    p.caixa(-5.7, -.3, 0, .18, 4.0, 4.5, ALUMINIO, METAL, ch=.03, sem="t")
    # Oitão em arco e cobertura curva.
    n = 10; arco = [(-8 + 16 * i / n, 5.6 + 2.4 * math.sin(math.pi * i / n)) for i in range(n + 1)]
    for (a, za), (b, zb) in zip(arco, arco[1:]):
        p.em(); p.face([(a, 0, 5.6), (b, 0, 5.6), (b, 0, zb + .25), (a, 0, za + .25)], BRANCO, PAREDE, (0, 1, 0))
        p.face([(a, -.2, 5.6), (b, -.2, 5.6), (b, -.2, zb + .25), (a, -.2, za + .25)], BRANCO, PAREDE, (0, -1, 0))
        p.face([(a, 0, za + .25), (b, 0, zb + .25), (b, -.2, zb + .25), (a, -.2, za + .25)], CINZA, CONCRETO, (0, 0, 1))
        p.face([(a, -.2, za), (b, -.2, zb), (b, -20, zb), (a, -20, za)], FIBRO, METAL, (0, 0, 1))
        p.face([(a, -20, 5.6), (b, -20, 5.6), (b, -20, zb), (a, -20, za)], BRANCO, TIJOLO, (0, -1, 0))
    p.caixa(-8.05, 8.05, 0, .1, 5.45, 5.65, CINZA, CONCRETO, ch=.03, sem="t"); p.relogio(1.6); p.col(-8, 8, 0, 20, 0, 6.6)


# ------------------------------------------------------------------ comunidade (origem no centro da testada; alicerce desce 3,5 m)
def barraco(nome, L, P, andares, semente, tipos, laje="espera", escada=False):
    p = peca(nome, L, semente); m = L / 2
    p.em(); p.caixa(-m, m, -P, 0, -3.5, .02, CINZA, CONCRETO, sem="b")
    for a in range(andares):
        z = a * 2.75; av = .55 * (a > 0) if laje != "zinco" else 0
        tp = tipos[a % len(tipos)]
        fr = [(-m + .4, -m + 1.25, z + .05, z + 2.1), (m - 1.7, m - .5, z + 1.0, z + 2.05)] if a == 0 else [(-m + .5, -m + 1.7, z + 1.0, z + 2.05), (m - 1.3, m - .5, z + .1, z + 2.1)]
        p.corpo(-m, m, -av, P, z, z + 2.6, fr, [(-.6, .5, z + 1.0, z + 2.0)], [(P * .5, P * .5 + .9, z + 1.1, z + 2.0)], tipo=tp, cega=TIJOLO if a else tp, chanfro=.02)
        if a == 0: p.porta(fr[0], vidro=False, parede=tp); p.janela(fr[1], 0, 2, grade=True, parede=tp)
        else: p.janela(fr[0], 0, 2, parede=tp); p.porta(fr[1], vidro=False, parede=tp)
        p.em(); p.caixa(-m - .06, m + .06, -P - .06, av + .1, z + 2.6, z + 2.75, CINZA, CONCRETO, ch=.02)
    H = andares * 2.75; p.em()
    if laje == "espera":
        for u in (-m + .2, m - .2):
            for w in (-.2, -P + .2):
                p.caixa(u - .1, u + .1, w - .1, w + .1, H, H + .5, CINZA, CONCRETO, sem="b")
                for d in (-.05, .05): p.tubo([(u + d, w + d, H + .5), (u + d * 1.6, w + d, H + 1.1)], .012, 3, "#6b3f2a", OWN, False)
        p.caixa_dagua(m - 1.1, P - 1.2, H, .55)
        p.em(); p.tubo([(-m + .3, -1, H + 1.5), (0, -1.2, H + 1.38), (m - .3, -1, H + 1.5)], .012, 3, BRANCO, OWN, False)
        for i, c in enumerate(("#c9c5ba", "#41617d", "#b0563c", "#c9b48a", "#55606a")):
            u = -m + .7 + i * (L - 1.6) / 5
            for w, s in ((-1.10, 1), (-1.12, -1)): p.face([(u, w, H + 1.42), (u + .45, w, H + 1.42), (u + .45, w, H + .85), (u, w, H + .85)], c, OWN, (0, s, 0))
    elif laje == "zinco":
        p.face([(-m - .2, .4, H + .15), (m + .2, .4, H + .15), (m + .2, -P - .2, H + .75), (-m - .2, -P - .2, H + .75)], FIBRO, TELHA, (0, 0, 1))
        p.face([(-m - .2, .4, H + .12), (m + .2, .4, H + .12), (m + .2, -P - .2, H + .72), (-m - .2, -P - .2, H + .72)], FIBRO, OWN, (0, 0, -1))
        for u in (-m, m - .1): p.caixa(u, u + .1, -P, 0, H - .1, H + .4, CINZA, TIJOLO, sem="b")
        for i in range(5): p.caixa(-m + .5 + i * L / 6, -m + .75 + i * L / 6, -1.5 - i * .4, -1.3 - i * .4, H + .25 + i * .06, H + .36 + i * .06, TELHA_COR, TIJOLO, sem="b")
    else:
        p.laje(-m, m, 0, P, H, .8, .12, TIJOLO); p.parabolica(-m + .9, 1.4, H); p.caixa_dagua(m - 1, P - 1, H, .55)
    if escada:
        p.em()
        for i in range(12):
            z = 2.75 * (i + 1) / 12; w = -P + .3 + i * .27
            p.caixa(m, m + .8, w, w + .3, z - .3, z, CINZA, CONCRETO, sem="e")
    p.col(-m, m, 0, P, -3.5, H + .1)


# ------------------------------------------------------------------ rua
def poste():
    p = peca("poste", .4, 51); p.em()
    p.tubo([(0, 0, -.1), (0, 0, 9.0)], 0, 8, "#9a958b", CONCRETO, True, [.17, .11])
    p.caixa(-.07, .07, -1.0, 1.0, 8.45, 8.57, "#6d5b48", OWN, ch=.015)
    for u in (-.9, -.35, .9): p.tubo([(0, u, 8.57), (0, u, 8.66), (0, u, 8.72)], 0, 6, "#7a4632", OWN, True, [.05, .06, .03])
    for z in (6.7, 6.95, 7.2): p.caixa(-.2, -.1, -.04, .04, z - .04, z + .04, "#7a4632")
    p.tubo([(0, .1, 7.5), (0, 1.0, 7.95), (0, 2.3, 8.05)], .035, 6, "#8c8f90", METAL, False)
    p.caixa(-.13, .13, 2.2, 2.85, 7.98, 8.12, "#8c8f90", METAL, ch=.04); p.face([(-.1, 2.28, 7.975), (.1, 2.28, 7.975), (.1, 2.78, 7.975), (-.1, 2.78, 7.975)], BRANCO, LAMPADA, (0, 0, -1))
    p.caixa(-.13, .13, .13, .2, 1.4, 1.8, "#d9d6cc", OWN, sem="t"); p.col(-.15, .15, -.15, .15, 0, 9)


def transformador():
    p = peca("transformador", 1, 52, alcance=130); p.em()
    p.tubo([(.0, -.42, 7.0), (.0, -.42, 7.05), (0, -.42, 7.85), (0, -.42, 7.9)], 0, 12, "#767a78", METAL, True, [.24, .28, .28, .22])
    for u in (-.14, .14): p.tubo([(u, -.42, 7.9), (u, -.42, 8.12)], .035, 6, "#7a4632", OWN)
    for i in range(6):
        a = i * math.tau / 6; p.caixa(math.cos(a) * .28 - .02, math.cos(a) * .28 + .02, -.42 + math.sin(a) * .28 - .02, -.42 + math.sin(a) * .28 + .02, 7.12, 7.75, "#676b69", METAL)
    p.caixa(-.05, .05, -.2, -.05, 7.3, 7.4, CINZA, METAL)


def fios():
    """Vão de 30 m ao longo de +X (a partir da origem); esticado conforme o vão."""
    p = peca("fios", 30, 53, alcance=170); p.em()
    n = 8
    for w, z, flecha, r in ((-.9, 8.72, .55, .012), (-.35, 8.72, .55, .012), (.9, 8.72, .55, .012), (-.02, 7.2, .7, .02), (.0, 6.95, .8, .02), (.05, 6.7, 1.0, .03)):
        p.tubo([(30 * i / n, w, z - flecha * 4 * (i / n) * (1 - i / n)) for i in range(n + 1)], r, 3, "#1a1b1c", FIO, False)


def arvore(nome, semente, alt, copa, n, tronco):
    p = peca(nome, 2, semente); p.em(); p.r.seed(semente)
    p.arvore(0, 0, alt, copa, n, 0, tronco)
    k = .55; p.em()
    p.face([(-k, -k, .012), (k, -k, .012), (k, k, .012), (-k, k, .012)], "#4b3a2a", OWN, (0, 0, 1))
    p.col(-.18, .18, -.18, .18, 0, 2.4)


def palmeira():
    p = peca("palmeira", 1.2, 57); p.em()
    H = 7.5
    p.tubo([(0, 0, -.1), (0, 0, .4), (.05, 0, 3), (.02, 0, H - 1.0), (0, 0, H)], 0, 10, "#8d857a", OWN, False, [.32, .24, .19, .17, .11])
    p.tubo([(0, 0, H - .9), (0, 0, H + .2)], 0, 8, "#5f7f3a", OWN, False, [.15, .08])
    for i in range(15):
        a = i * 2.39996; c, s = math.cos(a), math.sin(a); sobe = .9 - (i % 5) * .28; L = 2.6
        pts = [(c * L * t, s * L * t, H + sobe * t * 1.6 - 1.7 * t * t) for t in (0, .2, .42, .66, .86, 1)]
        for k, (q0, q1) in enumerate(zip(pts, pts[1:])):
            l0, l1 = (.12, .42, .5, .4, .2, .02)[k:k + 2]
            for lado in (1, -1):
                q = [q0, q1, (q1[0] - s * l1 * lado, q1[1] + c * l1 * lado, q1[2] - l1 * .55), (q0[0] - s * l0 * lado, q0[1] + c * l0 * lado, q0[2] - l0 * .55)]
                cor = "#587a35" if i % 3 else "#6b8a40"
                p.face(q, cor, OWN); p.face(q[::-1], cor, OWN)
    p.col(-.2, .2, -.2, .2, 0, 2.4)


def mato():
    p = peca("mato", 2.4, 58, alcance=70); p.em(); r = p.r
    for i in range(70):
        u, w = r.uniform(-1.2, 1.2), r.uniform(-1.2, 1.2); a = r.random() * math.tau; h = r.uniform(.35, 1.0); d = h * .35; c, s = math.cos(a), math.sin(a)
        cor = r.choice(("#6f7f3c", "#7f8a45", "#5b7032", "#94904f"))
        q = [(u - s * .03, w + c * .03, 0), (u + s * .03, w - c * .03, 0), (u + c * d * .5 + s * .02, w + s * d * .5 - c * .02, h * .7), (u + c * d, w + s * d, h)]
        p.face(q, cor, OWN); p.face(q[::-1], cor, OWN)


def moita():
    p = peca("moita", 2, 59, alcance=160); p.em(); p.tubo([(0, 0, 0), (0, 0, .5)], .04, 4, TRONCO, OWN, False)
    p.folhas.append((0, 0, .75, 1.15, .75, 22))


def lixeira():
    p = peca("lixeira", .5, 61, alcance=75); p.em()
    p.tubo([(0, -.16, 0), (0, -.16, 1.25)], .035, 6, "#5c6062", METAL)
    p.tubo([(0, .08, .42), (0, .08, .46), (0, .08, 1.0), (0, .08, 1.04)], 0, 12, "#2f6b45", OWN, True, [.17, .19, .23, .235])
    p.caixa(-.2, .2, -.14, -.1, .8, .88, "#5c6062", METAL); p.tubo([(0, .08, 1.041), (0, .08, 1.045)], .19, 12, "#141516")


def saco_lixo():
    p = peca("saco_lixo", .8, 62, alcance=60); p.em()
    for u, w, r in ((-.2, 0, .24), (.2, .05, .27), (.02, -.2, .22)):
        p.tubo([(u, w, 0), (u, w, r * .5), (u + .02, w, r * 1.2), (u, w + .02, r * 1.6), (u, w, r * 2.0), (u + .03, w, r * 2.25)], 0, 9, "#17191a", OWN, True, [r * .7, r, r * .9, r * .45, r * .1, r * .22])


def orelhao():
    """Telefone público: concha de fibra aberta na frente e embaixo, no alcance da cabeça de quem telefona. Topo a 2,15 m."""
    p = peca("orelhao", 1.0, 63, alcance=110); p.em()
    rx, ry, rz, meio, fibra = .48, .46, .55, 1.6, .955
    n, m = 9, 18

    def casca(i, j, k):
        t = math.radians(122) * i / n; a = math.radians(48) + math.radians(264) * j / m
        return p.p(math.sin(a) * math.sin(t) * rx * k, math.cos(a) * math.sin(t) * ry * k, meio + math.cos(t) * rz * k)

    # Lisa: azul por fora, amarela por dentro.
    for k, cor, dentro in ((1, "#2c5f9e", False), (fibra, "#e0a92e", True)):
        base = len(p.v)
        p.v += [casca(i, j, k) for i in range(n + 1) for j in range(m + 1)]
        for i in range(n):
            for j in range(m):
                q = [base + i * (m + 1) + j, base + i * (m + 1) + j + 1, base + (i + 1) * (m + 1) + j + 1, base + (i + 1) * (m + 1) + j]
                p.f.append(tuple(q if dentro else q[::-1])); p.info.append((hexa(cor), OWN, 0.0, True))
    # Beirada da fibra, embaixo e nos dois lados da abertura.
    for j in range(m): p.face([casca(n, j, 1), casca(n, j + 1, 1), casca(n, j + 1, fibra), casca(n, j, fibra)], "#d9d6cc", OWN, (0, 0, -1), bruto=True)
    for i in range(n):
        for j in (0, m): p.face([casca(i, j, 1), casca(i + 1, j, 1), casca(i + 1, j, fibra), casca(i, j, fibra)][:4 if i else 3], "#d9d6cc", OWN, (0, 1, 0), bruto=True)
    # Letreiro nas costas, acompanhando a curva.
    p.em(graus=180); k = len(p.v)
    p.texto("TELEFONE", 0, 1.68, 0, .1, "#f2efe6", OWN, .006); p.texto("PÚBLICO", 0, 1.52, 0, .1, "#f2efe6", OWN, .006)
    p.v[k:] = [(x, y + ry * math.sqrt(1 - (x / rx) ** 2 - ((z - meio) / rz) ** 2) + .004, z) for x, y, z in p.v[k:]]
    # Poste e aparelho, inteiros do lado de dentro da concha.
    p.em(); p.tubo([(0, -.3, 0), (0, -.3, 1.45)], .045, 8, "#6d7173", METAL)
    p.caixa(-.13, .13, -.35, -.2, 1.4, 1.82, "#8b9092", METAL, ch=.02); p.caixa(-.17, -.13, -.33, -.23, 1.45, 1.78, ESCURO, OWN, ch=.015); p.caixa(-.05, .09, -.2, -.193, 1.5, 1.66, ESCURO, OWN)
    p.col(-.3, .3, .1, .46, 0, 2.1)


def ponto_onibus():
    p = peca("ponto_onibus", 4.2, 64, alcance=140); p.em()
    for u in (-1.9, 1.9): p.caixa(u - .05, u + .05, -.55, -.45, 0, 2.5, "#3d4245", METAL, ch=.01, sem="b")
    p.caixa(-2.1, 2.1, -.7, .55, 2.5, 2.62, "#4a5054", METAL, ch=.04)
    p.face([(-1.85, -.5, .3), (1.0, -.5, .3), (1.0, -.5, 2.3), (-1.85, -.5, 2.3)], "#4a5a5e", VIDRO, (0, 1, 0), .999); p.face([(-1.85, -.51, .3), (1.0, -.51, .3), (1.0, -.51, 2.3), (-1.85, -.51, 2.3)], "#4a5a5e", VIDRO, (0, -1, 0), .999)
    p.caixa(1.05, 1.95, -.55, -.42, .4, 2.2, "#cfcabb", LETREIRO, ch=.02); p.caixa(1.13, 1.87, -.42, -.415, .5, 1.5, "#b3202a", LETREIRO, sem="t"); p.caixa(1.13, 1.87, -.42, -.415, 1.6, 2.1, "#1f4e79", LETREIRO, sem="t")
    p.caixa(-1.6, .8, -.42, -.05, .45, .5, "#8a6a48", OWN, ch=.015)
    for u in (-1.4, .6): p.caixa(u - .04, u + .04, -.35, -.12, 0, .45, "#3d4245", METAL, sem="bc")
    p.col(-2, 2, .42, .56, 0, 2.5); p.col(-1.6, .8, .05, .42, 0, .5)


def banco_praca():
    p = peca("banco_praca", 1.8, 65, alcance=90); p.em()
    for u in (-.7, .7): p.caixa(u - .06, u + .06, -.45, 0, 0, .42, CINZA, CONCRETO, ch=.02, sem="b"); p.caixa(u - .05, u + .05, -.5, -.42, .4, .88, CINZA, CONCRETO, ch=.02)
    for i in range(4): p.caixa(-.9, .9, -.43 + i * .11, -.34 + i * .11, .42, .46, "#7a4f2e", OWN, ch=.01)
    for z in (.56, .68, .8): p.caixa(-.9, .9, -.42, -.385, z, z + .09, "#7a4f2e", OWN, ch=.01)
    p.col(-.9, .9, 0, .5, 0, .9)


def poste_praca():
    p = peca("poste_praca", .5, 66, alcance=150); p.em()
    p.tubo([(0, 0, 0), (0, 0, .3), (0, 0, .35), (0, 0, 3.4)], 0, 10, "#26332c", METAL, True, [.14, .12, .06, .045])
    p.tubo([(0, 0, 3.4), (0, 0, 3.5), (0, 0, 3.66), (0, 0, 3.82), (0, 0, 3.92)], 0, 12, "#f2efe6", LAMPADA, True, [.06, .16, .2, .15, .04]); p.col(-.12, .12, -.12, .12, 0, 3)


def semaforo():
    """Coluna com braço sobre a pista (+Z do Godot = rua). As lentes acesas são do mundo, por código."""
    p = peca("semaforo", .5, 67, alcance=220); p.em()
    p.tubo([(0, 0, 0), (0, 0, 5.6)], 0, 8, "#4b5052", METAL, True, [.1, .07]); p.tubo([(0, 0, 5.4), (0, 2.0, 5.65), (0, 4.2, 5.7)], .05, 7, "#4b5052", METAL)
    p.col(-.12, .12, -.12, .12, 0, 5)


def foco():
    """Caixa de três lentes; origem no centro, olha para +Z."""
    p = peca("foco", .4, 68, alcance=170); p.em()
    p.caixa(-.17, .17, -.12, .1, -.5, .5, "#15171a", OWN, ch=.03)
    for z in (-.31, 0, .31):
        n = 8
        for i in range(n):
            a, b = math.pi * i / n, math.pi * (i + 1) / n
            q = [(math.cos(a) * .125, .1, z + math.sin(a) * .125), (math.cos(b) * .125, .1, z + math.sin(b) * .125), (math.cos(b) * .125, .26, z + math.sin(b) * .125), (math.cos(a) * .125, .26, z + math.sin(a) * .125)]
            p.face(q, "#15171a", OWN); p.face(q[::-1], "#15171a", OWN)
        p.tubo([(0, .1, z), (0, .108, z)], .11, 12, "#1d1f1c", OWN)


def poste_placa():
    """Poste das placas de rua. As chapas (mobiliario.gd) saem para um lado só, a 6 cm do eixo: a de cima para +Z do Godot, a de baixo para +X."""
    p = peca("poste_placa", .3, 69, alcance=110); p.em(); p.tubo([(0, 0, 0), (0, 0, 3.0)], .032, 7, "#8d9193", METAL); p.col(-.05, .05, -.05, .05, 0, 2.8)
    for alto, frente in ((2.86, True), (2.58, False)):
        for z in (alto - .07, alto + .07):
            p.tubo([(0, 0, z - .016), (0, 0, z + .016)], .042, 8, "#6f7476", METAL)
            for a, b in ((-.021, -.015), (.015, .021)):  # duas presilhas abraçam a chapa, que tem 24 mm
                p.caixa(*((a, b, .03, .12) if frente else (.03, .12, a, b)), z - .016, z + .016, "#6f7476", METAL)


def pare():
    """Chapa de 66 cm entre lados retos, verso de alumínio sem pintura; borda de baixo a 2,1 m, para passar por baixo."""
    p = peca("pare", .7, 70, alcance=110); p.em(); p.tubo([(0, 0, 0), (0, 0, 2.7)], .03, 7, "#8d9193", METAL)
    p.tubo([(0, .035, 2.45), (0, .047, 2.45)], .36, 8, "#9a9ea0", METAL, liso=False, giro=.5); p.tubo([(0, .047, 2.45), (0, .05, 2.45)], .36, 8, "#d9d6cc", OWN, liso=False, giro=.5)
    p.tubo([(0, .05, 2.45), (0, .056, 2.45)], .33, 8, "#b3202a", OWN, giro=.5); p.texto("PARE", 0, 2.36, .054, .19, "#f2efe6", OWN, .006)
    p.col(-.05, .05, -.05, .05, 0, 2.6)


def banca():
    p = peca("banca", 4, 71, alcance=170); p.em()
    p.caixa(-2, 2, -1.8, 0, 0, 2.4, "#3f6b52", METAL, ch=.05, sem="bf"); p.vitrine((-1.7, 1.7, .4, 2.2), 0, .8, ("#d9b24c", "#b04c3a", "#41617d", "#d8d2c2", "#6b7f5b"))
    p.parede(-2, 2, 0, 2.4, 0, [(-1.7, 1.7, .4, 2.2)], METAL, "#3f6b52"); p.caixa(-2.2, 2.2, -2, .9, 2.4, 2.52, "#345a45", METAL, ch=.04)
    p.caixa(-1.8, 1.8, .75, .9, 2.52, 2.95, "#e3b23c", LETREIRO, ch=.03); p.texto("JORNAIS E REVISTAS", 0, 2.64, .9, .17, "#1b1e21", OWN, .02); p.col(-2, 2, 0, 1.8, 0, 2.5)


def coreto():
    p = peca("coreto", 8, 72); R = 3.6; n = 8; p.em()
    p.tubo([(0, 0, 0), (0, 0, .85), (0, 0, .95)], 0, n, BRANCO, PAREDE, True, [R + .15, R + .15, R + .3])
    P = [(math.cos((i + .5) * math.tau / n) * R, math.sin((i + .5) * math.tau / n) * R) for i in range(n)]
    for i, (x, y) in enumerate(P):
        p.em(); p.tubo([(x, y, .95), (x, y, 1.1), (x, y, 1.15), (x, y, 3.7), (x, y, 3.85)], 0, 10, BRANCO, OWN, False, [.16, .16, .1, .085, .15])
        x2, y2 = P[(i + 1) % n]
        if i != 5:
            for z in (1.2, 1.85): p.tubo([(x, y, z), (x2, y2, z)], .03, 5, "#2f4a3c", METAL, False)
            for k in range(1, 9): u = x + (x2 - x) * k / 9; w = y + (y2 - y) * k / 9; p.tubo([(u, w, 1.2), (u, w, 1.85)], .014, 4, "#2f4a3c", METAL, False)
    p.tubo([(0, 0, 3.8), (0, 0, 4.0), (0, 0, 4.75), (0, 0, 5.6), (0, 0, 5.7)], 0, n, TELHA_COR, OWN, True, [R + .7, R + .7, R * .55, .25, .12], False)
    p.tubo([(0, 0, 5.7), (0, 0, 6.4)], 0, 6, "#2f4a3c", METAL, True, [.05, .015]); p.tubo([(0, 0, 3.6), (0, 0, 3.7)], .22, 10, "#f2efe6", LAMPADA)
    # Escada voltada para +Z.
    for i in range(5): p.caixa(-1.0, 1.0, R - .3, R + .2 + (5 - i) * .3, i * .19, (i + 1) * .19, CINZA, CONCRETO, ch=.02, sem="bt")
    p.col(-3.3, 3.3, -3.3, 3.3, 0, .95)


# ------------------------------------------------------------------ bordas do mapa
def muro():
    p = peca("muro", 4, 81); p.em(); p.caixa(-2, 2, -.16, 0, 0, 2.3, BRANCO, PAREDE, sem="bed"); p.caixa(-2.02, 2.02, -.2, .04, 2.3, 2.37, CINZA, CONCRETO, ch=.015)
    for u in (-2, 1.8): p.caixa(u, u + .2, -.2, .04, 0, 2.3, BRANCO, PAREDE, ch=.015, sem="bc")
    p.col(-2, 2, 0, .2, 0, 2.5)


def muro_pre():
    """Muro de placas pré-moldadas da ferrovia, com cerca no alto."""
    p = peca("muro_pre", 6, 82); p.em()
    for u in (-3, -1, 1): p.caixa(u - .08, u + .08, -.1, .06, 0, 3.0, "#a09c93", CONCRETO, ch=.015, sem="b")
    for i in range(5): p.caixa(-3, 3, -.06, 0, i * .5 + .01, i * .5 + .49, "#a09c93", CONCRETO, ch=.02, sem="ed" + ("b" if i == 0 else ""))
    for z in (2.65, 2.85): p.tubo([(-3, 0, z), (3, 0, z)], .012, 3, "#5c6062", FIO, False)
    p.col(-3, 3, -.05, .15, 0, 6)


def trilho():
    """30 m de via férrea: brita, dormentes, dois trilhos e poste da rede aérea."""
    p = peca("trilho", 30, 83); p.em()
    p.face([(-15, 2.2, 0), (15, 2.2, 0), (15, 1.5, .4), (-15, 1.5, .4)], "#6f6a62", OWN, (0, 1, .5)); p.face([(-15, -1.5, .4), (15, -1.5, .4), (15, 1.5, .4), (-15, 1.5, .4)], "#77726a", OWN, (0, 0, 1))
    p.face([(-15, -2.2, 0), (15, -2.2, 0), (15, -1.5, .4), (-15, -1.5, .4)], "#6f6a62", OWN, (0, -1, .5))
    for i in range(40): u = -14.6 + i * .75; p.caixa(u, u + .24, -1.25, 1.25, .38, .5, "#857f74", CONCRETO, sem="b")
    for w in (-.8, .8): p.caixa(-15, 15, w - .035, w + .035, .5, .66, "#6d5a4d", METAL, sem="bed")
    p.tubo([(0, 3.2, 0), (0, 3.2, 7)], .12, 8, "#7e8385", METAL); p.tubo([(0, 3.2, 6.6), (0, 0, 6.6)], .05, 6, "#7e8385", METAL, False); p.tubo([(-15, 0, 6.2), (15, 0, 6.2)], .012, 3, "#1a1b1c", FIO, False)


def vagao():
    p = peca("vagao", 14, 84); p.em()
    p.caixa(-6.8, 6.8, -1.4, 1.4, 1.2, 1.5, "#33302c", METAL, ch=.05); p.caixa(-6.7, 6.7, -1.35, 1.35, 1.5, 4.0, "#7a3b2a", METAL, ch=.08, sem="b")
    for i in range(14): u = -6.4 + i * .98; p.caixa(u, u + .1, 1.35, 1.43, 1.5, 3.95, "#6b3425", METAL, sem="t"); p.caixa(u, u + .1, -1.43, -1.35, 1.5, 3.95, "#6b3425", METAL, sem="f")
    for u in (-4.8, -3.0, 3.0, 4.8):
        for w in (-.8, .8): p.tubo([(u, w - .06, 1.08), (u, w + .06, 1.08)], .42, 12, "#26211d", METAL)
    p.texto("FEPASUL  4127", 0, 2.5, 1.43, .5, "#c9c0ae", OWN, .01)


def horizonte():
    """60 m de silhueta de cidade ao longe; só volume e janelas."""
    p = peca("horizonte", 60, 85); r = p.r; u = -30
    while u < 29:
        L = r.uniform(4, 11); P = r.uniform(8, 14); H = r.choice((6, 7, 9, 14, 18, 26, 34)); w = -r.uniform(0, 14); L = min(L, 30 - u)
        p.em(); p.caixa(u, u + L, w - P, w, 0, H, r.choice(("#b7ad9b", "#a9a79c", "#c4b8a2", "#9aa5a6", "#b59c85", "#a65a3a")), OWN, sem="bt")
        for z in range(1, int(H / 3)):
            for k in range(int(L / 2.4)): p.face([(u + .7 + k * 2.4, w + .03, z * 3.0), (u + 2.0 + k * 2.4, w + .03, z * 3.0), (u + 2.0 + k * 2.4, w + .03, z * 3.0 + 1.3), (u + .7 + k * 2.4, w + .03, z * 3.0 + 1.3)], ESCURO, VIDRO, (0, 1, 0), r.random())
        u += L + r.choice((0, 0, .5, 2))


terrea_a(); terrea_b(); terrea_c(); sobrado_a(); sobrado_b(); sobrado_loja_a(); sobrado_loja_b(); predinho(); banco(); galpao_a(); galpao_b()
predio("predio_a", 16, 18, 10, 35, 5, (1, 3))
predio("predio_b", 18, 18, 7, 36, 6, (), "portaria", CINZA)
predio("predio_c", 14, 18, 13, 37, 4, (0, 3), "loja")
barraco("barraco_a", 5, 5.5, 1, 91, [TIJOLO], "zinco"); barraco("barraco_b", 5.4, 6, 2, 92, [TIJOLO, TIJOLO], "espera")
barraco("barraco_c", 4.6, 6, 2, 93, [PAREDE, TIJOLO], "mureta"); barraco("barraco_d", 6, 6.2, 3, 94, [PAREDE, TIJOLO, TIJOLO], "espera"); barraco("barraco_e", 5.6, 5.5, 1, 95, [PAREDE], "mureta")
poste(); transformador(); fios(); arvore("arvore_a", 55, 6.4, 2.5, 54, .15); arvore("arvore_b", 56, 7.8, 3.3, 72, .2); palmeira(); mato(); moita()
lixeira(); saco_lixo(); orelhao(); ponto_onibus(); banco_praca(); poste_praca(); semaforo(); foco(); poste_placa(); pare(); banca(); coreto()
muro(); muro_pre(); trilho(); vagao(); horizonte()
D = "D:/pmsp/jogo/mundo/modelos/"
exportar(TODAS, D + "kit.glb", D + "kit.json")
