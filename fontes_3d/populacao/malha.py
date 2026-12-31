"""Ferramentas de modelagem dos civis: lofts, união por voxel, cortes, pesos copiados do policial, sombra de contato."""
import bpy, bmesh, math, random
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree

IDX = {n: i for i, n in enumerate(["pele", "cabelo", "olho", "iris", "pupila", "labio", "boca", "cima", "baixo", "calcado",
                                   "sola", "extra", "detalhe", "metal", "refletivo", "branco"])}
# A farda tem tabela própria (jogo/populacao/farda.gdshader).
IDX.update({n: i for i, n in enumerate(["pm_pele", "pm_camisa", "pm_calca", "pm_colete", "pm_cadarco", "pm_polimero", "pm_couro", "pm_sola", "pm_dourado",
                                        "pm_TxFrente", "pm_TxCostas", "pm_TxNome", "pm_BandeiraSP", "pm_LogoPMESP"])})


def novo(nome, verts, faces, cor="pele"):
    me = bpy.data.meshes.new(nome)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    o = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(o)
    pintar(o, cor)
    return o


def pintar(o, cor, teste=None):
    at = o.data.attributes.get("idx") or o.data.attributes.new("idx", "INT", "FACE")
    for p in o.data.polygons:
        if teste is None or teste(p.center, p.normal):
            at.data[p.index].value = IDX[cor]
    return o


def anel(c, rx, ry, eixo=(0, 0, 1), n=24, p=2.0, ry2=None, ref=(1, 0, 0)):
    """Superelipse; ry = para a frente (-Y), ry2 = para trás."""
    e = Vector(eixo).normalized(); u = Vector(ref); u = (u - e * u.dot(e)).normalized(); v = e.cross(u)
    r = []
    for k in range(n):
        a = math.tau * k / n
        ca, sa = math.cos(a), math.sin(a)
        x = abs(ca) ** (2 / p) * (1 if ca >= 0 else -1); y = abs(sa) ** (2 / p) * (1 if sa >= 0 else -1)
        ryy = ry if (v * y).y <= 0 or ry2 is None else ry2
        r.append(Vector(c) + u * x * rx + v * y * ryy)
    return r


def loft(aneis, cor="cima", tampas=True, nome="loft"):
    n = len(aneis[0]); vs = [p for a in aneis for p in a]; fs = []
    for i in range(len(aneis) - 1):
        for k in range(n):
            a, b = i * n + k, i * n + (k + 1) % n
            fs.append((a, b, b + n, a + n))
    if tampas:
        fs.append(tuple(reversed(range(n)))); fs.append(tuple((len(aneis) - 1) * n + k for k in range(n)))
    o = novo(nome, vs, fs, cor)
    normais(o)
    return o


def tubo(pts, raios, cor="cima", n=14, achata=1.0, ref=(1, 0, 0)):
    pts = [Vector(p) for p in pts]; an = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)])
        an.append(anel(p, raios[i], raios[i] * achata, d, n, ref=ref))
    return loft(an, cor)


