"""Fachadas dos oito lugares com interior. A porta fica sempre em x = 0, na testada (y = 0). Uso: jogo.py blender lugares.py"""
import sys, math
sys.path.insert(0, "D:/pmsp/fontes_3d/mundo")
sys.dont_write_bytecode = True
from pecas import *

limpar()
TODAS = []


def peca(nome, larg, semente, cor):
    p = Peca("lugar_" + nome, semente); p.extra = dict(l=larg, cor=cor); TODAS.append(p); return p


def faixa(p, u0, u1, v0, v1, cor, w=.35, tipo=OWN):
    p.caixa(u0, u1, 0, w, v0, v1, cor, tipo, ch=.05, sem="t")


def muro(p, u0, u1, h=2.3):
    p.em(); p.caixa(u0, u1, -.16, 0, 0, h, BRANCO, PAREDE, sem="b"); p.caixa(u0 - .02, u1 + .02, -.19, .03, h, h + .06, CINZA, CONCRETO, ch=.015)
    p.col(u0, u1, 0, .2, 0, max(h, 2.4))


def porta_vidro(p, f, moldura="#3a3f44"):
    p.janela(f, 0, 2, moldura=moldura, peitoril=False)
    m = (f[0] + f[1]) / 2
    for u in (m - .12, m + .08): p.tubo([(u, -.02, f[2] + .85), (u, -.02, f[2] + 1.35)], .018, 6, ALUMINIO, METAL)


def janelas(p, lista, n=2, **k):
    for f in lista: p.janela(f, 0, n, **k)


def mastro(p, u, w, h=8.0):
    p.em(); p.tubo([(u, w, 0), (u, w, .4), (u, w, .42), (u, w, h)], 0, 9, "#c9c9c4", METAL, True, [.2, .2, .05, .035])
    p.tubo([(u, w, h), (u, w, h + .12)], .06, 8, "#e3b23c", METAL); p.col(u - .12, u + .12, -w - .12, -w + .12, 0, h)


def casa():
    p = peca("casa", 20, 1, "#7FA39A")
    f = [(-6.2, -4.4, 1.0, 2.2), (-3.4, -1.6, 1.0, 2.2), (-.45, .45, .05, 2.15)]
    p.corpo(-7, 1.7, 0, 12, 0, 3.1, f, [(-5, -3.8, 1, 2.1)], [(4, 5.2, 1, 2.1)])
    janelas(p, f[:2], grade=True); p.porta(f[2]); p.caixa(-.6, .6, 0, .12, 0, .05, CINZA, CONCRETO, sem="tb")
    p.caixa(-.9, .9, 0, .75, 2.45, 2.55, CINZA, CONCRETO, ch=.03, sem="t"); p.caixa(-7.02, 1.72, 0, .03, 0, .55, "#5d7a73", OWN, sem="tb")
    p.texto("112", .95, 1.75, .01, .16, FERRO, OWN, .02); p.relogio(-1.1)
    muro(p, -10, -7); muro(p, 5.0, 10)
    p.caixa(4.7, 5.0, -.2, .04, 0, 2.45, BRANCO, PAREDE, ch=.02, sem="b"); p.portao(1.75, 4.7, .05, 2.3, -.05); p.col(1.7, 5, 0, .2, 0, 2.4)
    p.em(); p.face([(1.7, 0, .02), (10, 0, .02), (10, -20, .02), (1.7, -20, .02)], "#8f8778", OWN, (0, 0, 1))
    for x in (-10, 9.88): p.caixa(x, x + .12, -20, -.2, 0, 2.1, CINZA, CONCRETO, sem="b"); p.col(x, x + .12, .2, 20, 0, 2.4)
    p.caixa(1.9, 5.4, -5.5, -.4, 2.6, 2.72, FIBRO, METAL, ch=.02)
    p.telhado(-7, 1.7, 0, 12, 3.1, 1.7, .4); p.antena(-4.5, 7, 4.3); p.caixa_dagua(-1, 13.5, 2.0, .6); p.arvore(7.5, 9, 6, 2.3, 50); p.col(-7, 1.7, 0, 12, 0, 3.5)


