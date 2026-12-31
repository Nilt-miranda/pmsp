"""Gera jogador/modelos/corpo.glb a partir do policial.glb: mesmo esqueleto, malhas separadas para trocar roupa e esconder a cabeça na 1ª pessoa.
Malhas: Cabeca, Bone, Bracos (com formas FecharE/FecharD), Farda, HTColete, HT (na mão), Camiseta, Jeans, Tenis.
python ferramentas/jogo.py blender fontes_3d/jogador/corpo.py [fotos]"""
import bpy, bmesh, math, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

SAIDA = 'D:/pmsp/jogo/jogador/modelos/corpo.glb'
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='D:/pmsp/jogo/jogador/modelos/policial.glb', bone_heuristic='BLENDER')
arm = bpy.data.objects['PolicialPM']; base = bpy.data.objects['Corpo']; bpy.data.objects.remove(bpy.data.objects['Icosphere'])
arm.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
H = {b.name: b.matrix_local.to_translation() for b in arm.data.bones}
col = bpy.context.scene.collection
def suave(a, b, x):
    t = max(0, min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t)

mats = [m.name for m in base.data.materials]
def ilhas(bm):
    vis = set(); out = []
    for f in bm.faces:
        if f in vis: continue
        pilha = [f]; vis.add(f); il = []
        while pilha:
            g = pilha.pop(); il.append(g)
            for v in g.verts:
                for h in v.link_faces:
                    if h not in vis: vis.add(h); pilha.append(h)
        out.append(il)
    return out

