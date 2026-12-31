"""Blender: monta a casca (paredes, piso, teto, vãos) e a mobília de cada interior e exporta um .glb por interior.
uso: python D:/pmsp/ferramentas/jogo.py blender D:/pmsp/fontes_3d/interiores/construir.py [id ...]"""
import bpy, importlib, json, math, pathlib, random, sys, time
from mathutils import Vector
from mathutils.bvhtree import BVHTree

AQUI = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(AQUI))
sys.dont_write_bytecode = True
from malha import Malha, cor
from plantas import PLANTAS, LUZES, T
import moveis, pecas

SAIDA = AQUI.parents[1] / "jogo/interiores/modelos"
SAIDA.mkdir(parents=True, exist_ok=True)
SEM_SOMBRA = {"luz", "tela", "janela", "vidro", "espelho"}
PASSAGEM = {"porta", "livre"}
CORTE = 0.3  # malha das superfícies grandes, para a sombra de contato por vértice


class Obra:
    """Um interior: uma malha por sala, uma 'comum' e as peças soltas (que o jogo gira)."""

    def __init__(self, id):
        self.id, self.p = id, PLANTAS[id]
        self.salas = {s: Malha(i + 3) for i, s in enumerate(self.p["salas"])}
        self.comum = Malha(1)
        self.luzes = {s: Malha(9) for s in self.p["salas"]}  # luminárias à parte: não fazem sombra
        self.soltos = {}
        self.colisoes = []
        self.marcas = []  # (nome, x, y, z, giro): lugares em que o jogo escreve ou prende algo

    def marca(self, nome, m, x, y, z):
        self.marcas.append((nome, *(round(v, 4) for v in m._p((x, y, z))), m.giro))

    def parede(self, sala, lado, pos, y=0.0):
        """Contexto local encostado numa parede: x ao longo dela, +z para dentro da sala."""
        x0, z0, x1, z1 = self.p["salas"][sala]["r"]
        x, z, ry = {"n": (pos, z0, 0), "s": (pos, z1, 180), "o": (x0, pos, 90), "l": (x1, pos, -90)}[lado]
        return self.salas[sala].em(x, y, z, ry=ry)

    def solto(self, nome, x, y, z, ry=0.0):
        m = Malha(2)
        self.soltos[nome] = (m, (x, y, z), ry)
        return m


def cortes(a, b, furos):
    pts = {round(a, 4), round(b, 4)}
    for f in furos:
        pts |= {round(v, 4) for v in f if a < v < b}
    pts = sorted(pts)
    r = [pts[0]]
    for p in pts[1:]:
        n = max(1, math.ceil((p - r[-1]) / CORTE - 0.01))
        i = r[-1]
        r += [i + (p - i) * k / n for k in range(1, n + 1)]
    return r


