"""Peças comuns para modelar veículos por script. Blender: x = direita, y = frente, z = cima (no jogo a frente vira -Z)."""
import bpy, bmesh, json, math, pathlib
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

RAIZ = pathlib.Path("D:/pmsp")
SAIDA = RAIZ / "jogo/veiculos/modelos"
TIPOS = json.loads((RAIZ / "jogo/veiculos/dados/tipos.json").read_text(encoding="utf8"))
_mats = {}


def limpar():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear()


def cor(hexa):
    r, g, b = (int(hexa[i:i + 2], 16) / 255 for i in (0, 2, 4))
    lin = lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
    return lin(r), lin(g), lin(b), 1


#        nome          cor       metal rug  alfa
PADRAO = {
    "Pintura": ("A9ADB0", .25, .28, 1), "Branca": ("E9E8E4", .05, .3, 1), "Preto": ("17191B", 0, .62, 1),
    "Borracha": ("1A1B1C", 0, .85, 1), "Vidro": ("0D1214", .1, .06, .55), "Metal": ("B8BBBD", .9, .28, 1),
    "Aro": ("8D9194", .85, .33, 1), "AroPreto": ("202225", .4, .38, 1), "Tecido": ("2B2E31", 0, .9, 1), "Painel": ("5C6064", 0, .75, 1), "Forro": ("A9ABA8", 0, .9, 1),
    "Teto": ("5A5D5E", 0, .95, 1), "Coluna": ("26292C", 0, .85, 1),
    "Cinza": ("4B4F54", .05, .3, 1), "Azul": ("123C8E", 0, .12, 1), "Tela": ("0B1210", 0, .25, 1),
    "Farol": ("F4F1E6", 0, .15, 1), "Lanterna": ("A3141A", 0, .15, 1), "Seta": ("D9720F", 0, .2, 1),
    "Vermelho": ("B3202A", 0, .35, 1), "Rubi": ("8E0F16", 0, .12, 1), "Pele": ("9A6B4B", 0, .7, 1), "Roupa": ("4A5560", 0, .9, 1),
    "Cabelo": ("201A17", 0, .85, 1), "Couro": ("17191B", 0, .55, 1), "Motor": ("55595C", .7, .45, 1),
}


def mat(nome, textura=None):
    if nome in _mats:
        return _mats[nome]
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    h, me, ru, al = PADRAO.get(nome, PADRAO["Branca"])
    b.inputs["Base Color"].default_value = cor(h)
    b.inputs["Metallic"].default_value = me
    b.inputs["Roughness"].default_value = ru
    b.inputs["Alpha"].default_value = al
    if al < 1:
        m.surface_render_method = "BLENDED"
    m.use_backface_culling = al == 1
    if textura:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(textura))
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    _mats[nome] = m
    return m


def objeto(nome, bm, mats, pai=None, suave=38):
    """Fecha o bmesh num objeto, com aresta viva acima de `suave` graus."""
    bm.normal_update()
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(suave)) and len(e.link_faces) == 2
    me = bpy.data.meshes.new(nome)
    bm.to_mesh(me)
    bm.free()
    for m in mats:
        me.materials.append(mat(m) if isinstance(m, str) else m)
    o = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(o)
    o.parent = pai
    return o


def vazio(nome, pos, pai=None, giro=(0, 0, 0)):
    o = bpy.data.objects.new(nome, None)
    o.location = pos
    o.rotation_euler = giro
    bpy.context.scene.collection.objects.link(o)
    o.parent = pai
    return o


def juntar(nome, objs, pai=None):
    objs = [o for o in objs if o]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    objs[0].name = nome
    objs[0].data.name = nome
    objs[0].parent = pai
    return objs[0]


def interp(chaves, x):
    """Interpolação suave sem ultrapassar os pontos (Hermite monótona)."""
    k = chaves
    if x <= k[0][0]:
        return k[0][1]
    if x >= k[-1][0]:
        return k[-1][1]
    d = [(k[i + 1][1] - k[i][1]) / (k[i + 1][0] - k[i][0]) for i in range(len(k) - 1)]
    m = [d[0]] + [0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i]) for i in range(1, len(d))] + [d[-1]]
    i = next(i for i in range(len(k) - 1) if x <= k[i + 1][0])
    h = k[i + 1][0] - k[i][0]
    t = (x - k[i][0]) / h
    return ((2 * t ** 3 - 3 * t ** 2 + 1) * k[i][1] + (t ** 3 - 2 * t ** 2 + t) * h * m[i]
            + (-2 * t ** 3 + 3 * t ** 2) * k[i + 1][1] + (t ** 3 - t ** 2) * h * m[i + 1])


