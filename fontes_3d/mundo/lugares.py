"""Fachadas dos lugares com interior e os lugares abertos (posto, estacionamento, quadra). A porta fica sempre em x = 0, na testada (y = 0). Uso: jogo.py blender lugares.py"""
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
    faixa(p, -11.4, 11.4, 3.65, 5.05, "#6e2b1e"); p.texto("PADARIA ESTRELA DA MANHÃ", .6, 3.98, .35, .82, "#f4d98a", peso=.012)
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
    p.texto("57º BPM/M", 0, 3.45, 0, .85, "#15171a", OWN, .06, .02); p.texto("POLÍCIA MILITAR", 0, 7.7, 0, .62, "#15171a", OWN, .06, .015)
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
    p.caixa(-5.2, 5.2, 0, 1.5, 3.0, 4.2, "#1b1e21", OWN, ch=.05, sem="t"); p.texto("98º DISTRITO POLICIAL", 0, 3.5, 1.5, .56, BRANCO, peso=.01); p.texto("POLÍCIA CIVIL", 0, 3.16, 1.5, .22, "#c9c9c4")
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
    p.caixa(-9.5, 7.5, 0, .3, 3.15, 4.55, "#b3202a", OWN, ch=.05, sem="t"); p.caixa(-9.3, 7.3, .3, .32, 3.25, 4.45, "#e3b23c", LETREIRO, sem="t"); p.texto("BAR DO TONHÃO", -1.0, 3.45, .32, .9, "#8e1a20", OWN, peso=.03)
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
    p.caixa(-9, 9, 0, 2.3, 3.15, 3.75, BRANCO, PAREDE, ch=.05, sem="t"); p.caixa(-9.02, 9.02, 2.3, 2.34, 3.2, 3.7, verm, OWN, sem="t"); p.texto("PRONTO-SOCORRO MUNICIPAL", 0, 3.27, 2.34, .4, "#f4efe2", peso=.008)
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


# ------------------------------------------------------------------ lugares abertos (medidas iguais às de jogo/mundo/lugares.gd)
def chao(p, u0, u1, w0, w1, cor, v=.012, tipo=OWN):
    p.face([(u0, w0, v), (u1, w0, v), (u1, w1, v), (u0, w1, v)], cor, tipo, (0, 0, 1))


def muro_fundo(p, x, w0, w1, h, tipo=PAREDE):
    """Muro de divisa, correndo para o fundo. x = face de fora."""
    a, b = (x, x + .16) if x < 0 else (x - .16, x)
    p.caixa(a, b, w0, w1, 0, h, BRANCO, tipo, sem="b"); p.caixa(a - .02, b + .02, w0 - .02, w1 + .02, h, h + .06, CINZA, CONCRETO, ch=.015); p.col(a, b, -w1, -w0, 0, h)


def muro_reto(p, u0, u1, w, h, tipo=PAREDE):
    """Muro de frente ou de fundo. w = face da rua."""
    p.caixa(u0, u1, w - .16, w, 0, h, BRANCO, tipo, sem="b"); p.caixa(u0 - .02, u1 + .02, w - .18, w + .02, h, h + .06, CINZA, CONCRETO, ch=.015); p.col(u0, u1, -w, -w + .16, 0, h)


def seta(p, u, w, rumo, cor="#e3c35a"):
    """Seta pintada no piso. rumo: 0 = para o fundo, 90 = para a esquerda."""
    a = math.radians(rumo); c, n = math.cos(a), math.sin(a)
    def q(x, y): return (u + x * c - y * n, w - x * n - y * c, .02)
    p.face([q(-.09, -1), q(.09, -1), q(.09, .3), q(-.09, .3)], cor, OWN, (0, 0, 1)); p.face([q(-.32, .3), q(.32, .3), q(0, 1)], cor, OWN, (0, 0, 1))