def bola(c, r, cor="pele", esc=(1, 1, 1), seg=16):
    bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=seg // 2 + 2, radius=r)
    for v in bm.verts: v.co = Vector((v.co.x * esc[0], v.co.y * esc[1], v.co.z * esc[2])) + Vector(c)
    me = bpy.data.meshes.new("bola"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("bola", me); bpy.context.scene.collection.objects.link(o)
    return pintar(o, cor)


def normais(o):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()


def ativar(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o


def juntar(objs, nome="junto"):
    objs = [o for o in objs if o]
    if len(objs) > 1:
        with bpy.context.temp_override(active_object=objs[0], object=objs[0], selected_objects=objs, selected_editable_objects=objs):
            bpy.ops.object.join()
    objs[0].name = nome
    return objs[0]


def mod(o, tipo, **k):
    m = o.modifiers.new("m", tipo)
    for a, b in k.items(): setattr(m, a, b)
    ativar(o); bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def reduzir(o, alvo, simetria=False):
    t = tris(o)
    if t > alvo:
        mod(o, 'DECIMATE', ratio=alvo / t, use_symmetry=simetria, symmetry_axis='X')
    return o


def fundir(objs, voxel=0.009, suave=5, cor="cima", nome="roupa"):
    """União orgânica: vira uma pele só, sem costura entre manga e tronco."""
    o = juntar(objs, nome)
    mod(o, 'REMESH', mode='VOXEL', voxel_size=voxel, adaptivity=0.0)
    if suave: mod(o, 'SMOOTH', factor=0.5, iterations=suave)
    at = o.data.attributes.get("idx")
    if at: o.data.attributes.remove(at)
    return pintar(o, cor)


def dobras(o, forca, regiao=None, freq=(9, 9, 26), semente=0):
    """Pregas de tecido: ruído achatado na vertical, empurrando pela normal."""
    ns = [v.normal.copy() for v in o.data.vertices]
    for v, n in zip(o.data.vertices, ns):
        f = regiao(v.co) if regiao else 1.0
        if f > 0:
            p = Vector((v.co.x * freq[0] + semente, v.co.y * freq[1], v.co.z * freq[2] + v.co.x * 14))
            v.co += n * forca * f * noise.noise(p) * 1.6
    return o


def cortar(o, ponto, normal, filtro=None, borda=0.008):
    """Corta e joga fora o lado da normal; dobra a barra para dentro para o tecido ter espessura."""
    bm = bmesh.new(); bm.from_mesh(o.data)
    fs = [f for f in bm.faces if filtro is None or filtro(f.calc_center_median())]
    geo = list({v for f in fs for v in f.verts}) + list({e for f in fs for e in f.edges}) + fs
    r = bmesh.ops.bisect_plane(bm, geom=geo, plane_co=ponto, plane_no=normal, clear_outer=True)
    es = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge) and e.is_boundary]
    if borda and es:
        nn = Vector(normal).normalized()
        c = sum((v.co for e in es for v in e.verts), Vector()) / (2 * len(es))
        ex = bmesh.ops.extrude_edge_only(bm, edges=es)
        vs = [v for v in ex['geom'] if isinstance(v, bmesh.types.BMVert)]
        for v in vs:
            d = (c - v.co); d -= nn * d.dot(nn)
            v.co += d.normalized() * borda * 0.7 - nn * borda
    bm.to_mesh(o.data); bm.free()
    return o