def mistura(a, b, t):
    return a + (b - a) * t


def caixa(bm, centro, tam, chanfro=.01, mi=0, giro=None, seg=2):
    r = bmesh.ops.create_cube(bm, size=1)
    vs = r["verts"]
    M = Matrix.Translation(centro) @ (giro.to_matrix().to_4x4() if giro else Matrix()) @ Matrix.Diagonal((*tam, 1))
    bmesh.ops.transform(bm, matrix=M, verts=vs)
    es = {e for v in vs for e in v.link_edges}
    antes = set(bm.faces)
    if chanfro:
        r = bmesh.ops.bevel(bm, geom=list(es), offset=min(chanfro, min(tam) * .45), segments=seg, affect="EDGES", profile=.5)
        fs = {f for v in vs if v.is_valid for f in v.link_faces} | set(r["faces"])
    else:
        fs = {f for v in vs for f in v.link_faces}
    for f in fs:
        f.material_index = mi
    return list(fs)


def elipsoide(bm, centro, raios, mi=0, u=14, v=9, giro=None):
    r = bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=1)
    M = Matrix.Translation(centro) @ (giro.to_matrix().to_4x4() if giro else Matrix()) @ Matrix.Diagonal((*raios, 1))
    bmesh.ops.transform(bm, matrix=M, verts=r["verts"])
    for f in {f for x in r["verts"] for f in x.link_faces}:
        f.material_index = mi


def tubo(bm, pontos, raio, mi=0, lados=8, fechar=True, circular=False):
    """Tubo por uma linha de pontos; raio pode ser número ou lista."""
    ps = [Vector(p) for p in pontos]
    n = len(ps)
    aneis = []
    ref = Vector((0, 0, 1))
    for i, p in enumerate(ps):
        d = (ps[(i + 1) % n] - ps[i - 1]) if circular else (ps[min(i + 1, n - 1)] - ps[max(i - 1, 0)])
        d.normalize()
        a = d.cross(ref if abs(d.dot(ref)) < .95 else Vector((1, 0, 0))).normalized()
        b = d.cross(a)
        r = raio[i] if isinstance(raio, (list, tuple)) else raio
        aneis.append([bm.verts.new(p + (a * math.cos(t) + b * math.sin(t)) * r) for t in (math.tau * k / lados for k in range(lados))])
    for i in range(n if circular else n - 1):
        A, B = aneis[i], aneis[(i + 1) % n]
        for k in range(lados):
            f = bm.faces.new((A[k], A[(k + 1) % lados], B[(k + 1) % lados], B[k]))
            f.material_index = mi
    if fechar and not circular:
        for A in (aneis[0], aneis[-1]):
            bm.faces.new(A).material_index = mi
    return aneis


def torno(bm, perfil, seg=28, mi=0, eixo="x"):
    """Revolução do perfil [(posição no eixo, raio, material)] em volta de X."""
    aneis = []
    for p in perfil:
        x, r = p[0], p[1]
        if r < 1e-4:
            aneis.append([bm.verts.new((x, 0, 0))])
        else:
            aneis.append([bm.verts.new((x, r * math.sin(t), r * math.cos(t))) for t in (math.tau * k / seg for k in range(seg))])
    for i in range(len(perfil) - 1):
        A, B = aneis[i], aneis[i + 1]
        m = perfil[i][2] if len(perfil[i]) > 2 else mi
        for k in range(seg):
            q = (k + 1) % seg
            vs = [A[k % len(A)], A[q % len(A)], B[q % len(B)], B[k % len(B)]]
            vs = list(dict.fromkeys(vs))
            if len(vs) > 2:
                bm.faces.new(vs).material_index = m