def placa_dupla(p, x, y, larg, v0, v1, fundo, linhas):
    """Painel de dois lados, de frente para quem vem pela rua. linhas = [(texto, u, v, alt, cor)]."""
    for g in (90, -90):
        p.em(x, y, 0, g); p.caixa(-larg / 2, larg / 2, 0, .09, v0, v1, fundo, LETREIRO, ch=.02, sem="t")
        for txt, u, v, alt, cor in linhas: p.texto(txt, u, v, .092, alt, cor, LETREIRO, .004, .004, chapada=True)
    p.em()


def posto():
    """Terreno 30 x 24. Carro entra pela avenida, à direita, para ao lado da bomba e sai reto pela rua da esquerda."""
    p = peca("posto", 30, 10, "#e4e0d2"); p.em()
    verde, ouro, claro = "#1d6b45", "#e3b23c", "#e9e7df"
    chao(p, -15, 15, -24, 0, "#8d8b85")
    for w in (-3.7, -8.7, -11.7, -16.7): chao(p, -5.5, 5.5, w - 1.05, w + 1.05, "#74726d", .016)
    seta(p, 10, -2.2, 0)
    for w in (-7.0, -13.4): seta(p, -11.5, w, 90)
    for w in (-6.2, -14.2):
        p.caixa(-3.7, 3.7, w - .6, w + .6, 0, .1, CINZA, CONCRETO, ch=.03, sem="b")
        for u in (-3.5, 3.5): p.caixa(u - .22, u + .22, w - .62, w + .62, 0, .115, ouro, OWN, ch=.03, sem="b")
        for u in (-2.8, 2.8): p.caixa(u - .16, u + .16, w - .16, w + .16, .1, 5.0, claro, OWN, ch=.02, sem="bc"); p.caixa(u - .17, u + .17, w - .17, w + .17, .1, 1.1, verde, OWN, sem="bc"); p.col(u - .17, u + .17, -w - .17, -w + .17, 0, 5)
        # Bomba de dois lados: corpo, visor, bicos e mangueiras.
        p.caixa(-.5, .5, w - .3, w + .3, .1, 1.45, claro, OWN, ch=.03, sem="b"); p.caixa(-.5, .5, w - .3, w + .3, 1.5, 2.05, verde, LETREIRO, ch=.03); p.caixa(-.46, .46, w - .26, w + .26, 1.45, 1.5, ESCURO, OWN, sem="bc")
        p.col(-.52, .52, -w - .32, -w + .32, 0, 2.05)
        for l in (1, -1):
            p.em(0, -w, 0, 0 if l > 0 else 180)
            p.caixa(-.34, .34, .3, .312, 1.0, 1.35, "#15202a", OWN, sem="t"); p.caixa(-.28, .28, .312, .316, 1.2, 1.3, "#b9d7a8", LETREIRO, sem="t"); p.caixa(-.28, .28, .312, .316, 1.05, 1.15, "#b9d7a8", LETREIRO, sem="t")
            p.texto("SABIÁ", 0, 1.66, .3, .2, ouro, LETREIRO, .006, .006, chapada=True)
            for u, cor in ((-.3, "#b3202a"), (.3, verde)):
                p.caixa(u - .05, u + .05, .3, .4, .62, .9, cor, OWN, ch=.015, sem="t"); p.tubo([(u, .36, .66), (u * 1.1, .46, .4), (u * 1.5, .42, .22), (u * 1.75, .32, .6), (u * 1.7, .12, 1.3)], .018, 5, "#17191a", OWN, False)
        p.em(); p.caixa(-1.9, -1.55, w - .17, w + .17, .1, .75, "#3d4245", OWN, ch=.03, sem="b")
    # Cobertura com testeira acesa e seis luminárias embaixo.
    p.caixa(-6.6, 6.6, -18.3, -1.9, 5.0, 5.9, claro, OWN, ch=.03); p.caixa(-6.64, 6.64, -18.34, -1.86, 5.2, 5.72, verde, LETREIRO, sem="bc"); p.caixa(-6.66, 6.66, -18.36, -1.84, 5.1, 5.18, ouro, LETREIRO, sem="bc")
    for u in (-3.5, 3.5):
        for w in (-4.0, -10.2, -16.2): p.caixa(u - .7, u + .7, w - .45, w + .45, 4.95, 5.0, "#fbfbf5", ACESO, sem="c")
    p.texto("POSTO SABIÁ", 0, 5.25, -1.86, .42, "#f4efe2", LETREIRO, .03, .012)
    for g, x in ((-90, -6.64), (90, 6.64)): p.em(x, 10.1, 0, g); p.texto("POSTO SABIÁ", 0, 5.25, 0, .42, "#f4efe2", LETREIRO, .03, .012)
    # Lojinha fechada: o caixa atende pela janela.
    f = [(-6.1, -3.9, 1.05, 2.1), (-3.1, -2.1, .05, 2.25), (-1.2, 2.5, .6, 2.3)]
    p.corpo(-9, 3, 19, 24, 0, 3.3, f, (), ()); p.vitrine(f[0], 0, 1.4, ("#b0563c", "#d9b24c", "#41617d", "#d8d2c2")); p.porta(f[1], cor="#3a3f44", tipo=OWN); p.vitrine(f[2], 0, 1.4, ("#b0563c", "#d9b24c", "#55783a", "#41617d"))
    for a, b in ((-6.1, -3.9), (-1.2, 2.5)):  # Vidro fechado por cima do balcão: só os montantes aparecem.
        n = 3 if a < -2 else 4
        for i in range(n + 1): u = a + (b - a) * i / n; p.caixa(u - .025, u + .025, -.06, -.01, 1.05 if a < -2 else .6, 2.1 if a < -2 else 2.3, "#3a3f44", METAL, sem="bc")
    p.caixa(-6.3, -3.7, 0, .32, .97, 1.05, CINZA, CONCRETO, ch=.02, sem="t")
    p.caixa(-9.02, 3.02, 0, .1, 2.5, 3.2, verde, LETREIRO, ch=.02, sem="t"); p.texto("CAIXA", -5.0, 2.68, .1, .32, "#f4efe2", LETREIRO, .02, .01); p.texto("CONVENIÊNCIA", .6, 2.7, .1, .28, "#f4d98a", LETREIRO, .02, .008)
    p.laje(-9, 3, 19, 24, 3.3, .35); p.em(); p.caixa(-1.5, -.1, -22.4, -21.4, 3.3, 4.0, ALUMINIO, METAL, ch=.03, sem="b"); p.col(-9, 3, 19, 24, 0, 3.7)
    # Divisas, canteiro da esquina e totem de preço.
    muro_fundo(p, 15, -24, -.3, 2.2); muro_reto(p, 3, 15, -23.84, 2.2); muro_reto(p, -15, -9, -23.84, 2.2); muro_fundo(p, -15, -23.8, -15.6, 1.0)
    p.caixa(-13.5, -3.2, -1.4, -.4, 0, .22, CINZA, CONCRETO, ch=.03, sem="b"); chao(p, -13.4, -3.3, -1.3, -.5, "#55703a", .228); p.col(-13.5, -3.2, .4, 1.4, 0, .22)
    for w in (-2.9, -1.9): p.caixa(-13.9, -13.7, w - .08, w + .08, 0, 2.0, "#3d4245", METAL, sem="bc")
    p.col(-13.95, -13.65, 1.5, 3.3, 0, 6.3)
    precos = [("SABIÁ", 0, 5.55, .48, ouro)] + [x for i, (nome, preco) in enumerate((("GASOLINA", "6,19"), ("ETANOL", "4,09"), ("DIESEL", "6,05"))) for x in ((nome, 0, 5.0 - i * 1.0, .2, "#f4efe2"), (preco, 0, 4.42 - i * 1.0, .46, "#f4efe2"))]
    placa_dupla(p, -13.8, 2.4, 1.8, 2.0, 6.3, "#123f2b", precos)