def padaria():
    p = peca("padaria", 24, 2, "#D3C7AC")
    tema = ("#c98d45", "#d9b071", "#8a5427", "#ead9b5", "#b0563c")
    f = [(-11, -6.4, .5, 2.75), (-5.8, -1.5, .5, 2.75), (-1.0, 1.0, .05, 2.6), (1.5, 5.8, .5, 2.75), (6.4, 11, .5, 2.75)]
    p.corpo(-12, 12, 0, 17, 0, 5.6, f, [(-4, -2.8, 1, 2.1)], [], cega=CONCRETO)
    for q in (f[0], f[1], f[3], f[4]): p.vitrine(q, 0, 1.8, tema)
    porta_vidro(p, f[2], "#7a4f2e")
    for a, b in ((-12, -1.1), (1.1, 12)): p.caixa(a, b, 0, .05, 0, .48, "#7a3b2a", OWN, ch=.01, sem="tb")
    p.toldo(-11.6, 11.6, 3.35, .02, 1.35, ("#a83a2e", "#efe8d8"), .5, .5)
    faixa(p, -11.4, 11.4, 3.65, 5.05, "#6e2b1e"); p.texto("PADARIA ESTRELA DA MANHÃ", .5, 4.06, .35, .62, "#f4d98a", peso=.012)
    # Estrela de cinco pontas.
    pts = [(-10.3 + math.sin(i * math.pi / 5) * (.5 if i % 2 == 0 else .2), 4.36 + math.cos(i * math.pi / 5) * (.5 if i % 2 == 0 else .2)) for i in range(10)]
    for i in range(10): a, b = pts[i], pts[(i + 1) % 10]; p.face([(-10.3, .4, 4.36), (a[0], .36, a[1]), (b[0], .36, b[1])], "#e3b23c", LETREIRO, (0, 1, 0))
    p.caixa(-12.05, 12.05, 0, .14, 5.35, 5.6, CINZA, CONCRETO, ch=.04, sem="t"); p.ar(8, 5.62 - .55, -.6)
    p.laje(-12, 12, 0, 17, 5.6, .6); p.caixa_dagua(6, 13, 5.6, .8); p.em(); p.tubo([(-7, -12, 5.6), (-7, -12, 8.2)], .22, 10, ALUMINIO, METAL); p.col(-12, 12, 0, 17, 0, 6.2)


def academia():
    p = peca("academia", 30, 3, "#6d7072")
    f = [(-13.5, -9.5, .9, 4.6), (-8.5, -4.5, .9, 4.6), (-1.1, 1.1, .05, 2.6), (4.5, 8.5, .9, 4.6), (9.5, 13.5, .9, 4.6)]
    p.corpo(-15, 15, 0, 20, 0, 8.2, f, [], [], cega=TIJOLO)
    for q in (f[0], f[1], f[3], f[4]):
        p.janela(q, 0, 4, moldura="#15171a")
        for z in (2.1, 3.35): p.caixa(q[0], q[1], -.12, -.07, z, z + .05, "#15171a", OWN, sem="t")
    porta_vidro(p, f[2], "#15171a"); p.marquise(-2, 2, 2.85, 1.4, .2)
    for u in (-14.9, -9.2, -4.2, 3.9, 8.8, 14.4): p.caixa(u, u + .5, 0, .16, 0, 8.2, BRANCO, TIJOLO, ch=.02, sem="tb")
    faixa(p, -13.6, 13.6, 5.3, 7.3, "#17191b"); p.texto("FERRO VELHO", 1.4, 6.0, .35, .95, "#e3b23c", peso=.03); p.texto("ACADEMIA  ·  MUSCULAÇÃO  ·  JUDÔ  ·  JIU-JÍTSU", 1.4, 5.5, .35, .26, BRANCO)
    p.tubo([(-11.9, .42, 6.3), (-9.5, .42, 6.3)], .07, 8, "#c9c9c4", LETREIRO)
    for u, r in ((-11.5, .5), (-11.25, .62), (-10.25, .62), (-10.0, .5)): p.tubo([(u, .42, 6.3), (u + .16, .42, 6.3)], r, 14, "#b3202a", LETREIRO)
    p.laje(-15, 15, 0, 20, 8.2, .6); p.caixa(4, 7, -12, -9, 8.2, 9.6, ALUMINIO, METAL, ch=.05, sem="b"); p.caixa_dagua(-8, 15, 8.2, .8); p.col(-15, 15, 0, 20, 0, 8.8)


