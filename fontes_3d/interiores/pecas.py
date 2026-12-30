"""Peças de mobília. Origem no chão, no centro; a frente olha para +Z local. Coloque com m.em(x, y, z, ry=...)."""
import json, math, pathlib

REG = json.loads((pathlib.Path(__file__).resolve().parent / "regioes.json").read_text("utf8"))
BR = (1.0, 1.0, 1.0)
ACO, PRETO, CROMO, ALUM = "#8D9296", "#17191B", "#C9CDD0", "#B4B8BA"
MAD, MAD_ESC, MAD_CLARA = "#8A5A36", "#5E3B25", "#C39A6B"
INOX = "#C6CACC"
PORTAO, VERM_ = "#2B2E31", "#B3202A"


# ------------------------------------------------------------ impressos e parede
def cartaz(m, nome, larg, x=0.0, y=1.5, z=0.012, ry=0.0, rx=0.0, rz=0.0, moldura=None, esp=0.02):
    """Impresso com `larg` metros de largura, centro em (x, y), rente ao plano z."""
    u0, v0, u1, v1, asp = REG[nome]
    alt = larg / asp
    if moldura:
        m.caixa("madeira" if moldura in (MAD, MAD_ESC, MAD_CLARA) else "brilho", moldura, (larg + .05, alt + .05, esp), (x, y - alt / 2 - .025, z + esp / 2 - .012), .006)
        z += esp - .010
    m.quad("impresso", BR, larg, alt, (x, y, z), (u0, v0, u1, v1), rx, ry, rz)
    return alt


def relogio(m, o, nome, x, y, z, ry):
    """Relógio de parede; os ponteiros são peças soltas que o jogo gira."""
    with m.em(x, y, z, ry=ry):
        m.cil("brilho", PRETO, .165, .035, (0, 0, 0), 28, .008, rx=90)
        u0, v0, u1, v1, _ = REG["relogio"]
        n, vs, uvs = 28, [(0, 0, .037)], [((u0 + u1) / 2, 1 - (v0 + v1) / 2)]
        for i in range(n):
            a = 2 * math.pi * i / n
            vs.append((.15 * math.cos(a), .15 * math.sin(a), .037))
            uvs.append(((u0 + u1) / 2 + math.cos(a) * (u1 - u0) / 2 * .97, 1 - (v0 + v1) / 2 + math.sin(a) * (v1 - v0) / 2 * .97))
        m._add("impresso", BR, vs, [(0, 0, 1)] * (n + 1), uvs, [(0, i + 1, (i + 1) % n + 1) for i in range(n)])
        c = m._p((0, 0, .042))
        giro = m.giro
    for tipo, comp, esp in (("hora", .08, .012), ("minuto", .122, .008)):
        p = o.solto(f"ponteiro_{tipo}_{nome}", *c, giro)
        p.caixa("pintura", PRETO, (esp, comp + .02, .004), (0, -.02, .004 if tipo == "minuto" else 0), .001)


def interruptor(m, x, y=1.15, z=0.0):
    m.caixa("brilho", "#EDEBE3", (.075, .115, .012), (x, y, z + .006), .004)
    m.caixa("brilho", "#FAF8F2", (.026, .05, .012), (x, y + .032, z + .014), .003, rx=6)


def quadro_avisos(m, larg, alt, y, folhas):
    """Cortiça com moldura; folhas = [(impresso, x, y, largura, giro)] relativos ao centro."""
    m.caixa("madeira", MAD_CLARA, (larg + .08, alt + .08, .025), (0, y - alt / 2 - .04, .0125), .006)
    m.caixa("tecido", "#B98A5A", (larg, alt, .01), (0, y - alt / 2, .024), .003)
    for i, (n, dx, dy, w, g) in enumerate(folhas):
        h = cartaz(m, n, w, dx, y + dy, .031 + i * .0006, rz=g)
        m.cil("brilho", ("#B3202A", "#E3B23C", "#1F4E79", "#2F6B4A")[i % 4], .008, .012, (dx, y + dy + h / 2 - .02, .03), 8, .002, rx=90)


def luminaria(m, modelo, x, alt, z, c, giro=0):
    with m.em(x, alt, z, ry=giro):
        if modelo == "bulbo":
            m.cil("brilho", "#E9E6DC", .05, .03, (0, -.03, 0), 14)
            m.tubo("brilho", PRETO, [(0, -.03, 0), (0, -.2, 0)], .004, 6)
            m.cil("brilho", "#E9E6DC", .02, .05, (0, -.25, 0), 12)
            m.torno("luz", c, [(0, -.34), (.02, -.335), (.032, -.31), (.03, -.285), (.016, -.25)], (0, 0, 0), 14)
        elif modelo == "plafon":
            m.cil("brilho", "#E9E6DC", .17, .03, (0, -.03, 0), 28)
            m.torno("luz", c, [(0, -.09), (.08, -.083), (.13, -.06), (.15, -.03)], (0, 0, 0), 28)
        elif modelo == "calha":
            m.caixa("brilho", "#E4E4DE", (.2, .05, 1.26), (0, -.05, 0), .012)
            for dx in (-.05, .05):
                m.cil("luz", c, .014, 1.18, (dx, -.075, -.59), 10, .002, rx=90)
                for s in (-1, 1):
                    m.caixa("brilho", "#E4E4DE", (.03, .05, .02), (dx, -.095, s * .6), .004)
        elif modelo == "painel":
            m.caixa("brilho", "#DEDED8", (.62, .03, .62), (0, -.03, 0), .008)
            m.quad("luz", c, .56, .56, (0, -.032, 0), rx=90)
        elif modelo == "pendente":
            m.tubo("brilho", PRETO, [(0, 0, 0), (0, -.72, 0)], .005, 6)
            m.torno("brilho", "#2F4A3C", [(.19, -.95), (.185, -.93), (.12, -.82), (.04, -.76), (.03, -.72), (0, -.72)], (0, 0, 0), 24)
            m.torno("pintura", "#EDE8DA", [(.03, -.77), (.11, -.83), (.18, -.94)], (0, 0, 0), 24)
            m.torno("luz", c, [(0, -.93), (.035, -.915), (.045, -.88), (.03, -.84), (0, -.82)], (0, 0, 0), 14)


def ventilador_teto(m, o, nome, x, alt, z, c="#E9E6DC"):
    m.cil("brilho", c, .06, .04, (x, alt - .04, z), 16)
    m.cil("brilho", c, .015, .3, (x, alt - .34, z), 10)
    p = o.solto("gira_" + nome, x, alt - .46, z)
    p.cil("brilho", c, .10, .12, (0, 0, 0), 20, .02)
    for k in range(3):
        with p.em(0, 0, 0, ry=k * 120):
            p.caixa("metal", ALUM, (.18, .008, .04), (.16, .05, 0), .002)
            p.caixa("madeira", MAD, (.44, .01, .13), (.44, .05, 0), .004, rx=10)


