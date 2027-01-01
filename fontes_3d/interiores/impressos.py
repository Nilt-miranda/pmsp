"""Folha única de impressos (cartazes, placas, rótulos, cardápios): textura impresso.png + regioes.json.
uso: D:/pmsp_ferramentas/venv/Scripts/python impressos.py"""
import json, math, pathlib, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

AQUI = pathlib.Path(__file__).resolve().parent
RAIZ = AQUI.parents[1]
FONTE = str(RAIZ / "jogo/comum/fontes/Overpass.ttf")
MONO = str(RAIZ / "jogo/comum/fontes/OverpassMono.ttf")
LADO, ALTURA = 2560, 2560
rng = random.Random(3)
PAPEL, TINTA, AMARELO, VERM, VERDE, AZUL = "#F1EDE2", "#1B1E21", "#E3B23C", "#B3202A", "#2F6B4A", "#1F4E79"
itens = {}


def fonte(t, peso=500, mono=False):
    f = ImageFont.truetype(MONO if mono else FONTE, t)
    eixo = f.get_variation_axes()[0]
    f.set_variation_by_axes([max(eixo["minimum"], min(eixo["maximum"], peso))])
    return f


def folha(nome, w, h, fundo=PAPEL):
    im = Image.new("RGB", (w, h), fundo)
    itens[nome] = im
    return im, ImageDraw.Draw(im)


def txt(d, x, y, s, t, c=TINTA, peso=500, meio=False, larg=None, mono=False, entre=1.25):
    """Escreve; quebra por largura. Devolve o y seguinte."""
    f = fonte(t, peso, mono)
    linhas = []
    for par in s.split("\n"):
        atual = ""
        for p in par.split(" "):
            n = (atual + " " + p).strip()
            if larg and d.textlength(n, font=f) > larg and atual:
                linhas.append(atual)
                atual = p
            else:
                atual = n
        linhas.append(atual)
    for l in linhas:
        d.text((x - d.textlength(l, font=f) / 2 if meio else x, y), l, font=f, fill=c)
        y += t * entre
    return y


def mao(im, x, y, s, t, c, peso=300, inclina=3.0):
    """Letra de quem escreve à mão: cada caractere treme, sobe e desce."""
    for ch in s:
        f = fonte(int(t * rng.uniform(.93, 1.08)), peso)
        w = f.getlength(ch)
        if ch != " ":
            g = Image.new("L", (int(w + t), int(t * 1.9)), 0)
            ImageDraw.Draw(g).text((t * .4, t * .3), ch, font=f, fill=255)
            g = g.transform(g.size, Image.AFFINE, (1, rng.uniform(.12, .22), -t * .18, 0, 1, 0), Image.BICUBIC)
            g = g.rotate(rng.uniform(-inclina, inclina), Image.BICUBIC)
            im.paste(Image.new("RGB", g.size, c), (int(x - t * .4), int(y - t * .3 + rng.uniform(-.04, .04) * t)), g)
        x += w * rng.uniform(.95, 1.06)
    return x


def lousa(nome, w, h, titulo, linhas, fundo="#20302A", t=30, precos=True):
    im, d = folha(nome, w, h, fundo)
    for _ in range(26):  # apagador
        x, y = rng.randint(0, w), rng.randint(0, h)
        d.line([(x, y), (x + rng.randint(-160, 160), y + rng.randint(-30, 30))], fill=tuple(int(v * 1.12) for v in Image.new("RGB", (1, 1), fundo).getpixel((0, 0))), width=22)
    im.paste(im.filter(ImageFilter.GaussianBlur(7)))
    mao(im, 28, 18, titulo, int(t * 1.45), "#F3D98B", 500)
    d.line([(26, 24 + t * 2), (w - 40, 20 + t * 2)], fill="#D8D4C4", width=3)
    y = 24 + t * 2.4
    for l in linhas:
        a, b = l if isinstance(l, tuple) else (l, None)
        x = mao(im, 32, y, a, t, "#F0EEE4")
        if b:
            xb = w - 40 - len(b) * t * .56
            for k in range(int(x) + 10, int(xb) - 8, 14):
                d.ellipse([k, y + t * .82, k + 3, y + t * .82 + 3], fill="#A9B0A4")
            mao(im, xb, y, b, t, "#F3D98B")
        y += t * 1.5
    return im


def placa(nome, w, h, s, fundo, c="#FFFFFF", t=None, borda=None, peso=800, sub=None):
    im, d = folha(nome, w, h, fundo)
    if borda:
        d.rectangle([5, 5, w - 6, h - 6], outline=borda, width=4)
    t = t or int(h * .5)
    while fonte(t, peso).getlength(max(s.split("\n"), key=len)) > w * .9:
        t -= 1
    n = s.count("\n") + 1
    alt = t * 1.12 * n + (t * .62 if sub else 0)
    y = txt(d, w / 2, (h - alt) / 2 - t * .02, s, t, c, peso, True, entre=1.12)
    if sub:
        t2 = int(t * .5)
        while fonte(t2, 500).getlength(sub) > w * .9:
            t2 -= 1
        txt(d, w / 2, y, sub, t2, c, 500, True)


