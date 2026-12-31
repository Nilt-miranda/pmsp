"""Gera jogador/modelos/capacete.glb: capacete fechado com viseira, no lugar da cabeça do policial em repouso.
Malhas: Casco (pintura trocável), Forro, Viseira, Faixa e Letreiro (só no da polícia).
python ferramentas/jogo.py blender fontes_3d/jogador/capacete.py [fotos]"""
import bpy, bmesh, math, sys, pathlib
from mathutils import Vector

SAIDA = 'D:/pmsp/jogo/jogador/modelos/capacete.glb'
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
bpy.ops.wm.read_factory_settings(use_empty=True)
col = bpy.context.scene.collection
if 'fotos' in args:
    bpy.ops.import_scene.gltf(filepath='D:/pmsp/jogo/jogador/modelos/corpo.glb', bone_heuristic='BLENDER')
    for a in [o for o in bpy.data.objects if o.type == 'ARMATURE']: a.data.pose_position = 'REST'
    for o in list(bpy.data.objects):
        if o.name in ('Icosphere', 'Bone', 'CabeloTopo', 'HT', 'Camiseta', 'Jeans', 'Tenis'): bpy.data.objects.remove(o)
    v = [bpy.data.objects['Cabeca'].matrix_world @ p.co for p in bpy.data.objects['Cabeca'].data.vertices]
    for k in 'xyz': print('CABECA', k, '%.3f %.3f' % (min(getattr(p, k) for p in v), max(getattr(p, k) for p in v)))
    for z in (1.56, 1.60, 1.64, 1.68, 1.72, 1.76):
        f = [p for p in v if abs(p.z - z) < .015]
        if f: print('CORTE %.2f' % z, 'x %.3f y %.3f..%.3f' % (max(p.x for p in f), min(p.y for p in f), max(p.y for p in f)))

C = Vector((0, .012, 1.695))  # frente = -Y

def raio(d):
    """Distância do centro à casca na direção d: ovo com queixeira avançada e nuca mais baixa."""
    rx, ry, rz = .128, .150 if d.y > 0 else .148, .140
    r = 1 / math.sqrt((d.x / rx) ** 2 + (d.y / ry) ** 2 + (d.z / rz) ** 2)
    if d.y < 0 and d.z < 0:  # queixeira
        r *= 1 + .20 * min(1, -d.z * 1.6) * d.y * d.y
    return r

def direcao(az, el):  # az 0 = frente, positivo para +X
    a, e = math.radians(az), math.radians(el)
    return Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))

def base_el(az):  # borda de baixo, mais alta dos lados do pescoço
    return -50 + 4 * math.cos(math.radians(2 * az))

