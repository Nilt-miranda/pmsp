"""Adesivos da viatura e placas. Uso: D:/pmsp_ferramentas/venv/Scripts/python.exe fontes_3d/veiculos/texturas.py"""
import json, math, pathlib, sys
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from perfis import *

RAIZ = pathlib.Path("D:/pmsp")
AQUI = RAIZ / "fontes_3d/veiculos/texturas"
MODELOS = RAIZ / "jogo/veiculos/modelos"
TIPOS = json.loads((RAIZ / "jogo/veiculos/dados/tipos.json").read_text(encoding="utf8"))
BRANCO, PRETO, VERMELHO, CINZA = "#E9E8E4", "#15171A", "#B3202A", "#4B4F54"
LOGO = Image.open(RAIZ / "jogo/comum/institucional/logomarca_pmesp.png").convert("RGBA")
BANDEIRA_SP = Image.open(RAIZ / "jogo/comum/institucional/bandeira_sp.png").convert("RGBA")


def fonte(tam, peso=800):
    f = ImageFont.truetype(str(RAIZ / "jogo/comum/fontes/Overpass.ttf"), int(tam))
    f.set_variation_by_axes([peso])
    return f


def escrever(d, centro, texto, altura, cor, largura=None):
    """altura = da letra maiúscula, em pixels."""
    f = fonte(altura / .70)
    if largura:
        w = d.textlength(texto, font=f)
        if w > largura:
            f = fonte(altura / .70 * largura / w)
    d.text(centro, texto, font=f, fill=cor, anchor="mm")


def letras(texto, larg, alt, cor, peso=900, tomba=.18):
    """Texto na medida exata (pixels), com a leve inclinação das letras da viatura."""
    f = fonte(300, peso)
    x0, _, x1, y1 = f.getbbox(texto)
    ac = 90  # sobra em cima para o acento não achatar as letras
    topo = f.getbbox("M")[1]
    h = y1 - topo + ac
    im = Image.new("RGBA", (x1 - x0 + 160, h), cor + "00")
    ImageDraw.Draw(im).text((80 - x0, ac - topo), texto, font=f, fill=cor)
    if tomba:
        im = im.transform(im.size, Image.AFFINE, (1, tomba, -tomba * h / 2, 0, 1, 0), Image.BICUBIC)
    c = im.getchannel("A").getbbox()
    im = im.crop((c[0], 0, c[2], h))
    # A sobra do acento vai igual para baixo: o centro da peça é o centro da letra maiúscula.
    r = Image.new("RGBA", (im.width, h + ac), cor + "00")
    r.paste(im, (0, 0))
    return r.resize((int(larg), int(alt * (h + ac) / (h - ac))), Image.LANCZOS)


def colar(im, peca, cx, cy):
    im.paste(peca, (int(cx - peca.width / 2), int(cy - peca.height / 2)), peca)