def papel(nome, w, h, titulo, corpo, t=15, fundo=PAPEL, c_tit=TINTA, faixa=None):
    im, d = folha(nome, w, h, fundo)
    y = 14
    if faixa:
        c_tit = "#FFFFFF"
        fim = txt(d, w / 2, y, titulo, int(t * 1.5), c_tit, 800, True, w - 24)
        d.rectangle([0, 0, w, fim + 4], fill=faixa)
    y = txt(d, w / 2, y, titulo, int(t * 1.5), c_tit, 800, True, w - 24)
    y += t * (1.0 if faixa else .7)
    for l in corpo:
        y = txt(d, 18, y, l, t, TINTA, 500, larg=w - 34, entre=1.28) + t * .3
    return im, d, y


def tabela(d, x, y, larguras, linhas, t, cab=AZUL, alt=None, c_cab="#FFFFFF"):
    alt = alt or int(t * 1.7)
    for i, l in enumerate(linhas):
        cx = x
        if i == 0:
            d.rectangle([x, y, x + sum(larguras), y + alt], fill=cab)
        for w, s in zip(larguras, l):
            d.rectangle([cx, y, cx + w, y + alt], outline="#8C8878")
            txt(d, cx + 6, y + (alt - t * 1.2) / 2, s, t, c_cab if i == 0 else TINTA, 700 if i == 0 else 500)
            cx += w
        y += alt
    return y


# ---------------------------------------------------------------- casa
im, d = folha("calendario", 256, 360, "#F6F1E4")
d.rectangle([0, 0, 256, 150], fill="#C46A2B")
d.ellipse([70, 16, 186, 132], fill="#E9B44C")
for a in range(0, 360, 30):
    r = math.radians(a)
    d.polygon([(128 + 56 * math.cos(r - .12), 74 + 56 * math.sin(r - .12)), (128 + 74 * math.cos(r), 74 + 74 * math.sin(r)),
               (128 + 56 * math.cos(r + .12), 74 + 56 * math.sin(r + .12))], fill="#E9B44C")
d.ellipse([84, 52, 172, 102], fill="#8C4B1F")
for k in range(4):
    d.line([(98 + k * 18, 62), (106 + k * 18, 90)], fill="#E9C58A", width=5)
d.rectangle([0, 150, 256, 186], fill="#7A2F17")
txt(d, 128, 156, "Padaria Estrela da Manhã", 18, "#FFF2D8", 700, True)
txt(d, 128, 336, "Rua das Palmeiras – pão quente às 6h, 11h e 16h", 10, "#7A2F17", 600, True)
for nome, c, s in (("ima_pizza", VERM, "Pizzaria\ndo Beto\n5555-0142"), ("ima_gas", "#2A6FA8", "Gás e água\nentrega já\n5555-0177"),
                   ("ima_chaveiro", "#3E7D4F", "Chaveiro\n24 horas\n5555-0119")):
    im, d = folha(nome, 112, 84, c)
    txt(d, 56, 9, s, 17, "#FFFFFF", 800, True)
papel("conta_luz", 150, 200, "Conta de luz", ["Vencimento dia 10", "Consumo 142 kWh", "Total a pagar no app ou na lotérica."], 12, faixa="#2A6FA8")
im, d = folha("bilhete", 130, 110, "#F3E27A")
mao(im, 10, 12, "Comprar", 20, "#24406B", 400)
mao(im, 10, 42, "café e leite", 20, "#24406B", 400)
mao(im, 10, 72, "ligar p/ mãe", 20, "#24406B", 400)
im, d = folha("quadro_serra", 300, 200, "#E8B77A")
for y0, c, amp, f in ((92, "#8D7FA0", 26, .021), (120, "#5D6E86", 22, .03), (148, "#33524E", 14, .045)):
    d.polygon([(0, 200)] + [(x, y0 - amp * math.sin(x * f + y0) - amp * .4 * math.sin(x * f * 2.7)) for x in range(0, 301, 4)] + [(300, 200)], fill=c)
d.ellipse([196, 28, 236, 68], fill="#F7E3B0")
im, d = folha("foto_turma", 260, 180, "#9FB4C4")
d.rectangle([0, 120, 260, 180], fill="#6F7466")
for fila, (y, n) in enumerate(((66, 9), (90, 8), (114, 9))):
    for k in range(n):
        x = 26 + k * 26 + (13 if fila == 1 else 0)
        d.rounded_rectangle([x - 11, y + 8, x + 11, y + 50], 5, fill="#7C8286")
        d.ellipse([x - 6, y - 6, x + 6, y + 8], fill=rng.choice(["#C99872", "#8B5A3C", "#E0B592", "#5E3B28"]))
        d.rectangle([x - 7, y - 8, x + 7, y - 2], fill="#42474B")
