"""Motos e os bonecos de motorista: jogo.py blender fontes_3d/veiculos/motos.py [moto moto_rocam boneco boneco_moto] [--foto]"""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from lib import *
from mathutils import Euler
from perfis import ADESIVO, FOLHA_MOTO

MATS = ["Pintura", "Preto", "Metal", "Motor", "Couro", "Borracha"]  # índices 0 a 5


def loft(bm, secoes, mi, lados=16, pot=2.4, cx=0):
    """Volume por seções (y, z centro, meia largura, meia altura) em superelipse."""
    an = []
    for y, zc, a, b in secoes:
        r = []
        for k in range(lados):
            t = math.tau * k / lados
            c, s = math.cos(t), math.sin(t)
            r.append(bm.verts.new((cx + a * abs(c) ** (2 / pot) * (1 if c >= 0 else -1), y, zc + b * abs(s) ** (2 / pot) * (1 if s >= 0 else -1))))
        an.append(r)
    for A, B in zip(an, an[1:]):
        for k in range(lados):
            bm.faces.new((A[k], A[(k + 1) % lados], B[(k + 1) % lados], B[k])).material_index = mi
    bm.faces.new(an[0]).material_index = mi
    bm.faces.new(an[-1]).material_index = mi


def suavizar(secoes, n=4):
    """Mais seções entre as dadas, em curva."""
    ys = [s[0] for s in secoes]
    r = []
    for a, b in zip(ys, ys[1:]):
        for i in range(n):
            y = mistura(a, b, i / n)
            r.append((y, *[interp([(s[0], s[k]) for s in secoes], y) for k in (1, 2, 3)]))
    r.append(secoes[-1])
    return r


def paralama(bm, centro, r, a0, a1, larg, mi):
    ant = None
    for i in range(15):
        t = math.radians(mistura(a0, a1, i / 14))
        k = math.sin(math.pi * i / 14) ** .4 if 0 < i < 14 else .45
        w = larg / 2 * k
        linha = []
        for x, dr in ((-w, -.028), (-w * .9, -.004), (0, .006), (w * .9, -.004), (w, -.028)):
            linha.append(bm.verts.new((x, centro[0] + (r + dr) * math.cos(t), centro[1] + (r + dr) * math.sin(t))))
        if ant:
            for j in range(4):
                bm.faces.new((ant[j], linha[j], linha[j + 1], ant[j + 1])).material_index = mi
        ant = linha