# costura vértices duplicados (o glTF separa por normal/UV), mantendo o sombreado liso
bm = bmesh.new(); bm.from_mesh(base.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
grupo = bm.faces.layers.int.new('grupo')
NOMES = ['Cabeca', 'Bone', 'Bracos', 'Farda', 'HTColete']
for il in ilhas(bm):
    c = Vector(); n = 0
    for f in il:
        for v in f.verts: c += v.co; n += 1
    c /= n; m = mats[il[0].material_index]; xs = [v.co.x for f in il for v in f.verts]
    if m in ('Calca', 'Dourado') and c.z > 1.65: g = 1
    elif m == 'Pele' and c.z < 1.4: g = 2
    elif m == 'Polimero' and c.x > .30: g = 2  # relógio
    elif m == 'Polimero' and min(xs) > .08 and c.z > 1.3: g = 4  # HT do colete
    elif c.z > 1.55: g = 0
    else: g = 3
    for f in il: f[grupo] = g
bm.to_mesh(base.data); bm.free()

def peca(nome, filtro):
    """Cópia do corpo só com as faces de `filtro`, e só com os materiais usados."""
    o = base.copy(); o.data = base.data.copy(); o.name = o.data.name = nome; col.objects.link(o)
    b = bmesh.new(); b.from_mesh(o.data); gl = b.faces.layers.int['grupo']
    bmesh.ops.delete(b, geom=[f for f in b.faces if not filtro(f, gl)], context='FACES')
    b.to_mesh(o.data); b.free(); limpar(o); return o
def limpar(o):
    me = o.data; us = sorted({p.material_index for p in me.polygons}); ms = [me.materials[i] for i in us]
    idx = [us.index(p.material_index) for p in me.polygons]
    me.materials.clear()
    for m in ms: me.materials.append(m)
    me.polygons.foreach_set('material_index', idx)
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    if 'grupo' in me.attributes: me.attributes.remove(me.attributes['grupo'])
def mat(nome, cor, asp=.85):
    m = bpy.data.materials.new(nome); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*[((int(cor[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (1, 3, 5)], 1); b.inputs['Roughness'].default_value = asp
    return m

P = {n: peca(n, lambda f, gl, i=i: f[gl] == i) for i, n in enumerate(NOMES)}
CAM, CAL, COU, SOL = (mats.index(x) for x in ('Camisa', 'Calca', 'Couro', 'Sola'))

def abrir_axila(b, zt=1.33, material=0):
    """A camisa vem com manga e tronco colados até a barra da manga. Corta os dois ali e fecha cada lado, para a manga ir com o braço.
    Marca os vértices em 'lado': 1 = tronco, 2 = manga (só abaixo de zt)."""
    marca = b.verts.layers.int.new('lado')
    for s in (1, -1):
        no = Vector((s * .991, 0, .131)); co = Vector((s * .1925, 0, 1.20))
        perto = [f for f in b.faces if f.material_index == material and all(.12 < v.co.x * s < .28 and v.co.z < 1.42 for v in f.verts)]
        geo = perto + list({e for f in perto for e in f.edges}) + list({v for f in perto for v in f.verts})
        r = bmesh.ops.bisect_plane(b, geom=geo, plane_co=co, plane_no=no, dist=1e-5)
        corte = [e for e in r['geom_cut'] if isinstance(e, bmesh.types.BMEdge) and all(v.co.z < zt for v in e.verts)]
        bmesh.ops.split_edges(b, edges=corte)
        soltas = [e for e in b.edges if e.is_boundary and e.link_faces[0].material_index == material and all(abs((v.co - co).dot(no)) < 2e-5 and v.co.z < zt for v in e.verts)]
        for lado in (1, 2):
            meu = [e for e in soltas if ((e.link_faces[0].calc_center_median() - co).dot(no) > 0) == (lado == 2)]
            vs = {v for e in meu for v in e.verts}
            graus = {v: sum(e in meu for e in v.link_edges) for v in vs}; pt = [v for v, n in graus.items() if n == 1]
            # tampa em leque
            m = b.verts.new(sum((v.co for v in vs), Vector()) / len(vs)); b.verts.ensure_lookup_table()
            novas = [b.faces.new((*e.verts, m)) for e in meu]
            if len(pt) == 2: novas.append(b.faces.new((*pt, m)))
            for f in novas: f.smooth = True; f.material_index = material
        for v in b.verts:
            if 1.10 < v.co.z < zt + .03 and .12 < v.co.x * s < .34:  # abaixo disso já é o lado do quadril
                d = (v.co - co).dot(no)
                if abs(d) < 2e-5: d = sum((f.calc_center_median() - co).dot(no) for f in v.link_faces)
                v[marca] = 2 if d > 0 else 1
    bmesh.ops.recalc_face_normals(b, faces=[f for f in b.faces if f.material_index == material])

def aneis_em(b, alturas, filtro=lambda f: True, no=Vector((0, 0, 1)), co=Vector()):
    """Corta anéis na malha: sem eles os triângulos compridos não dobram junto com o corpo e sujam a sombra."""
    for z in alturas:
        fs = [f for f in b.faces if filtro(f) and min((v.co - co).dot(no) for v in f.verts) < z < max((v.co - co).dot(no) for v in f.verts)]
        bmesh.ops.bisect_plane(b, geom=fs + list({e for f in fs for e in f.edges}) + list({v for f in fs for v in f.verts}), plane_co=co + no * z, plane_no=no, dist=1e-5)

def soltar_manga(o):
    """Tira o peso do braço das partes da camisa que são tronco: sem isso o pano estica quando o braço sobe."""
    me = o.data; gi = {g.index: g.name for g in o.vertex_groups}; peito = o.vertex_groups['Chest'].index; esp = o.vertex_groups['Spine'].index
    marca = me.attributes.get('lado')
    alvo = {v for p in me.polygons if me.materials[p.material_index].name.startswith(('Camisa', 'Camiseta')) for v in p.vertices}
    for vi in alvo:
        v = me.vertices[vi]; z = v.co.z; xa = .182 + (.115 - .182) * suave(1.24, 1.44, z)
        k = suave(xa, xa + .055, abs(v.co.x)); tira = 0
        lado = marca.data[vi].value if marca else 0
        if lado:  # separados: manga inteira no braço, tronco inteiro no peito; mistura só perto do ombro
            a = sum(g.weight for g in v.groups if 'Arm' in gi[g.group]); baixo = suave(1.37, 1.30, z)
            novo = a * k + ((1 if lado == 2 else 0) - a * k) * baixo
            for g in v.groups: g.weight = 0
            t = suave(1.15, 1.25, z)
            for ind, w in ((o.vertex_groups[('Left' if v.co.x > 0 else 'Right') + 'UpperArm'].index, novo), (peito, (1 - novo) * t), (esp, (1 - novo) * (1 - t))):
                if w > 0: o.vertex_groups[ind].add([vi], w, 'REPLACE')
            continue
        for g in v.groups:
            if 'Arm' in gi[g.group]: tira += g.weight * (1 - k); g.weight *= k
        if tira > 0:
            t = suave(1.15, 1.25, z)
            for ind, w in ((peito, tira * t), (esp, tira * (1 - t))):
                if w > 0: o.vertex_groups[ind].add([vi], w, 'ADD')
    if marca: me.attributes.remove(marca)

# ---------- roupa civil ----------
cam = peca('Camiseta', lambda f, gl: f[gl] == 3 and f.material_index == CAM)
b = bmesh.new(); b.from_mesh(cam.data); il = ilhas(b)
gola = [i for i in il if min(v.co.z for f in i for v in f.verts) > 1.44]
bmesh.ops.delete(b, geom=[f for i in gola for f in i], context='FACES')
b.faces.ensure_lookup_table(); abrir_axila(b, material=b.faces[0].material_index)
# calça: só a peça principal, sem bolsos cargo
jeans = peca('Jeans', lambda f, gl: f[gl] == 3 and f.material_index == CAL)
bj = bmesh.new(); bj.from_mesh(jeans.data); il = sorted(ilhas(bj), key=len)
bmesh.ops.delete(bj, geom=[f for i in il[:-1] for f in i], context='FACES')
bmesh.ops.holes_fill(bj, edges=[e for e in bj.edges if e.is_boundary], sides=12); bmesh.ops.recalc_face_normals(bj, faces=bj.faces)
t0 = BVHTree.FromBMesh(bj)
def raio_perna(s, d, z):
    e = Vector((s * .108, 0, z)); h = t0.ray_cast(e + d * .4, -d)[0]
    return (h - e).length if h else .09
for v in bj.verts:  # alisa o volume dos bolsos: raio da perna interpolado entre acima e abaixo deles
    if .50 < v.co.z < .86:
        s = math.copysign(1, v.co.x); e = Vector((s * .108, 0, v.co.z)); d = v.co - e; r = d.length; d.normalize()
        if d.x * s < .15: continue
        k = (v.co.z - .50) / .36; alvo = raio_perna(s, d, .50) * (1 - k) + raio_perna(s, d, .86) * k
        v.co = e + d * (r + (alvo - r) * suave(.15, .45, d.x * s))
for v in bj.verts:  # barra até o tênis
    if v.co.z < .38: v.co.z = .075 + (v.co.z - .228) * (.38 - .075) / (.38 - .228)
bj.normal_update(); tree = BVHTree.FromBMesh(bj)
# barra da camiseta por cima da calça
bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(0, 0, 1.012), plane_no=(0, 0, 1), clear_inner=True)
bmesh.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary and e.verts[0].co.z > 1.02], sides=12)
ZB, Z0, Z1 = .885, min(v.co.z for v in b.verts), 1.10
for v in b.verts:
    if v.co.z < Z1 and abs(v.co.x) < .23:
        v.co.z = ZB + (v.co.z - Z0) * (Z1 - ZB) / (Z1 - Z0)
def afastar():
    """Empurra a barra da camiseta para fora da calça."""
    for v in b.verts:
        if v.co.z < 1.08 and abs(v.co.x) < .23:
            o = Vector((0, .01, v.co.z)); d = v.co - o; r = d.length; d.normalize()
            h = tree.ray_cast(o + d * .6, -d)[0]
            folga = .014 + .010 * suave(1.02, .885, v.co.z)
            if h: v.co = o + d * max(r, (h - o).length + folga)
afastar()
for _ in range(6): bmesh.ops.smooth_vert(b, verts=[v for v in b.verts if v.co.z < 1.06 and abs(v.co.x) < .23], factor=.5, use_axis_x=True, use_axis_y=True, use_axis_z=False)
afastar()
aneis_em(b, (.895, .91, .93, .955, .98, 1.01), lambda f: all(abs(v.co.x) < .23 for v in f.verts)); afastar()
bainha = [e for e in b.edges if e.is_boundary and e.verts[0].co.z < 1.0]
r = bmesh.ops.extrude_edge_only(b, edges=bainha)
for v in [g for g in r['geom'] if isinstance(g, bmesh.types.BMVert)]:
    d = Vector((v.co.x, v.co.y - .01, 0)).normalized(); v.co += -d * .014 + Vector((0, 0, .006))
bmesh.ops.split_edges(b, edges=[e for e in bainha if e.is_valid])  # quina viva: a sombra do forro não sobe pelo pano
bmesh.ops.delete(bj, geom=[f for f in bj.faces if min(v.co.z for v in f.verts) > .925], context='FACES')  # calça que o pano sempre esconde
b.to_mesh(cam.data); bj.to_mesh(jeans.data); b.free(); bj.free()
mc = mat('Camiseta', '#5E2A2C', .95); mj = mat('Jeans', '#2C3A52', .9)
for o, m in ((cam, mc), (jeans, mj)):
    o.data.materials.clear(); o.data.materials.append(m); n = len(o.data.polygons)
    o.data.polygons.foreach_set('material_index', [0] * n); o.data.polygons.foreach_set('use_smooth', [True] * n)
# pesos da barra: a parte abaixo da cintura acompanha o quadril
vq = cam.vertex_groups['Hips'].index
for v in cam.data.vertices:
    if abs(v.co.x) < .23 and v.co.z < 1.06:
        k = suave(1.06, .98, v.co.z)
        for g in v.groups: g.weight *= (1 - k)
        cam.vertex_groups[vq].add([v.index], k, 'ADD')
# perto da barra o pano usa os pesos da calça que está embaixo: a coxa sobe e leva a barra junto
bj = bmesh.new(); bj.from_mesh(jeans.data); bj.faces.ensure_lookup_table(); tree = BVHTree.FromBMesh(bj); dl = bj.verts.layers.deform.active
for v in cam.data.vertices:
    k = suave(1.03, .93, v.co.z) if abs(v.co.x) < .23 else 0
    if k <= 0: continue
    pt, _, i, _ = tree.find_nearest(v.co); soma = {}; ps = [(1 / ((w.co - pt).length + 1e-4), w) for w in bj.faces[i].verts]; tot = sum(q for q, w in ps)
    for q, w in ps:
        for g, x in w[dl].items(): soma[g] = soma.get(g, 0) + x * q / tot
    for g in v.groups: g.weight *= 1 - k
    for g, x in soma.items():
        if x > .001: cam.vertex_groups[jeans.vertex_groups[g].name].add([v.index], x * k, 'ADD')
bj.free()
# espalha os pesos entre vizinhos, para o pano esticar em curva entre uma coxa e outra em vez de rasgar no lado do quadril.
# Vértices no mesmo lugar (quina da barra) contam como um só.
def lugar(v): return tuple(round(c, 4) for c in v.co)
pes = {}; viz = {}
for v in cam.data.vertices:
    if v.co.z < 1.10 and abs(v.co.x) < .23: pes[lugar(v)] = {g.group: g.weight for g in v.groups if g.weight > 0}
for e in cam.data.edges:
    a, c = (lugar(cam.data.vertices[i]) for i in e.vertices)
    if a != c and a in pes and c in pes: viz.setdefault(a, set()).add(c); viz.setdefault(c, set()).add(a)
for _ in range(10):
    novo = {}
    for a, w in pes.items():
        if a[2] > 1.07 or a not in viz: novo[a] = w; continue
        m = {g: x * .5 for g, x in w.items()}; ds = [(1 / (Vector(a) - Vector(c)).length, c) for c in viz[a]]; tot = sum(d for d, c in ds)
        for d, c in ds:
            for g, x in pes[c].items(): m[g] = m.get(g, 0) + .5 * x * d / tot
        novo[a] = m
    pes = novo
for v in cam.data.vertices:
    w = pes.get(lugar(v))
    if w and v.co.z <= 1.07:
        for g in v.groups: g.weight = 0
        for g, x in sorted(w.items(), key=lambda q: -q[1])[:4]: cam.vertex_groups[g].add([v.index], x, 'REPLACE')
# tênis: aproveita a bota abaixo do tornozelo
ten = peca('Tenis', lambda f, gl: f[gl] == 3 and (f.material_index == SOL or f.material_index == COU and max(v.co.z for v in f.verts) < .15))
b = bmesh.new(); b.from_mesh(ten.data)
for v in b.verts:
    if v.co.z < .03:
        v.co.x += math.copysign(.004, v.co.x - math.copysign(.12, v.co.x)); v.co.z = max(0, v.co.z)
b.to_mesh(ten.data); b.free()
nomes_t = [m.name for m in ten.data.materials]; idx = [p.material_index for p in ten.data.polygons]; ten.data.materials.clear()
for n in nomes_t: ten.data.materials.append(mat('TenisSola', '#D9D6CE', .7) if n == 'Sola' else mat('TenisCouro', '#3A3D42', .75))
ten.data.polygons.foreach_set('material_index', idx)
b = bmesh.new(); b.from_mesh(P['Farda'].data)
abrir_axila(b, material=[m.name for m in P['Farda'].data.materials].index('Camisa')); b.to_mesh(P['Farda'].data); b.free()
for o in (cam, P['Farda']): soltar_manga(o)

# gola careca: anel que acompanha a camiseta em volta do pescoço
def arvore(o):
    """superfície em repouso (FromObject pegaria o corpo na pose que veio no arquivo)"""
    m = bmesh.new(); m.from_mesh(o.data); t = BVHTree.FromBMesh(m); m.free(); return t
tc = arvore(cam)
tp = arvore(P['Cabeca']); n_pano = [(v.co.copy(), v.normal.copy()) for v in cam.data.vertices if v.co.z > 1.36 and abs(v.co.x) < .2]
b = bmesh.new(); N, K = 32, 8; aneis = []
for i in range(N):
    a = 2 * math.pi * i / N; d = Vector((math.sin(a), -math.cos(a), 0))
    q = Vector((d.x * .073, .018 + d.y * .070, 0)); h = tc.ray_cast(Vector((q.x, q.y, 1.7)), Vector((0, 0, -1)))[0]
    q.z = h.z if h and h.z > 1.42 else 0; aneis.append(q)
# altura = plano suave (média + inclinação frente/trás), para tampar o recorte da nuca
am = [(math.cos(2 * math.pi * i / N), q.z) for i, q in enumerate(aneis) if q.z]
mc_, mz = sum(c for c, z in am) / len(am), sum(z for c, z in am) / len(am)
inc = min(-.008, sum((c - mc_) * (z - mz) for c, z in am) / sum((c - mc_) ** 2 for c, z in am)); md = mz - inc * mc_; print('gola', md, inc)
for i in range(N): aneis[i].z = md + inc * math.cos(2 * math.pi * i / N) + .004
aba = []
for i, q in enumerate(aneis):
    a = 2 * math.pi * i / N; d = Vector((math.sin(a), -math.cos(a), 0)); l = []
    for k in range(5):
        w = q + d * (.004 + .011 * k); h = tc.ray_cast(Vector((w.x, w.y, 1.7)), Vector((0, 0, -1)))[0]; zz = q.z - .003 - .0045 * k
        l.append(b.verts.new((w.x, w.y, max(zz, h.z + .0015 - (.0035 if k == 4 else 0)) if h and h.z > zz - .03 else zz)))
    # na nuca o pano cai quase reto: a aba desce colada nele, em vez de ficar no ar deixando ver a pele
    w = q + d * .048; h = tc.ray_cast(Vector((w.x, w.y, 1.7)), Vector((0, 0, -1)))[0]
    if not h or h.z < q.z - .051:
        for k in range(1, 5):
            z = q.z - .004 - .013 * k; e = Vector((0, .018, z)); rs = [(c - e).length for c in (t.ray_cast(e + d * .4, -d)[0] for t in (tc, tp)) if c]
            l[k].co = e + d * (max(rs) + (.004 if k < 4 else -.001)) if rs else l[k].co
    else:  # nos ombros e na frente a aba deita sobre o pano, sempre por fora dele: não corta a superfície em dentes
        for k in range(1, 5):
            c, n, _, _ = tc.find_nearest(l[k].co)
            if n.z < 0: n = -n
            l[k].co = l[k].co.lerp(c + n * (.0045 - .0008 * k), (.75, 1, 1, 1)[k - 1])
    aba.append(l)
for i in range(N):
    for k in range(4): b.faces.new((aba[i][k], aba[(i + 1) % N][k], aba[(i + 1) % N][k + 1], aba[i][k + 1])).smooth = True
vs = []
for i, q in enumerate(aneis):
    a = 2 * math.pi * i / N; d = Vector((math.sin(a), -math.cos(a), 0))
    vs.append([b.verts.new(q + d * math.cos(2 * math.pi * k / K) * .008 + Vector((0, 0, 1)) * math.sin(2 * math.pi * k / K) * .0055) for k in range(K)])
for i in range(N):
    for k in range(K): b.faces.new((vs[i][k], vs[i][(k + 1) % K], vs[(i + 1) % N][(k + 1) % K], vs[(i + 1) % N][k])).smooth = True
bmesh.ops.recalc_face_normals(b, faces=b.faces)
da_aba = {v for l in aba for v in l}; b.normal_update()
for f in b.faces:  # a aba é folha aberta: o lado de fora é para cima e para longe do pescoço
    if all(v in da_aba for v in f.verts):
        c = f.calc_center_median()
        if f.normal.dot(Vector((c.x, c.y - .018, 0)).normalized() + Vector((0, 0, 1))) < 0: f.normal_flip()
co_aba = [[v.co.copy() for v in l] for l in aba]
me = bpy.data.meshes.new('g'); b.to_mesh(me); b.free(); g = bpy.data.objects.new('g', me); col.objects.link(g); me.materials.append(mc)
g.vertex_groups.new(name='Chest').add(range(len(me.vertices)), 1, 'REPLACE')
bpy.ops.object.select_all(action='DESELECT'); g.select_set(True); cam.select_set(True); bpy.context.view_layer.objects.active = cam
pos_aba = {tuple(round(c, 5) for c in v): k for l in co_aba for k, v in enumerate(l)}; bpy.ops.object.join()
# a borda da aba copia a sombra do pano em volta: a emenda some
nn = []
for v in cam.data.vertices:
    n = v.normal.copy(); k = pos_aba.get(tuple(round(c, 5) for c in v.co), 0)
    if k >= 2:
        m = Vector()
        for c, q in n_pano:
            d = (c - v.co).length
            if .012 < d < .05 and (c - Vector((0, .018, c.z))).length > .115: m += q / d ** 2
        if m.length > 0: n = n.lerp(m.normalized(), (k - 1) / 3).normalized()
    nn.append(n)
cam.data.normals_split_custom_set_from_vertices(nn)

# ---------- cabelo do topo (aparece sem o boné) ----------
b = bmesh.new(); b.from_mesh(P['Cabeca'].data); ip = [m.name for m in P['Cabeca'].data.materials].index('Pele')
def linha(q):  # altura da raiz do cabelo: alta na testa, desce para trás
    return 1.752 - .055 * suave(-.075, .0, q.y) - .012 * suave(.03, .075, abs(q.x))
bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index != ip or min(v.co.z - linha(v.co) for v in f.verts) < 0 or f.calc_center_median().z < 1.68], context='FACES')
b.normal_update(); nv = {v: v.normal.copy() for v in b.verts}
for v in b.verts: v.co += nv[v] * (.0015 + .0085 * suave(0, .028, v.co.z - linha(v.co))) + Vector((0, 0, .003 * suave(1.76, 1.80, v.co.z)))
bor = [e for e in b.edges if e.is_boundary]; r = bmesh.ops.extrude_edge_only(b, edges=bor)
for v in [g for g in r['geom'] if isinstance(g, bmesh.types.BMVert)]: v.co -= (v.co - Vector((0, .01, 1.70))).normalized() * .006
ct = P['Cabeca'].copy(); ct.data = P['Cabeca'].data.copy(); ct.name = ct.data.name = 'CabeloTopo'; col.objects.link(ct); b.to_mesh(ct.data); b.free()
ct.data.materials.clear(); ct.data.materials.append(bpy.data.materials['Cabelo']); ct.data.polygons.foreach_set('material_index', [0] * len(ct.data.polygons))