def cortina(m, larg, y0, y1, c, x=0.0, z=.06, dobras=9):
    """Pano ondulado."""
    n = dobras * 6
    vs, ns, uvs, fs = [], [], [], []
    for i in range(n + 1):
        t = i / n
        a = t * dobras * 2 * math.pi
        px, pz = x + (t - .5) * larg, z + .022 * math.sin(a)
        d = .022 * math.cos(a) * dobras * 2 * math.pi / larg
        k = math.hypot(1, d)
        for y in (y0, y1):
            vs.append((px, y, pz))
            ns.append((-d / k, 0, 1 / k))
            uvs.append((px, y))
    for i in range(n):
        fs.append((2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1))
    m._add("tecido", c, vs, ns, uvs, fs)
    m._add("tecido", c, vs, [(-a, 0, -b) for a, _, b in ns], uvs, fs)


# ------------------------------------------------------------ vãos
def esquadria(m, tipo, larg, y0, y1, z0, z1, op):
    alt, cy = y1 - y0, (y0 + y1) / 2
    zf = z0 + .035

    def quadro(c, e=.045, mat="brilho", prof=.045, z=zf, x0=-larg / 2, x1=larg / 2, ya=y0, yb=y1):
        for x in (x0 + e / 2, x1 - e / 2):
            m.caixa(mat, c, (e, yb - ya, prof), (x, ya, z), .005)
        for y in (ya, yb - e):
            m.caixa(mat, c, (x1 - x0 - 2 * e, e, prof), ((x0 + x1) / 2, y, z), .005)

    def rua(x0, x1, ya, yb, z=z0 + .012):
        u = op.get("u", (m.T[0] * .13 + m.T[2] * .31) % 1)
        k = 7.0  # metros de rua que cabem na imagem
        m.quad("janela", BR, x1 - x0, yb - ya, ((x0 + x1) / 2, (ya + yb) / 2, z), (u + x0 / k, 1 - yb / 2.75, u + x1 / k, 1 - ya / 2.75))

    if tipo in ("janela", "vitrine"):
        rua(-larg / 2, larg / 2, y0, y1)
        quadro(ALUM)
        n = 1 if tipo == "janela" and larg < 1.9 else 2
        for i in range(1, n + 1):
            m.caixa("brilho", ALUM, (.04, alt, .04), (-larg / 2 + larg * i / (n + 1), y0, zf), .004)
        m.quad("vidro", BR, larg, alt, (0, cy, zf))
        m.caixa("granilite", "#A9A599", (larg + .08, .025, -z0 + .05), (0, y0 - .012, z0 / 2 + .02), .006)
        if tipo == "janela" and op.get("grade", True):
            k = max(3, round(larg / .14))
            for i in range(1, k):
                m.tubo("brilho", "#E4E2DA", [(-larg / 2 + larg * i / k, y0, z0 + .02), (-larg / 2 + larg * i / k, y1, z0 + .02)], .006, 5)
            m.tubo("brilho", "#E4E2DA", [(-larg / 2, cy, z0 + .02), (larg / 2, cy, z0 + .02)], .006, 5)
    elif tipo == "vitrine_porta":
        rua(-larg / 2, larg / 2, y0, y1)
        for s in (-1, 1):
            a, b = sorted((0, s * larg / 2))
            quadro(ALUM, .06, x0=a, x1=b)
            m.quad("vidro", BR, larg / 2, alt, (s * larg / 4, cy, zf))
            m.tubo("inox", CROMO, [(s * .1, .85, zf + .02), (s * .1, .85, zf + .07), (s * .1, 1.25, zf + .07), (s * .1, 1.25, zf + .02)], .012, 8)
        m.caixa("metal", "#9BA0A2", (larg + .3, .3, .26), (0, y1 + .02, .13), .02)  # caixa da porta de enrolar
        for s in (-1, 1):
            m.caixa("metal", "#85898B", (.07, y1, .05), (s * (larg / 2 + .05), 0, .025), .006)
        m.caixa("borracha", "#2B2C2D", (larg * .8, .012, .7), (0, 0, .55), .004)
    elif tipo in ("saida", "patio"):
        c = "#5B2B26" if op.get("casa") else "#42474B"
        folhas = [(-larg / 2, larg / 2)] if larg < 1.25 else [(-larg / 2, 0), (0, larg / 2)]
        m.caixa("pintura", PRETO, (larg, alt, .01), (0, y0, z0 + .003), .001)
        for i, (a, b) in enumerate(folhas):
            w, cx = b - a, (a + b) / 2
            quadro(c, .11, "brilho", .045, zf, a + .006, b - .006, y0 + .008, y1 - .01)
            m.caixa("brilho", c, (w - .2, alt * .42, .025), (cx, y0 + .1, zf), .006)
            m.caixa("brilho", c, (w - .2, .09, .045), (cx, y0 + alt * .45, zf), .006)
            rua(a + .1, b - .1, y0 + alt * .48, y1 - .1, zf - .008)
            for k in range(1, 4):
                x = a + .1 + (w - .2) * k / 4
                m.tubo("brilho", c, [(x, y0 + alt * .48, zf + .012), (x, y1 - .1, zf + .012)], .007, 6)
            lado = b - .06 if i == 0 else a + .06
            m.caixa("inox", CROMO, (.04, .2, .008), (lado, .95, zf + .026), .003)
            m.tubo("inox", CROMO, [(lado, 1.06, zf + .03), (lado, 1.06, zf + .07), (lado - .11 * (1 if i == 0 else -1), 1.06, zf + .07)], .009, 8)
        if not op.get("casa"):
            cartaz(m, "saida", .34, 0, y1 + .16)
        m.caixa("tecido", "#4A3B30" if op.get("casa") else "#2F3133", (min(larg, 1.4) * .85, .012, .5), (0, 0, .42), .005)
    elif tipo in ("porta", "porta_fechada", "livre"):
        c = op.get("cor", "#8A6A4C" if tipo != "livre" else "#8E8B84")
        mat = "madeira" if tipo != "livre" else "brilho"
        for z, s in ((z0, -1), (z1, 1)) if tipo != "porta_fechada" else ((z1, 1),):
            for x in (-1, 1):
                m.caixa(mat, c, (.07, y1 + .07, .016), (x * (larg / 2 + .025), 0, z + s * .007), .005)
            m.caixa(mat, c, (larg - .02, .07, .016), (0, y1, z + s * .007), .005)
        if tipo == "porta_fechada":
            folha_porta(m, larg - .02, y1 - .01, 0, z0 + .06, 0, c)
            if "placa" in op:
                cartaz(m, op["placa"], .26, 0, 1.6, z0 + .086)
        elif tipo == "porta" and op.get("folha", True):
            # dobradiça em `lado` (-1/1), abrindo para `para` (+1 = +z local)
            lado, para = op.get("lado", -1), op.get("para", 1)
            z = z1 if para > 0 else z0
            with m.em(lado * (larg / 2 - .02), 0, z + para * .02, ry=(-90 + 6 * lado) if para > 0 else (90 - 6 * lado)):
                folha_porta(m, larg - .04, y1 - .02, (larg - .04) / 2, 0, 0, c)
                m.col((larg - .04, y1, .05), ((larg - .04) / 2, 0, 0))
        if "placa" in op:
            for z, r in ((z1 + .02, 0), (z0 - .02, 180)) if tipo != "porta_fechada" else ():
                cartaz(m, op["placa"], .5, 0, y1 + .2, z, r)
    elif tipo == "guiche":
        m.caixa("granilite", "#8E8B84", (larg + .1, .035, .5), (0, y0 - .02, 0), .01)
        quadro(PORTAO, .05, "brilho", .06, 0)
        k = round(larg / .11)
        for i in range(1, k):
            x = -larg / 2 + larg * i / k
            m.tubo("brilho", PORTAO, [(x, y0 + (.2 if abs(x) < .33 else 0), 0), (x, y1, 0)], .009, 6)
        for y in (y0 + .2, y0 + .56):
            m.tubo("brilho", PORTAO, [(-larg / 2, y, 0), (larg / 2, y, 0)], .009, 6)


