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
    "viatura_sw4": dict(cintura=[(-2.35, 1.14), (0, 1.12), (1.3, 1.10), (2.38, .95)], topo=[(-2.4, 1.16), (.9, 1.17), (1.4, 1.15), (2.1, 1.08), (2.4, .95)],
                        para=1.22, y1=.58, y2=-1.80, vig=-2.16, base=1.12, wt=.66, janelas=[(.055, .41), (.44, .70), (.735, .90)], nariz=.52, cauda=.28,
                        arco="largo", rack=True, estribo=True, policia=True),
    "viatura_duster": dict(cintura=[(-2.1, 1.05), (0, 1.03), (1.1, 1.0), (2.15, .88)], topo=[(-2.15, 1.07), (.75, 1.08), (1.2, 1.06), (1.85, 1.0), (2.15, .88)],
                           para=1.02, y1=.42, y2=-1.55, vig=-1.94, base=1.03, wt=.64, janelas=[(.055, .43), (.46, .74), (.775, .89)], nariz=.58, cauda=.32,
                           arco="largo", rack=True, policia=True),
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