def casca(o):
    alt, salas = o.p["altura"], o.p["salas"]
    for nome, s in salas.items():
        m = o.salas[nome]
        x0, z0, x1, z1 = s["r"]
        us, vs = cortes(0, x1 - x0, []), cortes(0, z1 - z0, [])
        m.plano(s["piso"][0], cor(s["piso"][1]), (x0, 0, z0), (1, 0, 0), (0, 0, 1), (0, 1, 0), us, vs, lambda a, b: False)
        m.plano("parede", cor(s.get("teto", "#E8E6DF")), (x0, alt, z0), (1, 0, 0), (0, 0, 1), (0, -1, 0), us, vs, lambda a, b: False)
        for lado in "nslo":
            horizontal = lado in "ns"
            fixo = {"n": z0, "s": z1, "o": x0, "l": x1}[lado]
            a0, a1 = (x0, x1) if horizontal else (z0, z1)
            vaos = [v for v in o.p["vaos"] if (v[0] == "h") == horizontal and abs(v[1] - fixo) < T and a0 < v[2] < a1]
            furos = [(v[2] - v[3] / 2 - a0, v[2] + v[3] / 2 - a0, v[4], v[5]) for v in vaos]
            origem = (x0, 0, fixo) if horizontal else (fixo, 0, z0)
            u = (1, 0, 0) if horizontal else (0, 0, 1)
            n = {"n": (0, 0, 1), "s": (0, 0, -1), "o": (1, 0, 0), "l": (-1, 0, 0)}[lado]
            barra = s.get("barra")
            faixas = [(0, alt, "parede", s["parede"])]
            if barra:
                faixas = [(0, barra[0], barra[2] if len(barra) > 2 else "brilho", barra[1]), (barra[0], alt, "parede", s["parede"])]
            uc = cortes(0, a1 - a0, [f[:2] for f in furos])
            for ya, yb, mat, c in faixas:
                m.plano(mat, cor(c), origem, u, (0, 1, 0), n, uc, cortes(ya, yb, [f[2:] for f in furos]),
                        lambda a, b: any(f[0] < a < f[1] and f[2] < b < f[3] for f in furos))
            # rodapé e filete da barra, interrompidos nos vãos
            livres, ini = [], 0.0
            for f in sorted(f for f in furos if f[2] < 0.05):
                livres.append((ini, f[0]))
                ini = f[1]
            livres.append((ini, a1 - a0))
            c_rod = cor(s.get("rodape", "#5E5A54"))
            for a, b in livres:
                if b - a > 0.05:
                    k = a0 + (a + b) / 2
                    px, pz = (k, fixo + n[2] * 0.006) if horizontal else (fixo + n[0] * 0.006, k)
                    tam = (b - a, 0.08, 0.014) if horizontal else (0.014, 0.08, b - a)
                    m.caixa("brilho", c_rod, tam, (px, 0, pz), 0.004)
            # colisão da parede, para fora da sala
            cx = fixo - n[2] * T / 2 if horizontal else fixo - n[0] * T / 2
            passa = sorted((f for v, f in zip(vaos, furos) if v[6] in PASSAGEM), key=lambda f: f[0])

            def bloco(a, b, y0, y1):
                if b - a < 0.01 or y1 - y0 < 0.01:
                    return
                k = a0 + (a + b) / 2
                m.col((b - a, y1 - y0, T) if horizontal else (T, y1 - y0, b - a), (k, y0, cx) if horizontal else (cx, y0, k))
            ini = -T
            for f in passa:
                bloco(ini, f[0], 0, alt)
                bloco(f[0], f[1], f[3], alt)
                ini = f[1]
            bloco(ini, a1 - a0 + T, 0, alt)
    xs = [s["r"][0] for s in salas.values()] + [s["r"][2] for s in salas.values()]
    zs = [s["r"][1] for s in salas.values()] + [s["r"][3] for s in salas.values()]
    tam = (max(xs) - min(xs) + 1, 0.4, max(zs) - min(zs) + 1)
    c = ((max(xs) + min(xs)) / 2, (max(zs) + min(zs)) / 2)
    o.comum.col(tam, (c[0], -0.4, c[1]))
    o.comum.col(tam, (c[0], alt, c[1]))
    for i, v in enumerate(o.p["vaos"]):
        vao(o, v)


def vao(o, v):
    """Revestimento interno do vão + esquadria. Trabalha em eixo local: x ao longo da parede, +z para dentro da sala."""
    ori, pos, cen, larg, y0, y1, tipo = v[:7]
    op = v[7] if len(v) > 7 else {}
    alt = y1 - y0
    dona = None
    for nome, s in o.p["salas"].items():
        x0, z0, x1, z1 = s["r"]
        for fixo, eixo, a0, a1, ry in ((z0, "h", x0, x1, 0), (z1, "h", x0, x1, 180), (x0, "v", z0, z1, 90), (x1, "v", z0, z1, -90)):
            if eixo == ori and abs(fixo - pos) < 0.02 and a0 < cen < a1:
                dona = (nome, ry)
    if dona:
        m, ry = o.salas[dona[0]], dona[1]
        prof, base = (-0.14, 0.0), (cen, 0, pos) if ori == "h" else (pos, 0, cen)
    else:
        m, ry = o.comum, 0 if ori == "h" else 90
        prof, base = (-T / 2, T / 2), (cen, 0, pos) if ori == "h" else (pos, 0, cen)
    with m.em(*base, ry=ry):
        b = cor("#CFCBC0")
        z0, z1 = prof
        zs = [z0, z1]
        m.plano("parede", b, (-larg / 2, 0, 0), (0, 1, 0), (0, 0, 1), (1, 0, 0), [y0, y1], zs, lambda *_: False)
        m.plano("parede", b, (larg / 2, 0, 0), (0, 1, 0), (0, 0, 1), (-1, 0, 0), [y0, y1], zs, lambda *_: False)
        m.plano("parede", b, (0, y1, 0), (1, 0, 0), (0, 0, 1), (0, -1, 0), [-larg / 2, larg / 2], zs, lambda *_: False)
        m.plano("granilite", cor("#8E8B84"), (0, y0, 0), (1, 0, 0), (0, 0, 1), (0, 1, 0), [-larg / 2, larg / 2], zs, lambda *_: False)
        pecas.esquadria(m, tipo, larg, y0, y1, z0, z1, op)