def batalhao():
    """Terreno 50 x 34. Pórtico na testada; alas recuadas atrás do muro com grade; mastros no jardim."""
    p = peca("batalhao", 50, 4, "#D8D5CC")
    azul, verm = "#42474b", "#b3202a"
    # Corpo principal, dois pavimentos.
    a = [(u, u + 2.2, 1.0, 2.6) for u in (-22.5, -19, -15.5, -12, -8.5, 6.3, 9.8, 13.3, 16.8, 20.3)]
    b = [(u, u + 2.2, 4.6, 6.2) for u in (-22.5, -19, -15.5, -12, -8.5, 6.3, 9.8, 13.3, 16.8, 20.3)]
    p.corpo(-24.5, 24.5, 7, 32, 0, 7.4, a + b, [(u, u + 1.6, 4.6, 6) for u in (-20, -14, -8, -2, 4, 10, 16)], [(12, 14, 4.6, 6), (20, 22, 4.6, 6)])
    janelas(p, a, 2, grade=True); janelas(p, b, 2)
    p.caixa(-24.5, 24.5, 0, .05, 0, .8, azul, OWN, sem="tb"); p.caixa(-24.55, 24.55, 0, .08, 3.5, 3.72, verm, OWN, sem="t"); p.caixa(-24.6, 24.6, 0, .5, 7.2, 7.5, CINZA, CONCRETO, ch=.05, sem="t")
    # Pórtico de entrada.
    f = [(-1.1, 1.1, .05, 2.6), (-4.2, -1.9, .9, 2.6), (1.9, 4.2, .9, 2.6)]
    p.corpo(-5, 5, 0, 7.5, 0, 8.6, f, (), (), chanfro=.08); porta_vidro(p, f[0], "#15171a"); janelas(p, f[1:], 2, grade=True)
    p.caixa(-5.02, 5.02, 0, .05, 0, .8, azul, OWN, sem="tb"); p.marquise(-2.2, 2.2, 2.85, 1.3, .22)
    p.texto("57º BPM/M", 0, 3.5, 0, .62, "#15171a", OWN, .06, .02); p.texto("POLÍCIA MILITAR", 0, 7.75, 0, .5, "#15171a", OWN, .06, .015)
    p.laje(-5, 5, 0, 7.5, 8.6, .4); p.laje(-24.5, 24.5, 7, 32, 7.4, .5)
    p.caixa_dagua(16, 26, 7.4, 1.0); p.em(); p.tubo([(-16, -24, 7.4), (-16, -24, 19)], .14, 6, verm, METAL, True); p.tubo([(-16, -24, 15), (-16, -24, 18.6)], .2, 6, BRANCO, OWN)
    # Jardim, muro baixo com grade e mastros.
    p.em()
    for a0, b0 in ((-25, -5), (5, 25)):
        p.caixa(a0, b0, -.2, 0, 0, .9, BRANCO, PAREDE, sem="b"); p.caixa(a0 - .02, b0 + .02, -.24, .04, .9, .97, CINZA, CONCRETO, ch=.015); p.portao(a0, b0, .97, 2.5, -.07, False)
        p.face([(a0, -.2, .03), (b0, -.2, .03), (b0, -7, .03), (a0, -7, .03)], "#5b7038", OWN, (0, 0, 1)); p.col(a0, b0, 0, .24, 0, 2.6)
    for x in (-25, 24.8): p.caixa(x, x + .2, -34, -.2, 0, 2.8, BRANCO, PAREDE, ch=.02, sem="b"); p.col(x, x + .2, .2, 34, 0, 2.9)
    for u in (-9.2, -7.8, -6.4): mastro(p, u, -3.4, 8.5 if u == -7.8 else 7.6)
    for x, y in ((-20, 3.5), (12, 3.6), (20, 3.4)): p.arvore(x, y, 5.6, 2.0, 40)
    p.col(-24.5, 24.5, 7, 32, 0, 7.9); p.col(-5, 5, 0, 7.5, 0, 9)
    p.extra.update(brasao=[0, 6.1, .06, 2.1], mastros=[[-7.8, 8.4, -3.4], [-9.2, 7.5, -3.4], [-6.4, 7.5, -3.4]])