def folha_porta(m, w, h, x, z, ry, c):
    m.caixa("madeira", c, (w, h, .036), (x, .005, z), .005, ry=ry)
    for ya, hh in ((.16, h * .36), (h * .5, h * .42)):
        for s in (-1, 1):
            m.caixa("madeira", c, (w * .68, hh, .008), (x, ya, z + s * .018), .012, ry=ry)
    for s in (-1, 1):
        m.tubo("inox", CROMO, [(x + w / 2 - .07, 1.02, z + s * .018), (x + w / 2 - .07, 1.02, z + s * .06), (x + w / 2 - .18, 1.02, z + s * .06)], .009, 8)


# ------------------------------------------------------------ mesas, cadeiras
def mesa(m, w, d, h=.75, tampo="madeira", c=MAD, pes=("brilho", PORTAO), col=True, esp=.03):
    m.caixa(tampo, c, (w, esp, d), (0, h - esp, 0), .008)
    for x in (-1, 1):
        for z in (-1, 1):
            m.caixa(pes[0], pes[1], (.04, h - esp, .04), (x * (w / 2 - .05), 0, z * (d / 2 - .05)), .006)
        m.caixa(pes[0], pes[1], (.025, .05, d - .14), (x * (w / 2 - .05), h - esp - .055, 0), .004)
    m.caixa(pes[0], pes[1], (w - .14, .05, .025), (0, h - esp - .055, 0), .004)
    if col:
        m.col((w, h, d), (0, 0, 0))


def cadeira(m, c=MAD, assento="#C9B79A", col=True):
    for x in (-.18, .18):
        m.caixa("madeira", c, (.035, .44, .035), (x, 0, .18), .006)
        m.caixa("madeira", c, (.035, .92, .035), (x, 0, -.18), .006, rx=-3)
    m.caixa("madeira", c, (.4, .03, .4), (0, .42, 0), .01)
    m.almofada("tecido", assento, (.37, .035, .37), (0, .445, 0), .016)
    for y in (.6, .72, .84):
        m.caixa("madeira", c, (.34, .06, .018), (0, y, -.19 - (y - .45) * .05), .006)
    if col:
        m.col((.4, .85, .4), (0, 0, 0))


def cadeira_plastica(m, c="#EDEBE3"):
    """Monobloco de bar."""
    for x in (-1, 1):
        m.caixa("brilho", c, (.045, .43, .04), (x * .22, 0, .2), .012, rz=-3 * x)
        m.caixa("brilho", c, (.045, .43, .04), (x * .2, 0, -.2), .012, rz=-3 * x)
        m.tubo("brilho", c, [(x * .235, .42, .2), (x * .25, .64, .17), (x * .25, .66, .0), (x * .22, .68, -.22)], .017, 8)
    m.almofada("brilho", c, (.45, .035, .45), (0, .41, 0), .017)
    for k in range(5):
        m.caixa("brilho", c, (.045, .36, .014), (-.15 + k * .075, .45, -.25), .006, rx=-10)
    m.almofada("brilho", c, (.46, .07, .03), (0, .79, -.285), .014, rx=-10)
    m.col((.48, .85, .48), (0, 0, 0))


def banqueta(m, c="#7A2F17", h=.72):
    m.cil("inox", CROMO, .19, .02, (0, 0, 0), 24, .006)
    m.cil("inox", CROMO, .025, h - .08, (0, .01, 0), 12)
    pts = [(.15 * math.cos(a * math.pi / 8), .26, .15 * math.sin(a * math.pi / 8)) for a in range(16)]
    m.tubo("inox", CROMO, pts, .009, 6, True)
    m.torno("brilho", c, [(0, h - .07), (.16, h - .07), (.175, h - .05), (.175, h - .02), (.15, h), (0, h + .005)], (0, 0, 0), 24)
    m.col((.32, h, .32), (0, 0, 0))


def cadeira_escritorio(m, c="#2B2E31"):
    for k in range(5):
        with m.em(0, 0, 0, ry=k * 72):
            m.caixa("brilho", PRETO, (.27, .03, .04), (.14, .06, 0), .008, rz=-6)
            m.cil("brilho", PRETO, .028, .03, (.27, .028, -.015), 10, rx=90)
    m.cil("metal", ACO, .025, .36, (0, .08, 0), 12)
    m.almofada("tecido", c, (.48, .08, .46), (0, .44, 0), .035)
    m.almofada("tecido", c, (.44, .5, .07), (0, .62, -.25), .034, rx=-8)
    m.caixa("brilho", PRETO, (.05, .3, .03), (0, .42, -.26), .008)
    for x in (-1, 1):
        m.tubo("brilho", PRETO, [(x * .2, .46, 0), (x * .28, .5, 0), (x * .28, .66, -.04)], .013, 6)
        m.caixa("brilho", PRETO, (.05, .025, .24), (x * .28, .66, .02), .01)


def cadeira_universitaria(m, c="#33506B"):
    for x in (-.19, .19):
        m.tubo("brilho", PORTAO, [(x, 0, .2), (x, .43, .17), (x, .44, -.17), (x, .85, -.24)], .012, 6)
        m.tubo("brilho", PORTAO, [(x, 0, -.24), (x, .43, -.12)], .012, 6)
    m.almofada("brilho", c, (.42, .03, .4), (0, .44, 0), .014)
    m.almofada("brilho", c, (.42, .24, .025), (0, .62, -.225), .012, rx=-9)
    m.tubo("brilho", PORTAO, [(.19, .44, .1), (.25, .66, .1)], .01, 6)
    m.caixa("madeira", MAD_CLARA, (.24, .018, .42), (.2, .67, .16), .008)
    m.col((.46, .85, .5), (0, 0, 0))


def longarina(m, n=4, c="#42474B"):
    """Cadeiras de espera presas numa barra."""
    w = n * .54
    m.caixa("brilho", PORTAO, (w, .05, .05), (0, .33, -.02), .006)
    for x in (-1, 1):
        m.caixa("brilho", PORTAO, (.05, .33, .05), (x * (w / 2 - .25), 0, -.02), .006)
        m.caixa("brilho", PORTAO, (.06, .035, .5), (x * (w / 2 - .25), 0, 0), .008)
    for i in range(n):
        x = (i - (n - 1) / 2) * .54
        m.almofada("brilho", c, (.47, .045, .44), (x, .4, .02), .02)
        m.almofada("brilho", c, (.47, .4, .04), (x, .47, -.24), .018, rx=-12)
    m.col((w, .85, .55), (0, 0, 0))


def banco(m, w, c=MAD_CLARA, h=.45, d=.34):
    for k in range(3):
        m.caixa("madeira", c, (w, .03, d / 3 - .012), (0, h - .03, (k - 1) * d / 3), .006)
    for x in (-1, 1):
        for z in (-1, 1):
            m.tubo("brilho", PORTAO, [(x * (w / 2 - .12), 0, z * (d / 2 - .02)), (x * (w / 2 - .16), h - .03, z * (d / 2 - .06))], .014, 8)
        m.tubo("brilho", PORTAO, [(x * (w / 2 - .14), .14, -d / 2 + .04), (x * (w / 2 - .14), .14, d / 2 - .04)], .01, 6)
    m.col((w, h, d), (0, 0, 0))


