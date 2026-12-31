"""Medidas de cada carro, usadas pelo modelo (Blender) e pelas texturas (Pillow)."""
# Medidas em metros. Alturas do perfil: lista (y, z) da traseira (-) para a frente (+).
# para = base do para-brisa, y1/y2 = começo e fim do teto, vig = base do vidro traseiro.
P = {
    "hatch": dict(cintura=[(-1.9, .92), (0, .90), (1.0, .85), (1.95, .70)], topo=[(-1.95, .95), (.85, .93), (1.15, .90), (1.7, .78), (1.95, .70)],
                  para=1.02, y1=.32, y2=-1.54, vig=-1.89, base=.90, wt=.60, janelas=[(.055, .47), (.51, .84)], nariz=.60, cauda=.34, arco="lip"),
    "sedan": dict(cintura=[(-2.2, .95), (0, .92), (1.2, .85), (2.2, .68)], topo=[(-2.2, .98), (-1.4, 1.0), (.9, .94), (1.3, .90), (1.95, .77), (2.2, .68)],
                  para=1.12, y1=.38, y2=-.95, vig=-1.62, base=.92, wt=.60, janelas=[(.055, .43), (.46, .74), (.755, .84)], nariz=.60, cauda=.45, arco="lip"),
    "suv": dict(cintura=[(-2.1, 1.05), (0, 1.02), (1.1, .98), (2.15, .84)], topo=[(-2.15, 1.07), (.8, 1.06), (1.2, 1.03), (1.85, .95), (2.15, .84)],
                para=1.04, y1=.42, y2=-1.60, vig=-1.95, base=1.03, wt=.64, janelas=[(.055, .43), (.46, .76), (.79, .91)], nariz=.62, cauda=.30, arco="largo", rack=True),
    "pickup": dict(cintura=[(-2.55, 1.10), (0, 1.10), (1.5, 1.08), (2.58, .95)], topo=[(-2.6, 1.13), (1.1, 1.14), (1.7, 1.13), (2.3, 1.06), (2.6, .95)],
                   para=1.42, y1=.78, y2=-.72, vig=-.88, base=1.11, wt=.65, janelas=[(.07, .50), (.55, .90)], nariz=.50, cauda=.22, arco="largo", cacamba=True),
    "van": dict(cintura=[(-2.4, 1.18), (.6, 1.16), (1.7, 1.08), (2.45, .82)], topo=[(-2.45, 1.20), (1.35, 1.18), (1.75, 1.12), (2.2, .98), (2.45, .82)],
                para=1.78, y1=.98, y2=-2.20, vig=-2.38, base=1.16, wt=.80, janelas=[(.055, .30)], nariz=.55, cauda=.22, arco="lip", furgao=True),
    # O nome interno continua viatura_sw4; a carroceria é a da Trailblazer, que é o SUV grande da frota de hoje.
    "viatura_sw4": dict(cintura=[(-2.4, 1.14), (0, 1.12), (1.35, 1.11), (2.44, .97)], topo=[(-2.44, 1.16), (.95, 1.17), (1.5, 1.16), (2.2, 1.09), (2.44, .97)],
                        para=1.24, y1=.46, y2=-2.04, vig=-2.31, base=1.12, wt=.66, janelas=[(.055, .40), (.43, .69), (.72, .91)], nariz=.50, cauda=.30,
                        arco="largo", rack=True, estribo=True, policia=True, cara="trailblazer", quebra_mato=True),
    "viatura_duster": dict(cintura=[(-2.1, 1.05), (0, 1.03), (1.1, 1.02), (2.17, .92)], topo=[(-2.17, 1.07), (.75, 1.08), (1.25, 1.075), (1.9, 1.03), (2.17, .92)],
                           para=1.02, y1=.30, y2=-1.80, vig=-2.06, base=1.03, wt=.67, janelas=[(.055, .43), (.46, .74), (.775, .90)], nariz=.50, cauda=.32,
                           arco="largo", rack=True, policia=True, cara="duster"),
}