def delegacia():
    p = peca("delegacia", 40, 5, "#C9C4B6")
    a = [(u, u + 2.4, 1.1, 2.7) for u in (-18.6, -15.2, -11.8, -8.4, 6.0, 9.4, 12.8, 16.2)]
    b = [(-19, -6.5, 4.6, 6.4), (6.5, 19, 4.6, 6.4)]
    f = [(-1.2, 1.2, .05, 2.7), (-4.4, -1.9, .6, 2.7), (1.9, 4.4, .6, 2.7)]
    p.corpo(-20, 20, 0, 24, 0, 7.6, a + b + f, [(u, u + 1.4, 4.6, 5.9) for u in (-15, -9, -3, 3, 9, 15)], [(8, 10, 4.6, 5.9), (15, 17, 4.6, 5.9)], cega=CONCRETO)
    janelas(p, a, 2, grade=True); janelas(p, b, 8, moldura="#3a3f44"); porta_vidro(p, f[0]); janelas(p, f[1:], 2, moldura="#3a3f44")
    # Brises verticais de concreto na frente das janelas altas.
    for a0, b0 in ((-19, -6.5), (6.5, 19)):
        for i in range(14): u = a0 + (b0 - a0) * i / 13; p.caixa(u - .05, u + .05, 0, .5, 4.4, 6.6, CINZA, CONCRETO, sem="t")
    p.caixa(-20.05, 20.05, 0, .55, 6.6, 7.0, CINZA, CONCRETO, ch=.05, sem="t"); p.caixa(-20.05, 20.05, 0, .55, 4.1, 4.4, CINZA, CONCRETO, ch=.05, sem="t")
    p.caixa(-5.2, 5.2, 0, 1.5, 3.0, 4.2, "#1b1e21", OWN, ch=.05, sem="t"); p.texto("98º DISTRITO POLICIAL", 0, 3.52, 1.5, .5, BRANCO, peso=.01); p.texto("POLÍCIA CIVIL", 0, 3.16, 1.5, .22, "#c9c9c4")
    for u in (-4.9, 4.9): p.tubo([(u, 1.2, 0), (u, 1.2, 3.0)], .09, 10, CINZA, CONCRETO, False); p.col(u - .1, u + .1, -1.3, -1.1, 0, 3)
    p.caixa(-20.02, 20.02, 0, .04, 0, .7, "#4a4f52", OWN, sem="tb")
    p.laje(-20, 20, 0, 24, 7.6, .5); p.caixa_dagua(12, 18, 7.6, 1.0); p.antena(-9, 12, 7.6); p.em(); p.tubo([(-14, -16, 7.6), (-14, -16, 14)], .06, 6, "#b3202a", METAL); p.col(-20, 20, 0, 24, 0, 8.1)


def bar():
    p = peca("bar", 24, 6, "#B98F4E")
    tema = ("#6b3f1c", "#2f5a3f", "#b98a2e", "#8e2b20", "#d8d2c2")
    f = [(-11, -6.2, .02, 2.8), (-5.2, -1.5, .02, 2.8), (-1.0, 1.0, .05, 2.5), (1.5, 5.6, .02, 2.8), (7.6, 9.8, 1.2, 2.4)]
    p.corpo(-12, 12, 0, 15, 0, 5.0, f, [(-4, -2.8, 1, 2.1)], [], cega=TIJOLO)
    p.vitrine(f[1], 0, 3, tema); p.vitrine(f[3], 0, 3, tema); p.rolo(f[0], cor="#7c5a2e"); p.porta(f[2], cor="#6d4322", tipo=OWN); p.janela(f[4], 0, 3, grade=True)
    for a, b in ((-12, -11.05), (-6.15, -5.25), (-1.45, -1.05), (1.05, 1.45), (5.65, 12)): p.caixa(a, b, 0, .04, 0, 1.1, "#2f5a63", OWN, sem="tb")
    p.caixa(-9.5, 7.5, 0, .3, 3.15, 4.55, "#b3202a", OWN, ch=.05, sem="t"); p.caixa(-9.3, 7.3, .3, .32, 3.25, 4.45, "#e3b23c", LETREIRO, sem="t"); p.texto("BAR DO TONHÃO", -1.0, 3.55, .32, .72, "#8e1a20", OWN, peso=.03)
    p.toldo(-5.4, 5.8, 3.12, .32, 1.0, ("#e3b23c", "#b3202a"), .3, .6)
    # Engradados e botijão ao lado da porta fechada.
    for i, (u, v) in enumerate(((-10.6, 0), (-10.6, .33), (-10.1, 0), (-10.6, .66))): p.caixa(u - .22, u + .22, .05, .42, v, v + .31, ("#b3202a", "#d9a92c")[i % 2], OWN, ch=.02, sem="b")
    p.ar(9.6, 3.0); p.relogio(6.4)
    p.laje(-12, 12, 0, 15, 5.0, .9); p.caixa_dagua(-6, 11, 5.0, .7); p.parabolica(6, 4, 5.0); p.antena(2, 10, 5); p.col(-12, 12, 0, 15, 0, 5.9)


