"""Armas genéricas (sem marca) de Operação: Rotina.  python ferramentas/jogo.py blender fontes_3d/combate/armas.py [render]
Blender: +Y = cano (vira -Z no Godot), +Z = cima, origem = palma da mão no punho.
Cada .glb tem um corpo, partes móveis (Ferrolho, Carregador, Tambor) e os vazios Boca e Ejecao."""
import bpy, math, sys, pathlib
from mathutils import Vector, Matrix

SAIDA = pathlib.Path("D:/pmsp/jogo/combate/modelos")
SAIDA.mkdir(parents=True, exist_ok=True)
MAT = {}


def material(nome, cor, metal, rug):
    h = [int(cor[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    lin = [c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4 for c in h]
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rug
    m.diffuse_color = (*lin, 1)
    MAT[nome] = m


def limpar():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MAT.clear()
    material("Aco", "#2A2C2F", .85, .38)
    material("Polimero", "#1B1D1F", 0, .62)
    material("Inox", "#8D9194", .95, .3)
    material("Marca", "#E9E8E4", 0, .5)


def malha(nome, verts, faces, mat):
    me = bpy.data.meshes.new(nome)
    me.from_pydata(verts, [], faces)
    me.update()
    o = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(MAT[mat])
    return o


def aplicar(o, bisel=0.0, seg=2, cortes=()):
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    if bisel > 0:
        m = o.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method, m.angle_limit = bisel, seg, "ANGLE", math.radians(28)
        bpy.ops.object.modifier_apply(modifier="b")
    for c in cortes:
        m = o.modifiers.new("c", "BOOLEAN")
        m.operation, m.object, m.solver = "DIFFERENCE", c, "EXACT"
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="c")
        bpy.data.objects.remove(c)
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.set_sharp_from_angle(angle=math.radians(32))
    return o


def perfil(nome, pts, larg, mat, bisel=.0015, seg=2, x=0.0, cortes=()):
    """Contorno (y, z) extrudado em X."""
    n = len(pts)
    v = [(x - larg / 2, y, z) for y, z in pts] + [(x + larg / 2, y, z) for y, z in pts]
    f = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, (i + 1) % n + n, i + n] for i in range(n)]
    return aplicar(malha(nome, v, f, mat), bisel, seg, cortes)


def bloco(nome, y0, y1, z0, z1, larg, mat, bisel=.0012, seg=2, x=0.0, cortes=()):
    return perfil(nome, [(y0, z0), (y1, z0), (y1, z1), (y0, z1)], larg, mat, bisel, seg, x, cortes)


def corte(y0, y1, z0, z1, larg, x=0.0):
    return bloco("corte", y0, y1, z0, z1, larg, "Aco", 0, 1, x)


def cilindro(nome, y0, y1, z, raio, mat, lados=20, bisel=.0008, x=0.0, furo=0.0, eixo="Y", centro=0.0):
    """Tubo ao longo de Y (ou de X, com `centro` = y). `furo` abre a boca com fundo escuro."""
    aneis = [(y0, 0), (y0, raio - bisel), (y0 + bisel, raio), (y1 - bisel, raio), (y1, raio - bisel)]
    aneis += [(y1, furo), (y1 - .012, furo), (y1 - .012, 0)] if furo else [(y1, 0)]
    v, f = [], []
    for a, r in aneis:
        for i in range(lados):
            t = 2 * math.pi * i / lados
            c, s = r * math.cos(t), r * math.sin(t)
            v.append((x + c, a, z + s) if eixo == "Y" else (a, centro + c, z + s))
    for k in range(len(aneis) - 1):
        for i in range(lados):
            j = (i + 1) % lados
            f.append([k * lados + i, k * lados + j, (k + 1) * lados + j, (k + 1) * lados + i])
    o = malha(nome, v, f, mat)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=1e-6)
    bpy.ops.object.mode_set(mode="OBJECT")
    return aplicar(o)