def estacionamento():
    """Terreno 36 x 24: 10 vagas no fundo, 2 de cada lado da frente, guarita e cancela aberta."""
    p = peca("estacionamento", 36, 11, "#c9bfa8"); p.em()
    linha, ouro = "#d9d7cf", "#e3b23c"
    chao(p, -18, 18, -24, 0, "#605f5d")
    for i in range(11): u = -13.5 + 2.7 * i; chao(p, u - .05, u + .05, -23.5, -18.5, linha, .018)
    for s in (-1, 1):
        for u in (10.15, 12.85, 15.55): chao(p, s * u - .05, s * u + .05, -6.4, -1.4, linha, .018)
    for i in range(10): u = -12.15 + 2.7 * i; p.caixa(u - .8, u + .8, -23.62, -23.5, 0, .12, CINZA, CONCRETO, ch=.02, sem="b")
    seta(p, -1.2, -4.5, 0); seta(p, 1.2, -4.5, 180)
    for s in (-1, 1): seta(p, s * 6.5, -12.6, s * -90)
    muro_reto(p, -18, -3.3, -.02, .9); muro_reto(p, 3.6, 18, -.02, .9)
    muro_fundo(p, -18, -24, -.2, 2.4, TIJOLO); muro_fundo(p, 18, -24, -.2, 2.4, TIJOLO); muro_reto(p, -18, 18, -23.84, 2.4, TIJOLO)
    # Guarita.
    f = [(4.85, 6.35, 1.0, 2.2)]
    p.corpo(4.6, 6.6, 2.6, 4.6, 0, 2.6, f, [(-6.3, -4.9, 1.0, 2.2)], [(3.0, 4.2, 1.0, 2.2)]); p.janela(f[0], 0, 2); p.em()
    p.caixa(4.3, 6.9, -4.9, -2.3, 2.6, 2.75, CINZA, CONCRETO, ch=.03); p.caixa(4.58, 6.62, -4.62, -2.58, 0, .5, "#1f4e79", OWN, sem="bc"); p.col(4.6, 6.6, 2.6, 4.6, 0, 2.7)
    # Cancela levantada.
    p.caixa(3.15, 3.5, -1.2, -.85, 0, 1.05, ouro, OWN, ch=.03, sem="b"); p.col(3.15, 3.5, .85, 1.2, 0, 1.05)
    for i in range(6): a, b = .9 + i * .55, .9 + (i + 1) * .55; p.tubo([(3.25 - a * .06, -1.02, a), (3.25 - b * .06, -1.02, b)], .04, 6, ("#b3202a", "#f1efe8")[i % 2], OWN, i == 5)
    # Placa de preço e três postes de luz presos às divisas.
    p.tubo([(-4.3, -1.3, 0), (-4.3, -1.3, 4.5)], .05, 8, "#3d4245", METAL); p.col(-4.36, -4.24, 1.24, 1.36, 0, 4)
    placa_dupla(p, -4.3, 1.3, 2.3, 2.2, 4.7, "#1f4e79", [("E", 0, 3.82, .66, "#f4efe2"), ("ESTACIONAMENTO", 0, 3.42, .2, "#f4efe2"), ("1 HORA  R$ 12", 0, 2.9, .27, ouro), ("DIÁRIA  R$ 35", 0, 2.42, .27, ouro)])
    for s in (-1, 1):
        p.tubo([(s * 17.6, -12, 0), (s * 17.6, -12, 5.8), (s * 16.5, -12, 6.0)], .06, 8, "#8c8f90", METAL); p.caixa(s * 16.1, s * 16.8, -12.15, -11.85, 5.88, 6.0, "#8c8f90", METAL, ch=.02); p.caixa(s * 16.2, s * 16.7, -12.12, -11.88, 5.86, 5.88, "#f6f8fb", ACESO, sem="c"); p.col(s * 17.6 - .08, s * 17.6 + .08, 11.92, 12.08, 0, 5.8)
    p.tubo([(0, -23.55, 0), (0, -23.55, 5.8), (0, -22.5, 6.0)], .06, 8, "#8c8f90", METAL); p.caixa(-.15, .15, -22.8, -22.1, 5.88, 6.0, "#8c8f90", METAL, ch=.02); p.caixa(-.12, .12, -22.7, -22.2, 5.86, 5.88, "#f6f8fb", ACESO, sem="c"); p.col(-.08, .08, 23.47, 23.63, 0, 5.8)