d.rectangle([0, 0, 260, 22], fill="#1B1E21")
txt(d, 130, 3, "Curso de Formação de Soldados", 13, "#F1EDE2", 700, True)

# ---------------------------------------------------------------- padaria
lousa("cardapio_padaria", 440, 500, "Hoje tem", [("Pão na chapa", "6,00"), ("Misto quente", "11,00"), ("Café coado", "4,00"), ("Pingado", "5,50"),
      ("Suco de laranja", "9,50"), ("Coxinha", "8,00"), ("Bolo de fubá", "7,00"), "Fiado só com o seu Joaquim"], t=29)
placa("letreiro_padaria", 640, 96, "Padaria Estrela da Manhã", "#7A2F17", "#F6DDA6")
placa("fornada", 300, 130, "Pão quentinho", "#E3B23C", "#5A2412", 40, "#5A2412", sub="6h, 11h e 16h")
placa("caixa", 200, 72, "Caixa", "#F1EDE2", "#7A2F17", 48, "#7A2F17")
placa("fumar", 220, 150, "Proibido fumar", "#F1EDE2", VERM, 28, VERM, sub="Lei estadual 13.541/2009")
placa("filmado", 220, 90, "Sorria, você está\nsendo filmado", "#E3B23C", TINTA, 24, TINTA)
for k, (s, p) in enumerate((("Pão francês kg", "19,90"), ("Broa de milho", "6,50"), ("Sonho", "8,00"), ("Pão de queijo", "5,00"))):
    im, d = folha(f"etiqueta_{k}", 120, 60, "#FBF7EA")
    mao(im, 6, 3, s, 14, "#5A2412", 500)
    mao(im, 30, 24, p, 24, VERM, 600)

# ---------------------------------------------------------------- bar
lousa("cardapio_bar", 420, 400, "Tonhão recomenda", [("Torresmo", "18,00"), ("Calabresa acebolada", "32,00"), ("Bolinho de bacalhau", "28,00"),
      ("Caldo de mocotó", "15,00"), ("Refrigerante", "7,00"), ("Ficha da sinuca", "3,00")], "#26221F", 28)
placa("fiado", 300, 110, "Fiado só amanhã", "#F1EDE2", VERM, 34, VERM, sub="A gerência agradece a compreensão")
placa("menor", 300, 120, "É proibida a venda de\nbebida alcoólica a\nmenores de 18 anos", "#F1EDE2", TINTA, 24, TINTA)
im, d = folha("cartaz_cerveja", 240, 340, "#C98A1E")
d.ellipse([-60, 180, 300, 520], fill="#E9B44C")
d.rounded_rectangle([92, 110, 148, 300], 16, fill="#4A2A12")
d.rounded_rectangle([108, 60, 132, 130], 8, fill="#4A2A12")
d.rectangle([92, 180, 148, 240], fill="#F1EDE2")
txt(d, 120, 196, "Serrana", 14, VERM, 800, True)
txt(d, 120, 14, "Cerveja Serrana", 27, "#4A2A12", 800, True)
txt(d, 120, 308, "Gelada de verdade", 18, "#4A2A12", 700, True)
im, d = folha("flamula", 180, 240, "#F1EDE2")
d.polygon([(0, 0), (180, 0), (90, 240)], fill="#2F6B4A")
d.polygon([(40, 0), (140, 0), (90, 136)], fill="#F1EDE2")
txt(d, 90, 14, "União da\nOlaria", 17, "#2F6B4A", 800, True)
txt(d, 90, 62, "1978", 15, "#2F6B4A", 700, True)
placa("banheiro", 170, 60, "Banheiro", "#F1EDE2", TINTA, 32, TINTA)

# ---------------------------------------------------------------- mercado
for k, (s, u, p) in enumerate((("Arroz", "pacote de 1 kg", "7,50"), ("Café em pó", "500 g", "21,90"), ("Leite", "caixa de 1 L", "5,90"), ("Feijão carioca", "1 kg", "8,90"),
                               ("Banana", "cacho com 6", "6,90"), ("Macarrão", "500 g", "5,20"))):
    im, d = folha(f"oferta_{k}", 220, 160, "#F6D33C")
    d.rectangle([4, 4, 215, 155], outline=VERM, width=5)
    txt(d, 110, 12, s, 28, TINTA, 800, True)
    txt(d, 110, 44, u, 15, TINTA, 600, True)
    lp = fonte(58, 900).getlength(p)
    txt(d, 110 - lp / 2 - 14, 70, "R$", 20, VERM, 800)
    txt(d, 124, 72, p, 58, VERM, 900, True)
for k, s in enumerate(("Mercearia", "Limpeza", "Bebidas", "Hortifrúti", "Frios e laticínios", "Congelados", "Padaria")):
    placa(f"setor_{k}", 340, 74, s, VERM, "#FFFFFF", 44)