def moto(tipo):
    d = TIPOS[tipo]
    pol = d.get("viatura", False)
    R, C = d["raio"], d["comprimento"]
    yd = C / 2 - d["balanco"]
    yt = yd - d["entre_eixos"]
    zb, yb = d["banco"], -d["banco_z"]
    k = 1.08 if pol else 1.0
    bm = bmesh.new()
    # tanque, banco, rabeta e laterais
    ztq = zb + .085
    loft(bm, suavizar([(yb + .16, ztq - .04, .075, .06), (yb + .26, ztq + .01, .125 * k, .105), (yb + .42, ztq + .045, .150 * k, .125), (yb + .58, ztq + .035, .135 * k, .115), (yb + .68, ztq + .0, .07, .07)]), 0)
    loft(bm, suavizar([(yb + .22, zb + .015, .075, .035), (yb + .08, zb - .03, .115, .045), (yb - .10, zb - .035, .130, .045), (yb - .24, zb + .01, .120, .050), (yb - .48, zb + .035, .105, .045), (yb - .60, zb + .05, .06, .03)][::-1]), 4)
    loft(bm, suavizar([(yb - .74, zb + .02, .045, .035), (yb - .60, zb - .02, .085, .055), (yb - .30, zb - .08, .115, .060), (yb + .06, zb - .13, .105, .085), (yb + .16, zb - .12, .09, .05)]), 0)
    # motor, cárter e aletas
    ym, zm = (yd + yt) / 2 + .02, R + .09
    caixa(bm, (0, ym - .06, zm), (.23, .34, .24), .06, 3)
    for l in (1, -1):
        G = Euler((0, math.pi / 2, 0))
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=.095, radius2=.08, depth=.045)
        bmesh.ops.transform(bm, matrix=Matrix.Translation((l * .13, ym - .10, zm)) @ Matrix.Rotation(l * math.pi / 2, 4, "Y"), verts=r["verts"])
        for f in {f for v in r["verts"] for f in v.link_faces}:
            f.material_index = 2
    inc = Euler((math.radians(-16), 0, 0))
    for i in range(7):
        q = Vector((0, ym + .09 + .012 * i, zm + .13 + .032 * i))
        caixa(bm, q, (.17 - .006 * i, .17, .016), .004, 3, inc, 1)
    caixa(bm, (0, ym + .125, zm + .23), (.125, .125, .32), .02, 3, inc)
    caixa(bm, (0, ym + .16, zm + .37), (.14, .15, .06), .02, 3, inc)
    # quadro e balança
    cab = Vector((0, yd - .27, zb + .11))  # caixa de direção
    for l in (1, -1):
        tubo(bm, [cab, (l * .10, yd - .33, zb - .10), (l * .12, ym + .20, zm + .02), (l * .11, ym + .05, zm - .15), (l * .11, ym - .22, zm - .13)], .017, 1, 8)
        tubo(bm, [cab + Vector((0, -.03, -.03)), (l * .09, yb + .20, zb - .05), (l * .10, yb - .30, zb - .06), (l * .06, yb - .60, zb + .0)], .015, 1, 8)
        tubo(bm, [(l * .10, ym - .20, zm - .04), (l * .095, yt, R)], .021, 1, 8)
        tubo(bm, [(l * .115, yt + .06, R + .04), (l * .11, yb - .22, zb - .10)], [.030, .024], 1, 10)
        tubo(bm, [(l * .115, yt + .09, R + .10), (l * .112, yb - .19, zb - .15)], .035, 2, 10)
        tubo(bm, [(l * .11, ym - .05, zm - .13), (l * .23, ym - .05, zm - .13)], .013, 5, 8)  # pedaleira
        tubo(bm, [(l * .10, yt + .22, zm - .02), (l * .20, yt + .20, zm + .02)], .012, 5, 8)
    # escapamento
    tubo(bm, [(.05, ym + .20, zm + .26), (.10, ym + .30, zm + .10), (.12, ym + .20, zm - .14), (.14, ym - .15, zm - .15), (.17, yt + .18, zm - .06), (.175, yt - .02, zm + .0)], .020, 2, 9)
    if pol:  # ponteira alta e larga, de aço
        tubo(bm, [(.17, yt + .34, zm + .02), (.19, yt + .22, zm + .10), (.20, yt - .16, zm + .27), (.20, yt - .20, zm + .285)], [.026, .046, .050, .036], 3, 14)
    else:
        tubo(bm, [(.175, yt + .16, zm - .065), (.18, yt + .12, zm - .055), (.19, yt - .20, zm + .05), (.19, yt - .24, zm + .062)], [.025, .045, .048, .030], 1, 12)
    # corrente, para-lama traseiro
    tubo(bm, [(-.085, ym - .16, zm + .03), (-.085, yt, R + .055)], .008, 2, 4)
    tubo(bm, [(-.085, ym - .16, zm - .05), (-.085, yt, R - .055)], .008, 2, 4)
    paralama(bm, (yt, R), R + .055, 55, 172, .15, 1)
    ypl, zpl = yt - R - .06, R + .30
    caixa(bm, (0, ypl + .05, zpl + .06), (.12, .03, .32), .01, 1, Euler((math.radians(14), 0, 0)))
    for l in (1, -1):  # alça do garupa
        tubo(bm, [(l * .09, yb - .35, zb + .01), (l * .125, yb - .48, zb + .05), (l * .08, yb - .66, zb + .075), (0, yb - .70, zb + .08)], .011, 1, 7)
    la = bmesh.new()
    caixa(la, (0, yb - .755, zb + .01), (.13, .04, .055), .015)
    objeto("Lanternas", la, ["Lanterna"])
    se = {}
    for l, n in ((1, "SetaD"), (-1, "SetaE")):
        se[l] = bmesh.new()
        elipsoide(se[l], (l * .17, yb - .72, zb - .04), (.030, .035, .022), 0, 10, 7)
        tubo(bm, [(l * .04, yb - .70, zb - .02), (l * .15, yb - .72, zb - .04)], .007, 1, 5)
        tubo(bm, [(l * .06, yb - .74, zpl + .12), (l * .02, ypl + .04, zpl + .10)], .006, 1, 5)
    if pol:
        # carenagem de trail grande: abas cinza ao lado do tanque, radiador coberto de preto, protetor de motor e baú traseiro preto
        for l in (1, -1):
            loft(bm, suavizar([(.21, zb + .10, .012, .030), (.30, zb + .07, .030, .085), (.44, zb + .045, .040, .115), (.56, zb + .055, .034, .085), (.66, zb + .07, .012, .035)]), 0, 14, 2.6, l * .165)
            loft(bm, suavizar([(.26, zb - .13, .012, .05), (.36, zb - .12, .030, .12), (.48, zb - .10, .030, .11), (.56, zb - .08, .012, .05)], 3), 1, 12, 2.6, l * .150)
            tubo(bm, [(l * .10, ym + .26, zb - .10), (l * .23, ym + .30, zb - .14), (l * .27, ym + .24, zm + .10), (l * .23, ym + .12, zm - .10), (l * .11, ym + .06, zm - .13)], .014, 1, 8)
            tubo(bm, [(l * .25, ym + .27, zm + .20), (l * .10, ym + .32, zm + .16)], .012, 1, 6)
            tubo(bm, [(l * .09, yb - .40, zb - .02), (l * .13, yb - .62, zb + .06), (l * .12, yb - .86, zb + .07)], .011, 1, 6)
            loft(bm, suavizar([(yb - .22, zb - .15, .010, .03), (yb - .02, zb - .17, .024, .075), (yb + .20, zb - .13, .030, .085), (yb + .40, zb - .10, .022, .05)], 2), 1, 10, 2.8, l * .098)  # tampa preta entre o banco e o motor
        caixa(bm, (0, ym + .05, zm + .12), (.25, .30, .20), .045, 3)  # motor de dois cilindros
        caixa(bm, (0, ym + .07, zm + .25), (.27, .24, .10), .030, 3)
        caixa(bm, (0, yd - .335, zb - .20), (.24, .035, .30), .010, 1)  # radiador
        caixa(bm, (0, ym + .02, zm - .15), (.24, .40, .03), .012, 2)  # protetor de cárter
        caixa(bm, (0, yb - .74, zb + .15), (.42, .36, .15), .05, 1)
        caixa(bm, (0, yb - .74, zb + .265), (.43, .37, .15), .06, 1)
        caixa(bm, (0, yb - .74, zb + .205), (.436, .376, .012), .004, 2)
        for l, n in ((-1, "GiroE"), (1, "GiroD")):
            g = bmesh.new()
            caixa(g, (l * .215, ym + .52, zb + .155), (.075, .045, .045), .012)
            caixa(g, (l * .14, yb - .930, zb + .155), (.10, .030, .040), .010)
            objeto(n, g, ["Rubi" if l < 0 else "Azul"])
    corrigir_normais(bm)
    objeto("Carroceria", bm, ["Cinza" if pol else "Pintura"] + MATS[1:] + (["Vermelho"] if pol else []), suave=42)
    # conjunto que gira com o guidão (a roda da frente entra aqui no jogo)
    g = vazio("Volante", (0, cab.y, 0))
    off = lambda p: Vector(p) - Vector((0, cab.y, 0))
    f = bmesh.new()
    zg = zb + .235
    for l in (1, -1):
        a, b = off((l * .085, yd, R)), off((l * .085, cab.y + .02, cab.z + .10))
        tubo(f, [a, a.lerp(b, .5)], .028, 1, 10)
        tubo(f, [a.lerp(b, .48), b], .019, 2, 10)
        tubo(f, [off((0, cab.y + .02, zg - .06)), off((l * .10, cab.y + .02, zg - .03)), off((l * .20, cab.y - .02, zg + .04)), off((l * .36, cab.y - .10, zg + .03))], .012, 1, 8)
        tubo(f, [off((l * .27, cab.y - .06, zg + .036)), off((l * .385, cab.y - .115, zg + .03))], .018, 5, 10)
        tubo(f, [off((l * .25, cab.y - .01, zg + .035)), off((l * .36, cab.y - .045, zg + .02))], .006, 2, 5)
        tubo(f, [off((l * .21, cab.y - .02, zg + .04)), off((l * .27, cab.y + .02, zg + .17))], .006, 1, 5)
        elipsoide(f, off((l * .29, cab.y + .02, zg + .20)), (.055, .014, .036), 1, 12, 8)
        elipsoide(se[l], off((l * .17, cab.y + .10, zg - .10)) + Vector((0, cab.y, 0)), (.028, .034, .022), 0, 10, 7)
        tubo(f, [off((l * .06, cab.y + .08, zg - .10)), off((l * .15, cab.y + .10, zg - .10))], .007, 1, 5)
    caixa(f, off((0, cab.y + .02, cab.z + .06)), (.21, .06, .03), .01, 1)
    caixa(f, off((0, cab.y + .06, cab.z - .10)), (.21, .06, .03), .01, 1)
    caixa(f, off((0, cab.y + .06, zg + .03)), (.17, .06, .08), .025, 1, Euler((math.radians(-30), 0, 0)))
    zf = zg - .10
    Y = lambda y: off((0, y, 0)).y
    if pol:
        zf = zg - .06
        loft(f, [(Y(cab.y + .03), zf, .06, .06), (Y(cab.y + .10), zf, .125, .075), (Y(cab.y + .18), zf - .005, .130, .070), (Y(cab.y + .215), zf - .010, .112, .055)], 1)
        # bico acima da roda
        loft(f, suavizar([(Y(yd - .20), zf - .045, .10, .030), (Y(yd - .05), zf - .075, .095, .030), (Y(yd + .14), zf - .120, .060, .022), (Y(yd + .25), zf - .150, .022, .010)]), 0, 14)
        paralama(f, (Y(yd), R), R + .030, 35, 150, .125, 1)
        for l in (1, -1):
            caixa(f, off((l * .118, yd + .005, R + .17)), (.018, .075, .34), .008, 1, Euler((math.radians(16), 0, 0)))  # protetor do garfo
            caixa(f, off((l * .315, cab.y + .015, zg + .035)), (.17, .035, .085), .016, 1, Euler((0, 0, l * -.25)))  # protetor de mão
        larg, alto_b, sobe = .150, .40, .17
        ant = None
        for i in range(8):  # bolha com adesivo
            t = i / 7
            r = [f.verts.new((x * mistura(.165, .105, t ** 1.6), Y(cab.y + .215) - sobe * t - .09 * abs(x) ** 2, zf + .03 + alto_b * t)) for x in (-1, -.6, -.2, .2, .6, 1)]
            if ant:
                for j in range(5):
                    f.faces.new((ant[j], ant[j + 1], r[j + 1], r[j])).material_index = 6
            ant = r
    else:
        loft(f, [(Y(cab.y + .05), zf, .06, .06), (Y(cab.y + .10), zf, .10, .09), (Y(cab.y + .17), zf, .105, .095), (Y(cab.y + .19), zf, .098, .088)], 0)
        paralama(f, (Y(yd), R), R + .045, 25, 150, .13, 0)
    corrigir_normais(f)
    objeto("frente", f, ["Cinza" if pol else "Pintura"] + MATS[1:] + ["Vidro"], g, suave=42)
    fa = bmesh.new()
    if pol:
        for l in (1, -1):
            elipsoide(fa, off((l * .055, cab.y + .205, zf - .008)), (.046, .022, .038), 0, 14, 8)
    else:
        elipsoide(fa, off((0, cab.y + .178, zf)), (.088, .040, .078), 0, 16, 10)
    objeto("Farois", fa, ["Farol"], g)
    for l, n in ((1, "SetaD"), (-1, "SetaE")):
        objeto(n, se[l], ["Seta"])
    for n, l in (("PegaE", -1), ("PegaD", 1)):
        vazio(n, off((l * .33, cab.y - .088, zg + .032)), g)
    for n, l in (("PedalE", -1), ("PedalD", 1)):
        vazio(n, (l * .19, ym - .05, zm - .12))
    vazio("PlacaT", (0, ypl + .028, zpl - .03), None, (math.radians(-14), 0, 0))
    if pol:
        casca = Casca([bpy.data.objects["Carroceria"]])
        for n, l in (("PrefixoE", -1), ("PrefixoD", 1)):
            h, nn = casca.raio((l * 3, .375, zb + .012), (-l, 0, 0))
            vazio(n, h + nn * .006, None, (0, 0, l * math.pi / 2))
        vazio("PrefixoT", (0, yb - .9275, zb + .264), None, (0, 0, 0))
        ades = mat("Adesivos", RAIZ / "fontes_3d/veiculos/texturas/adesivos.png")
        nt = ades.node_tree
        tx = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
        bs = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        cort = nt.nodes.new("ShaderNodeMath")
        cort.operation = "GREATER_THAN"
        cort.inputs[1].default_value = .5
        nt.links.new(tx.outputs["Alpha"], cort.inputs[0])
        nt.links.new(cort.outputs[0], bs.inputs["Alpha"])
        def recorte(bm, fs, nome):
            x, y, w, h = ADESIVO[nome]
            lay = bm.loops.layers.uv.verify()
            for fc in fs:
                for lp in fc.loops:
                    u, v = lp[lay].uv
                    lp[lay].uv = ((x + u * w) / FOLHA_MOTO[0], 1 - (y + (1 - v) * h) / FOLHA_MOTO[1])
        def plano(bm, pts, nome):
            fc = bm.faces.new([bm.verts.new(p) for p in pts])
            for lp, w in zip(fc.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
                lp[bm.loops.layers.uv.verify()].uv = w
            recorte(bm, [fc], nome)
        t = bmesh.new()
        for l in (1, -1):  # aba: dizer em cima, 190 ao lado do prefixo
            for nome, y, z, a, b in (("policia", .425, zb + .092, .125, .0227), ("190", .545, zb + .022, .043, .0161)):
                q = [(y - l * a, z - b), (y + l * a, z - b), (y + l * a, z + b), (y - l * a, z + b)]
                fs = casca.remendo(t, q, (-l, 0, 0), afasta=.0035, n=6, m=3, redondo=0, borda=0, uv=True)
                recorte(t, fs, nome)
        objeto("adesivos", t, [ades])
        t = bmesh.new()
        b0 = lambda x, k: (x, Y(cab.y + .218) - sobe * k - .09 * abs(x / mistura(.165, .105, k ** 1.6)) ** 2 + .004, zf + .03 + alto_b * k)
        for nome, w, k0, k1 in (("policia", .098, .20, .295), ("logo", .070, .36, .72)):
            for i in range(4):  # quatro tiras acompanham a curva da bolha; visto de frente a direita da folha fica em -X
                xa, xb = mistura(w, -w, i / 4), mistura(w, -w, (i + 1) / 4)
                fc = t.faces.new([t.verts.new(p) for p in (b0(xa, k0), b0(xb, k0), b0(xb, k1), b0(xa, k1))])
                lay = t.loops.layers.uv.verify()
                for lp, uv in zip(fc.loops, ((i / 4, 0), ((i + 1) / 4, 0), ((i + 1) / 4, 1), (i / 4, 1))):
                    lp[lay].uv = uv
                recorte(t, [fc], nome)
        inc_g = Euler((math.radians(16), 0, 0)).to_matrix()
        for l in (1, -1):  # ROCAM em pé, na frente do protetor do garfo
            c = Vector(off((l * .118, yd + .005, R + .17)))
            plano(t, [c + inc_g @ Vector(p) for p in ((.0085, .0385, -.145), (-.0085, .0385, -.145), (-.0085, .0385, .145), (.0085, .0385, .145))], "rocam")
            plano(t, [c + inc_g @ Vector((l * .0098, l * y, z)) for y, z in ((-.030, -.145), (.030, -.145), (.030, .145), (-.030, .145))], "rocam")
        objeto("adesivos_frente", t, [ades], g)
    (roda_raiada if pol else roda)(R, .115 if pol else .10)
    return C, yd, yt, R


def roda(R, larg):
    a, h = R * .70, larg / 2
    bm = bmesh.new()
    torno(bm, [(-h * .72, a, 0), (-h, a + .03, 0), (-h * .86, R - .03, 0), (-h * .45, R - .004, 0), (-h * .1, R, 0), (h * .1, R, 0), (h * .45, R - .004, 0), (h * .86, R - .03, 0),
               (h, a + .03, 0), (h * .72, a, 1), (h * .66, a - .018, 1), (-h * .66, a - .018, 1), (-h * .72, a, 1)], 30)
    for k in range(5):
        t = math.tau * k / 5
        for s in (-.16, .16):
            tubo(bm, [(0, .03 * math.sin(t), .03 * math.cos(t)), (0, (a - .012) * math.sin(t + s), (a - .012) * math.cos(t + s))], [.017, .012], 1, 6)
    torno(bm, [(-h * 1.1, 0, 1), (-h * 1.1, .035, 1), (h * 1.1, .035, 1), (h * 1.1, 0, 1)], 14)
    torno(bm, [(-h * 1.0, .055, 2), (-h * 1.0, .125, 2), (-h * .9, .125, 2), (-h * .9, .055, 2), (-h * 1.0, .055, 2)], 24)
    corrigir_normais(bm)
    objeto("Roda", bm, ["Borracha", "Aro", "Metal"], suave=35)


def roda_raiada(R, larg):
    """Aro preto com raios finos cruzados e pneu de uso misto."""
    a, h = R * .74, larg / 2
    bm = bmesh.new()
    torno(bm, [(-h * .66, a, 0), (-h * .95, a + .03, 0), (-h, R - .035, 0), (-h * .62, R - .006, 0), (0, R, 0), (h * .62, R - .006, 0), (h, R - .035, 0),
               (h * .95, a + .03, 0), (h * .66, a, 1), (h * .60, a - .014, 1), (0, a - .022, 1), (-h * .60, a - .014, 1), (-h * .66, a, 1)], 30)
    for k in range(28):
        l = 1 if k % 2 else -1
        t = math.tau * k / 28
        t2 = t + (.32 if k % 4 < 2 else -.32)
        tubo(bm, [(l * h * .62, .040 * math.sin(t2), .040 * math.cos(t2)), (l * h * .10, (a - .018) * math.sin(t), (a - .018) * math.cos(t))], .0030, 2, 3, False)
    torno(bm, [(-h * 1.1, 0, 1), (-h * 1.1, .045, 1), (h * 1.1, .045, 1), (h * 1.1, 0, 1)], 14)
    for l in (1, -1):  # discos
        torno(bm, [(l * h * 1.05, .092, 2), (l * h * 1.05, .130, 2), (l * h * .95, .130, 2), (l * h * .95, .092, 2), (l * h * 1.05, .092, 2)], 24)
    corrigir_normais(bm)
    objeto("Roda", bm, ["Borracha", "AroPreto", "Metal"], suave=35)


def boneco(na_moto):
    """Origem = contato do quadril com o banco. Frente +Y."""
    bm = bmesh.new()  # 0 roupa, 1 pele, 2 cabelo/capacete, 3 calça, 4 viseira
    if na_moto:
        om, cab, mao, joe, pe = (0, .16, .50), (0, .24, .75), (.33, .53, .235), (.17, .40, .03), (.19, .12, -.42)
    else:
        om, cab, mao, joe, pe = (0, -.13, .53), (0, -.10, .76), (.165, .34, .33), (.12, .44, .10), (.11, .66, -.24)
    om, cab = Vector(om), Vector(cab)
    qua = Vector((0, .0, .09))
    M = lambda t: qua.lerp(om, t)
    an = []
    for t, a, b in ((-.12, .13, .10), (0, .17, .125), (.35, .155, .115), (.7, .185, .125), (.95, .185, .11), (1.08, .13, .085), (1.18, .06, .06)):
        c = M(t)
        an.append([bm.verts.new((c.x + a * math.cos(k * math.tau / 14), c.y + b * math.sin(k * math.tau / 14), c.z)) for k in range(14)])
    for i, (A, B) in enumerate(zip(an, an[1:])):
        for k in range(14):
            bm.faces.new((A[k], A[(k + 1) % 14], B[(k + 1) % 14], B[k])).material_index = 3 if i == 0 else 0
    bm.faces.new(an[0]).material_index = 3
    bm.faces.new(an[-1]).material_index = 0
    tubo(bm, [M(1.12), cab - Vector((0, .0, .08))], .052, 1, 10)
    if na_moto:
        elipsoide(bm, cab + Vector((0, 0, .03)), (.132, .158, .148), 2, 18, 12)
        elipsoide(bm, cab + Vector((0, .045, .035)), (.112, .125, .062), 4, 16, 8)
    else:
        elipsoide(bm, cab + Vector((0, .01, .01)), (.075, .095, .122), 1, 16, 12)
        elipsoide(bm, cab + Vector((0, -.018, .045)), (.082, .095, .100), 2, 16, 10)
        elipsoide(bm, cab + Vector((0, .105, -.005)), (.014, .020, .022), 1, 6, 5)
        for l in (1, -1):
            elipsoide(bm, cab + Vector((l * .078, 0, .0)), (.012, .022, .032), 1, 6, 5)
    for l in (1, -1):
        s = Vector((l * .195, om.y, om.z - .03))
        m = Vector((l * mao[0], mao[1], mao[2]))
        cot = s.lerp(m, .5) + Vector((l * .07, -.03, -.10))
        elipsoide(bm, s, (.062, .062, .066), 0, 10, 8)
        tubo(bm, [s, s.lerp(cot, .5), cot], [.056, .050, .043], 0, 9)
        tubo(bm, [cot, cot.lerp(m, .85)], [.043, .031], 0, 9)
        elipsoide(bm, m, (.036, .046, .042), 4 if na_moto else 1, 9, 7)
        j, p = Vector((l * joe[0], joe[1], joe[2] + .03)), Vector((l * pe[0], pe[1], pe[2]))
        q = Vector((l * .095, .02, .085))
        tubo(bm, [q, q.lerp(j, .5), j], [.088, .080, .062], 3, 10)
        elipsoide(bm, j, (.060, .060, .060), 3, 9, 7)
        tubo(bm, [j, j.lerp(p, .45), p], [.058, .055, .040], 3, 10)
        caixa(bm, p + Vector((0, .055, -.03)), (.085, .25, .085), .03, 2)
    corrigir_normais(bm)
    objeto("Boneco", bm, ["Roupa", "Pele", "Preto" if na_moto else "Cabelo", "Tecido", "Couro"], suave=60)


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    for nome in [x for x in a if not x.startswith("--")] or ["moto", "moto_rocam", "boneco", "boneco_moto"]:
        limpar()
        if nome.startswith("boneco"):
            boneco(nome.endswith("moto"))
            exportar(nome)
            continue
        C, yd, yt, R = moto(nome)
        exportar(nome)
        if "--foto" in a:
            r = bpy.data.objects["Roda"]
            for y in (yd, yt):
                o = r.copy()
                o.location = (0, y, R)
                bpy.context.scene.collection.objects.link(o)
            r.hide_render = True
            boneco(True)
            b = bpy.data.objects["Boneco"]
            b.location = (0, -TIPOS[nome]["banco_z"], TIPOS[nome]["banco"])
            if nome == "moto_rocam":
                b.hide_render = True
            retratar(f"D:/pmsp/capturas/veiculo_{nome}", C * 1.15, .6)