def quadra():
    """Terreno 36 x 24, jogo de 30 x 16 cercado de alambrado, com portão aberto no meio da frente."""
    p = peca("quadra", 36, 12, "#a9a79c"); p.em()
    branco, zinco = "#e6e4dc", "#8c9093"
    chao(p, -18, 18, -24, 0, "#8b8880"); chao(p, -15.4, 15.4, -18.9, -2.1, "#a5573f", .016); chao(p, -15, 15, -18.5, -2.5, "#2f6a55", .02)

    def risco(u0, u1, w0, w1, v=.026): chao(p, u0, u1, w0, w1, branco, v)
    for w in (-2.58, -18.5): risco(-15, 15, w, w + .08)
    for u in (-15, 14.92, -.04): risco(u, u + .08, -18.5, -2.5)
    for s in (-1, 1):
        a, b = sorted((s * 15, s * 11)); chao(p, a, b, -14.5, -6.5, "#b0603f", .023)
        risco(min(s * 11, s * 11.08), max(s * 11, s * 11.08), -14.5, -6.5); risco(a, b, -6.58, -6.5); risco(a, b, -14.5, -14.42)
    for i in range(28):
        a, b = i * math.tau / 28, (i + 1) * math.tau / 28
        p.face([(math.cos(t) * r, -10.5 + math.sin(t) * r, .026) for t, r in ((a, 2.2), (b, 2.2), (b, 2.12), (a, 2.12))], branco, OWN, (0, 0, 1))
    for s in (-1, 1):
        # Gol e, atrás dele, a tabela de basquete.
        u, v = s * 14.95, s * 15.75
        p.tubo([(u, -9.0, 0), (u, -9.0, 2.0), (u, -12.0, 2.0), (u, -12.0, 0)], .045, 7, branco, OWN)
        for w in (-9.0, -12.0): p.tubo([(u, w, 2.0), (v, w, 1.3), (v, w, 0)], .025, 5, branco, OWN); p.col(min(u, v) - .04, max(u, v) + .04, -w - .05, -w + .05, 0, 1.3)
        p.tubo([(v, -9.0, .05), (v, -12.0, .05)], .025, 5, branco, OWN)
        for i in range(1, 12): w = -9 - i * .25; p.tubo([(u, w, 2.0), (v, w, 1.3), (v, w, .05)], .005, 3, branco, FIO, False)
        for k in (.35, .65, .95): p.tubo([(v, -9.0, k), (v, -12.0, k)], .005, 3, branco, FIO, False)
        p.col(v - .04, v + .04, 9, 12, 0, 1.3)
        p.tubo([(s * 16.5, -10.5, 0), (s * 16.5, -10.5, 3.2), (s * 15.1, -10.5, 3.45)], .07, 8, zinco, METAL); p.col(s * 16.5 - .09, s * 16.5 + .09, 10.41, 10.59, 0, 3.3)
        p.caixa(s * 15.0, s * 15.06, -11.4, -9.6, 2.9, 3.95, branco, OWN); p.caixa(s * 14.985, s * 14.99, -10.8, -10.2, 3.1, 3.55, "#b3202a", OWN)
        p.tubo([(s * 14.72 + math.cos(i * math.tau / 12) * .23, -10.5 + math.sin(i * math.tau / 12) * .23, 3.05) for i in range(13)], .012, 5, "#d5672a", OWN, False)
        p.caixa(s * 14.9, s * 15.0, -10.55, -10.45, 3.0, 3.08, "#d5672a", OWN)
    # Arquibancada de três degraus.
    for i in range(3):
        w = -20.1 - i * .8; h = .45 * (i + 1)
        p.caixa(-9, 9, w - .8, w, 0, h, CINZA, CONCRETO, ch=.02, sem="b"); p.caixa(-9, 9, w - .09, w + .004, h - .002, h + .006, "#e3b23c", OWN, sem="b"); p.col(-9, 9, -w, -w + .8, 0, h)
    # Estrutura do alambrado; a tela é outra peça, que some de longe.
    def mourao(u, w, h): p.tubo([(u, w, 0), (u, w, h)], .04, 7, zinco, METAL)
    for w in (-.15, -23.85):
        for i in range(13):
            if w < -1 or i != 6: mourao(-17.85 + i * 2.975, w, 3.5)
    for s in (-1, 1):
        for i in range(1, 8): mourao(s * 17.85, -.15 - i * 2.9625, 3.5)
        p.tubo([(s * 17.85, -.15, 3.5), (s * 17.85, -23.85, 3.5)], .03, 6, zinco, METAL); p.tubo([(s * 17.85, -.15, .08), (s * 17.85, -23.85, .08)], .03, 6, zinco, METAL); p.col(s * 17.85 - .06, s * 17.85 + .06, .1, 23.9, 0, 1.4)
        mourao(s * 1.1, -.15, 3.5); p.tubo([(s * 1.1, -.15, .08), (s * 17.85, -.15, .08)], .03, 6, zinco, METAL); p.col(*sorted((s * 1.1, s * 17.9)), .1, .2, 0, 1.4)
    p.tubo([(-17.85, -.15, 3.5), (17.85, -.15, 3.5)], .03, 6, zinco, METAL); p.tubo([(-1.1, -.15, 2.3), (1.1, -.15, 2.3)], .03, 6, zinco, METAL)
    for v in (.08, 3.5): p.tubo([(-17.85, -23.85, v), (17.85, -23.85, v)], .03, 6, zinco, METAL)
    p.col(-17.9, 17.9, 23.8, 23.9, 0, 1.4)
    p.em(-1.05, .2, 0, 90); p.portao(-1.95, 0, .1, 2.2, 0, False); p.col(-1.1, -1.0, .2, 2.15, 0, 1.4); p.em()  # folha aberta para dentro
    p.caixa(-9.5, -3.6, -.12, -.06, 2.35, 3.25, "#1f4e79", LETREIRO, ch=.015); p.texto("QUADRA DA VILA", -6.55, 2.6, -.06, .44, "#f4efe2", LETREIRO, .02, .012)
    # Refletores virados para o meio do jogo.
    for s in (-1, 1):
        for w in (-1.3, -21.9):
            u = s * 16.9; d = 1 if w < -10 else -1
            p.tubo([(u, w, 0), (u, w, .5), (u, w, 8.4)], 0, 8, zinco, METAL, True, [.11, .11, .07]); p.col(u - .12, u + .12, -w - .12, -w + .12, 0, 8); p.caixa(u - .7, u + .7, w - .05, w + .05, 8.0, 8.1, zinco, METAL)
            for k in (-.42, .42):
                p.caixa(u + k - .26, u + k + .26, w - .1, w + .1, 8.05, 8.5, "#3d4245", METAL, ch=.02)
                y = w + d * .105; p.face([(u + k - .22, y, 8.1), (u + k + .22, y, 8.1), (u + k + .22, y, 8.46), (u + k - .22, y, 8.46)], "#f6f8fb", ACESO, (0, d, 0))
    t = Peca("lugar_quadra_tela", 13); t.extra = dict(l=36, alcance=120); TODAS.append(t)

    def tela(a, b, v0=.1, v1=3.5, passo=.34):
        """Fios cruzados a 45 graus entre dois pontos (u, w) do chão."""
        L = math.dist(a, b); du, dw = (b[0] - a[0]) / L, (b[1] - a[1]) / L; h = v1 - v0; k = -h + passo / 2
        while k < L:
            i, f = max(0, -k), min(h, L - k)
            if f - i > .05:
                for esp in (False, True):
                    q = [(L - (k + x) if esp else k + x, v0 + x) for x in (i, f)]
                    t.tubo([(a[0] + du * s, a[1] + dw * s, v) for s, v in q], .005, 3, "#9aa0a2", FIO, False)
            k += passo
    for s in (-1, 1): tela((s * 1.1, -.15), (s * 17.85, -.15)); tela((s * 17.85, -.15), (s * 17.85, -23.85))
    tela((-1.1, -.15), (1.1, -.15), 2.3); tela((-17.85, -23.85), (17.85, -23.85))