placa("letreiro_mercado", 640, 96, "Mercado Bom Dia", VERM, "#FFFFFF")
placa("caixa_rapido", 250, 90, "Caixa 1", "#F6D33C", VERM, 50, VERM)
marcas = [("Arroz", "Bom Grão", "#F4F0E2", "#2F6B4A"), ("Feijão", "Bom Grão", "#7A3B22", "#F6E7C8"), ("Café", "Serra Azul", "#2B1A12", "#E3B23C"), ("Açúcar", "Doce Lar", "#FFFFFF", "#2A6FA8"),
          ("Leite", "Vale Verde", "#DDEBF5", "#1F4E79"), ("Macarrão", "Nonna Rosa", "#E9C23C", "#B3202A"), ("Óleo", "Girassol", "#E8C64A", "#2F6B4A"), ("Molho", "Horta Boa", "#B3202A", "#FFFFFF"),
          ("Biscoito", "Tico", "#D9722B", "#FFFFFF"), ("Sabão em pó", "Alvo", "#2A6FA8", "#FFFFFF"), ("Detergente", "Limpol", "#5FA85A", "#FFFFFF"), ("Água sanitária", "Alvo", "#F1F1EE", "#1F4E79"),
          ("Farinha", "Moinho Sul", "#EFE3C4", "#7A2F17"), ("Fubá", "Moinho Sul", "#F0C64A", "#7A2F17"), ("Achocolatado", "Tico", "#5A2B17", "#F6D33C"), ("Papel higiênico", "Nuvem", "#CFE3EE", "#2A6FA8")]
for k, (s, m, f, c) in enumerate(marcas):
    im, d = folha(f"rotulo_{k}", 100, 128, f)
    d.rectangle([0, 34, 100, 74], fill=c)
    t = 20
    while fonte(t, 800).getlength(s) > 90:
        t -= 1
    txt(d, 50, 43, s, t, f, 800, True)
    txt(d, 50, 9, m, 14, c, 800, True)
    d.ellipse([32, 82, 68, 118], fill=c)
    d.ellipse([39, 89, 61, 111], fill=f)

# ---------------------------------------------------------------- batalhão
im, d = folha("escala", 640, 440, "#F1EDE2")
d.rectangle([0, 0, 640, 46], fill="#42474B")
txt(d, 320, 9, "Escala de serviço – 57º BPM/M", 26, "#F1EDE2", 800, True)
for y in range(80, 440, 40):
    d.line([(0, y), (640, y)], fill="#8C8878", width=2)
im, d = folha("mapa", 512, 560, "#EDE7D6")
mp = json.loads((RAIZ / "jogo/dados/mapa.json").read_text("utf8"))
px = lambda v: 16 + (v + 262) / 524 * 480
cores = {"vila_aurora": "#C9D6C2", "centro": "#D8CDB6", "jardim_palmeiras": "#C2D2D6", "vila_operaria": "#DCC3B4"}
for k, b in mp["bairros"].items():
    d.rectangle([px(b["x"][0]), 48 + px(b["z"][0]), px(b["x"][1]), 48 + px(b["z"][1])], fill=cores.get(k, "#D0CCC0"))
for r in mp["ruas"]["norte_sul"]:
    d.rectangle([px(r["x"]) - r["largura"] / 2, 48 + px(-250), px(r["x"]) + r["largura"] / 2, 48 + px(250)], fill="#FFFFFF")
for r in mp["ruas"]["leste_oeste"]:
    d.rectangle([px(-250), 48 + px(r["z"]) - r["largura"] / 2, px(250), 48 + px(r["z"]) + r["largura"] / 2], fill="#FFFFFF")
    txt(d, px(-115), 48 + px(r["z"]) - 7, r["nome"], 11, "#5E5A54", 600)
for k, b in mp["bairros"].items():
    txt(d, px(sum(b["x"]) / 2), 48 + px(sum(b["z"]) / 2) - 40, b["nome"], 19, "#3A3B3C", 800, True)
for k, l in mp["lugares"].items():
    x, y = px(l["porta"][0]), 48 + px(l["porta"][2])
    c = VERM if k == "batalhao" else AZUL
    d.ellipse([x - 7, y - 7, x + 7, y + 7], fill=c)
    if k in ("batalhao", "delegacia", "hospital"):
        txt(d, x, y - 24 if l["porta"][2] < 0 else y + 8, {"batalhao": "57º BPM/M", "delegacia": "98º DP", "hospital": "Pronto-Socorro"}[k], 13, c, 800, True)
txt(d, 256, 12, mp["nome"], 27, TINTA, 800, True)

itens["lousa_prelecao"] = im = Image.new("RGB", (760, 360), "#EFF1EE")
mao(im, 28, 16, "Atenção no turno", 42, "#B3202A", 500)
for k, s in enumerate(("Conferir a lista de roubados antes de sair", "Verbalizar primeiro, força só se precisar", "Sem motivo não aborda. Com motivo, anota", "QTH certo no rádio traz apoio rápido", "Colete e cinto, sempre")):
    mao(im, 34, 84 + k * 50, "- " + s, 30, "#1F3E79", 400)