# ---------- farda: tira a camisa escondida sob o colete ----------
fa = P['Farda']; ic = [m.name for m in fa.data.materials].index('Camisa')
b = bmesh.new(); b.from_mesh(fa.data)
bmesh.ops.delete(b, geom=[f for f in b.faces if f.material_index == ic and all(abs(v.co.x) < .125 and 1.13 < v.co.z < 1.36 for v in f.verts)], context='FACES')
b.to_mesh(fa.data); b.free()

# ---------- braço: some a parte que a manga esconde, e perto da barra ele se mexe igual ao pano ----------
br = P['Bracos']; b = bmesh.new(); b.from_mesh(br.data); dl = b.verts.layers.deform.active
def no_braco(q):
    """distância do ombro ao longo do braço (a barra da manga fica em .224)"""
    l = 'Left' if q.x > 0 else 'Right'; e = (H[l + 'LowerArm'] - H[l + 'UpperArm']).normalized(); return (q - H[l + 'UpperArm']).dot(e)
for s in (1, -1):  # corte reto, senão sobram dentes e se vê através da manga
    l = 'Left' if s > 0 else 'Right'; e = (H[l + 'LowerArm'] - H[l + 'UpperArm']).normalized()
    aneis_em(b, (.180, .210, .232, .255), lambda f: f.calc_center_median().x * s > 0, e, H[l + 'UpperArm'])