# ------------------------------------------------------------ casa
def sofa(m, w=1.85, c="#5F6B62"):
    m.almofada("tecido", c, (w, .26, .82), (0, .1, 0), .05)
    for x in (-1, 1):
        m.almofada("tecido", c, (.2, .5, .84), (x * (w / 2 - .1), .1, 0), .08)
        m.almofada("tecido", c, ((w - .42) / 2, .17, .6), (x * (w - .42) / 4, .33, .1), .06, estufa=.02)
        m.almofada("tecido", c, ((w - .42) / 2, .42, .2), (x * (w - .42) / 4, .44, -.27), .08, rx=-10)
        for z in (-1, 1):
            m.cil("madeira", MAD_ESC, .025, .1, (x * (w / 2 - .12), 0, z * .32), 10)
    m.almofada("tecido", "#C98A3A", (.4, .38, .13), (-w / 2 + .36, .47, .02), .06, rx=-22, ry=18)
    m.col((w, .8, .84), (0, 0, 0))


def cama(m, w=1.38, comp=1.92, c="#48607A", madeira=MAD, travesseiros=2):
    """Cabeceira em -z."""
    m.caixa("madeira", madeira, (w + .06, .95, .05), (0, 0, -comp / 2 - .03), .012)
    m.caixa("madeira", madeira, (w + .02, .22, comp), (0, .1, 0), .012)
    for x in (-1, 1):
        for z in (-1, 1):
            m.caixa("madeira", madeira, (.07, .12, .07), (x * (w / 2 - .06), 0, z * (comp / 2 - .08)), .008)
    m.almofada("tecido", "#E7E3D6", (w - .02, .2, comp - .03), (0, .31, 0), .05)
    m.almofada("tecido", c, (w + .05, .2, comp * .66), (0, .33, comp * .17), .05, estufa=.012)
    m.almofada("tecido", "#DCD6C4", (w + .055, .04, .22), (0, .505, -comp * .16 + .05), .018)
    for i in range(travesseiros):
        x = (i - (travesseiros - 1) / 2) * .66
        m.almofada("tecido", "#EFECE2", (.6, .11, .4), (x, .5, -comp / 2 + .24), .05, rx=-10, estufa=.025)
    m.col((w, .55, comp + .08), (0, 0, 0))


def criado_mudo(m, c=MAD):
    m.caixa("madeira", c, (.42, .48, .36), (0, .04, 0), .01)
    for y in (.08, .29):
        m.caixa("madeira", c, (.37, .18, .02), (0, y, .185), .008)
        m.cil("inox", CROMO, .012, .02, (0, y + .09, .195), 10, rx=90)
    m.col((.42, .52, .36), (0, 0, 0))


def guarda_roupa(m, w=1.7, h=2.05, d=.52, c="#B08D65"):
    m.caixa("madeira", c, (w, h, d), (0, .06, -.01), .012)
    m.caixa("madeira", MAD_ESC, (w - .04, .07, d - .06), (0, 0, -.01), .005)
    n = 3
    for i in range(n):
        x = (i - 1) * (w / n)
        m.caixa("madeira", c, (w / n - .012, h - .5, .022), (x, .5, d / 2), .006)
        m.caixa("madeira", c, (w / n - .012, .38, .022), (x, .1, d / 2), .006)
        m.tubo("inox", CROMO, [(x + (.2 if i < 1 else -.2), 1.1, d / 2 + .01), (x + (.2 if i < 1 else -.2), 1.1, d / 2 + .035), (x + (.2 if i < 1 else -.2), 1.3, d / 2 + .035), (x + (.2 if i < 1 else -.2), 1.3, d / 2 + .01)], .006, 6)
        m.tubo("inox", CROMO, [(x - .07, .3, d / 2 + .01), (x - .07, .3, d / 2 + .035), (x + .07, .3, d / 2 + .035), (x + .07, .3, d / 2 + .01)], .006, 6)
    m.quad("espelho", "#E8ECEE", w / n - .1, h - .75, (0, 1.32, d / 2 + .0125))
    m.caixa("tecido", "#7A6A52", (.5, .22, .36), (-.4, h + .06, 0), .03)
    m.caixa("pintura", "#B79A6E", (.42, .26, .34), (.35, h + .06, 0), .008)
    m.col((w, h, d), (0, 0, 0))


def farda(m, y=1.95):
    """Farda passada, no cabide, pendurada na parede (frente em +z)."""
    CAM, CAL = "#7C8286", "#42474B"
    m.cil("inox", CROMO, .02, .06, (0, y, 0), 10, rx=90)
    m.tubo("inox", CROMO, [(0, y, .05), (.02, y - .02, .06), (0, y - .06, .07), (0, y - .1, .07)], .004, 6)
    m.tubo("madeira", MAD_CLARA, [(-.21, y - .17, .07), (-.1, y - .115, .07), (0, y - .1, .07), (.1, y - .115, .07), (.21, y - .17, .07)], .014, 8)
    m.almofada("tecido", CAL, (.3, .98, .05), (0, y - 1.32, .045), .022)
    m.almofada("tecido", CAM, (.42, .66, .11), (0, y - .8, .075), .05)
    for x in (-1, 1):
        m.almofada("tecido", CAM, (.15, .34, .1), (x * .235, y - .47, .075), .045, rz=x * 13)
        m.almofada("tecido", CAM, (.14, .05, .04), (x * .055, y - .165, .115), .018, rz=x * -28)
        m.caixa("tecido", CAM, (.12, .13, .012), (x * .1, y - .47, .132), .005)
        m.caixa("tecido", CAM, (.125, .045, .012), (x * .1, y - .365, .137), .004)
    for k in range(5):
        m.cil("brilho", CAL, .007, .004, (0, y - .27 - k * .11, .13), 8, .001, rx=90)
    m.caixa("tecido", PRETO, (.1, .026, .006), (.1, y - .315, .132), .002)
    # boné no gancho ao lado
    m.cil("inox", CROMO, .02, .06, (.42, y - .1, 0), 10, rx=90)
    m.torno("tecido", CAL, [(.1, 0), (.105, .03), (.1, .08), (.06, .12), (0, .13)], (.42, y - .27, .06), 18, rx=78)
    m.almofada("tecido", CAL, (.17, .015, .1), (.42, y - .36, .1), .007, rx=72)


def coturnos(m):
    for x in (-.07, .07):
        m.almofada("brilho", PRETO, (.1, .09, .27), (x, .005, .02), .04)
        m.almofada("brilho", PRETO, (.095, .2, .12), (x, .05, -.055), .04)
        m.caixa("borracha", PRETO, (.1, .018, .27), (x, 0, .02), .006)