def mercado():
    p = peca("mercado", 30, 7, "#DAD6C8")
    tema = ("#b0563c", "#d9b24c", "#55783a", "#41617d", "#d8d2c2", "#c98d45")
    f = [(-13.8, -8.2, .02, 3.1), (-7.4, -1.9, .02, 3.1), (-1.3, 1.3, .05, 2.7), (1.9, 7.4, .02, 3.1), (8.2, 13.8, .02, 3.1)]
    p.corpo(-15, 15, 0, 22, 0, 7.0, f, [], [], cega=CONCRETO)
    for q in (f[1], f[3], f[4]): p.vitrine(q, 0, 3.2, tema)
    p.rolo(f[0], cor="#8b9092"); porta_vidro(p, f[2], "#2f6b45")
    p.caixa(-15, 15, 0, .45, 4.1, 6.4, "#2f6b45", OWN, ch=.06, sem="t"); p.caixa(-15, 15, .45, .47, 4.1, 4.4, "#e3b23c", OWN, sem="t")
    p.texto("MERCADO BOM DIA", 1.6, 4.85, .45, 1.05, "#f4efe2", peso=.03)
    p.tubo([(-11.4, .45, 5.4), (-11.4, .56, 5.4)], .62, 22, "#e3b23c", LETREIRO)
    for i in range(8): a = i * math.pi / 8; p.caixa(-11.4 + math.cos(a * 2) * .92 - .07, -11.4 + math.cos(a * 2) * .92 + .07, .45, .52, 5.4 + math.sin(a * 2) * .92 - .07, 5.4 + math.sin(a * 2) * .92 + .07, "#e3b23c", LETREIRO, sem="t")
    p.marquise(-15, 15, 3.4, 1.6, .2)
    for i in range(4):  # Carrinhos encaixados junto à parede.
        u = -7.9 + 0 * i; w = .1 + i * .16
        p.caixa(u - .24, u + .24, w, w + .5, .5, .95, ALUMINIO, METAL, sem="cb"); p.tubo([(u - .24, w - .02, 1.0), (u + .24, w - .02, 1.0)], .018, 5, "#b3202a", OWN)
    p.laje(-15, 15, 0, 22, 7.0, .6)
    for x in (-6, 0, 6): p.em(); p.caixa(x - .9, x + .9, -12, -10.4, 7.0, 8.1, ALUMINIO, METAL, ch=.04, sem="b")
    p.caixa_dagua(11, 18, 7.0, .9); p.col(-15, 15, 0, 22, 0, 7.6)


def hospital():
    p = peca("hospital", 50, 8, "#E2E0D8")
    verm = "#b3202a"
    a = [(u, u + 3.0, 1.0, 2.7) for u in (-23.5, -19.5, -15.5, 12.5, 16.5, 20.5)]
    b = [(u, u + 3.4, z, z + 1.5) for z in (4.6, 8.0) for u in (-24, -20, -16, -12, -8, 4.6, 8.6, 12.6, 16.6, 20.6)]
    f = [(-1.4, 1.4, .05, 2.8), (-9.5, -2.2, .4, 2.8), (2.2, 9.5, .4, 2.8)]
    p.corpo(-25, 25, 0, 32, 0, 10.6, a + b + f, [(u, u + 2, z, z + 1.4) for z in (4.6, 8.0) for u in (-20, -14, -8, -2, 4, 10, 16)], [(y, y + 2, z, z + 1.4) for z in (4.6, 8.0) for y in (6, 14, 22)])
    janelas(p, a, 3, moldura="#3a3f44"); janelas(p, b, 3, simples=True, prof=.16); porta_vidro(p, f[0], "#c9c9c4"); janelas(p, f[1:], 5, moldura="#c9c9c4", peitoril=False)
    for z in (3.9, 7.3, 10.4): p.caixa(-25.03, 25.03, 0, .07, z, z + .2, "#3d7f86", OWN, sem="t")
    # Cobertura de embarque sobre a calçada e volume vertical com a cruz.
    p.caixa(-9, 9, 0, 2.3, 3.15, 3.75, BRANCO, PAREDE, ch=.05, sem="t"); p.caixa(-9.02, 9.02, 2.3, 2.34, 3.2, 3.7, verm, OWN, sem="t"); p.texto("PRONTO-SOCORRO MUNICIPAL", 0, 3.3, 2.34, .34, "#f4efe2", peso=.008)
    p.caixa(-3.2, 3.2, 0, .5, 3.75, 12.6, BRANCO, PAREDE, ch=.06); p.caixa(-.45, .45, .5, .6, 8.3, 11.3, verm, LETREIRO, ch=.03, sem="t"); p.caixa(-1.5, 1.5, .5, .61, 9.35, 10.25, verm, LETREIRO, ch=.03, sem="t")
    p.texto("EMERGÊNCIA 24 HORAS", 0, 6.6, .5, .42, verm, LETREIRO)
    p.laje(-25, 25, 0, 32, 10.6, .7); p.caixa_dagua(15, 24, 10.6, 1.2); p.caixa_dagua(11.5, 24, 10.6, 1.2)
    for x in (-18, -12, 8): p.em(); p.caixa(x - 1.2, x + 1.2, -16, -14, 10.6, 12, ALUMINIO, METAL, ch=.05, sem="b")
    p.col(-25, 25, 0, 32, 0, 11.3)