bmesh.ops.delete(b, geom=[f for f in b.faces if no_braco(f.calc_center_median()) < .180], context='FACES')
for v in b.verts:
    k = 1 - suave(.226, .262, no_braco(v.co))
    if k > 0:
        for g in v[dl].keys(): v[dl][g] *= 1 - k
        g = br.vertex_groups[('Left' if v.co.x > 0 else 'Right') + 'UpperArm'].index; v[dl][g] = v[dl].get(g, 0) + k
b.to_mesh(br.data); b.free()

# ---------- pescoço: a pele sob a gola fica presa ao peito, como o pano; senão ela fura a nuca quando a cabeça vai para trás ----------
ca = P['Cabeca']; vp = ca.vertex_groups['Chest'] if 'Chest' in ca.vertex_groups else ca.vertex_groups.new(name='Chest')
# na nuca há triângulos de 13 cm que iam da gola à cabeça: corta em anéis para a pele poder dobrar
b = bmesh.new(); b.from_mesh(ca.data)
aneis_em(b, (1.465, 1.49, 1.51, 1.53, 1.55), lambda f: min(v.co.z for v in f.verts) < 1.54)
b.to_mesh(ca.data); b.free()
for v in ca.data.vertices:
    k = 1 - suave(1.505, 1.56, v.co.z)
    if k > 0:
        for g in v.groups: g.weight *= 1 - k
        vp.add([v.index], k, 'ADD')