def arvore(objs):
    vs, fs = [], []
    for o in objs:
        b = len(vs); vs += [v.co.copy() for v in o.data.vertices]
        fs += [tuple(b + i for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(vs, fs)


def placa(alvo, contorno, cor, desloc=0.003, frente=True, passo=0.02, esp=0.0):
    """Recorte de tecido aplicado sobre a roupa: contorno em XZ projetado na superfície."""
    bm = bmesh.new()
    y0 = -1.0 if frente else 1.0
    vs = [bm.verts.new((x, y0, z)) for x, z in contorno]
    f = bm.faces.new(vs); f.normal_update()
    if (f.normal.y > 0) == frente: f.normal_flip()
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    xs = [c[0] for c in contorno]; zs = [c[1] for c in contorno]
    for eixo, a, b in ((0, min(xs), max(xs)), (2, min(zs), max(zs))):
        k = math.floor(a / passo) + 1
        while k * passo < b - 1e-6:
            p = [0, y0, 0]; p[eixo] = k * passo; nn = [0, 0, 0]; nn[eixo] = 1
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=p, plane_no=nn)
            k += 1
    t = arvore([alvo]); d = Vector((0, 1 if frente else -1, 0))
    for v in bm.verts:
        h = t.ray_cast(v.co, d)
        if h[0] is not None: v.co = h[0] - d * desloc
        else:
            q = t.find_nearest((v.co.x, -0.12 if frente else 0.12, v.co.z)); v.co = q[0] - d * desloc
    if esp:
        bordas = [e for e in bm.edges if e.is_boundary]
        ex = bmesh.ops.extrude_edge_only(bm, edges=bordas)
        for v in ex['geom']:
            if isinstance(v, bmesh.types.BMVert): v.co += d * esp
    me = bpy.data.meshes.new("placa"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("placa", me); bpy.context.scene.collection.objects.link(o)
    return pintar(o, cor)


class Pesos:
    """Copia os pesos de osso do policial para qualquer malha, pela face mais próxima."""
    def __init__(self, doadores, nomes):
        self.v, self.f, self.w = [], [], []
        for o in doadores:
            b = len(self.v); g = {x.index: x.name for x in o.vertex_groups}
            self.v += [v.co.copy() for v in o.data.vertices]
            self.w += [{g[x.group]: x.weight for x in v.groups if x.weight > 1e-4 and g[x.group] in nomes} for v in o.data.vertices]
            self.f += [tuple(b + i for i in p.vertices) for p in o.data.polygons]
        self.t = BVHTree.FromPolygons(self.v, self.f)

    def em(self, co):
        _, _, i, _ = self.t.find_nearest(co)
        s = {}; tot = 0
        for k in self.f[i]:
            q = 1 / ((self.v[k] - co).length + 1e-4); tot += q
            for n, w in self.w[k].items(): s[n] = s.get(n, 0) + w * q
        return {n: w / tot for n, w in s.items()}


def aplicar_pesos(o, fn, suave=2):
    ps = [fn(v.co) for v in o.data.vertices]
    viz = [[] for _ in ps]
    for e in o.data.edges: viz[e.vertices[0]].append(e.vertices[1]); viz[e.vertices[1]].append(e.vertices[0])
    for _ in range(suave):
        nv = []
        for i, p in enumerate(ps):
            if not viz[i]: nv.append(p); continue
            s = {k: w * 0.5 for k, w in p.items()}
            for j in viz[i]:
                for k, w in ps[j].items(): s[k] = s.get(k, 0) + 0.5 * w / len(viz[i])
            nv.append(s)
        ps = nv
    o.vertex_groups.clear(); g = {}
    for i, p in enumerate(ps):
        m = sorted(p.items(), key=lambda x: -x[1])[:4]; t = sum(w for _, w in m) or 1
        for k, w in m:
            if w / t < 0.01: continue
            if k not in g: g[k] = o.vertex_groups.new(name=k)
            g[k].add([i], w / t, 'REPLACE')
    return o


def acabar(o, contra=None, raios=14, alcance=0.22, manter_uv=False):
    """Normais suaves, UV = posição em repouso (para estampas) e cor de vértice: R = índice, G = sombra de contato."""
    ativar(o); bpy.ops.object.shade_smooth()
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)
    me = o.data
    me.set_sharp_from_angle(angle=math.radians(48))
    t = arvore([o] + (contra or [])); rnd = random.Random(1); dirs = []
    while len(dirs) < raios:
        d = Vector([rnd.uniform(-1, 1) for _ in range(3)])
        if 0.1 < d.length < 1: dirs.append(d.normalized())
    ao = []
    for v in me.vertices:
        n = v.normal; q = 0; tot = 0
        for d in dirs:
            if d.dot(n) < 0: d = -d
            w = d.dot(n); tot += w
            h = t.ray_cast(v.co + n * 0.004 + d * 0.003, d, alcance)
            if h[0] is not None: q += w * (1 - h[3] / alcance)
        ao.append(max(0.0, 1 - q / max(tot, 1e-6)))
    idx = [x.value for x in me.attributes["idx"].data]
    while me.color_attributes: me.color_attributes.remove(me.color_attributes[0])
    c = me.color_attributes.new("Cor", 'FLOAT_COLOR', 'CORNER')
    if not manter_uv:
        while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
        uv = me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        for l in p.loop_indices:
            vi = me.loops[l].vertex_index; co = me.vertices[vi].co
            c.data[l].color = ((idx[p.index] * 16 + 8) / 255, ao[vi], 1 if co.y < 0 else 0, 1)
            if not manter_uv: uv.data[l].uv = (co.x + 0.5, co.z / 2)
    me.color_attributes.active_color = c
    me.materials.clear(); me.materials.append(bpy.data.materials.get("Pessoa") or bpy.data.materials.new("Pessoa"))
    me.attributes.remove(me.attributes["idx"])
    return o