def sombra(o, raios=28, alcance=1.3):
    """Sombra de contato por vértice (oclusão), misturada à cor."""
    vs, fs, partes = [], [], []
    todas = list(o.salas.values()) + list(o.luzes.values()) + [o.comum]
    for m in todas:
        for mat, s in m.s.items():
            if mat in SEM_SOMBRA:
                continue
            b = len(vs)
            vs += s.v
            fs += [tuple(b + i for i in f) for f in s.f]
            partes.append(s)
    arv = BVHTree.FromPolygons(vs, fs)
    rng = random.Random(5)
    dirs = []
    for i in range(raios):  # hemisfério com peso de cosseno, em torno de +Z
        r, g = math.sqrt((i + 0.5) / raios), i * 2.399963
        dirs.append((r * math.cos(g), r * math.sin(g), math.sqrt(max(0, 1 - r * r))))
    for s in partes:
        memo = {}
        for i, (p, n) in enumerate(zip(s.v, s.n)):
            chave = (round(p[0], 3), round(p[1], 3), round(p[2], 3), round(n[0], 1), round(n[1], 1), round(n[2], 1))
            k = memo.get(chave)
            if k is None:
                nv = Vector(n)
                t = nv.orthogonal().normalized()
                bt = nv.cross(t)
                org = Vector(p) + nv * 0.012
                luz = 0.0
                for d in dirs:
                    dv = t * d[0] + bt * d[1] + nv * d[2]
                    h = arv.ray_cast(org, dv, alcance)
                    luz += 1.0 if h[0] is None else 0.65 * (h[3] / alcance)
                k = memo[chave] = 0.38 + 0.62 * min(1.0, luz / raios * 1.12)
            c = s.c[i]
            s.c[i] = (c[0] * k, c[1] * k, c[2] * k)


def objeto(nome, m, pos=(0, 0, 0), ry=0.0):
    V, N, C, UV, F, MI = [], [], [], [], [], []
    me = bpy.data.meshes.new(nome)
    for i, (mat, s) in enumerate(sorted(m.s.items())):
        b = len(V)
        V += [(p[0], -p[2], p[1]) for p in s.v]
        N += [(p[0], -p[2], p[1]) for p in s.n]
        C += s.c
        UV += s.uv
        F += [tuple(b + j for j in f) for f in s.f]
        MI += [i] * len(s.f)
        bm = bpy.data.materials.get(mat) or bpy.data.materials.new(mat)
        me.materials.append(bm)
    me.from_pydata(V, [], F, shade_flat=False)
    me.polygons.foreach_set("material_index", MI)
    a = me.color_attributes.new("Cor", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", [x for c in C for x in (c[0], c[1], c[2], 1.0)])
    uv = me.uv_layers.new(name="UV")
    idx = [0] * len(me.loops)
    me.loops.foreach_get("vertex_index", idx)
    uv.data.foreach_set("uv", [x for i in idx for x in UV[i]])
    me.normals_split_custom_set_from_vertices(N)
    ob = bpy.data.objects.new(nome, me)
    ob.location = (pos[0], -pos[2], pos[1])
    ob.rotation_euler[2] = math.radians(ry)
    bpy.context.scene.collection.objects.link(ob)
    return sum(len(f) - 2 for f in F)


def fazer(id):
    t = time.time()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    o = Obra(id)
    casca(o)
    for s, modelo, x, z, c, _, _, _, giro in LUZES[id]:
        pecas.luminaria(o.luzes[s], modelo, x, o.p["altura"], z, c, giro)
    getattr(moveis, id)(o)
    sombra(o)
    tri = sum(objeto("sala_" + n, m) for n, m in o.salas.items())
    tri += sum(objeto("luz_" + n, m) for n, m in o.luzes.items())
    if o.comum.s:
        tri += objeto("comum", o.comum)
    for n, (m, pos, ry) in o.soltos.items():
        tri += objeto(n, m, pos, ry)
    for m in list(o.salas.values()) + [o.comum]:
        o.colisoes += m.colisoes
    bpy.ops.export_scene.gltf(filepath=str(SAIDA / f"{id}.glb"), export_yup=True, export_animations=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_skins=False, export_morph=False,
                              export_materials="EXPORT", export_normals=True, export_texcoords=True)
    dados = [[[round(x, 4) for x in c], [round(x, 4) for x in t], round(g, 2)] for c, t, g in o.colisoes]
    (AQUI / "colisoes" / f"{id}.json").write_text(json.dumps({"colisoes": dados, "marcas": o.marcas}), "utf8")
    print(f"{id}: {tri} triângulos, {len(dados)} colisões, {time.time() - t:.1f}s")


(AQUI / "colisoes").mkdir(exist_ok=True)
ids = sys.argv[sys.argv.index("--") + 1:] or list(PLANTAS)
for i in ids:
    fazer(i)