# ---------- mãos que fecham ----------
br = P['Bracos']; br.shape_key_add(name='Basis')
def eixos(lado):
    f = (H[lado + 'Hand'] - H[lado + 'LowerArm']).normalized(); n = Vector((-1 if lado == 'Left' else 1, 0, 0)); n = (n - f * n.dot(f)).normalized()
    return H[lado + 'Hand'], f, n, Vector((0, -1, 0))
def dobra(q, juntas):
    for (a0, n0, ang) in reversed(juntas):
        k = suave(a0 - .010, a0 + .012, q.x)
        if k <= 0: continue
        t = math.radians(ang) * k; dx, dn = q.x - a0, q.y - n0
        q = Vector((a0 + dx * math.cos(t) - dn * math.sin(t), n0 + dx * math.sin(t) + dn * math.cos(t), q.z))
    return q
me = br.data; viz = {i: set() for i in range(len(me.vertices))}
for e in me.edges:
    a, c = e.vertices; viz[a].add(c); viz[c].add(a)
for lado, chave in (('Left', 'FecharE'), ('Right', 'FecharD')):
    O, F, N_, T = eixos(lado); s = 1 if lado == 'Left' else -1
    loc = {v.index: Vector(((v.co - O).dot(F), (v.co - O).dot(N_), (v.co - O).dot(T))) for v in me.vertices if v.co.x * s > 0 and (v.co - O).dot(F) > .0}
    # dedos = componentes soltos depois de cortar a palma
    resto = {i for i, q in loc.items() if q.x > .098}; comps = []
    while resto:
        p = [resto.pop()]; c = set(p)
        while p:
            for w in viz[p.pop()]:
                if w in resto:
                    resto.discard(w); c.add(w); p.append(w)
        comps.append(c)
    comps = [c for c in comps if len(c) > 20]
    comps.sort(key=lambda c: -sum(loc[i].z for i in c) / len(c))
    for c in comps: print(lado, len(c), *('%s %.3f..%.3f' % (n, min(loc[i][k] for i in c), max(loc[i][k] for i in c)) for n, k in (('a', 0), ('t', 2), ('n', 1))))
    ded = {i: k for k, c in enumerate(comps) for i in c}
    kb = br.shape_key_add(name=chave); tem_polegar = len(comps) == 5
    for i, q in loc.items():
        k = ded.get(i, -1)
        if (tem_polegar and k == 0) or (k < 0 and q.z > .030 and q.x > .035):
            g = suave(.035, .075, q.x) if k < 0 else 1
            # polegar cruza por cima dos dedos fechados
            d = q - Vector((.045, .0, .034)); a = math.radians(38 * g)
            novo = Vector((.045 + d.x * math.cos(a * .5), d.y + max(d.x, 0) * math.sin(a) * .75, .034 + d.z * math.cos(a) - max(d.x, 0) * math.sin(a) * .35))
        elif q.x > .07:
            novo = dobra(q, [(.094, .004, 62), (.128, .010, 88), (.156, .016, 50)])
        else: continue
        kb.data[i].co = O + F * novo.x + N_ * novo.y + T * novo.z