def rack_tv(m, w=1.5, ligada=False):
    m.caixa("madeira", MAD, (w, .04, .4), (0, .42, 0), .008)
    m.caixa("madeira", MAD, (w, .04, .38), (0, .06, 0), .008)
    for x in (-w / 2 + .02, -w / 6, w / 6, w / 2 - .02):
        m.caixa("madeira", MAD, (.03, .34, .37), (x, .09, 0), .005)
    m.caixa("madeira", MAD_CLARA, (w / 3 - .04, .32, .02), (w / 3, .095, .18), .006)
    m.caixa("brilho", PRETO, (.3, .05, .2), (-w / 3, .1, .03), .008)  # receptor
    m.caixa("luz", "#7BE07B", (.012, .006, .004), (-w / 3 + .1, .122, .131), .001)
    with m.em(0, .46, -.03):
        tv(m, 1.05, ligada)
        m.caixa("brilho", PRETO, (.36, .012, .2), (0, 0, 0), .004)
        m.caixa("brilho", PRETO, (.06, .08, .03), (0, .01, -.02), .004)
    m.col((w, .46, .4), (0, 0, 0))


def tv(m, w=1.05, ligada=False, y=.07):
    h = w * .575
    m.caixa("brilho", PRETO, (w, h, .045), (0, y, 0), .01)
    if ligada:
        u0, v0, u1, v1, _ = REG["tv_jogo"]
        m.quad("tela", BR, w - .03, h - .035, (0, y + h / 2 + .004, .0235), (u0, v0, u1, v1))
    else:
        m.quad("brilho", "#0B0D10", w - .03, h - .035, (0, y + h / 2 + .004, .0235))


def geladeira(m, c="#ECEBE6"):
    m.caixa("brilho", c, (.66, 1.62, .6), (0, .05, -.04), .03)
    m.caixa("brilho", c, (.655, .42, .06), (0, 1.235, .285), .025)
    m.caixa("brilho", c, (.655, 1.14, .06), (0, .075, .285), .025)
    for y0, y1 in ((1.27, 1.45), (.85, 1.15)):
        m.tubo("inox", CROMO, [(-.27, y0, .31), (-.27, y0, .345), (-.27, y1, .345), (-.27, y1, .31)], .009, 8)
    for x in (-.26, .26):
        m.cil("brilho", PRETO, .02, .05, (x, 0, .2), 10)
    m.col((.66, 1.67, .66), (0, 0, 0))


def fogao(m):
    m.caixa("brilho", "#E9E8E4", (.54, .8, .56), (0, .06, -.02), .012)
    m.caixa("inox", INOX, (.55, .025, .58), (0, .86, -.01), .008)
    m.quad("brilho", "#101214", .4, .3, (0, .5, .2615))
    m.tubo("inox", CROMO, [(-.2, .7, .26), (-.2, .7, .3), (.2, .7, .3), (.2, .7, .26)], .01, 8)
    for k in range(5):
        m.cil("brilho", PRETO, .017, .025, (-.2 + k * .1, .815, .26), 12, rx=90)
    for x in (-.13, .13):
        for z in (-.15, .11):
            m.cil("brilho", PRETO, .045, .012, (x, .885, z), 16)
            for a in (0, 90):
                m.caixa("pintura", PRETO, (.2, .012, .01), (x, .9, z), .003, ry=a)
    m.caixa("vidro", "#9FB3B5", (.54, .42, .012), (0, .885, -.29), .004)
    m.col((.55, .9, .6), (0, 0, 0))


def panela(m, r=.1, h=.11, c=INOX, y=0.0):
    m.torno("inox", c, [(0, y), (r - .01, y), (r, y + .012), (r, y + h), (r + .006, y + h + .004), (r - .004, y + h + .004), (r - .006, y + .012), (0, y + .012)], (0, 0, 0), 22)
    m.torno("inox", c, [(r, y + h + .006), (r * .6, y + h + .022), (0, y + h + .028)], (0, 0, 0), 22)
    m.cil("brilho", PRETO, .014, .024, (0, y + h + .026, 0), 10)
    for s in (-1, 1):
        m.caixa("brilho", PRETO, (.04, .014, .05), (s * (r + .018), y + h * .75, 0), .005)


def bancada(m, w, d=.56, h=.88, c="#E4DFD2", tampo=("granilite", "#6E6A64"), portas=None, cuba=None, col=True):
    m.caixa("madeira", c, (w, h - .12, d - .04), (0, .09, -.02), .006)
    m.caixa("brilho", "#4B4844", (w - .02, .1, d - .1), (0, 0, -.03), .003)
    n = portas or max(1, round(w / .45))
    for i in range(n):
        x = -w / 2 + w * (i + .5) / n
        m.caixa("madeira", c, (w / n - .01, h - .15, .018), (x, .105, d / 2 - .035), .005)
        m.caixa("inox", CROMO, (.09, .01, .014), (x, h - .1, d / 2 - .022), .003)
    m.caixa(*tampo, (w + .02, .03, d + .02), (0, h - .03, 0), .008)
    if cuba is not None:
        m.caixa("inox", INOX, (.46, .012, .36), (cuba, h - .006, .01), .005)
        m.caixa("inox", "#8E9396", (.4, .006, .3), (cuba, h + .002, .01), .002)
        m.tubo("inox", CROMO, [(cuba, h, -.21), (cuba, h + .24, -.21), (cuba, h + .29, -.16), (cuba, h + .27, -.06), (cuba, h + .23, -.05)], .011, 8)
    if col:
        m.col((w, h, d), (0, 0, 0))


def armario_aereo(m, w, h=.55, d=.32, c="#E4DFD2", n=None):
    m.caixa("madeira", c, (w, h, d), (0, 0, d / 2), .006)
    n = n or max(1, round(w / .45))
    for i in range(n):
        x = -w / 2 + w * (i + .5) / n
        m.caixa("madeira", c, (w / n - .01, h - .02, .018), (x, .01, d + .008), .005)
        m.caixa("inox", CROMO, (.09, .01, .014), (x, .05, d + .022), .003)


def botijao(m, c="#4E7FA8"):
    m.torno("brilho", c, [(0, .02), (.13, .02), (.17, .06), (.18, .14), (.18, .32), (.16, .4), (.09, .44), (0, .45)], (0, 0, 0), 22)
    m.torno("brilho", c, [(.12, 0), (.125, .05)], (0, 0, 0), 18)
    m.torno("brilho", c, [(.1, .42), (.105, .52), (.11, .53)], (0, 0, 0), 18)
    m.cil("inox", "#B08A3A", .02, .06, (0, .44, 0), 10)
    m.col((.36, .5, .36), (0, 0, 0))


def privada(m, c="#F2F1EC"):
    m.torno("brilho", c, [(0, 0), (.13, 0), (.14, .02), (.11, .14), (.14, .28), (.185, .37), (.19, .395), (.17, .4), (0, .4)], (0, 0, .06), 26)
    m.almofada("brilho", c, (.37, .035, .44), (0, .4, .05), .016)
    m.almofada("brilho", c, (.38, .36, .17), (0, .4, -.24), .04)
    m.almofada("brilho", c, (.4, .03, .19), (0, .76, -.24), .014)
    m.cil("inox", CROMO, .02, .01, (0, .79, -.24), 12)
    m.col((.4, .78, .62), (0, 0, -.02))


