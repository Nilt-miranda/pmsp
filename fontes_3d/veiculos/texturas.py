"""Adesivos da viatura e placas. Uso: D:/pmsp_ferramentas/venv/Scripts/python.exe fontes_3d/veiculos/texturas.py"""
import json, pathlib, sys
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from perfis import P, portas

RAIZ = pathlib.Path("D:/pmsp")
AQUI = RAIZ / "fontes_3d/veiculos/texturas"
MODELOS = RAIZ / "jogo/veiculos/modelos"
TIPOS = json.loads((RAIZ / "jogo/veiculos/dados/tipos.json").read_text(encoding="utf8"))
BRANCO, PRETO, VERMELHO = "#E9E8E4", "#15171A", "#B3202A"
LOGO = Image.open(RAIZ / "jogo/comum/institucional/logomarca_pmesp.png").convert("RGBA")
E = 819.2  # pixels por metro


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


def lateral(tipo, direita):
    """Um lado do carro, 0 a 1,25 m de altura, desenhado na escala real e depois esticado para a folha."""
    C = TIPOS[tipo]["comprimento"]
    p = P[tipo]
    yt = C / 2 - TIPOS[tipo]["balanco"] - TIPOS[tipo]["entre_eixos"]
    yd = C / 2 - TIPOS[tipo]["balanco"]
    larg = int(C * E)
    im = Image.new("RGB", (larg, 1024), BRANCO)
    d = ImageDraw.Draw(im)
    X = lambda y: (y + C / 2) * E if direita else (C / 2 - y) * E
    Z = lambda z: 1024 - z * E
    alto = p["base"]
    z0, z1 = alto * .60, alto * .77  # faixa preta
    (a, b), (_, c) = portas(p, yt)
    # Faixas: retas de trás até a porta da frente, descendo em diagonal até o para-lama.
    fim, quina = yd - .30, a - .10
    def faixa(k0, k1, cor):
        cai = .20
        d.polygon([(X(-C / 2), Z(k0)), (X(quina), Z(k0)), (X(fim), Z(k0 - cai)), (X(fim + .16), Z(k0 - cai)), (X(quina + .05), Z(k1)), (X(-C / 2), Z(k1))], fill=cor)
    faixa(z0, z1, PRETO)
    faixa(z0 - .075, z0 - .022, VERMELHO)
    # O dizer cabe entre a logomarca e a caixa da roda de trás.
    cl = a - .30
    t0, t1 = cl - .27, yt + TIPOS[tipo]["raio"] + .15
    escrever(d, (X((t0 + t1) / 2), Z((z0 + z1) / 2) + 2), "POLÍCIA MILITAR", .10 * E, "#F4F3EF", (t0 - t1) * E)
    # Logomarca na porta da frente, sobre um disco branco que interrompe a faixa.
    cx, cz, r = X(cl), Z((z0 + z1) / 2 - .01), .235 * E
    d.ellipse((cx - r, cz - r, cx + r, cz + r), fill=BRANCO)
    t = int(.45 * E)
    im.paste(LOGO.resize((t, t), Image.LANCZOS), (int(cx - t / 2), int(cz - t / 2)), LOGO.resize((t, t), Image.LANCZOS))
    escrever(d, (X((yt - C / 2) / 2 - .02), Z(alto * .885)), "190", .125 * E, VERMELHO)
    return im.resize((2048, 1024), Image.LANCZOS)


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


def dizer(tam, texto, alt, larg):
    im = Image.new("RGB", tam, BRANCO)
    escrever(ImageDraw.Draw(im), (tam[0] / 2, tam[1] / 2 + 4), texto, alt, PRETO, larg)
    return im


if __name__ == "__main__":
    for t in P:
        if P[t].get("policia"):
            folha = Image.new("RGB", (2048, 2048), BRANCO)
            folha.paste(lateral(t, True), (0, 0))
            folha.paste(lateral(t, False), (0, 1024))
            folha.save(AQUI / f"lateral_{t}.png")
    dizer((1024, 256), "POLÍCIA", 150, 960).save(AQUI / "capo.png")
    dizer((1024, 146), "POLÍCIA MILITAR", 84, 980).save(AQUI / "tampa.png")
    placa((768, 250), False).save(MODELOS / "placa.png")
    placa((512, 435), True).save(MODELOS / "placa_moto.png")