# ---------- HT na mão esquerda ----------
O, F, N_, T = eixos('Left'); cen = O + F * .085 + N_ * .040
b = bmesh.new()
def caixa(c, tam, chanfro):
    vs = bmesh.ops.create_cube(b, size=1)['verts']
    for v in vs:
        q = Vector((v.co.x * tam[0], v.co.y * tam[1], v.co.z * tam[2])); v.co = c + F * q.x + N_ * q.y + T * q.z
    bmesh.ops.bevel(b, geom=list({e for v in vs for e in v.link_edges}), offset=chanfro, segments=2, affect='EDGES')
caixa(cen, (.054, .030, .115), .006); caixa(cen + N_ * .016 - F * .004 + T * .022, (.036, .004, .030), .0015)
caixa(cen + F * .017 + T * .070, (.011, .011, .03), .003); caixa(cen - F * .012 + T * .064, (.013, .013, .016), .003); caixa(cen + F * .017 + T * .130, (.008, .008, .10), .003)
bmesh.ops.recalc_face_normals(b, faces=b.faces)
me = bpy.data.meshes.new('HT'); b.to_mesh(me); b.free(); ht = bpy.data.objects.new('HT', me); col.objects.link(ht); ht.parent = arm
me.materials.append(bpy.data.materials['Polimero']); ht.vertex_groups.new(name='LeftHand').add(range(len(me.vertices)), 1, 'REPLACE'); ht.modifiers.new('a', 'ARMATURE').object = arm