def portas(p, yt):
    """(frente, trás) de cada porta, em metros ao longo do carro."""
    y0, y1 = p["para"] - .27, p["vig"] + .15
    sy = lambda f: y0 + (y1 - y0) * f
    j = p["janelas"]
    r = [(sy(j[0][0] + .045) + .10, sy((j[0][1] + j[1][0]) / 2) if len(j) > 1 else sy(j[0][1]) - .03)]
    if len(j) > 1:
        r.append((r[0][1], max(sy(j[1][1]) - .02, yt + .12)))
    return r


# --- Folha de pintura das viaturas ----------------------------------------------------------------
# Uma imagem por modelo. Em cima os dois lados inteiros; embaixo frente, traseira e capô, cada um visto de fora.
FOLHA = (4096, 3072)
ZB, ZT = .15, 1.27  # faixa de altura que a folha cobre, em metros
FRENTE, TRAS, CAPO = (0, 2048, 1024, 1024), (1024, 2048, 1536, 1024), (2560, 2048, 1536, 1024)  # x, y, largura, altura
BANDEIRA = (1064, 2890, 300, 170)  # canto que a lataria não usa (atrás do para-choque preto)

# Adesivos da moto numa folha só, com fundo transparente: nome -> (x, y, largura, altura)
FOLHA_MOTO = (1024, 512)
ADESIVO = {"policia": (8, 8, 660, 120), "190": (690, 8, 320, 120), "rocam": (8, 140, 100, 364), "logo": (500, 140, 364, 364)}


def folha_lado(C, direita, y, z):
    t = (y + C / 2) / C if direita else (C / 2 - y) / C
    return t * FOLHA[0], (0 if direita else 1024) + (1 - (min(max(z, ZB), ZT) - ZB) / (ZT - ZB)) * 1024


def folha_ponta(q, x, z):
    """q = FRENTE (vista de frente, a direita do carro fica à esquerda) ou TRAS."""
    t = (1 - x) / 2 if q is FRENTE else (x + 1) / 2
    return q[0] + t * q[2], q[1] + (1 - (min(max(z, ZB), ZT) - ZB) / (ZT - ZB)) * q[3]


def folha_capo(p, C, x, y):
    y0 = p["para"] - .40
    return CAPO[0] + (.95 - x) / 1.9 * CAPO[2], CAPO[1] + min(max((y - y0) / (C / 2 + .10 - y0), 0), 1) * CAPO[3]


def onda(p, d):
    """Faixa vermelha da lateral, da frente para trás: (y, z do meio, largura). Sai do farol, passa por cima da roda,
    desce pela porta da frente e sobe na porta de trás até o vidro."""
    C = d["comprimento"]
    yd = C / 2 - d["balanco"]
    yt = yd - d["entre_eixos"]
    (a, b), _ = portas(p, yt)
    arco = 2 * d["raio"] + .145  # alto da moldura preta da roda
    zf = p["base"] - .44
    v = b - .25
    return [(C / 2 + .1, zf, .13), (C / 2 - .16, zf, .13), (yd + .36, (zf + arco) / 2 + .055, .135), (yd + .12, arco + .055, .135), (yd - .12, arco + .072, .13), (yd - .36, arco + .025, .12),
            (a, p["base"] - .245, .095), ((a + b) / 2, p["base"] - .355, .066), (b + .12, p["base"] - .39, .056), (b - .10, p["base"] - .36, .05),
            (v + .035, p["base"] - .26, .046), (v, p["base"] - .12, .044), (v - .005, p["base"] + .10, .044)]


def curva(pontos, n=14):
    """Catmull-Rom pelos pontos, com a largura junto."""
    q = [pontos[0]] + list(pontos) + [pontos[-1]]
    r = []
    for i in range(1, len(q) - 2):
        a, b, c, e = q[i - 1:i + 3]
        for k in range(n):
            t = k / n
            r.append(tuple(.5 * (2 * b[m] + (c[m] - a[m]) * t + (2 * a[m] - 5 * b[m] + 4 * c[m] - e[m]) * t * t + (3 * b[m] - a[m] - 3 * c[m] + e[m]) * t ** 3) for m in range(3)))
    return r + [tuple(pontos[-1])]