def lavatorio(m, coluna=True, c="#F2F1EC", y=.8):
    if coluna:
        m.torno("brilho", c, [(.1, 0), (.09, .1), (.075, .4), (.1, y - .1)], (0, 0, -.06), 18)
    m.almofada("brilho", c, (.5, .13, .4), (0, y - .08, 0), .06, k=4)
    m.torno("pintura", "#D5D4CE", [(0, y + .02), (.1, y + .03), (.15, y + .052)], (0, 0, .02), 22)
    m.tubo("inox", CROMO, [(0, y + .04, -.15), (0, y + .15, -.15), (0, y + .17, -.1), (0, y + .15, -.04)], .011, 8)
    m.col((.5, y, .42), (0, 0, 0))


def espelho(m, w, h, y, moldura="#D9D6CC"):
    m.caixa("brilho", moldura, (w + .05, h + .05, .018), (0, y - .025, .009), .006)
    m.quad("espelho", "#E8ECEE", w, h, (0, y + h / 2, .0195))


def ventilador(m, o, nome, x, z, ry):
    """Ventilador de coluna."""
    with m.em(x, 0, z, ry=ry):
        m.cil("brilho", "#E6E4DC", .2, .035, (0, 0, 0), 26, .012)
        m.cil("inox", CROMO, .014, .95, (0, .03, 0), 10)
        m.cil("brilho", "#E6E4DC", .055, .16, (0, 1.08, -.14), 18, .02, rx=90)
        for z2 in (.04, .12):
            for r in (.07, .13, .2):
                m.tubo("metal", ALUM, [(r * math.cos(a * math.pi / 10), 1.08 + r * math.sin(a * math.pi / 10), z2 + (.2 - r) * .12) for a in range(20)], .0022, 4, True)
            for a in range(14):
                g = a * math.pi / 7
                m.tubo("metal", ALUM, [(.03 * math.cos(g), 1.08 + .03 * math.sin(g), z2 + .02), (.2 * math.cos(g), 1.08 + .2 * math.sin(g), z2)], .0016, 4)
        c, giro = m._p((0, 1.08, .06)), m.giro
        m.col((.3, 1.1, .3), (0, 0, 0))
    p = o.solto("giraz_" + nome, *c, giro)
    p.cil("brilho", "#7F9FB5", .03, .05, (0, 0, -.02), 12, rx=90)
    for k in range(4):
        with p.em(0, 0, 0, rz=k * 90):
            p.almofada("brilho", "#7F9FB5", (.09, .14, .008), (0, .03, 0), .003, ry=24)


def vaso_planta(m, s=1.0, c="#A65A3A"):
    m.torno("pintura", c, [(0, 0), (.11 * s, 0), (.16 * s, .27 * s), (.175 * s, .28 * s), (.175 * s, .31 * s), (.15 * s, .31 * s), (.145 * s, .27 * s), (0, .27 * s)], (0, 0, 0), 20)
    for k in range(13):
        a, l = k * 137.5, (.5 + .35 * ((k * 7) % 5) / 5) * s
        r = math.radians(a)
        dx, dz = math.cos(r), math.sin(r)
        inc = .25 + .5 * ((k * 3) % 7) / 7
        pts = [(dx * .03, .27 * s, dz * .03), (dx * l * inc * .4, .27 * s + l * .6, dz * l * inc * .4), (dx * l * inc, .27 * s + l * .85, dz * l * inc)]
        m.tubo("pintura", "#4E6B3C", pts, .005, 4)
        m.almofada("brilho", ("#3F6B3A", "#4F7F45", "#5B8A4A")[k % 3], (.24 * s, .008, .085 * s), pts[2], .0035, ry=-a, rz=-25)


def pessoa_mesa(m, itens):
    """Louça simples: itens = [(tipo, x, z)]."""
    for t, x, z in itens:
        if t == "xicara":
            m.torno("brilho", "#F2F0E8", [(0, 0), (.028, 0), (.04, .055), (.036, .055), (.026, .008), (0, .008)], (x, .012, z), 16)
            m.torno("brilho", "#F2F0E8", [(0, 0), (.04, 0), (.068, .012), (0, .008)], (x, 0, z), 18)
            m.cil("brilho", "#3A2214", .034, .002, (x, .055, z), 14, .0005)
        elif t == "prato":
            m.torno("brilho", "#EFEDE4", [(0, 0), (.06, 0), (.11, .018), (.105, .021), (.06, .008), (0, .008)], (x, 0, z), 22)
        elif t == "copo":
            m.torno("vidro", "#DDE8EA", [(.026, 0), (.032, .1), (.029, .1), (.024, .008), (0, .008)], (x, 0, z), 14)


# ------------------------------------------------------------ comércio
def pao_frances(m, x, y, z, ry=0.0, s=1.0):
    m.almofada("pintura", "#C98A45", (.15 * s, .055 * s, .065 * s), (x, y, z), .027 * s, 2, ry=ry)
    m.almofada("pintura", "#E3B878", (.09 * s, .012 * s, .018 * s), (x, y + .047 * s, z), .005 * s, 1, ry=ry)


def garrafa(m, x, y, z, c="#4A2A12", s=1.0, rotulo="#E9E2CF", n=10):
    m.torno("brilho", c, [(0, 0), (.034 * s, 0), (.036 * s, .01 * s), (.036 * s, .17 * s), (.014 * s, .23 * s), (.013 * s, .29 * s), (0, .29 * s)], (x, y, z), n)
    m.torno("pintura", rotulo, [(.0368 * s, .05 * s), (.0368 * s, .13 * s)], (x, y, z), n)
    m.cil("metal", "#C9A13A", .0145 * s, .012 * s, (x, y + .285 * s, z), 8, .002)