bpy.data.objects.remove(base)
for o in bpy.data.objects:
    if o.type == 'MESH':
        o.data.calc_loop_triangles(); print(o.name, len(o.data.loop_triangles), 'tris', [m.name for m in o.data.materials])
arm.data.pose_position = 'REST'
if args and args[0] == 'fotos':
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading
    sh.color_type = 'MATERIAL'; sh.show_cavity = True; sh.background_type = 'VIEWPORT'; sh.background_color = (.45, .5, .55)
    for m in bpy.data.materials:
        q = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None) if m.node_tree else None
        if q:
            c = q.inputs['Base Color'].default_value; m.diffuse_color = (c[0] ** .6, c[1] ** .6, c[2] ** .6, 1)
    cd = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cd); col.objects.link(co); sc.camera = co; cd.clip_start = .01
    sc.render.resolution_x = sc.render.resolution_y = 480
    def foto(n, p, t, lens=60):
        cd.lens = lens; co.location = p; co.rotation_euler = (Vector(t) - Vector(p)).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = f'D:/pmsp/capturas/jogador/c{n}.png'; bpy.ops.render.render(write_still=True)
    for n in ('Farda', 'HTColete', 'HT', 'Bone'): bpy.data.objects[n].hide_render = True
    foto(1, (.9, -3.4, 1.2), (0, 0, .95)); foto(2, (-1, 3.4, 1.2), (0, 0, .95)); foto(3, (.4, -1.4, 1.75), (0, 0, 1.45)); foto(4, (-.5, 1.3, 1.8), (0, 0, 1.5))
    for k in br.data.shape_keys.key_blocks[1:]: k.value = 1
    bpy.data.objects['HT'].hide_render = False
    foto(5, (-1.2, -.6, .85), (-.40, 0, .85), 120); foto(6, (.4, -.4, .80), (-.40, 0, .85), 120); foto(7, (.9, -1.5, .9), (0, 0, .95)); foto(8, (.0, -.6, 1.2), (.4, 0, .85), 60)
else:
    bpy.ops.export_scene.gltf(filepath=SAIDA, export_animations=False, export_yup=True, export_morph=True, export_morph_normal=True)
    print('OK', SAIDA)