def fone190(alt_px, prop, fundo=VERMELHO):
    """Telefone num disco branco e o número, como na faixa da viatura. prop = quanto esticar na horizontal."""
    k = 4 * 64
    im = Image.new("RGBA", (int(k * 2.9), k), fundo + "00")
    d = ImageDraw.Draw(im)
    d.ellipse((6, 6, k - 6, k - 6), fill="#F4F3EF")
    g = Image.new("RGBA", (k, k), fundo + "00")
    dg = ImageDraw.Draw(g)
    dg.arc((k * .34, k * .10, k * 1.14, k * .90), 125, 235, fill=fundo, width=int(k * .11))
    for sy in (-1, 1):
        dg.rounded_rectangle((k * .40, k * (.5 + sy * .27) - k * .085, k * .62, k * (.5 + sy * .27) + k * .085), k * .05, fill=fundo)
    g = g.rotate(18, Image.BICUBIC, center=(k / 2, k / 2))
    im.alpha_composite(g)
    t = letras("190", k * 1.55, k * .62, "#F4F3EF", 800, .10)
    im.alpha_composite(t, (int(k * 1.22), (k - t.height) // 2))
    return im.resize((int(alt_px * 2.9 * prop), int(alt_px)), Image.LANCZOS)


def lateral(tipo, direita):
    """Um lado inteiro da lataria, visto de fora: branco na frente, cinza atrás e embaixo, onda vermelha com filete branco."""
    D, p = TIPOS[tipo], P[tipo]
    C = D["comprimento"]
    yd = C / 2 - D["balanco"]
    yt = yd - D["entre_eixos"]
    (a, b), _ = portas(p, yt)
    k = 2  # desenha no dobro e reduz: borda lisa
    im = Image.new("RGB", (4096 * k, 1024 * k), CINZA)
    d = ImageDraw.Draw(im)
    def T(y, z):
        x, l = folha_lado(C, direita, y, z)
        return x * k, (l % 1024 if l < 1024 or not direita else l) * k if direita else (l - 1024) * k
    pts = curva(onda(p, D))
    dentro, fora, filete = [], [], []
    for i, (y, z, w) in enumerate(pts):
        ay, az, _ = pts[max(i - 1, 0)]
        by, bz, _ = pts[min(i + 1, len(pts) - 1)]
        c = math.hypot(by - ay, bz - az)
        ny, nz = -(bz - az) / c, (by - ay) / c  # indo para trás (y diminui): esta normal aponta para baixo e para trás
        dentro.append((y - ny * w / 2, z - nz * w / 2))
        fora.append((y + ny * w / 2, z + nz * w / 2))
        filete.append((y + ny * (w / 2 + .020), z + nz * (w / 2 + .020)))
    d.polygon([T(*q) for q in filete] + [T(filete[-1][0], ZT + .3), T(C / 2 + .1, ZT + .3)], fill=BRANCO)
    d.polygon([T(*q) for q in dentro] + [T(*q) for q in fora[::-1]], fill=VERMELHO)
    # emenda branca da faixa na quina do para-lama, como no adesivo de verdade
    i = min(range(len(pts)), key=lambda i: abs(pts[i][0] - (yd + .44)))
    d.line([T(*dentro[i]), T(*fora[i])], fill=BRANCO, width=int(9 * k))
    im = im.resize((4096, 1024), Image.LANCZOS)
    S = lambda y, z: tuple(v / k for v in T(y, z))
    ex, ez = 4096 / C, 1024 / (ZT - ZB)
    # 190 na faixa, em cima da roda
    q = min(pts, key=lambda q: abs(q[0] - (yd - .20)))
    f = fone190(.078 * ez, ex / ez)
    colar(im, f, *S(q[0], q[1] + .002))
    # logomarca na porta da frente
    t = .37
    colar(im, LOGO.resize((int(t * ex), int(t * ez)), Image.LANCZOS), *S((a + b) / 2 + .04, p["base"] - .165))
    # dizer na parte de baixo das portas, entre as duas caixas de roda
    r = D["raio"] + .20
    y0, y1 = yt + r + .03, yd - r - .03
    zc = D["raio"] + .185
    larg = min(y1 - y0, 1.62)
    colar(im, letras("POLÍCIA MILITAR", larg * ex, .118 * ez, "#F4F3EF"), *S((y0 + y1) / 2, zc))
    return im


def pontas(tipo, folha):
    D, p = TIPOS[tipo], P[tipo]
    d = ImageDraw.Draw(folha)
    zf = p["base"] - .44  # mesma altura em que a onda chega na quina
    # frente
    x, y, w, h = FRENTE
    d.rectangle((x, y, x + w, y + h), fill=CINZA)
    F = lambda z: folha_ponta(FRENTE, 0, z)[1]
    d.rectangle((x, y, x + w, F(zf - .085)), fill=BRANCO)
    d.rectangle((x, F(zf + .065), x + w, F(zf - .065)), fill=VERMELHO)
    if p["cara"] == "duster":
        d.rectangle((x, F(zf + .022), x + w, F(zf + .010)), fill=BRANCO)
    # traseira
    x, y, w, h = TRAS
    d.rectangle((x, y, x + w, y + h), fill=CINZA)
    R = lambda xx, z: folha_ponta(TRAS, xx, z)
    ex, ez = w / 2, h / (ZT - ZB)
    zt = p["topo"][0][1] - .115
    for t, l in (("POLÍCIA", -1), ("MILITAR", 1)):
        colar(folha, letras(t, .33 * ex, .058 * ez, "#F4F3EF"), *R(l * .345, zt))
    colar(folha, LOGO.resize((int(.23 * ex), int(.23 * ez)), Image.LANCZOS), *R(-.395, zt - .175))
    # capô
    x, y, w, h = CAPO
    d.rectangle((x, y, x + w, y + h), fill=BRANCO)
    C = D["comprimento"]
    y0, y1 = p["para"] - .40, C / 2 + .10
    ex, ez = w / 1.9, h / (y1 - y0)
    yc = (p["para"] + C / 2 - .32) / 2 + .06
    for t, dy in (("POLÍCIA", -.095), ("MILITAR", .095)):
        colar(folha, letras(t, .74 * ex, .125 * ez, PRETO), *folha_capo(p, C, 0, yc + dy))
    x, y, w, h = BANDEIRA
    folha.paste(BANDEIRA_SP.resize((w, h), Image.LANCZOS).convert("RGB"), (x, y))


def placa(tam, moto):
    """Base da placa Mercosul; as letras entram no jogo, uma por veículo."""
    w, h = tam
    im = Image.new("RGB", tam, "#F1F1EE")
    d = ImageDraw.Draw(im)
    f = int(h * (.20 if moto else .235))
    d.rounded_rectangle((3, 3, w - 4, h - 4), 16, outline="#16181A", width=5)
    d.rectangle((3, 3, w - 4, f), fill="#1B3F8B")
    d.text((w / 2, f / 2 + 2), "BRASIL", font=fonte(f * .78), fill="white", anchor="mm")
    # bandeira
    x, y, lx, ly = w - f * 1.75, f * .2, f * 1.05, f * .62
    d.rectangle((x, y, x + lx, y + ly), fill="#1E8A3C")
    d.polygon([(x + lx * .1, y + ly / 2), (x + lx / 2, y + ly * .1), (x + lx * .9, y + ly / 2), (x + lx / 2, y + ly * .9)], fill="#F2C81E")
    r = ly * .22
    d.ellipse((x + lx / 2 - r, y + ly / 2 - r, x + lx / 2 + r, y + ly / 2 + r), fill="#1B3F8B")
    d.text((f * .9, f / 2 + 2), "MERCOSUL", font=fonte(f * .30, 600), fill="white", anchor="mm")
    return im


def adesivos_moto(arq):
    im = Image.new("RGBA", FOLHA_MOTO, "#F4F3EF00")
    def por(nome, peca):
        x, y, w, h = ADESIVO[nome]
        colar(im, peca, x + w / 2, y + h / 2)
    por("policia", letras("POLÍCIA", 640, 84, "#F4F3EF"))
    por("190", fone190(100, 1, CINZA).resize((310, 107), Image.LANCZOS))
    x, y, w, h = ADESIVO["rocam"]
    for i, c in enumerate("ROCAM"):  # em pé no garfo, uma letra embaixo da outra
        colar(im, letras(c, 84, 60, "#F4F3EF", 900, 0), x + w / 2, y + h * (i + .5) / 5)
    por("logo", LOGO.resize(ADESIVO["logo"][2:], Image.LANCZOS))
    im.save(arq)


if __name__ == "__main__":
    for t in P:
        if P[t].get("policia"):
            folha = Image.new("RGB", FOLHA, CINZA)
            folha.paste(lateral(t, True), (0, 0))
            folha.paste(lateral(t, False), (0, 1024))
            pontas(t, folha)
            (AQUI / t).mkdir(exist_ok=True)
            folha.save(AQUI / t / "pintura.png")
    adesivos_moto(AQUI / "adesivos.png")
    placa((768, 250), False).save(MODELOS / "placa.png")
    placa((512, 435), True).save(MODELOS / "placa_moto.png")