im, d, y = papel("codigo_q", 300, 420, "Código Q", [], 19, faixa="#42474B")
tabela(d, 14, 60, [80, 192], [("Sinal", "Quer dizer"), ("QAP", "Na escuta"), ("QSL", "Entendido"), ("QTH", "Local"), ("QRV", "À disposição"), ("QRX", "Aguarde"), ("QRU", "Sem novidade"), ("QTR", "Hora certa"), ("TKS", "Obrigado")], 18, "#42474B", 37)
fon = json.loads((RAIZ / "jogo/copom/dados/fonetico.json").read_text("utf8"))["letras"]
im, d, y = papel("fonetico", 330, 460, "Alfabeto fonético", [], 18, faixa="#42474B")
for k, l in enumerate(sorted(fon)):
    x, y = 20 + (k // 13) * 155, 56 + (k % 13) * 30
    txt(d, x, y, l, 20, VERM, 800, mono=True)
    txt(d, x + 26, y, fon[l], 19)
papel("regras_armaria", 280, 340, "Reserva de armas", ["1. Arma sempre apontada para lugar seguro.", "2. Dedo fora do gatilho.", "3. Confira número, carregador e munição antes de assinar.", "4. Manejo só na caixa de areia.", "5. Devolução ao fim do turno, com cautela baixada."], 17, faixa=VERM)
papel("aviso_1", 200, 260, "Rancho", ["Seg: frango assado", "Ter: carne moída", "Qua: feijoada", "Qui: peixe", "Sex: macarronada", "Café das 5h às 7h30"], 15)
papel("aviso_2", 200, 240, "Campeonato interno", ["Futsal das companhias.", "Inscrição com o Cb Prado até sexta.", "Falta goleiro. De novo."], 15, "#F6E9A8")
papel("aviso_3", 200, 200, "Doação de sangue", ["Quinta, das 8h às 13h, no Pronto-Socorro.", "Leve documento."], 15, "#F2D4CF", VERM)
papel("aviso_4", 200, 150, "Achados", ["Uma chave com fita azul. Procurar a sentinela."], 15)
papel("aviso_5", 200, 260, "Atendimento psicológico", ["Conversa reservada para o policial e a família.", "Terça e quinta, das 9h às 17h.", "Pedir ajuda também é serviço."], 15, "#DCE8E0", VERDE)
for k, s in (("vestiario", "Vestiário"), ("armaria", "Armaria"), ("rancho", "Rancho"), ("prelecao", "Sala de preleção"), ("comando", "Comando"), ("cadeia", "Permanência"),
             ("patio", "Pátio das viaturas"), ("cartorio", "Cartório"), ("custodia", "Custódia"), ("triagem", "Triagem"), ("enfermaria", "Enfermaria"), ("recepcao", "Recepção")):
    placa("sala_" + k, 280, 66, s, "#42474B", "#F1EDE2", 36)
placa("lema", 760, 70, "57º BPM/M – Vila Aurora", "#42474B", "#E8E2D3", 46)
placa("tiro_areia", 200, 90, "Caixa de areia\nManejo seguro", "#E3B23C", TINTA, 24, TINTA)

# ---------------------------------------------------------------- delegacia
placa("letreiro_dp", 640, 80, "98º Distrito Policial", "#15171A", "#E8E2D3", 48)
placa("balcao_dp", 340, 74, "Registro de ocorrência", "#42474B", "#F1EDE2", 32)
papel("bo_internet", 230, 300, "Boletim pela internet", ["Furto, perda de documento, acidente sem vítima e outros casos podem ser registrados pela Delegacia Eletrônica.", "Não precisa esperar na fila."], 16, faixa=AZUL)
papel("disque_180", 230, 300, "Ligue 180", ["Central de Atendimento à Mulher.", "Funciona 24 horas, de graça e em sigilo.", "Em perigo agora, ligue 190."], 18, "#EFE1EC", faixa="#6B2F63")
papel("disque_181", 230, 260, "Disque Denúncia 181", ["Você não precisa se identificar.", "A informação pode salvar alguém."], 18, faixa=VERM)
papel("direitos", 240, 320, "Direitos do preso", ["Permanecer calado.", "Ter um advogado.", "Avisar a família.", "Saber quem o prendeu.", "Integridade física e moral.", "Constituição, art. 5º"], 18)
placa("senha", 200, 90, "Retire a senha", "#F1EDE2", TINTA, 26, TINTA, sub="e aguarde ser chamado")

# ---------------------------------------------------------------- academia
im, d = folha("letreiro_academia", 700, 150, "#1B1E21")
txt(d, 350, 24, "Ferro Velho", 84, AMARELO, 900, True)
txt(d, 350, 114, "academia de bairro desde 1994", 22, "#E8E2D3", 600, True)
im, d, y = papel("aulas", 330, 330, "Aulas de luta", [], 22, faixa="#1B1E21")
for y, arte, dias, horas, c in ((70, "Judô", "seg, qua, sex", "9h e 20h", VERM), (160, "Jiu-jitsu", "ter, qui, sáb", "10h e 20h", AZUL)):
    tabela(d, 14, y, [302], [(arte,)], 24, c, 36)
    tabela(d, 14, y + 36, [160, 142], [(dias, horas)], 21, "#FFFFFF", 38, TINTA)
txt(d, 165, 256, "Quimono limpo e unha cortada.", 17, TINTA, 600, True)
txt(d, 165, 282, "Respeite quem está começando.", 17, TINTA, 600, True)
CORES_FAIXA = {"Branca": "#FFFFFF", "Amarela": "#F0C62E", "Laranja": "#E0701E", "Verde": "#2C7A46", "Azul": "#1F4E99", "Roxa": "#5B2F86", "Marrom": "#5E3A22", "Preta": "#15171A"}


def graduacao(nome, w, h, titulo, faixas, ponteira):
    """Quadro com uma faixa por linha. A ponteira preta (vermelha na faixa preta) só existe no jiu-jitsu."""
    im, d = folha(nome, w, h, "#F1EDE2")
    txt(d, w / 2, 10, titulo, 24, TINTA, 800, True)
    for k, s in enumerate(faixas):
        y = 48 + k * 33
        d.rectangle([110, y, w - 20, y + 22], fill=CORES_FAIXA[s], outline="#8C8878")
        if ponteira:
            d.rectangle([w - 60, y, w - 34, y + 22], fill="#15171A" if s != "Preta" else VERM)
        txt(d, 16, y, s, 19)


graduacao("faixas", 330, 220, "Graduação do jiu-jitsu", ("Branca", "Azul", "Roxa", "Marrom", "Preta"), True)
graduacao("faixas_judo", 290, 286, "Graduação do judô", ("Branca", "Amarela", "Laranja", "Verde", "Roxa", "Marrom", "Preta"), False)
placa("guarde_pesos", 340, 110, "Usou, guardou.", "#E3B23C", TINTA, 40, TINTA, sub="O chão não é suporte de anilha.")
im, d = folha("cartaz_treino", 240, 340, "#B3202A")
txt(d, 120, 22, "Sem\npressa.\nSem\nparar.", 54, "#F1EDE2", 900, True, entre=1.05)
d.rectangle([40, 292, 200, 302], fill="#15171A")
for x in (40, 58, 176, 194):
    d.rectangle([x - 6, 268, x + 6, 326], fill="#15171A")
placa("planos", 300, 150, "Mensal 110,00", "#F1EDE2", TINTA, 34, TINTA, sub="com luta 190,00 / diária 25,00")

# ---------------------------------------------------------------- hospital
im, d, y = papel("risco", 300, 400, "Classificação de risco", [], 17, faixa="#2F6B6B")
for k, (s, p, c) in enumerate((("Emergência", "na hora", "#B3202A"), ("Muito urgente", "até 10 min", "#D9722B"), ("Urgente", "até 60 min", "#E3B23C"), ("Pouco urgente", "até 2 h", "#4E8F55"), ("Não urgente", "até 4 h", "#2A6FA8"))):
    y = 60 + k * 60
    d.rectangle([14, y, 286, y + 50], fill=c)
    txt(d, 26, y + 6, s, 21, "#FFFFFF", 800)
    txt(d, 26, y + 29, p, 15, "#FFFFFF", 600)
txt(d, 150, 368, "A ordem é pela gravidade.", 16, TINTA, 700, True)
placa("silencio", 220, 90, "Silêncio", "#DCE9F0", AZUL, 48, AZUL)
papel("lave_maos", 220, 270, "Lave as mãos", ["Antes e depois de tocar no paciente.", "Palmas, dorso, entre os dedos, unhas e punhos.", "40 segundos."], 17, "#E4F0F2", faixa="#2A6FA8")
papel("vacina", 220, 270, "Vacina em dia", ["Traga a carteirinha e o documento.", "Segunda a sexta, das 8h às 16h.", "Sala 2."], 18, "#F4EFD6", faixa=VERDE)
placa("letreiro_ps", 640, 80, "Pronto-Socorro Municipal", "#2F6B6B", "#FFFFFF", 48)
placa("atendimento_sus", 300, 70, "Atendimento gratuito", "#F1EDE2", "#2F6B6B", 30, "#2F6B6B")

# ---------------------------------------------------------------- comuns
placa("saida", 200, 72, "Saída", "#1E7A46", "#FFFFFF", 48)
placa("extintor", 90, 90, "Extintor", VERM, "#FFFFFF", 20)
placa("funcionarios", 240, 70, "Só funcionários", "#F1EDE2", TINTA, 28, TINTA)
im, d = folha("relogio", 200, 200, "#F4F2EA")
d.ellipse([2, 2, 198, 198], fill="#F7F5EE")
for k in range(60):
    a = math.radians(k * 6)
    r = 78 if k % 5 == 0 else 86
    d.line([(100 + r * math.sin(a), 100 - r * math.cos(a)), (100 + 92 * math.sin(a), 100 - 92 * math.cos(a))], fill=TINTA, width=4 if k % 5 == 0 else 1)
for k in range(1, 13):
    a = math.radians(k * 30)
    txt(d, 100 + 63 * math.sin(a), 100 - 63 * math.cos(a) - 13, str(k), 22, TINTA, 700, True)
im, d = folha("monitor", 240, 150, "#1E3A44")
d.rectangle([0, 0, 240, 16], fill="#D8D6CC")
for k in range(8):
    d.rectangle([12, 28 + k * 14, 12 + rng.randint(60, 200), 34 + k * 14], fill="#9FC0C2")
im, d = folha("tv_jogo", 320, 180, "#3F8A46")
for k in range(0, 320, 64):
    d.rectangle([k, 0, k + 32, 180], fill="#48964F")
d.line([(160, 0), (160, 180)], fill="#E8F0E4", width=3)
d.ellipse([122, 52, 198, 128], outline="#E8F0E4", width=3)
for k in range(14):
    x, y = rng.randint(20, 300), rng.randint(30, 160)
    d.rectangle([x, y, x + 5, y + 12], fill=rng.choice(["#F1EDE2", "#B3202A"]))
d.rectangle([12, 10, 118, 30], fill="#15171A")
txt(d, 65, 11, "OLA 1 x 0 VIL", 14, "#F1EDE2", 700, True)
im, d = folha("jornal", 160, 210, "#E6E1D2")
txt(d, 80, 8, "Folha da Vila", 20, TINTA, 800, True)
d.rectangle([12, 40, 148, 100], fill="#9A978C")
for k in range(9):
    d.line([(12, 112 + k * 10), (74, 112 + k * 10)], fill="#77746A", width=2)
    d.line([(86, 112 + k * 10), (148, 112 + k * 10)], fill="#77746A", width=2)
im, d = folha("livro_ponto", 200, 140, "#F4F1E6")
for k in range(8):
    d.line([(10, 22 + k * 14), (190, 22 + k * 14)], fill="#9AA7B8", width=1)
    if k < 5:
        mao(im, 14, 8 + k * 14, rng.choice(["Prado", "Kimura", "Nogueira", "Tavares", "Luz"]) + f"  0{rng.randint(5, 7)}:{rng.randint(10, 59)}", 11, "#24406B", 400)

# ---------------------------------------------------------------- farmácia (nomes de princípio ativo e marcas inventadas)
antes_da_farmacia = set(itens)
VF, VCLARO = "#1F7A4D", "#DDEFE6"
im, d = folha("letreiro_farmacia", 620, 92, VF)
txt(d, 310, 12, "Farmácia Boa Hora", 62, "#FFFFFF", 900, True)
for k, s in enumerate(("Higiene", "Bebê", "Primeiros socorros", "Vitaminas")):
    placa(f"farma_setor_{k}", 300, 60, s, VF, "#FFFFFF", 32)
placa("farma_receita", 220, 130, "Com receita", "#F1EDE2", VERM, 32, VERM, sub="Peça ao farmacêutico")
placa("farma_gerente", 200, 60, "Gerência", "#F1EDE2", VF, 32, VF)
papel("farma_pressao", 190, 200, "Meça a pressão", ["Sente e descanse 5 minutos.", "Pés no chão, braço apoiado.", "Não converse durante a medida."], 15, VCLARO, faixa=VF)
placa("farma_generico", 240, 110, "Peça o genérico", "#F2CF3A", "#1F4E79", 30, "#1F4E79", sub="Mesmo remédio, preço menor")
im, d = folha("farma_oferta", 150, 110, "#F6D33C")
d.rectangle([3, 3, 146, 106], outline=VF, width=4)
txt(d, 75, 10, "Protetor solar", 18, TINTA, 800, True)
txt(d, 75, 34, "R$", 14, VERM, 800, True)
txt(d, 75, 50, "34,90", 40, VERM, 900, True)
REMEDIOS = (("Dipirona", "500 mg", "#C8402E"), ("Paracetamol", "750 mg", "#2A6FA8"), ("Ibuprofeno", "400 mg", "#D9722B"), ("Loratadina", "10 mg", "#5B8FB8"),
            ("Omeprazol", "20 mg", "#7E3B7A"), ("Losartana", "50 mg", "#1F4E79"), ("Metformina", "850 mg", "#2F6B4A"), ("Amoxicilina", "500 mg", "#B3202A"),
            ("Sinvastatina", "20 mg", "#4A8F8A"), ("Simeticona", "40 mg", "#5FA85A"))
for k, (s, q, c) in enumerate(REMEDIOS):
    im, d = folha(f"remedio_{k}", 104, 52, "#F7F6F0")
    d.rectangle([0, 0, 14, 52], fill=c)
    if k % 2 == 0:
        d.rectangle([14, 37, 104, 52], fill="#F2CF3A")
        txt(d, 59, 38, "Genérico", 11, "#1F4E79", 800, True)
    else:
        d.polygon([(104, 52), (104, 26), (60, 52)], fill=c)
    t = 16
    while fonte(t, 800).getlength(s) > 82:
        t -= 1
    txt(d, 19, 3, s, t, TINTA, 800)
    txt(d, 19, 21, q, 11, c, 700)
PRODUTOS = (("Xampu", "Lumibel", "#3E8FA8", "#FFFFFF"), ("Sabonete", "Lumibel", "#F1DDE4", "#A8436B"), ("Creme dental", "Dentelim", "#F4F4F0", "#B3202A"), ("Fralda", "Xodozim", "#BFE0EC", "#2A5F8F"),
            ("Algodão", "Nuvelã", "#F4F4F0", "#2A6FA8"), ("Protetor solar", "Solarim", "#F0A030", "#FFFFFF"), ("Curativo", "Sarazim", "#E8C9A0", "#8A4A2A"), ("Gaze", "Sarazim", "#FFFFFF", "#2F6B4A"),
            ("Vitamina C", "Vigorim", "#E8801E", "#FFFFFF"), ("Hidratante", "Lumibel", "#E6EFD8", "#4F7F45"), ("Desodorante", "Lumibel", "#2B3A55", "#CFE3EE"), ("Soro oral", "Sarazim", "#DDEFE6", "#1F7A4D"))
for k, (s, m, f, c) in enumerate(PRODUTOS):
    im, d = folha(f"farma_{k}", 84, 92, f)
    d.rectangle([0, 24, 84, 56], fill=c)
    t = 17
    while fonte(t, 800).getlength(s) > 76:
        t -= 1
    txt(d, 42, 40 - t * .6, s, t, f, 800, True)
    txt(d, 42, 5, m, 13, c, 800, True)
    d.ellipse([30, 64, 54, 88], fill=c)
NOVOS = [n for n in itens if n not in antes_da_farmacia]

# empacota em prateleiras. ENCAIXES (lugar fixo) e NOVOS (primeiro buraco que servir) usam as sobras,
# sem mudar o lugar (UV) dos outros impressos: os interiores já exportados continuam valendo.
ENCAIXES = {"faixas_judo": (2266, 4)}
folha_final = Image.new("RGB", (LADO, ALTURA), "#D8D4C8")
regioes, x, y, alt = {}, 4, 4, 0


def colar(nome, im, x, y):
    w, h = im.size
    folha_final.paste(im.resize((w + 6, h + 6)), (x - 3, y - 3))  # sangria contra vazamento de mipmap
    folha_final.paste(im, (x, y))
    regioes[nome] = [(x + 1) / LADO, (y + 1) / ALTURA, (x + w - 1) / LADO, (y + h - 1) / ALTURA, w / h]


for nome, im in sorted(itens.items(), key=lambda i: -i[1].size[1]):
    w, h = im.size
    if nome in ENCAIXES or nome in NOVOS:
        continue
    if x + w + 4 > LADO:
        x, y, alt = 4, y + alt + 8, 0
    if y + h + 4 > ALTURA:
        raise SystemExit(f"não coube: {nome}")
    colar(nome, im, x, y)
    x, alt = x + w + 8, max(alt, h)
for nome, (ex, ey) in ENCAIXES.items():
    w, h = itens[nome].size
    dentro = ex + w + 4 <= LADO and ey + h + 4 <= ALTURA
    if not dentro or any(ex < b * LADO + 4 and ex + w > a * LADO - 4 and ey < f * ALTURA + 4 and ey + h > c * ALTURA - 4 for a, c, b, f, _ in regioes.values()):
        raise SystemExit(f"encaixe ocupado: {nome}")
    colar(nome, itens[nome], ex, ey)


def sobra(w, h):
    """Primeiro lugar vago, de cima para baixo, com 4 px de folga para os vizinhos."""
    for y in range(4, ALTURA - h - 3, 2):
        x = 4
        while x + w + 4 <= LADO:
            b = max((v[2] * LADO + 1 for v in regioes.values() if x < v[2] * LADO + 9 and x + w > v[0] * LADO - 9
                     and y < v[3] * ALTURA + 9 and y + h > v[1] * ALTURA - 9), default=None)
            if b is None:
                return x, y
            x = int(b) + 9
    raise SystemExit("não sobrou lugar na folha")


for nome in sorted(NOVOS, key=lambda n: (-itens[n].size[1], n)):
    colar(nome, itens[nome], *sobra(*itens[nome].size))
folha_final.save(RAIZ / "jogo/interiores/texturas/impresso.png")
(AQUI / "regioes.json").write_text(json.dumps(regioes), "utf8")
print(len(itens), "impressos; altura usada", y + alt)