def corrigir_normais(bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


class Casca:
    """Superfície de referência para projetar faróis, frisos, linhas de porta e adesivos."""
    def __init__(self, objs):
        vs, fs = [], []
        for o in objs:
            n = len(vs)
            vs += [o.matrix_world @ v.co for v in o.data.vertices]
            fs += [[n + i for i in p.vertices] for p in o.data.polygons]
        self.arv = BVHTree.FromPolygons(vs, fs)

    def raio(self, origem, direcao):
        p, n, _, _ = self.arv.ray_cast(Vector(origem), Vector(direcao).normalized())
        if p is None:
            return None, None
        return p, n if n.dot(Vector(direcao)) < 0 else -n

    def linha(self, bm, pontos, lado, larg=.007, altura=.0012, mi=0, direcao=None):
        """Fita projetada. pontos (y, z) vistos do lado (+1 direita, -1 esquerda) ou, com direcao, pontos 3D."""
        densos = []
        for a, b in zip(pontos, pontos[1:]):
            n = max(1, int((Vector(b) - Vector(a)).length / .06))
            densos += [Vector(a).lerp(Vector(b), i / n) for i in range(n)]
        densos.append(Vector(pontos[-1]))
        hits = []
        for p in densos:
            o, d = ((lado * 3, p[0], p[1]), (-lado, 0, 0)) if direcao is None else (Vector(p) - Vector(direcao) * 3, direcao)
            h, n = self.raio(o, d)
            if h:
                hits.append((h, n))
        ant = None
        for i, (h, n) in enumerate(hits):
            t = (hits[min(i + 1, len(hits) - 1)][0] - hits[max(i - 1, 0)][0]).normalized()
            s = t.cross(n).normalized() * larg / 2
            par = (bm.verts.new(h + n * altura - s), bm.verts.new(h + n * altura + s))
            if ant:
                f = bm.faces.new((ant[0], ant[1], par[1], par[0]))
                f.material_index = mi
                f.normal_update()
                if f.normal.dot(n) < 0:
                    f.normal_flip()
            ant = par

    def remendo(self, bm, cantos, direcao, origem=(0, 0, 0), afasta=.004, mi=0, n=8, m=6, redondo=.35, borda=.012, uv=False, girado=False):
        """Peça curvada colada na lataria. cantos: 4 pontos (a, b) no plano visto da direção:
        de frente/trás (x, z); de lado (y, z); de cima (x, y). redondo 0 = retângulo, 1 = elipse."""
        d = Vector(direcao).normalized()
        eixo = max(range(3), key=lambda i: abs(d[i]))
        c = [Vector(p) for p in cantos]
        G = []
        for j in range(m + 1):
            L = []
            for i in range(n + 1):
                u, v = 2 * i / n - 1, 2 * j / m - 1
                eu, ev = u * math.sqrt(1 - v * v / 2), v * math.sqrt(1 - u * u / 2)
                u, v = mistura(u, eu, redondo), mistura(v, ev, redondo)
                s, t = (u + 1) / 2, (v + 1) / 2
                q = c[0].lerp(c[1], s).lerp(c[3].lerp(c[2], s), t)
                p = [0, 0, 0]
                outros = [k for k in range(3) if k != eixo]
                p[outros[0]], p[outros[1]] = q
                o = Vector(p) - d * 4
                h, nn = self.raio(o, d)
                if h is None:
                    h, nn = (L[-1][0], L[-1][1]) if L else (G[-1][i][0], G[-1][i][1]) if G else (Vector(p), -d)
                L.append((h, nn, (s, t)))
            G.append(L)
        V = [[bm.verts.new(h + nn * afasta) for h, nn, _ in L] for L in G]
        lay = bm.loops.layers.uv.verify() if uv else None
        feitas = []
        def face(vs, uvs=None):
            vs2 = list(dict.fromkeys(vs))
            if len(vs2) < 3:
                return
            f = bm.faces.new(vs2)
            f.material_index = mi
            f.normal_update()
            feitas.append(f)
            if lay and uvs and len(vs2) == 4:
                for l, w in zip(f.loops, uvs):
                    l[lay].uv = (1 - w[0], 1 - w[1]) if girado else w
            return f
        for j in range(m):
            for i in range(n):
                ids = ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i))
                f = face([V[a][b] for a, b in ids], [G[a][b][2] for a, b in ids])
                if f and f.normal.dot(d) > 0:
                    f.normal_flip()
        if borda:
            cont = [(0, i) for i in range(n)] + [(j, n) for j in range(m)] + [(m, i) for i in range(n, 0, -1)] + [(j, 0) for j in range(m, 0, -1)]
            centro = sum((v.co for L in V for v in L), Vector()) / ((n + 1) * (m + 1))
            baixo = [bm.verts.new(V[j][i].co - G[j][i][1] * borda) for j, i in cont]
            for k in range(len(cont)):
                q = (k + 1) % len(cont)
                f = face([V[cont[k][0]][cont[k][1]], V[cont[q][0]][cont[q][1]], baixo[q], baixo[k]])
                if f and f.normal.dot(f.calc_center_median() - centro) < 0:
                    f.normal_flip()
        return feitas


def boleano(alvo, cortador, op="DIFFERENCE"):
    m = alvo.modifiers.new("b", "BOOLEAN")
    m.object = cortador
    m.operation = op
    m.solver = "EXACT"
    m.material_mode = "TRANSFER"
    bpy.context.view_layer.objects.active = alvo
    bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cortador)