def farmacia():
    p = peca("farmacia", 16, 14, "#e6e4da")
    verde = "#1f7a4d"; tema = ("#e9e7df", "#cfe3e8", "#3f8f6a", "#d9b24c", "#c4532d")
    f = [(-7.4, -4.7, .55, 2.85), (-4.2, -1.5, .55, 2.85), (-1.1, 1.1, .05, 2.6), (1.5, 4.2, .55, 2.85), (4.7, 7.4, .55, 2.85)]
    p.corpo(-8, 8, 0, 20, 0, 5.3, f, [(-4, -2.8, 1, 2.1)], (), cega=CONCRETO)
    for q in (f[0], f[1], f[3], f[4]): p.vitrine(q, 0, 1.5, tema)
    porta_vidro(p, f[2], "#e9e7df")
    for a, b in ((-8, -1.15), (1.15, 8)): p.caixa(a, b, 0, .05, 0, .5, verde, OWN, ch=.01, sem="tb")
    faixa(p, -7.8, 7.8, 3.35, 4.75, verde, .3); p.caixa(-7.8, 7.8, .3, .31, 3.35, 3.47, "#f1efe8", LETREIRO, sem="t"); p.texto("FARMÁCIA BOA HORA", .75, 3.78, .3, .66, "#f4f6f1", LETREIRO, .05, .018)
    def cruz(u, v, w, r):
        k = r * .34; p.caixa(u - k, u + k, w, w + .07, v - r, v + r, "#35d97f", ACESO, ch=.015, sem="t"); p.caixa(u - r, u + r, w, w + .068, v - k, v + k, "#35d97f", ACESO, ch=.015, sem="t")
    cruz(-6.6, 4.1, .3, .42)
    # Cruz de dois lados, presa de quina, para ser vista por quem vem pela avenida.
    for g in (90, -90): p.em(7.3, -1.05, 0, g); p.caixa(-.55, .55, 0, .06, 4.95, 6.05, "#eceae2", OWN, ch=.02, sem="t"); cruz(0, 5.5, .06, .44)
    p.em(); p.tubo([(7.3, 0, 5.15), (7.3, .5, 5.15)], .03, 6, ALUMINIO, METAL)
    p.caixa(-8.04, 8.04, 0, .12, 5.05, 5.3, CINZA, CONCRETO, ch=.04, sem="t")
    p.laje(-8, 8, 0, 20, 5.3, .6); p.caixa_dagua(-4, 15, 5.3, .8); p.em(); p.caixa(2.5, 4.3, -12, -10.6, 5.3, 6.3, ALUMINIO, METAL, ch=.04, sem="b"); p.col(-8, 8, 0, 20, 0, 5.9)


casa(); padaria(); academia(); batalhao(); delegacia(); bar(); mercado(); hospital(); guarita(); posto(); estacionamento(); quadra(); farmacia()
D = "D:/pmsp/jogo/mundo/modelos/"
exportar(TODAS, D + "lugares.glb", D + "lugares.json")