def mat(nome, cor, asp, alfa=1, metal=0):
    m = bpy.data.materials.new(nome); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']
    lin = [((int(cor[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (1, 3, 5)]
    b.inputs['Base Color'].default_value = (*lin, 1); b.inputs['Roughness'].default_value = asp; b.inputs['Metallic'].default_value = metal
    b.inputs['Alpha'].default_value = alfa
    if alfa < 1: m.surface_render_method = 'BLENDED'
    m.diffuse_color = (*[c ** .6 for c in lin], alfa)
    return m

def objeto(nome, bm, m):
    me = bpy.data.meshes.new(nome); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(nome, me); col.objects.link(o)
    me.materials.append(m); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); return o

def aplicar(o, *mods):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers): bpy.ops.object.modifier_apply(modifier=m.name)

def casca(escala, esp, el0=base_el, na=48, ne=18):
    """Casca aberta embaixo com espessura (sólido fechado)."""
    bm = bmesh.new(); aneis = []
    for camada in (escala, None):
        for j in range(ne + 1):
            an = []
            for i in range(na):
                az = i * 360 / na - 180; el = el0(az) + (86 - el0(az)) * j / ne; d = direcao(az, el)
                r = raio(d) * escala - (esp if camada is None else 0)
                an.append(bm.verts.new(C + d * r))
            aneis.append(an)
        topo = C + Vector((0, 0, raio(Vector((0, 0, 1))) * escala - (esp if camada is None else 0)))
        aneis.append(bm.verts.new(topo))
    fora, tf, den, td = aneis[:ne + 1], aneis[ne + 1], aneis[ne + 2:-1], aneis[-1]
    for i in range(na):
        k = (i + 1) % na
        for j in range(ne):
            bm.faces.new((fora[j][i], fora[j][k], fora[j + 1][k], fora[j + 1][i])); bm.faces.new((den[j][k], den[j][i], den[j + 1][i], den[j + 1][k]))
        bm.faces.new((fora[ne][i], fora[ne][k], tf)); bm.faces.new((den[ne][k], den[ne][i], td)); bm.faces.new((fora[0][k], fora[0][i], den[0][i], den[0][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm

def cortador(folga, prof):
    """Prisma de cantos redondos que abre o rosto: largura para os lados, topo e base em z."""
    bm = bmesh.new(); hw, z0, z1, r = .30, C.z - .050 - folga, C.z + .058 + folga, .030
    # de lado: a abertura recua até y = prof, com cantos redondos vistos de perfil
    pts = [(-.30, z0), (prof - r, z0)]
    for k in range(1, 6): a = math.pi / 2 * k / 6; pts.append((prof - r + r * math.sin(a), z0 + r - r * math.cos(a)))
    pts += [(prof, z0 + r), (prof, z1 - r)]
    for k in range(1, 6): a = math.pi / 2 * k / 6; pts.append((prof - r + r * math.cos(a), z1 - r + r * math.sin(a)))
    pts += [(prof - r, z1), (-.30, z1)]
    A = [bm.verts.new((-hw, y, z)) for y, z in pts]; B = [bm.verts.new((hw, y, z)) for y, z in pts]
    bm.faces.new(A); bm.faces.new(B[::-1])
    for i in range(len(pts)): k = (i + 1) % len(pts); bm.faces.new((A[k], A[i], B[i], B[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm

preto = mat('CapPreto', '#15171A', .75); branco = mat('CapCasco', '#E9EAE6', .28)
vis = mat('CapViseira', '#0B1014', .06, .72); verm = mat('CapVermelho', '#B3202A', .35); letra = mat('CapLetra', '#17191C', .5)

def booleano(o, cort, op):
    m = o.modifiers.new('b', 'BOOLEAN'); m.object = cort; m.operation = op; m.solver = 'EXACT'
def chanfro(o, w):
    m = o.modifiers.new('c', 'BEVEL'); m.width = w; m.segments = 2; m.limit_method = 'ANGLE'; m.angle_limit = math.radians(50)

ct = objeto('cort', cortador(0, C.y - .012), preto)
casco = objeto('Casco', casca(1, .014), branco); booleano(casco, ct, 'DIFFERENCE'); chanfro(casco, .003); aplicar(casco)
forro = objeto('Forro', casca(.905, .008, lambda a: base_el(a) - 3), preto); booleano(forro, ct, 'DIFFERENCE'); aplicar(forro)
cv = objeto('cort2', cortador(.007, C.y + .004), preto)
viseira = objeto('Viseira', casca(1.018, .003), vis); booleano(viseira, cv, 'INTERSECT'); aplicar(viseira)
bpy.data.objects.remove(ct); bpy.data.objects.remove(cv)

# botões da viseira e friso de baixo
bm = bmesh.new()
for s in (1, -1):
    d = direcao(88 * s, 1); p = C + d * raio(d) * 1.012
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=.017, radius2=.014, depth=.010, matrix=__import__('mathutils').Matrix.Translation(p) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4())
na = 48; secoes = []
for i in range(na):
    az = i * 360 / na; d = direcao(az, base_el(az)); p = C + d * (raio(d) - .007); lado = Vector((d.x, d.y, 0)).normalized()
    secoes.append([bm.verts.new(p + lado * (.011 * math.cos(t)) + Vector((0, 0, .007 * math.sin(t)))) for t in [k * math.tau / 6 for k in range(6)]])
for i in range(na):
    a, b = secoes[i], secoes[(i + 1) % na]
    for k in range(6): bm.faces.new((a[k], b[k], b[(k + 1) % 6], a[(k + 1) % 6]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces); fr = objeto('friso', bm, preto)
bpy.ops.object.select_all(action='DESELECT'); fr.select_set(True); forro.select_set(True); bpy.context.view_layer.objects.active = forro; bpy.ops.object.join()

# faixa vermelha em volta, acima da viseira
bm = bmesh.new(); n = 72; ant = None; prim = None
for i in range(n + 1):
    az = i * 360 / n; el = 34 + 5 * math.cos(math.radians(az)); par = []
    for e in (el - 2.6, el + 2.6): d = direcao(az, e); par.append(bm.verts.new(C + d * (raio(d) + .0012)))
    if ant: bm.faces.new((ant[0], par[0], par[1], ant[1]))
    ant = par
bmesh.ops.recalc_face_normals(bm, faces=bm.faces); faixa = objeto('Faixa', bm, verm)

# letreiros curvados sobre a casca
partes = []
def texto(t, az0, el0, alt):
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = t; cu.align_x = 'CENTER'; cu.align_y = 'CENTER'; cu.size = 1; cu.resolution_u = 2; cu.offset = .012; cu.space_character = 1.08
    o = bpy.data.objects.new('t', cu); col.objects.link(o); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .25], cuts=2); bmesh.ops.triangulate(bm, faces=bm.faces)
    for v in bm.verts:
        el = el0 + math.degrees(v.co.y * alt / .14); d = direcao(az0 + math.degrees(v.co.x * alt / (.14 * math.cos(math.radians(el0)))), el); v.co = C + d * (raio(d) + .0014)
    for f in bm.faces:
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - C) < 0: f.normal_flip()
    partes.append(objeto('Letreiro', bm, letra))
texto('POLÍCIA', 180, 14, .040); texto('MILITAR', 180, -4, .040)
for s in (1, -1): texto('ROCAM', 128 * s, 4, .034)
bpy.ops.object.select_all(action='DESELECT')
for o in partes: o.select_set(True)
bpy.context.view_layer.objects.active = partes[0]; bpy.ops.object.join(); partes[0].name = 'Letreiro'

novos = [casco, forro, viseira, faixa, partes[0]]
for o in novos:
    me = o.data; me.calc_loop_triangles(); print(o.name, len(me.loop_triangles), 'tris', [m.name for m in me.materials])
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40)); aplicar(o)
if 'fotos' in args:
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading; sh.color_type = 'MATERIAL'; sh.show_cavity = True
    sh.background_type = 'VIEWPORT'; sh.background_color = (.45, .5, .55); sc.render.resolution_x = sc.render.resolution_y = 480
    for m in bpy.data.materials:
        if m.name.startswith('Cap') or not m.node_tree: continue
        q = next((x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'), None)
        if q: c = q.inputs['Base Color'].default_value; m.diffuse_color = (c[0] ** .6, c[1] ** .6, c[2] ** .6, 1)
    cd = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cd); col.objects.link(co); sc.camera = co; cd.clip_start = .01; cd.lens = 85
    for k, p in enumerate([(.0, -1.3, 1.72), (.85, -1.0, 1.85), (1.3, .0, 1.70), (.8, 1.0, 1.80), (0, 1.3, 1.72), (.5, -.9, 1.25)]):
        co.location = p; co.rotation_euler = (C - Vector(p)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = f'D:/pmsp/capturas/jogador/cap{k}.png'; bpy.ops.render.render(write_still=True)
else:
    bpy.ops.export_scene.gltf(filepath=SAIDA, export_animations=False, export_yup=True, export_apply=True); print('OK', SAIDA)