class Liso:
    """Guarda as normais da lataria inteira para devolvê-las depois dos recortes: sem isso o corte da roda mancha o brilho."""
    def __init__(s, o):
        me = o.data
        me.calc_loop_triangles()
        s.tris = [tuple(t.vertices) for t in me.loop_triangles]
        s.lisos = [tuple(me.corner_normals[i].vector.copy() for i in t.loops) for t in me.loop_triangles]
        s.vs = [v.co.copy() for v in me.vertices]
        s.arv = BVHTree.FromPolygons(s.vs, s.tris)

    def aplicar(s, o):
        from mathutils.interpolate import poly_3d_calc
        me = o.data
        ns = [c.vector.copy() for c in me.corner_normals]
        for p in me.polygons:
            _, n, i, d = s.arv.find_nearest(p.center)
            if d > .003 or n.dot(p.normal) < .9:
                continue
            for k in p.loop_indices:
                co = me.vertices[me.loops[k].vertex_index].co
                q = co.lerp(p.center, .02)
                h, _, i, _ = s.arv.find_nearest(q)
                w = poly_3d_calc([s.vs[a] for a in s.tris[i]], h)
                ns[k] = sum((a * b for a, b in zip(s.lisos[i], w)), Vector()).normalized()
        me.normals_split_custom_set(ns)


def triangulos():
    dg = bpy.context.evaluated_depsgraph_get()
    r = {}
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            r[o.name] = sum(len(p.vertices) - 2 for p in o.data.polygons)
    return r


def exportar(nome):
    t = triangulos()
    print("TRIANGULOS", nome, sum(t.values()), t)
    bpy.ops.export_scene.gltf(filepath=str(SAIDA / (nome + ".glb")), export_yup=True, export_animations=False, export_apply=True)


def retratar(saida, comp=4.5, altura=.8, vistas=("frente", "tras", "lado", "topo"), tam=(640, 400)):
    """Folha de conferência em D:/pmsp/capturas (só para olhar durante a modelagem)."""
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = tam
    sc.view_settings.view_transform = "Standard"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (.42, .48, .55, 1)
    l = bpy.data.lights.new("sol", "SUN")
    l.energy = 3
    lo = bpy.data.objects.new("sol", l)
    lo.rotation_euler = (.7, .25, .6)
    sc.collection.objects.link(lo)
    pl = bpy.data.meshes.new("chao")
    pl.from_pydata([(-30, -30, 0), (30, -30, 0), (30, 30, 0), (-30, 30, 0)], [], [(0, 1, 2, 3)])
    po = bpy.data.objects.new("chao", pl)
    g = bpy.data.materials.new("chao")
    g.use_nodes = True
    g.node_tree.nodes[0].inputs[0].default_value = (.12, .12, .125, 1)
    pl.materials.append(g)
    sc.collection.objects.link(po)
    c = bpy.data.cameras.new("c")
    c.lens = 60
    co = bpy.data.objects.new("c", c)
    sc.collection.objects.link(co)
    sc.camera = co
    k = comp / 4.5
    pos = {"frente": (4.6 * k, 6.6 * k, 2.0 * k), "tras": (-4.8 * k, -6.4 * k, 2.3 * k), "lado": (8.6 * k, 0, 1.0 * k), "topo": (2.5 * k, 2.0 * k, 7.5 * k),
           "cara": (.9 * k, 5.6 * k, 1.0 * k)}
    arqs = []
    for v in vistas:
        co.location = pos[v]
        co.rotation_euler = (Vector((0, 0, altura)) - co.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = f"{saida}_{v}.png"
        bpy.ops.render.render(write_still=True)
        arqs.append(sc.render.filepath)
    # Junta tudo numa imagem só.
    import numpy as np
    ims = []
    for a in arqs:
        im = bpy.data.images.load(a)
        p = np.empty(tam[0] * tam[1] * 4, dtype=np.float32)
        im.pixels.foreach_get(p)
        ims.append(p.reshape(tam[1], tam[0], 4))
        pathlib.Path(a).unlink()
    while len(ims) % 2:
        ims.append(np.zeros_like(ims[0]))
    linhas = [np.concatenate(ims[i:i + 2], axis=1) for i in range(0, len(ims), 2)]
    tudo = np.concatenate(linhas[::-1], axis=0)
    f = bpy.data.images.new("folha", tudo.shape[1], tudo.shape[0])
    f.pixels.foreach_set(tudo.ravel())
    f.filepath_raw = f"{saida}.png"
    f.file_format = "PNG"
    f.save()
