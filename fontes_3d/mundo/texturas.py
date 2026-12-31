"""Texturas repetíveis do mundo. Rode com o python do venv de D:/pmsp_ferramentas."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import random, math

SAIDA = "D:/pmsp/jogo/mundo/texturas/"
rng = np.random.default_rng(7)
N = 512


def fbm(f0, oitavas, ganho=0.5):
    """Ruído periódico: soma de grades aleatórias interpoladas com volta."""
    total = np.zeros((N, N)); amp = 1; soma = 0
    for o in range(oitavas):
        f = f0 * 2 ** o
        g = rng.random((f, f))
        x = np.arange(N) * f / N
        i = x.astype(int); t = x - i; t = t * t * (3 - 2 * t)
        a = g[i % f]; b = g[(i + 1) % f]
        c = a * (1 - t[:, None]) + b * t[:, None]
        total += amp * (c[:, i % f] * (1 - t) + c[:, (i + 1) % f] * t)
        soma += amp; amp *= ganho
    total /= soma
    return (total - total.min()) / (total.max() - total.min())


def trincas():
    p = rng.random((26, 2)) * N
    y, x = np.mgrid[0:N, 0:N].astype(float)
    x += (fbm(8, 4) - .5) * 50; y += (fbm(8, 4) - .5) * 50
    d = []
    for q in p:
        dx = np.abs(x - q[0]) % N; dy = np.abs(y - q[1]) % N
        d.append(np.hypot(np.minimum(dx, N - dx), np.minimum(dy, N - dy)))
    d = np.sort(np.array(d), 0)
    v = np.clip(1 - (d[1] - d[0]) / 2.2, 0, 1)
    return v * (fbm(4, 2) > .5)


r = fbm(4, 6); g = fbm(64, 3, .8); b = trincas(); a = rng.random((N, N))
Image.fromarray((np.dstack([r, g, b, a]) * 255).astype("uint8"), "RGBA").save(SAIDA + "ruido.png")


def folhagem(nome, comprida, tons, semente):
    """Ramo com folhas miúdas, para os cartões das árvores."""
    random.seed(semente); T = 1024
    im = Image.new("RGBA", (T, T), (*tons[0], 0)); dr = ImageDraw.Draw(im)
    for camada in range(3):
        for _ in range(520):
            ang = random.random() * math.tau; raio = T * .43 * math.sqrt(random.random())
            cx, cy = T / 2 + math.cos(ang) * raio, T / 2 + math.sin(ang) * raio
            dire = ang + random.uniform(-.9, .9); L = T * (.075 if comprida else .034) * random.uniform(.7, 1.25); W = L * (.2 if comprida else .42)
            base = tons[min(camada, len(tons) - 1)]; k = random.uniform(.75, 1.2)
            cor = tuple(min(255, int(c * k)) for c in base) + (255,)
            pts = []
            for s in range(13):
                t = s / 12; w = W * math.sin(math.pi * t) ** .8
                pts.append((t * L - L / 2, w))
            pts += [(px, -py) for px, py in reversed(pts)]
            ca, sa = math.cos(dire), math.sin(dire)
            dr.polygon([(cx + px * ca - py * sa, cy + px * sa + py * ca) for px, py in pts], fill=cor)
    im = im.resize((512, 512), Image.LANCZOS)
    # Cor preenchida atrás do recorte, para não aparecer borda escura.
    arr = np.array(im).astype(float); alfa = arr[..., 3:] / 255
    arr[..., :3] = arr[..., :3] * alfa + np.array(tons[0]) * (1 - alfa)
    Image.fromarray(arr.astype("uint8"), "RGBA").save(SAIDA + nome)


folhagem("folha.png", False, [(46, 60, 30), (68, 86, 42), (92, 110, 56)], 3)
print("texturas ok")

# ---------------------------------------------------------------- atlas de placas (4 colunas x 16 linhas de 512 x 128)
import json
from PIL import ImageFont

FONTE = "D:/pmsp/jogo/comum/fontes/Overpass.ttf"
mapa = json.load(open("D:/pmsp/jogo/dados/mapa.json", encoding="utf8"))


def fonte(tam, peso):
    f = ImageFont.truetype(FONTE, tam)
    f.set_variation_by_axes([peso])
    return f


def escrever(dr, txt, caixa, cor, peso=800, maximo=90, ancora="mm"):
    x0, y0, x1, y1 = caixa
    t = maximo
    while t > 10:
        f = fonte(t, peso); b = dr.textbbox((0, 0), txt, font=f)
        if b[2] - b[0] <= x1 - x0 and b[3] - b[1] <= y1 - y0:
            break
        t -= 2
    dr.text((x0 if ancora[0] == "l" else (x0 + x1) / 2, (y0 + y1) / 2), txt, font=f, fill=cor, anchor=ancora)


atlas = Image.new("RGB", (2048, 2048), "#777777"); celulas = {"ruas": {}, "loja": [], "oficina": []}; k = 0


def celula(pintar):
    global k
    im = Image.new("RGB", (512, 128)); pintar(ImageDraw.Draw(im))
    atlas.paste(im, (k % 4 * 512, k // 4 * 128)); k += 1
    return [(k - 1) % 4, (k - 1) // 4]


def rua(nome):
    def f(dr):
        dr.rectangle((0, 0, 512, 128), fill="#143f7d"); dr.rounded_rectangle((7, 7, 504, 120), 8, outline="#e9ecef", width=4)
        prefixo, resto = nome.split(" ", 1)
        escrever(dr, {"Rua": "R.", "Avenida": "Av."}.get(prefixo, prefixo) + " " + resto, (24, 16, 488, 84), "#f3f5f7", 800, 66)
        escrever(dr, "DISTRITO DE VILA AURORA", (24, 88, 488, 112), "#cfd8e6", 600, 22)
    return f


for lista in mapa["ruas"]["norte_sul"], mapa["ruas"]["leste_oeste"]:
    for r in lista:
        celulas["ruas"][r["nome"]] = celula(rua(r["nome"]))

LOJAS = [("Farmácia Santa Rita", "remédios · perfumaria", "#f1efe8", "#b3202a"), ("Papelaria Escolar", "xerox · recarga", "#e3b23c", "#1b1e21"),
         ("Salão da Neide", "corte · escova · unha", "#7d3a5a", "#f6e9dd"), ("Açaí do Ponto", "copo · barca · vitamina", "#43234f", "#e6d7a8"),
         ("Casa de Carnes Boi Bom", "aceitamos cartão", "#8e1a20", "#f4efe2"), ("Ótica Visão Clara", "exame · armação", "#1f4e79", "#f1efe8"),
         ("Pastelaria Li", "caldo de cana gelado", "#d9a92c", "#7a1712"), ("Lotérica Trevo", "contas · jogos", "#2f6b45", "#f4efe2"),
         ("Bazar 1000 Coisas", "utilidades · brinquedos", "#c4532d", "#fbf3e0"), ("Pet Shop Amigo Fiel", "banho e tosa", "#3d7f86", "#f4efe2"),
         ("Barbearia Navalha", "fila por ordem de chegada", "#17191b", "#d8d2c2"), ("Assistência Celular", "troca de tela na hora", "#2b2e31", "#e3b23c"),
         ("Sapataria Dois Irmãos", "conserto · chave", "#6b4a2b", "#f1e6d0"), ("Tecidos Aurora", "por metro e no quilo", "#d3c7ac", "#5b2b26"),
         ("Lanchonete Boa Hora", "prato feito · lanche", "#b98f2e", "#2b1a10"), ("Drogaria Popular", "entrega no bairro", "#f1efe8", "#1f6a3f"),
         ("Lavanderia Rápida", "lava e passa", "#5b8ba6", "#ffffff"), ("Imobiliária Lar Certo", "aluga · vende", "#dcd8cc", "#7b2f1f"),
         ("Armarinho Linha Fina", "botão · zíper · lã", "#a9466a", "#fbf0e6"), ("Sorveteria Polo Sul", "massa e picolé", "#cfe3e8", "#1f4e79"),
         ("Quitanda da Praça", "fruta fresca todo dia", "#55783a", "#f4efe2"), ("Brechó da Lu", "roupa boa e barata", "#c08672", "#2b1a10"),
         ("Chaveiro Rápido", "cópia · abertura", "#e3b23c", "#8e1a20"), ("Mundo dos Colchões", "entrega e monta", "#1f3a5f", "#f1efe8")]
OFICINAS = [("Auto Mecânica Zequinha", "freio · suspensão · motor", "#e3b23c", "#1b1e21"), ("Metalúrgica São Jorge", "corte · dobra · solda", "#33475a", "#e8e2d3"),
            ("Funilaria e Pintura Souto", "orçamento sem compromisso", "#c9c5ba", "#8e1a20"), ("Depósito Irmãos Reis", "areia · bloco · cimento", "#a65a3a", "#f6ecd8"),
            ("Auto Elétrica Faísca", "bateria · alternador", "#1b1e21", "#e3b23c"), ("Marcenaria Tamburi", "móveis sob medida", "#6d4a2c", "#f0e2c4"),
            ("Transportes Vale Verde", "carga fracionada", "#2f5a3f", "#e8e2d3"), ("Ferro-Velho do Alemão", "compra cobre e alumínio", "#d8d2c2", "#2b2e31"),
            ("Borracharia 24 Horas", "pneu novo e meia-vida", "#1f4e79", "#f4efe2"), ("Serralheria Portão Bom", "grade · portão · escada", "#5b2b26", "#e8e2d3"),
            ("Embalagens Paulistana", "caixa · fita · sacola", "#c98d45", "#2b1a10"), ("Escapamentos Rodão", "troca na hora", "#8e1a20", "#e3b23c"),
            ("Tornearia Precisão", "peças sob desenho", "#6d7072", "#f1efe8"), ("Vidraçaria Cristal", "box · espelho · vidro", "#5b8ba6", "#ffffff"),
            ("Gráfica do Bairro", "cartão · faixa · panfleto", "#e8e2d3", "#1f4e79"), ("Retífica Três Irmãos", "motor a álcool e gasolina", "#2f4a3c", "#e3b23c")]


def loja(nome, linha, fundo, cor):
    def f(dr):
        dr.rectangle((0, 0, 512, 128), fill=fundo); dr.rectangle((0, 116, 512, 128), fill=cor)
        escrever(dr, nome, (18, 8, 494, 76), cor, 850, 62); escrever(dr, linha, (18, 80, 494, 110), cor, 550, 26)
    return f


for ramo, lista in (("loja", LOJAS), ("oficina", OFICINAS)):
    for n in lista:
        celulas[ramo].append(celula(loja(*n)))
atlas.save(SAIDA + "placas.png")
json.dump(celulas, open("D:/pmsp/jogo/mundo/modelos/placas.json", "w", encoding="utf8"), indent=1, ensure_ascii=False)
print("placas", k)