def guarita():
    """Pátio das viaturas (32 x 37): origem no meio do portão, frente para a avenida, piso em y = 0."""
    p = peca("patio", 32, 9, "#D8D5CC"); p.em()
    for a, b in ((-16, -8.6), (-5.6, -4.2), (4.2, 16)): p.caixa(a, b, -.2, 0, 0, 2.8, BRANCO, PAREDE, ch=.02, sem="b"); p.caixa(a - .02, b + .02, -.24, .04, 2.8, 2.88, CINZA, CONCRETO, ch=.015); p.caixa(a, b, 0, .03, 0, .8, "#42474b", OWN, sem="tb"); p.col(a, b, 0, .24, 0, 2.9)
    for x in (-16, 15.8): p.caixa(x, x + .2, -37, -.2, 0, 2.8, BRANCO, PAREDE, ch=.02, sem="b"); p.col(x, x + .2, .2, 37, 0, 2.9)
    p.caixa(-16, 16, -37, -36.8, 0, 2.8, BRANCO, PAREDE, ch=.02, sem="b"); p.col(-16, 16, 36.8, 37, 0, 2.9)
    # Portão de correr aberto (recolhido atrás do muro) e trilho no chão.
    p.portao(4.3, 12.3, .05, 2.5, -.32, False); p.caixa(-4, 12.3, -.36, -.3, 0, .012, FERRO, METAL, sem="b")
    # Guarita.
    f = [(-7.9, -6.5, 1.0, 2.2)]
    p.corpo(-8.6, -5.6, 0, 2.6, 0, 2.7, f, (), [(.6, 2.0, 1.0, 2.2)]); p.janela(f[0], 0, 2); p.em(); p.caixa(-8.8, -5.4, -2.8, .2, 2.7, 2.85, CINZA, CONCRETO, ch=.03); p.col(-8.6, -5.6, 0, 2.6, 0, 2.8)
    # Cobertura das vagas: colunas entre os carros (vagas a cada 5 m, centro 23 m para dentro).
    for x in (-12.5, -7.5, -2.5, 2.5, 7.5, 12.5):
        p.tubo([(x, -26.4, 0), (x, -26.4, 3.0)], .07, 8, "#42474b", METAL, False); p.tubo([(x, -26.4, 3.0), (x, -19.6, 3.35)], .05, 6, "#42474b", METAL, False); p.col(x - .1, x + .1, 26.3, 26.5, 0, 3)
        p.face([(x - .06, -26, .012), (x + .06, -26, .012), (x + .06, -20, .012), (x - .06, -20, .012)], "#e3b23c", OWN, (0, 0, 1))
    p.face([(-12.8, -26.8, 3.06), (12.8, -26.8, 3.06), (12.8, -19.3, 3.42), (-12.8, -19.3, 3.42)], "#8b9092", TELHA, (0, 0, 1)); p.face([(-12.8, -26.8, 3.04), (12.8, -26.8, 3.04), (12.8, -19.3, 3.4), (-12.8, -19.3, 3.4)], "#8b9092", METAL, (0, 0, -1))
    p.texto("SAÍDA DE VIATURAS", 9.8, 1.7, .0, .42, "#b3202a", OWN, .04, .01)


casa(); padaria(); academia(); batalhao(); delegacia(); bar(); mercado(); hospital(); guarita()
D = "D:/pmsp/jogo/mundo/modelos/"
exportar(TODAS, D + "lugares.glb", D + "lugares.json")