def expositor_bebidas(m, c="#B3202A", rotulos=True):
    """Geladeira de porta de vidro."""
    w, h, d = .7, 1.95, .62
    m.caixa("brilho", c, (w, .1, d), (0, 0, 0), .012)
    m.caixa("brilho", c, (w, .22, d), (0, h - .22, 0), .012)
    m.caixa("brilho", "#E9E8E4", (w, h - .32, .04), (0, .1, -d / 2 + .02), .006)
    for x in (-1, 1):
        m.caixa("brilho", "#E9E8E4", (.04, h - .32, d), (x * (w / 2 - .02), .1, 0), .006)
        m.caixa("brilho", PRETO, (.04, h - .34, .03), (x * (w / 2 - .02), .11, d / 2 + .01), .005)
    cores = ("#7A1F1F", "#4A2A12", "#2F6B3A", "#C96A1E", "#D8DDE0")
    for k in range(4):
        y = .16 + k * .39
        m.caixa("metal", ALUM, (w - .08, .012, d - .08), (0, y, 0), .003)
        for i in range(7):
            cc = cores[(k + i // 3) % 5]
            m.cil("brilho", cc, .033, .2, (-.27 + i * .09, y + .012, d / 2 - .1), 10, .008)
            m.cil("brilho", "#EDEBE3", .016, .05, (-.27 + i * .09, y + .21, d / 2 - .1), 8, .003)
            m.cil("brilho", cc, .033, .2, (-.27 + i * .09, y + .012, d / 2 - .19), 8, .008)
    m.caixa("luz", "#EAF3FF", (w - .1, .015, .02), (0, h - .245, d / 2 - .04), .003)
    m.quad("vidro", BR, w - .08, h - .34, (0, h / 2 - .06, d / 2 + .012))
    m.tubo("inox", CROMO, [(w / 2 - .05, .8, d / 2 + .02), (w / 2 - .05, .8, d / 2 + .055), (w / 2 - .05, 1.2, d / 2 + .055), (w / 2 - .05, 1.2, d / 2 + .02)], .009, 8)
    m.col((w, h, d), (0, 0, 0))


def caixa_registradora(m):
    m.caixa("brilho", "#2B2E31", (.36, .1, .38), (0, 0, 0), .012)
    m.caixa("brilho", "#3A3E42", (.34, .05, .26), (0, .1, .03), .015, rx=8)
    for i in range(5):
        for j in range(3):
            m.caixa("brilho", "#D8D6CC" if i < 4 else "#B3202A", (.03, .012, .03), (-.1 + i * .045, .153 - j * .006, -.03 + j * .045), .004, rx=8)
    m.caixa("brilho", PRETO, (.24, .17, .025), (0, .2, -.12), .01, rx=-14)
    m.quad("brilho", "#9BC27E", .19, .05, (0, .31, -.099), rx=-14)


def maquininha(m, x, z, ry=0):
    with m.em(x, 0, z, ry=ry, rx=12):
        m.caixa("brilho", "#2A6FA8", (.075, .025, .16), (0, .012, 0), .01)
        m.caixa("brilho", "#CFE0D0", (.055, .004, .05), (0, .036, -.035), .002)
        for i in range(3):
            for j in range(3):
                m.caixa("brilho", "#E9E8E4", (.013, .005, .011), (-.018 + i * .018, .036, .012 + j * .017), .002)


def engradado(m, c="#B3202A", cheio=True):
    w, d, h = .42, .32, .27
    for x in (-1, 1):
        for y in (0, .1, .2):
            m.caixa("brilho", c, (.018, .055, d), (x * (w / 2 - .009), y, 0), .004)
            m.caixa("brilho", c, (w - .03, .055, .018), (0, y, x * (d / 2 - .009)), .004)
        for z in (-1, 1):
            m.caixa("brilho", c, (.035, h, .035), (x * (w / 2 - .018), 0, z * (d / 2 - .018)), .006)
    m.caixa("brilho", c, (w - .03, .012, d - .03), (0, .008, 0), .003)
    if cheio:
        for i in range(4):
            for j in range(3):
                garrafa(m, -.15 + i * .1, .02, -.1 + j * .1, n=7)


# ------------------------------------------------------------ escritório
def computador(m, tela=True):
    m.caixa("brilho", PRETO, (.5, .32, .03), (0, .1, -.08), .008)
    u0, v0, u1, v1, _ = REG["monitor"]
    m.quad("tela", BR, .47, .285, (0, .262, -.064), (u0, v0, u1, v1))
    m.caixa("brilho", PRETO, (.05, .12, .03), (0, 0, -.1), .006)
    m.caixa("brilho", PRETO, (.22, .012, .16), (0, 0, -.09), .005)
    m.caixa("brilho", "#2B2E31", (.42, .018, .14), (0, 0, .14), .006)
    for j in range(4):
        m.caixa("brilho", "#4A4E52", (.38, .005, .02), (0, .017, .092 + j * .028), .002)
    m.almofada("brilho", "#2B2E31", (.06, .03, .1), (.29, 0, .14), .014)


def papelada(m, x, z, n=3, ry=0):
    for k in range(n):
        m.caixa("pintura", ("#F1EDE2", "#E8E2D3", "#DCE4EA")[k % 3], (.21, .004, .297), (x + k * .006, k * .004, z), .001, ry=ry + k * 5)


def mesa_escritorio(m, w=1.4, d=.7, c=MAD_CLARA):
    m.caixa("madeira", c, (w, .03, d), (0, .72, 0), .008)
    m.caixa("madeira", c, (w - .08, .4, .02), (0, .3, d / 2 - .1), .004)
    for x in (-1, 1):
        m.caixa("brilho", PORTAO, (.05, .72, d - .1), (x * (w / 2 - .05), 0, 0), .008)
    m.caixa("madeira", c, (.38, .45, d - .16), (w / 2 - .27, .26, -.02), .006)
    for y in (.29, .43, .57):
        m.caixa("madeira", c, (.35, .125, .016), (w / 2 - .27, y, -d / 2 + .055), .005)
        m.caixa("inox", CROMO, (.1, .01, .014), (w / 2 - .27, y + .07, -d / 2 + .042), .003)
    m.col((w, .75, d), (0, 0, 0))


def arquivo_aco(m, n=4, c="#8D9296"):
    m.caixa("brilho", c, (.46, .33 * n + .04, .58), (0, 0, 0), .01)
    for k in range(n):
        m.caixa("brilho", c, (.42, .3, .02), (0, .035 + k * .33, .29), .006)
        m.caixa("inox", CROMO, (.12, .018, .02), (0, .24 + k * .33, .305), .004)
        m.caixa("pintura", "#F1EDE2", (.08, .035, .004), (0, .17 + k * .33, .301), .001)
    m.col((.46, .33 * n + .04, .6), (0, 0, 0))


def armarios_vestiario(m, n, c="#6F7B80", h=1.9, d=.48, aberto=None):
    """Fileira de n armários de aço de 40 cm."""
    for i in range(n):
        x = (i - (n - 1) / 2) * .4
        m.caixa("brilho", c, (.398, h - .1, d), (x, .1, 0), .006)
        if i == aberto:
            m.quad("pintura", "#2A2E30", .35, h - .17, (x, .1 + (h - .1) / 2, d / 2 + .003))
            with m.em(x - .19, 0, d / 2 + .01, ry=-80):
                m.caixa("brilho", c, (.375, h - .13, .016), (.19, .115, 0), .004)
            m.almofada("tecido", "#7C8286", (.24, .5, .05), (x + .03, .95, d / 2 - .005), .022)
            continue
        m.caixa("brilho", c, (.375, h - .13, .016), (x, .115, d / 2 + .004), .005)
        for k in range(4):
            for y in (.3, h - .3):
                m.caixa("pintura", "#30363A", (.2, .008, .003), (x, y + k * .025, d / 2 + .0125), .001)
        m.caixa("inox", CROMO, (.02, .1, .014), (x + .14, 1.0, d / 2 + .018), .004)
        if i % 3:
            m.caixa("metal", "#B08A3A", (.03, .035, .014), (x + .14, .95, d / 2 + .024), .005)
        m.caixa("pintura", "#F1EDE2", (.09, .035, .003), (x, h - .18 + .0, d / 2 + .0125), .001)
    m.caixa("brilho", "#30363A", (n * .4 - .02, .1, d - .04), (0, 0, -.01), .004)
    m.col((n * .4, h, d + .02), (0, 0, 0))


def estante(m, w, h, d, n, c="#8D9296", mat="metal"):
    for x in (-1, 1):
        for z in (-1, 1):
            m.caixa(mat, c, (.035, h, .035), (x * (w / 2 - .018), 0, z * (d / 2 - .018)), .004)
    for k in range(n):
        m.caixa(mat, c, (w - .01, .03, d), (0, .1 + k * (h - .14) / max(1, n - 1), 0), .004)
    m.col((w, h, d), (0, 0, 0))
    return [.13 + k * (h - .14) / max(1, n - 1) for k in range(n)]


def livros(m, x0, x1, y, z, d=.2):
    x = x0
    while x < x1 - .04:
        w, h = m.rng.uniform(.02, .05), m.rng.uniform(.2, .28)
        m.caixa("tecido", m.rng.choice(["#6B2A24", "#26415C", "#2F4A3C", "#B79A6E", "#3A3B3C", "#8C4B33", "#D3C7AC"]), (w, h, d), (x + w / 2, y, z), .004)
        x += w + .002


def bandeira(m, mat, c_mastro=MAD, h=2.1, w=.95):
    """Bandeira em mastro de sala, caída em dobras."""
    m.cil("inox", "#B08A3A", .16, .03, (0, 0, 0), 20, .01)
    m.cil("madeira", c_mastro, .014, h, (0, .03, 0), 10)
    m.torno("inox", "#C9A13A", [(0, h), (.02, h + .02), (.025, h + .05), (0, h + .12)], (0, 0, 0), 12)
    n, vs, ns, uvs, fs = 22, [], [], [], []
    for i in range(n + 1):
        t = i / n
        a = t * 3.2 * 2 * math.pi
        x, z = .02 + t * .30, .05 * math.sin(a) * (.3 + t)
        d = .05 * math.cos(a) * 3.2 * 2 * math.pi / .3 * (.3 + t)
        k = math.hypot(1, d)
        for j in range(5):
            q = j / 4
            vs.append((x * (1 - .12 * q), h - .06 - t * .35 - q * w * .95, z))
            ns.append((-d / k, 0, 1 / k))
            uvs.append((t, 1 - q))
    for i in range(n):
        for j in range(4):
            fs.append((i * 5 + j, i * 5 + j + 1, i * 5 + j + 6, i * 5 + j + 5))
    m._add(mat, BR, vs, ns, uvs, fs)
    m._add(mat, BR, vs, [(-a, -b, -c) for a, b, c in ns], uvs, fs)


def bebedouro(m):
    m.caixa("inox", INOX, (.34, .92, .32), (0, 0, 0), .012)
    m.caixa("inox", "#9CA1A4", (.3, .01, .26), (0, .92, .01), .004)
    for x in (-.08, .08):
        m.tubo("inox", CROMO, [(x, .92, -.08), (x, 1.0, -.08), (x, 1.02, -.04), (x, .99, -.02)], .008, 8)
    m.caixa("brilho", "#2A6FA8", (.2, .04, .006), (0, .8, .162), .002)
    m.col((.34, .92, .34), (0, 0, 0))


def lixeira(m, c="#3A3E42", h=.5):
    m.torno("brilho", c, [(0, 0), (.13, 0), (.14, .01), (.165, h), (.17, h + .01), (.16, h + .01), (.15, .02), (0, .02)], (0, 0, 0), 20)


def extintor(m, y=.95):
    m.caixa("brilho", "#B3202A", (.05, .2, .02), (0, y + .2, .01), .004)
    m.torno("brilho", "#B3202A", [(0, 0), (.07, 0), (.078, .02), (.078, .4), (.05, .46), (.02, .48), (0, .48)], (0, y - .1, .1), 18)
    m.caixa("brilho", PRETO, (.03, .05, .1), (0, y + .38, .12), .008)
    m.tubo("borracha", PRETO, [(.02, y + .4, .1), (.09, y + .36, .12), (.1, y + .1, .13), (.095, y - .02, .13)], .009, 6)
    cartaz(m, "extintor", .2, 0, y + .72)


def ar_condicionado(m, w=.85):
    m.almofada("brilho", "#F1F0EB", (w, .28, .2), (0, 0, .1), .04)
    m.caixa("brilho", "#CFCFC9", (w - .1, .012, .06), (0, .02, .17), .004, rx=25)
    m.caixa("luz", "#7BE07B", (.03, .008, .004), (w / 2 - .12, .1, .2), .001)


# ------------------------------------------------------------ armas, grade
def fuzil(m, x, y, z, rz=90):
    with m.em(x, y, z, rz=rz):
        m.caixa("brilho", PRETO, (.24, .06, .035), (0, -.03, 0), .006)
        m.caixa("brilho", PRETO, (.22, .045, .04), (.23, -.02, 0), .01)
        m.cil("metal", "#2A2C2E", .009, .26, (.34, 0, 0), 8, rz=-90)
        m.cil("metal", "#2A2C2E", .013, .04, (.58, 0, 0), 8, rz=-90)
        m.caixa("brilho", PRETO, (.2, .035, .03), (-.21, -.015, 0), .006)
        m.caixa("brilho", PRETO, (.04, .12, .03), (-.31, -.075, 0), .008)
        m.caixa("brilho", PRETO, (.035, .1, .03), (-.08, -.12, 0), .008, rz=-18)
        m.caixa("brilho", "#24272A", (.05, .15, .022), (.045, -.17, 0), .006, rz=10)
        m.caixa("brilho", PRETO, (.17, .02, .02), (.02, .035, 0), .004)
        m.caixa("brilho", PRETO, (.012, .05, .012), (.4, .0, 0), .003)


def pistola(m, x, y, z, ry=0):
    with m.em(x, y, z, ry=ry, rx=90):
        m.caixa("brilho", PRETO, (.18, .032, .026), (0, 0, 0), .005)
        m.caixa("brilho", "#24272A", (.05, .11, .026), (-.055, -.1, 0), .008, rz=-14)
        m.caixa("brilho", PRETO, (.05, .006, .012), (.005, -.03, 0), .002)


def grade(m, w, h, c="#4E5A54", passo=.12, y0=0.0, porta=None):
    """Grade de cela ao longo de x. porta = (x centro, largura): folha com fechadura."""
    k = max(1, round(w / passo))
    for i in range(k + 1):
        x = -w / 2 + w * i / k
        m.tubo("brilho", c, [(x, y0, 0), (x, h, 0)], .011, 6)
    for y in (y0 + .02, h * .36, h * .7, h - .02):
        m.caixa("brilho", c, (w, .04, .014), (0, y - .02, 0), .003)
    if porta:
        x, lp = porta
        for s in (-1, 1):
            m.caixa("brilho", c, (.06, min(2.15, h), .06), (x + s * lp / 2, y0, 0), .006)
        m.caixa("brilho", c, (lp, .06, .06), (x, min(2.15, h) - .03, 0), .006)
        m.caixa("metal", "#6E7478", (.16, .2, .07), (x + lp / 2 - .1, .95, 0), .008)
        m.cil("metal", "#2A2C2E", .012, .012, (x + lp / 2 - .1, 1.03, .035), 8, rx=90)


def beliche(m, c="#4E5A54"):
    """Cabeceira em -z; 0,8 x 1,95."""
    for x in (-.38, .38):
        for z in (-.95, .95):
            m.caixa("brilho", c, (.045, 1.7, .045), (x, 0, z), .006)
    for y in (.38, 1.35):
        m.caixa("brilho", c, (.78, .04, 1.9), (0, y, 0), .006)
        m.almofada("tecido", "#6D7F8C", (.74, .11, 1.86), (0, y + .035, 0), .04)
        m.almofada("tecido", "#E3DFD2", (.5, .08, .3), (0, y + .13, -.74), .035)
        m.almofada("tecido", "#77715F", (.76, .05, .6), (0, y + .13, .55), .022)
    for k in range(4):
        m.tubo("brilho", c, [(.2, .5 + k * .24, .97), (-.2, .5 + k * .24, .97)], .011, 6)
    m.col((.8, 1.7, 1.95), (0, 0, 0))