def fita(nome, pts, larg, esp, mat, bisel=.001):
    """Guarda-mato: tira de espessura `esp` seguindo o contorno aberto (y, z)."""
    fora, dentro = [], []
    for i, p in enumerate(pts):
        a, b = Vector(pts[max(i - 1, 0)]), Vector(pts[min(i + 1, len(pts) - 1)])
        t = (b - a).normalized()
        n = Vector((-t.y, t.x)) * esp / 2
        fora.append(tuple(Vector(p) + n))
        dentro.append(tuple(Vector(p) - n))
    return perfil(nome, fora + dentro[::-1], larg, mat, bisel, 1)


def arco(cy, cz, r, a0, a1, n):
    return [(cy + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
            for i in range(n + 1)]


def juntar(nome, objs, origem=(0, 0, 0)):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = nome
    d = Vector(origem)
    o.data.transform(Matrix.Translation(-d))
    o.location = d
    return o


def vazio(nome, pos):
    e = bpy.data.objects.new(nome, None)
    e.location = pos
    e.empty_display_size = .02
    bpy.context.scene.collection.objects.link(e)
    return e


def exportar(arq, raiz, filhos):
    for f in filhos:
        f.parent = raiz
    bpy.context.view_layer.update()
    tri = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print("ARMA", arq, tri, "triangulos")
    bpy.ops.export_scene.gltf(filepath=str(SAIDA / arq), export_yup=True, export_apply=True, export_animations=False)
    if "render" in sys.argv:
        render(arq)


def render(arq):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 900, 560
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (.5, .54, .58, 1)
    for rot, en in (((.7, .3, .8), 3.5), ((1.1, -.2, -2.2), 1.6)):
        l = bpy.data.lights.new("s", "SUN")
        l.energy = en
        lo = bpy.data.objects.new("s", l)
        lo.rotation_euler = rot
        sc.collection.objects.link(lo)
    ms = [o for o in bpy.data.objects if o.type == "MESH"]
    ps = [o.matrix_world @ Vector(c) for o in ms for c in o.bound_box]
    mn = Vector([min(p[i] for p in ps) for i in range(3)])
    mx = Vector([max(p[i] for p in ps) for i in range(3)])
    alvo, tam = (mn + mx) / 2, (mx - mn).length
    c = bpy.data.cameras.new("c")
    c.lens = 60
    co = bpy.data.objects.new("c", c)
    sc.collection.objects.link(co)
    sc.camera = co
    co.location = alvo + Vector((1.0, .55, .45)).normalized() * tam * 1.75
    c.clip_start = .01
    co.rotation_euler = (alvo - co.location).to_track_quat("-Z", "Y").to_euler()
    pathlib.Path("D:/pmsp/capturas").mkdir(exist_ok=True)
    sc.render.filepath = f"D:/pmsp/capturas/arma_{arq[:-4]}.png"
    bpy.ops.render.render(write_still=True)


def punho(nome, topo_y, topo_z, comp, larg, inclina, mat, fundo=.046, topo=.044):
    """Punho inclinado, bem arredondado, com frisos finos nas laterais."""
    s, c = math.sin(math.radians(inclina)), math.cos(math.radians(inclina))
    def q(ao_longo, lado):  # ao_longo desce o punho; lado: + = frente
        return (topo_y - ao_longo * s + lado * c, topo_z - ao_longo * c - lado * s)
    pts = [q(0, topo / 2), q(comp * .25, topo / 2 - .003), q(comp * .55, topo / 2 - .001), q(comp, fundo / 2),
           q(comp, -fundo / 2), q(comp * .6, -topo / 2 - .003), q(comp * .25, -topo / 2 + .001), q(0, -topo / 2 - .002)]
    corpo = perfil(nome, pts, larg, mat, .0065, 4)
    frisos = []
    for i in range(9):
        a = comp * (.24 + .066 * i)
        p = [q(a, .013), q(a + .0032, .013), q(a + .0032, -.015), q(a, -.015)]
        frisos.append(perfil("friso", p, larg + .0014, mat, .0005, 1))
    return [corpo] + frisos


def pistola():
    limpar()
    topo = .044  # linha entre armação e ferrolho
    corpo = punho("Pistola", -.004, topo - .006, .098, .029, 17, "Polimero")
    corpo.append(perfil("armacao", [(-.046, topo - .012), (-.034, topo - .019), (.03, topo - .019), (.052, topo - .02), (.127, topo - .017),
                                    (.129, topo), (-.043, topo), (-.05, topo - .004)], .0265, "Polimero", .002, 3))
    corpo.append(bloco("trilho", .072, .122, topo - .023, topo - .016, .021, "Polimero", .001, 2,
                       cortes=[corte(.088, .092, topo - .03, topo - .0205, .05), corte(.102, .106, topo - .03, topo - .0205, .05)]))
    gm = [(.018, topo - .022), (.021, topo - .043)] + arco(.034, topo - .043, .0085, 215, 270, 4) + [(.058, topo - .0515)] + \
        arco(.0605, topo - .0425, .009, -90, -5, 5) + [(.071, topo - .02)]
    corpo.append(fita("guardamato", gm, .012, .0042, "Polimero"))
    corpo.append(perfil("gatilho", [(.040, topo - .016), (.0465, topo - .016), (.0462, topo - .026), (.049, topo - .037), (.0465, topo - .0385),
                                    (.0425, topo - .030)], .0075, "Aco", .0012, 2))
    corpo.append(perfil("retem_ferrolho", [(.004, topo - .009), (.03, topo - .008), (.03, topo - .005), (.004, topo - .003)], .0305, "Aco", .0008, 2))
    corpo.append(cilindro("retem_carregador", -.0155, .0155, topo - .027, .0042, "Aco", 14, .0008, eixo="X", centro=.0165))
    corpo.append(cilindro("pino", -.0138, .0138, topo - .0125, .002, "Aco", 10, .0003, eixo="X", centro=.036))
    corpo.append(cilindro("cano", -.0, .1395, topo + .0135, .0068, "Inox", 20, .0008, furo=.0046))
    corpo.append(cilindro("guia", .10, .1335, topo + .0035, .0036, "Aco", 12, .0006))
    raiz = juntar("Pistola", corpo)

    janela = corte(.012, .047, topo + .0125, topo + .04, .016, x=.011)
    boca = corte(.0, .2, topo + .0055, topo + .0215, .0152)
    serr = [corte(-.044 + i * .0048, -.0418 + i * .0048, topo + .004, topo + .0235, .008, x=lado * .0161)
            for i in range(6) for lado in (-1, 1)]
    serr += [corte(.099 + i * .0048, .1012 + i * .0048, topo + .004, topo + .0235, .008, x=lado * .0161)
             for i in range(4) for lado in (-1, 1)]
    f = [perfil("Ferrolho", [(-.052, topo + .0006), (.136, topo + .0006), (.136, topo + .019), (.1325, topo + .0285), (-.049, topo + .0285),
                             (-.053, topo + .023)], .0262, "Aco", .0034, 3, cortes=[boca, janela] + serr)]
    f.append(perfil("alca", [(-.045, topo + .027), (-.028, topo + .027), (-.031, topo + .0345), (-.043, topo + .0345)], .019, "Aco", .001, 2,
                    cortes=[corte(-.06, -.01, topo + .031, topo + .04, .0042)]))
    for x in (-.0062, .0062):
        f.append(cilindro("ponto", -.0455, -.0432, topo + .0318, .0014, "Marca", 10, .0001, x=x))
    f.append(perfil("massa", [(.119, topo + .027), (.129, topo + .027), (.1275, topo + .0348), (.1215, topo + .0348)], .0036, "Aco", .0007, 2))
    f.append(cilindro("ponto", .1185, .1215, topo + .0325, .0013, "Marca", 10, .0001))
    ferrolho = juntar("Ferrolho", f)

    s, c = math.sin(math.radians(17)), math.cos(math.radians(17))
    b = (-.004 - .1 * s, topo - .006 - .1 * c)
    def q(a, l):
        return (b[0] - a * s + l * c, b[1] - a * c - l * s)
    carr = [perfil("Carregador", [q(-.085, .0165), q(-.004, .0165), q(-.004, -.0165), q(-.085, -.0165)], .0205, "Aco", .002, 2),
            perfil("base", [q(-.004, .0235), q(.0045, .0245), q(.0045, -.0245), q(-.004, -.0225)], .0295, "Polimero", .0022, 3)]
    carregador = juntar("Carregador", carr)
    exportar("pistola.glb", raiz, [ferrolho, carregador, vazio("Boca", (0, .141, topo + .0135)), vazio("Ejecao", (.014, .03, topo + .02))])


def fuzil():
    limpar()
    z = .052  # base da caixa superior
    e = .078  # eixo do cano
    corpo = punho("Fuzil", -.006, .036, .098, .029, 22, "Polimero", .04, .042)
    corpo.append(perfil("caixa_inf", [(-.07, z), (-.068, .03), (-.045, .024), (.032, .024), (.05, .018), (.056, -.004), (.118, -.004), (.123, .02),
                                      (.123, z)], .028, "Aco", .0025, 3))
    corpo.append(perfil("caixa_sup", [(-.075, z), (.128, z), (.128, .102), (-.066, .102), (-.075, .094)], .031, "Aco", .0045, 3,
                        cortes=[corte(.035, .095, .068, .088, .012, x=.0165)]))
    corpo.append(bloco("ferrolho_visto", .032, .098, .066, .09, .0236, "Inox", .001, 1))
    corpo.append(perfil("defletor", [(.012, .07), (.03, .07), (.03, .092), (.022, .092)], .011, "Aco", .002, 2, x=.0165))
    corpo.append(cilindro("fecho", .002, .024, .072, .006, "Aco", 14, .001, x=.0165))
    corpo.append(cilindro("retem_carregador", -.0175, .0175, .024, .0045, "Aco", 14, .0008, eixo="X", centro=.04))
    corpo.append(cilindro("seletor", -.0168, .0168, .036, .005, "Aco", 14, .0008, eixo="X", centro=-.02))
    corpo.append(perfil("alavanca", [(-.024, .0385), (-.02, .0415), (.004, .0385), (.004, .0345), (-.02, .0325)], .004, "Aco", .0008, 1, x=-.0165))
    corpo.append(fita("guardamato", [(.018, .026), (.021, .006), (.026, .001), (.052, .001), (.059, .004)], .013, .004, "Aco"))
    corpo.append(perfil("gatilho", [(.033, .028), (.040, .028), (.0395, .018), (.043, .008), (.040, .0065), (.0355, .015)], .0075, "Aco", .0012, 2))
    corpo.append(perfil("guardamao", [(.13, .052), (.335, .056), (.335, .1), (.13, .104)], .046, "Polimero", .011, 4,
                        cortes=[corte(.155 + i * .035, .178 + i * .035, .073, .083, .1) for i in range(5)]))
    corpo.append(cilindro("anel", .1265, .1335, e, .0275, "Aco", 24, .0015))
    corpo.append(cilindro("tampa", .333, .339, e, .0215, "Aco", 24, .0015))
    corpo.append(cilindro("cano_interno", .13, .336, e, .0125, "Aco", 14, .001))
    corpo.append(cilindro("cano", .33, .47, e, .0085, "Aco", 18, .001))
    corpo.append(bloco("bloco_gas", .358, .388, e - .012, e + .022, .02, "Aco", .003, 3))
    for i in range(3):
        corpo.append(cilindro("quebra_chamas", .462 + i * .0145, .4735 + i * .0145, e, .0112, "Aco", 18, .0015))
    corpo.append(cilindro("quebra_nucleo", .46, .5085, e, .0092, "Aco", 18, .001, furo=.0052))
    corpo.append(bloco("trilho", -.062, .332, .1, .106, .0155, "Aco", .001, 1))
    for i in range(37):
        y = -.058 + i * .0104
        corpo.append(bloco("dente", y, y + .0052, .1055, .1095, .021, "Aco", .0008, 1))
    for y, alt in ((-.045, .145), (.312, .145)):
        corpo.append(perfil("base_mira", [(y - .012, .108), (y + .012, .108), (y + .008, .12), (y - .008, .12)], .02, "Aco", .0015, 2))
        for x in (-.0085, .0085):
            corpo.append(perfil("aba", [(y - .006, .117), (y + .006, .117), (y + .003, alt), (y - .003, alt)], .003, "Aco", .0008, 1, x=x))
    corpo.append(perfil("massa", [(.31, .117), (.314, .117), (.3132, .1385), (.3108, .1385)], .0024, "Aco", .0004, 1))
    corpo.append(bloco("alca_barra", -.0465, -.0435, .118, .1385, .0145, "Aco", .0006, 1, cortes=[corte(-.06, -.03, .1335, .15, .003)]))
    corpo.append(cilindro("tubo", -.215, -.07, .074, .0145, "Aco", 20, .0015))
    corpo.append(cilindro("porca", -.081, -.073, .074, .018, "Aco", 12, .0015))
    corpo.append(perfil("coronha", [(-.265, .099), (-.13, .096), (-.122, .09), (-.122, .058), (-.15, .052), (-.2, .034), (-.232, -.03), (-.268, -.034),
                                    (-.27, .09)], .034, "Polimero", .006, 4, cortes=[corte(-.225, -.19, .049, .056, .1)]))
    corpo.append(perfil("soleira", [(-.279, .097), (-.268, .098), (-.268, -.033), (-.277, -.032)], .031, "Polimero", .004, 3))
    corpo.append(perfil("alavanca_carga", [(-.082, .09), (-.066, .09), (-.066, .098), (-.082, .098)], .042, "Aco", .002, 2))
    raiz = juntar("Fuzil", corpo)
    frente, tras = [], []
    for i in range(8):
        t = i / 7
        cy, cz = .088 + .030 * t * t, .012 - .15 * t
        ang = math.radians(4 + 16 * t)
        d = Vector((math.cos(ang), math.sin(ang))) * .0285
        frente.append((cy + d.x, cz + d.y * .8))
        tras.append((cy - d.x, cz - d.y * .8))
    carr = [perfil("Carregador", frente + tras[::-1], .0225, "Aco", .0025, 3)]
    for i in (2, 3, 4, 5, 6):
        a, b = Vector(frente[i]), Vector(tras[i])
        m1, m2 = a.lerp(b, .14), a.lerp(b, .86)
        carr.append(perfil("nervura", [tuple(m1), (m1.x, m1.y - .004), (m2.x, m2.y - .004), tuple(m2)], .0245, "Aco", .0008, 1))
    a, b = Vector(frente[-1]), Vector(tras[-1])
    carr.append(perfil("base", [(a.x + .004, a.y + .003), (a.x + .005, a.y - .006), (b.x - .004, b.y - .006), (b.x - .004, b.y + .003)], .027, "Polimero",
                       .002, 2))
    carregador = juntar("Carregador", carr)
    exportar("fuzil.glb", raiz, [carregador, vazio("Boca", (0, .512, e)), vazio("Ejecao", (.02, .065, .078)), vazio("Apoio", (0, .24, .05))])


def revolver():
    limpar()
    material("Madeira", "#5A3826", 0, .55)
    e = .062
    corpo = punho("Revolver", -.012, .036, .088, .029, 24, "Madeira", .042, .034)
    corpo.append(perfil("armacao", [(-.04, .03), (-.02, .018), (.014, .02), (.02, .024), (.066, .024), (.07, .074), (-.012, .074), (-.03, .062)],
                        .017, "Inox", .003, 3, cortes=[corte(.018, .058, .0335, .0685, .03)]))
    corpo.append(cilindro("cano", .066, .142, e, .0078, "Inox", 20, .001, furo=.0046))
    corpo.append(perfil("fita_cano", [(.066, .066), (.141, .066), (.139, .0725), (.066, .0735)], .008, "Inox", .001, 2))
    corpo.append(bloco("haste", .066, .128, .0405, .0555, .011, "Inox", .003, 3))
    corpo.append(perfil("massa", [(.118, .071), (.138, .071), (.136, .0815), (.131, .0815)], .003, "Aco", .0006, 1))
    corpo.append(perfil("cao", [(-.026, .06), (-.014, .066), (-.018, .077), (-.033, .083), (-.035, .079), (-.026, .073)], .008, "Aco", .0015, 2))
    corpo.append(fita("guardamato", [(.004, .02), (.006, .004)] + arco(.017, .003, .011, 190, 270, 4) + [(.04, -.007)] +
                      arco(.043, .004, .012, -80, 0, 4) + [(.056, .026)], .009, .0036, "Inox"))
    corpo.append(perfil("gatilho", [(.026, .024), (.032, .024), (.032, .013), (.0355, .003), (.033, .002), (.028, .011)], .006, "Aco", .001, 2))
    raiz = juntar("Revolver", corpo)
    t = cilindro("Tambor", .0195, .0565, 0, .0178, "Inox", 36, .0022)
    canais = []
    for i in range(6):
        a = math.radians(60 * i + 30)
        canais.append(cilindro("c", .034, .08, .0205 * math.sin(a), .0052, "Aco", 12, .0004, x=.0205 * math.cos(a)))
    aplicar(t, 0, 1, canais)
    t.location = (0, 0, .051)
    exportar("revolver.glb", raiz, [t, vazio("Boca", (0, .144, e)), vazio("Ejecao", (.012, .03, .06))])


def faca():
    """Faca de cozinha: segurada com a lâmina para a frente."""
    limpar()
    material("Madeira", "#5A3826", 0, .55)
    partes = [perfil("Faca", [(-.055, -.012), (-.02, -.011), (.02, -.013), (.05, -.011), (.05, .012), (0, .014), (-.05, .012), (-.06, .004)], .019,
                     "Madeira", .005, 3)]
    for y in (-.035, 0, .032):
        partes.append(cilindro("rebite", -.0101, .0101, .001, .0032, "Inox", 12, .0004, eixo="X", centro=y))
    partes.append(perfil("gola", [(.049, -.0115), (.057, -.0135), (.057, .0125), (.049, .0125)], .013, "Inox", .002, 2))
    pts = [(.055, .012), (.15, .011), (.2, .005), (.226, -.007), (.2, -.0135), (.14, -.0175), (.07, -.0165), (.055, -.0135)]
    n = len(pts)
    esp = [.0011 if z > 0 else .0002 for _, z in pts]
    v = [(-w, *p) for w, p in zip(esp, pts)] + [(w, *p) for w, p in zip(esp, pts)]
    f = [list(range(n)), list(range(2 * n - 1, n - 1, -1))] + [[i, (i + 1) % n, (i + 1) % n + n, i + n] for i in range(n)]
    partes.append(aplicar(malha("lamina", v, f, "Inox")))
    exportar("faca.glb", juntar("Faca", partes), [vazio("Boca", (0, .226, -.007))])


pistola()
fuzil()
revolver()
faca()
