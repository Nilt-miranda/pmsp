"""Motos e os bonecos de motorista: jogo.py blender fontes_3d/veiculos/motos.py [moto moto_rocam boneco boneco_moto] [--foto]"""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from lib import *
from mathutils import Euler

MATS = ["Pintura", "Preto", "Metal", "Motor", "Couro", "Borracha"]  # índices 0 a 5


def loft(bm, secoes, mi, lados=16, pot=2.4):
    """Volume por seções (y, z centro, meia largura, meia altura) em superelipse."""
    an = []
    for y, zc, a, b in secoes:
        r = []
        for k in range(lados):
            t = math.tau * k / lados
            c, s = math.cos(t), math.sin(t)
            r.append(bm.verts.new((a * abs(c) ** (2 / pot) * (1 if c >= 0 else -1), y, zc + b * abs(s) ** (2 / pot) * (1 if s >= 0 else -1))))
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
        # baús laterais e traseiro, com protetor de motor e estrobos
        for l in (1, -1):
            caixa(bm, (l * .30, yt - .02, zb - .13), (.17, .40, .32), .05, 0)
            caixa(bm, (l * .30, yt - .02, zb - .10), (.176, .406, .022), .006, 1)
            caixa(bm, (l * .388, yt - .02, zb - .16), (.006, .30, .045), .002, 5)
            caixa(bm, (l * .30, yt - .02, zb - .075), (.176, .406, .012), .004, 6)
            tubo(bm, [(l * .10, ym + .30, zb - .02), (l * .25, ym + .34, zb - .10), (l * .29, ym + .26, zm + .10), (l * .24, ym + .16, zm - .10), (l * .11, ym + .10, zm - .12)], .014, 1, 8)
        caixa(bm, (0, yb - .74, zb + .20), (.40, .34, .26), .06, 0)
        caixa(bm, (0, yb - .74, zb + .17), (.408, .348, .020), .006, 1)
        caixa(bm, (0, yb - .70, zb + .068), (.20, .34, .024), .008, 1)
        for l, n in ((-1, "GiroE"), (1, "GiroD")):
            g = bmesh.new()
            caixa(g, (l * .27, ym + .35, zb - .06), (.075, .05, .05), .015)
            caixa(g, (l * .10, yb - .92, zb + .26), (.13, .035, .05), .012)
            objeto(n, g, ["Rubi"])
    corrigir_normais(bm)
    objeto("Carroceria", bm, ["Branca" if pol else "Pintura"] + MATS[1:] + (["Vermelho"] if pol else []), suave=42)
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
    loft(f, [(off((0, cab.y + .05, 0)).y, zf, .06, .06), (off((0, cab.y + .10, 0)).y, zf, .10, .09), (off((0, cab.y + .17, 0)).y, zf, .105, .095), (off((0, cab.y + .19, 0)).y, zf, .098, .088)], 0 if not pol else 1)
    paralama(f, (off((0, yd, 0)).y, R), R + .045, 25, 150, .13, 0)
    if pol:  # bolha e frente
        ant = None
        for i in range(7):
            t = i / 6
            r = [f.verts.new(off((x * mistura(.17, .11, t), cab.y + .21 - .16 * t - .10 * abs(x) ** 2, zf + .07 + .33 * t))) for x in (-1, -.5, 0, .5, 1)]
            if ant:
                for j in range(4):
                    f.faces.new((ant[j], ant[j + 1], r[j + 1], r[j])).material_index = 6
            ant = r
    corrigir_normais(f)
    objeto("frente", f, ["Branca" if pol else "Pintura"] + MATS[1:] + ["Vidro"], g, suave=42)
    fa = bmesh.new()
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
        for n, l in (("PrefixoE", -1), ("PrefixoD", 1)):
            vazio(n, (l * .3935, yt - .02, zb - .055), None, (0, 0, l * math.pi / 2))
        for l in (1, -1):  # logomarca no tanque, dizer nos baús
            t = bmesh.new()
            y0, y1 = yt - .16, yt + .12
            vs = [t.verts.new((l * .3925, y, z)) for y, z in ((y0, zb - .27), (y1, zb - .27), (y1, zb - .19), (y0, zb - .19))]
            fc = t.faces.new(vs if l > 0 else vs[::-1])
            lay = t.loops.layers.uv.verify()
            for lp in fc.loops:
                v = lp.vert.co
                u = (v.y - y0) / (y1 - y0)
                lp[lay].uv = (u if l > 0 else 1 - u, (v.z - zb + .27) / .08)
            objeto(f"dizer{l}", t, [mat("DizerTampa", RAIZ / "fontes_3d/veiculos/texturas/tampa.png")])
        t = bmesh.new()
        casca = Casca([bpy.data.objects["Carroceria"]])
        yc = yb + .42
        logo = mat("Logo", RAIZ / "jogo/comum/institucional/logomarca_pmesp.png")
        nt = logo.node_tree
        tx = next(n for n in nt.nodes if n.type == "TEX_IMAGE")
        bs = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        cort = nt.nodes.new("ShaderNodeMath")
        cort.operation = "GREATER_THAN"
        cort.inputs[1].default_value = .5
        nt.links.new(tx.outputs["Alpha"], cort.inputs[0])
        nt.links.new(cort.outputs[0], bs.inputs["Alpha"])
        for l in (1, -1):
            q = [(yc - l * .085, ztq - .04), (yc + l * .085, ztq - .04), (yc + l * .085, ztq + .13), (yc - l * .085, ztq + .13)]
            casca.remendo(t, q, (-l, 0, 0), afasta=.003, n=6, m=6, redondo=0, borda=0, uv=True)
        objeto("logo", t, [logo])
    roda(R, .115 if pol else .10)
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
