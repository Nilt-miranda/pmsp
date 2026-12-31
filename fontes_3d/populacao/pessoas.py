"""Corpos, cabeças, cabelos e acessórios dos civis → jogo/populacao/modelos/pessoas.glb. Tudo no esqueleto do policial."""
import bpy, bmesh, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector
from malha import *

SAIDA = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv and len(sys.argv) > sys.argv.index("--") + 1 else "D:/pmsp/jogo/populacao/modelos/pessoas.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath="D:/pmsp/jogo/jogador/modelos/policial.glb", bone_heuristic='BLENDER')
ARM = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
ARM.data.pose_position = 'REST'
if ARM.animation_data: ARM.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
OSSOS = {b.name: (b.head_local.copy(), b.tail_local.copy()) for b in ARM.data.bones}
base = next(o for o in bpy.data.objects if o.type == 'MESH' and o.vertex_groups)
for o in list(bpy.data.objects):
    if o not in (ARM, base): bpy.data.objects.remove(o)
base.parent = None; base.modifiers.clear()
ativar(base)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.remove_doubles(threshold=1e-5)
bpy.ops.mesh.separate(type='MATERIAL'); bpy.ops.object.mode_set(mode='OBJECT')
P = {}
for o in bpy.data.objects:
    if o.type == 'MESH':
        P[o.data.materials[o.data.polygons[0].material_index].name] = o


def ilhas(o, teste, cor, nome="parte"):
    """Cópia só das ilhas de malha que passam no teste (mínimo, máximo)."""
    n = o.copy(); n.data = o.data.copy(); n.name = nome; bpy.context.scene.collection.objects.link(n)
    bm = bmesh.new(); bm.from_mesh(n.data); vis = set(); fora = []
    for v in bm.verts:
        if v in vis: continue
        pilha = [v]; vis.add(v); g = []
        while pilha:
            a = pilha.pop(); g.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in vis: vis.add(b); pilha.append(b)
        lo = Vector([min(x.co[i] for x in g) for i in range(3)]); hi = Vector([max(x.co[i] for x in g) for i in range(3)])
        if not teste(lo, hi): fora += g
    bmesh.ops.delete(bm, geom=fora, context='VERTS'); bm.to_mesh(n.data); bm.free()
    n.data.materials.clear()
    return pintar(n, cor)


calca_pm = ilhas(P["Calca"], lambda lo, hi: hi.z < 1.1, "baixo")
PES = Pesos([P["Pele"], P["Camisa"], calca_pm, ilhas(P["Couro"], lambda lo, hi: hi.z < 0.4, "calcado")], set(OSSOS))
prontos = []


def larg_tronco(z):
    pts = [(.80, .20), (1.06, .150), (1.24, .172), (1.32, .182), (1.39, .176), (1.445, .140), (1.53, .066)]
    if z <= pts[0][0]: return pts[0][1]
    for (z0, r0), (z1, r1) in zip(pts, pts[1:]):
        if z <= z1: return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return .06


def pesos_corpo(c):
    """Pesos do policial, mas a lateral do tronco não segue o braço (senão vira asa de morcego)."""
    w = PES.em(c); braco_ = {k: v for k, v in w.items() if "Arm" in k or "Hand" in k}
    if not braco_: return w
    tr = max(0.0, min(1.0, 1 - (abs(c.x) - larg_tronco(c.z) - .004) / .028))
    if c.z < 1.0 and abs(c.x) < .30: tr = 1.0
    # Perto da barra, manga e braço seguem só o braço, juntos: com pesos diferentes a pele furava o pano por dentro.
    n = "Left" if c.x > 0 else "Right"; a = OSSOS[n + "UpperArm"][0]; d = OSSOS[n + "LowerArm"][0] - a
    u = (c - a).dot(d) / d.length_squared; r = (c - a - d * u).length
    tr *= 1 - max(0.0, min(1.0, (u - .50) / .12)) * max(0.0, min(1.0, (.073 - r) / .009))
    sobe = max(0.0, min(1.0, (c.z - 1.315) / .10)); sobe = sobe * sobe * (3 - 2 * sobe)
    m = 1 - tr * (1 - sobe); tira = sum(braco_.values()) * (1 - m)
    for k in braco_: w[k] *= m
    p = max(0.0, min(1.0, (c.z - 1.12) / .14)); h = max(0.0, min(1.0, (1.06 - c.z) / .10))
    for k, q in (("Chest", p), ("Spine", (1 - p) * (1 - h)), ("Hips", (1 - p) * h)): w[k] = w.get(k, 0) + tira * q
    return w


def finalizar(objs, nome, pesos=None, contra=None, suave=2, manter_uv=False):
    o = juntar(objs, nome); o.data.name = nome
    if pesos != 'originais': aplicar_pesos(o, pesos or pesos_corpo, suave)
    acabar(o, contra, manter_uv=manter_uv)
    prontos.append(o); print("%-24s %5d tris" % (nome, tris(o)))
    return o


# ---------------------------------------------------------------- corpo
def lado(s, p): return Vector((p[0] * s, p[1], p[2]))


def braco(s, fem, ate=0.0):
    """Braço original do policial (tem mão com dedos). `ate` é o mesmo da manga: a pele só começa 2 cm acima da barra,
    senão fura o tecido quando o braço balança."""
    o = ilhas(P["Pele"], lambda lo, hi: hi.z < 1.4 and (lo.x > 0) == (s > 0), "pele")
    k = 0.80 if fem else 0.96
    for v in o.data.vertices:
        for a, b in (("UpperArm", "LowerArm"), ("LowerArm", "Hand")):
            h = OSSOS[("Left" if s > 0 else "Right") + a][0]; t = OSSOS[("Left" if s > 0 else "Right") + b][0]
            d = (t - h); u = (v.co - h).dot(d) / d.length_squared
            if u < 1.0 or b == "Hand":
                e = h + d * u; q = k if u < 1.0 else (0.90 if fem else 1.0)
                if u < 1.35: v.co = e + (v.co - e) * q
                break
    reduzir(o, 1000 if ate <= .5 else 760)
    if ate:
        fim, d = barra_manga(s, ate)
        cortar(o, fim - d * .022, -d, borda=0)
    return o


TORSO_M = [(.80, .186, .124, .134), (.90, .186, .124, .134), (.98, .174, .116, .120), (1.06, .163, .110, .104), (1.15, .167, .113, .104),
           (1.24, .180, .122, .114), (1.32, .186, .122, .119), (1.39, .178, .106, .113), (1.445, .140, .082, .100), (1.485, .092, .068, .084), (1.53, .066, .060, .074)]
TORSO_F = [(.80, .192, .120, .146), (.90, .188, .118, .142), (.98, .164, .106, .118), (1.06, .134, .092, .088), (1.12, .131, .092, .086),
           (1.22, .146, .102, .096), (1.30, .156, .102, .102), (1.38, .152, .088, .098), (1.44, .122, .070, .086), (1.48, .080, .058, .070), (1.53, .056, .050, .062)]


def torso(fem, folga=0.0, barriga=0.0, desde=.80):
    r = []
    for z, rx, f, b in (TORSO_F if fem else TORSO_M):
        if z < desde - .02: continue
        g = folga if z < 1.42 else folga * .4
        q = barriga * math.exp(-((z - 1.04) / .10) ** 2)
        r.append(anel((0, .006, z), rx + g + q * .35, f + g + q, n=32, p=2.25, ry2=b + g))
    o = [loft(r)]; k = .86 if fem else 1.0
    for s in (1, -1): # trapézio: rampa do pescoço ao ombro
        o.append(tubo([(s * .020, .016, 1.468), (s * .085, .012, 1.442), (s * .150 * k, .008, 1.412), (s * .185 * k, .005, 1.388)], [.046 * k + folga, .050 * k + folga, .050 * k + folga, .048 * k + folga], n=14))
        if fem: o.append(bola((s * .060, -.062 - folga, 1.270), .058 + folga * .5, esc=(1.05, .85, 1.1)))
    return o


def barra_manga(s, ate):
    """Ponto e direção do braço onde a manga termina."""
    n = "Left" if s > 0 else "Right"
    a, b, c = OSSOS[n + "UpperArm"][0], OSSOS[n + "LowerArm"][0], OSSOS[n + "Hand"][0]
    return (a.lerp(b, ate * 2), (b - a).normalized()) if ate <= .5 else (b.lerp(c, ate * 2 - 1), (c - b).normalized())


def cortar_manga(o, m):
    """Só a manga: a lateral do tronco passa a 9 cm da barra e não pode ir junto."""
    fim, d = m[1], m[2]
    return cortar(o, fim, d, lambda c: (c - fim).length < .10 and ((c - fim) - d * (c - fim).dot(d)).length < .080)


def raio_gola(fem): return .066 if fem else .074


def abrir_gola(o, fem, cor="cima"):
    """Abre o pescoço com um poço redondo na malha ainda fina. Cortar por plano depois de simplificar deixava dentes e buracos."""
    r = raio_gola(fem)
    c = loft([anel((0, .008, z), r, r, n=40) for z in (1.40, 1.60)], cor)
    m = o.modifiers.new("m", 'BOOLEAN'); m.operation = 'DIFFERENCE'; m.solver = 'EXACT'; m.object = c
    ativar(o); bpy.ops.object.modifier_apply(modifier=m.name); bpy.data.objects.remove(c)
    return pintar(o, cor)


def debrum(o, fem, cor="detalhe"):
    """Gola redonda: um rolinho na beira do poço. A beira é assentada numa curva lisa, senão a gola sai em bico."""
    t = arvore([o]); r = raio_gola(fem); n = 48; zs = []
    ang = [math.tau * i / n for i in range(n)]
    for a in ang:
        h = t.ray_cast(Vector((math.cos(a) * (r + .004), .008 + math.sin(a) * (r + .004), 1.7)), Vector((0, 0, -1)))
        zs.append(h[0].z)
    m0 = sum(zs) / n; m1 = 2 * sum(z * math.sin(a) for z, a in zip(zs, ang)) / n; m2 = 2 * sum(z * math.cos(2 * a) for z, a in zip(zs, ang)) / n
    lisa = lambda a: m0 + m1 * math.sin(a) + m2 * math.cos(2 * a)
    def real(a):
        u = (a % math.tau) / math.tau * n; k = int(u) % n
        return zs[k] + (zs[(k + 1) % n] - zs[k]) * (u - int(u))
    for v in o.data.vertices:
        d = math.hypot(v.co.x, v.co.y - .008)
        if d > r + .045 or v.co.z < 1.405: continue
        a = math.atan2(v.co.y - .008, v.co.x); q = 1 - max(0.0, d - r) / .045
        v.co.z += (lisa(a) - real(a)) * q * q * (3 - 2 * q)
    g = [Vector((math.cos(a) * (r + .001), .008 + math.sin(a) * (r + .001), lisa(a) + .006)) for a in [math.tau * i / 24 for i in range(25)]]
    return tubo(g, [.0080] * 25, cor, 6)


def manga(s, fem, ate, folga=0.0):
    """ate: fração do braço inteiro (0.5 = cotovelo, 1 = pulso)."""
    n = "Left" if s > 0 else "Right"
    a, b, c = OSSOS[n + "UpperArm"][0], OSSOS[n + "LowerArm"][0], OSSOS[n + "Hand"][0]
    k = .84 if fem else 1.0
    pts = [a + Vector((-.040 * s, 0, -.022)), a + Vector((-.004 * s, 0, -.030))]; ra = [.050 * k + folga, .054 * k + folga]
    for u, r in ((.25, .057), (.5, .057), (.8, .056), (1.0, .055)):
        if u / 2 < ate: pts.append(a.lerp(b, u)); ra.append(r * k + folga + (.007 * u if ate <= .5 else 0)) # manga curta abre na barra
    for u, r in ((.3, .053), (.65, .046), (1.0, .040), (1.12, .040)):
        if .5 + u / 2 < ate + .08: pts.append(b.lerp(c, u)); ra.append(r * k + folga)
    d = (pts[-1] - pts[-2]).normalized(); pts.append(pts[-1] + d * .05); ra.append(ra[-1])
    return (tubo(pts, ra, n=16), *barra_manga(s, ate))


def blusa(fem, ate=.36, barra=.86, folga=0.0, barriga=0.0, cor="cima", tris_=2300, gola=True, vinco=.0035):
    ms = [manga(s, fem, ate, folga) for s in (1, -1)]
    o = fundir(torso(fem, folga, barriga, barra - .06) + [m[0] for m in ms], cor=cor)
    dobras(o, vinco, lambda c: 1.0 if c.z < 1.2 else .55, semente=3 if fem else 0)
    abrir_gola(o, fem, cor)
    reduzir(o, tris_)
    for m in ms: cortar_manga(o, m)
    cortar(o, (0, 0, barra), (0, 0, -1))
    if gola: o = juntar([o, debrum(o, fem)])
    return o


def calca(fem, barra=.045, folga=0.0, cor="baixo", tris_=1900, justa=False, vinco=.004, topo=.905):
    k = (.90 if fem else 1.0) * (.90 if justa else 1.0)
    q = [(.78, .150, .098, .110), (.86, .176, .108, .124), (.93, .172, .106, .118), (1.03, .155, .100, .102)]
    if fem: q = [(.78, .156, .098, .118), (.86, .184, .106, .134), (.93, .176, .102, .124), (1.06, .136, .090, .090)]
    os_ = [loft([anel((0, .006, z), rx + folga, f + folga, n=28, p=2.2, ry2=b + folga) for z, rx, f, b in q])]
    for s in (1, -1):
        c = [((.088, .008, .90), .086), ((.094, .004, .80), .088), ((.101, .0, .65), .077), ((.107, -.004, .50), .064), ((.110, .008, .36), .062),
             ((.114, .018, .20), .058), ((.115, .018, .08), .060), ((.115, .016, .0), .062)]
        if barra > .3: c = [(p, r + (.012 if p[2] < .7 else .004)) for p, r in c if p[2] > barra - .16]
        os_.append(tubo([lado(s, p) for p, _ in c], [r * k + folga for _, r in c], n=16, achata=1.06))
    o = fundir(os_, .009, 5, cor)
    if barra < .3: dobras(o, vinco, lambda c: 1.0 if c.z < .24 or .42 < c.z < .56 else .35, (12, 12, 34), 7)
    else: dobras(o, vinco * .7)
    reduzir(o, tris_)
    cortar(o, (0, 0, barra), (0, 0, -1)); cortar(o, (0, 0, topo), (0, 0, 1), borda=0)
    return o


def pernas(fem, topo=.62):
    k = .88 if fem else 1.0; r = []
    for s in (1, -1):
        c = [((.101, .0, topo), .070), ((.105, -.003, .54), .058), ((.108, -.006, .49), .054), ((.109, .004, .43), .050), ((.110, .014, .35), .055),
             ((.112, .016, .27), .047), ((.114, .018, .17), .036), ((.115, .018, .09), .036), ((.115, .016, .05), .040)]
        r.append(tubo([lado(s, p) for p, _ in c], [x * k for _, x in c], "pele", 14, 1.08))
    return r


def sapatos(tipo="tenis", fem=False):
    r = []; k = .90 if fem else 1.0
    alt = {"tenis": 1.0, "social": .82, "sandalia": .45, "bota": 1.15}[tipo]
    for s in (1, -1):
        for parte in ("corpo", "sola"):
            an = []
            for y, cx, rx, h in ((.082, .114, .020, .060), (.074, .114, .032, .085), (.045, .114, .038, .108), (.0, .115, .040, .108), (-.045, .117, .041, .086),
                                 (-.095, .120, .045, .066), (-.140, .123, .044, .054), (-.172, .124, .034, .044), (-.186, .125, .017, .034)):
                cx *= s
                if parte == "corpo":
                    hh = max(.030, h * alt)
                    an.append(anel((cx, y, (hh + .012) / 2), rx * k, (hh - .012) / 2, (0, 1, 0), 14, 2.6))
                else:
                    e = .020 if tipo == "tenis" else .012
                    an.append(anel((cx, y * 1.03, e / 2), (rx + .005) * k, e / 2, (0, 1, 0), 14, 4.0))
            r.append(loft(an, "calcado" if parte == "corpo" else "sola"))
    return r


def gola_social(fem):
    o = ilhas(P["Camisa"], lambda lo, hi: lo.z > 1.4, "cima"); reduzir(o, 420)
    k = .90 if fem else 1.0
    for v in o.data.vertices: v.co = Vector((v.co.x * k, .01 + (v.co.y - .01) * k, v.co.z - .002))
    return o


def botoes(alvo, zs, cor="detalhe"):
    t = arvore([alvo]); r = []
    for z in zs:
        h = t.ray_cast(Vector((0.0, -1, z)), Vector((0, 1, 0)))
        if h[0]: r.append(loft([anel(h[0] + Vector((0, -.004, 0)), .0055, .0055, (0, 1, 0), 8), anel(h[0] + Vector((0, .002, 0)), .0055, .0055, (0, 1, 0), 8)], cor))
    return r


def cinto(alvo_z, fem):
    q = (.176, .106, .124) if fem else (.174, .114, .118)
    a = [anel((0, .006, z), q[0] + e, q[1] + e, n=28, p=2.2, ry2=q[2] + e) for z, e in ((alvo_z - .016, .0), (alvo_z - .014, .006), (alvo_z + .014, .005), (alvo_z + .016, -.002))]
    f = loft([anel((0, -.006 - q[1], alvo_z), .02, .014, (0, 1, 0), 12, 5), anel((0, .004 - q[1], alvo_z), .02, .014, (0, 1, 0), 12, 5)], "metal")
    return [loft(a, "calcado", False), f]


def cinto_pano():
    return [loft([anel((0, .006, z), .136 + e, .094 + e, n=28, p=2.1, ry2=.090 + e) for z, e in ((1.075, .0), (1.078, .006), (1.106, .005), (1.110, -.001))], "detalhe", False)]


def pescoco(fem):
    """Pele que fecha o vão entre a gola e o pescoço, na frente e na nuca."""
    r = raio_gola(fem)
    return loft([anel((0, .008, z), r * q, r * q, n=24) for z, q in ((1.41, .97), (1.440, .97), (1.462, .90), (1.482, .80), (1.505, .70), (1.53, .62))], "pele")


def colo():
    """Pele do decote do vestido."""
    return loft([anel((0, .006, z), rx, f, n=20, ry2=t) for z, rx, f, t in ((1.36, .10, .066, .076), (1.42, .100, .062, .076), (1.462, .085, .055, .070), (1.50, .054, .047, .058))], "pele")


def aparar(o, sai):
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if sai(v.co)], context='VERTS'); bm.to_mesh(o.data); bm.free()
    return o


def corpo(nome, fem, tipo, barriga=0.0):
    """Monta uma roupa completa, com braços e pernas à mostra quando for o caso."""
    lados = (1, -1)
    curta = .34 if fem else .40
    if tipo == "camiseta_calca":
        pecas = [blusa(fem, curta), pescoco(fem), calca(fem, justa=fem), *sapatos("tenis", fem), *[braco(s, fem, curta) for s in lados]]
    elif tipo == "camiseta_bermuda":
        pecas = [blusa(fem, curta, folga=.004), pescoco(fem), calca(fem, .53 if fem else .47, .004, tris_=1300), *pernas(fem), *sapatos("tenis", fem), *[braco(s, fem, curta) for s in lados]]
    elif tipo == "social":
        b = blusa(fem, .96, .86 if fem else .90, .002, barriga, tris_=2700, gola=False)
        pl = placa(b, [(-.014, .95), (.014, .95), (.014, 1.455), (-.014, 1.455)], "cima", .0025)
        pecas = [b, calca(fem, folga=.002, topo=.905 if fem or barriga else .965), pl, gola_social(fem), pescoco(fem), *botoes(pl, [1.0 + .075 * i for i in range(6)]), *sapatos("social", fem), *[braco(s, fem, .96) for s in lados]]
        if not fem and not barriga:
            pecas += cinto(.955, fem); cortar(b, (0, 0, .955), (0, 0, -1), borda=0)
    elif tipo == "vestido":
        ms = [manga(s, True, .24) for s in lados]
        saia = loft([anel((0, .006, z), rx, f, n=32, p=2.1, ry2=t) for z, rx, f, t in
                     ((.50, .222, .176, .186), (.60, .215, .166, .178), (.72, .206, .148, .164), (.84, .196, .128, .146), (.94, .174, .108, .122), (1.04, .142, .094, .094))])
        b = fundir(torso(True, 0, 0, .95) + [m[0] for m in ms] + [saia])
        dobras(b, .010, lambda c: max(0, min(1, (.92 - c.z) / .3)), (30, 30, 2), 4); reduzir(b, 3000)
        for m in ms: cortar_manga(b, m)
        cortar(b, (0, 0, .55), (0, 0, -1)); cortar(b, (0, -.03, 1.462), (0, -.55, 1), lambda c: abs(c.x) < .12 and c.z > 1.36, .006)
        pecas = [b, *cinto_pano(), *pernas(True, .72), *sapatos("sandalia", True), *[braco(s, True, .24) for s in lados], colo()]
    elif tipo == "uniforme":
        b = blusa(fem, .42, .84, .006, tris_=2300, gola=False)
        q = (.133, .092, .088) if fem else (.165, .112, .104) # faixa em volta do corpo todo
        fx = loft([anel((0, .006, z), q[0] + e, q[1] + e, n=32, p=2.25, ry2=q[2] + e) for z, e in ((1.079, .004), (1.080, .015), (1.120, .015), (1.121, .004))], "refletivo", False)
        bolso = placa(b, [(.045, 1.27), (.115, 1.27), (.115, 1.36), (.045, 1.36)], "detalhe", .005, esp=.004)
        pecas = [b, calca(fem, folga=.006, vinco=.005), gola_social(fem), pescoco(fem), bolso, fx, *sapatos("bota", fem), *[braco(s, fem, .42) for s in lados]]
    elif tipo == "avental":
        b = blusa(fem, curta); w = .13 if fem else .15
        av = placa(b, [(-w, .93), (w, .93), (w * 1.02, 1.08), (.085, 1.33), (-.085, 1.33), (-w * 1.02, 1.08)], "branco", .008, esp=.006)
        saia = loft([anel((0, .0, z), rx, f, n=28, p=2.2, ry2=f) for z, rx, f in ((.58, .200, .150), (.72, .196, .142), (.86, .190, .132), (.95, .182, .126))], "branco", False)
        aparar(saia, lambda c: c.y > .035)
        r = raio_gola(fem) + .010 # a alça dá a volta na nuca, por fora da gola
        alcas = [tubo([(s * .078, -.128 if fem else -.118, 1.32), (s * .085, -.105, 1.41), (s * r, .0, 1.502), (s * r * .72, .008 + r * .72, 1.504), (0, .010 + r, 1.500)], [.011] * 5, "branco", 6, .35) for s in lados]
        pecas = [b, pescoco(fem), calca(fem), av, saia, *alcas, *sapatos("tenis", fem), *[braco(s, fem, curta) for s in lados]]
    elif tipo == "jaleco":
        ms = [manga(s, fem, .97, .008) for s in lados]
        saia = loft([anel((0, .006, z), rx, f, n=32, p=2.2, ry2=t) for z, rx, f, t in ((.55, .212, .150, .160), (.70, .206, .142, .154), (.84, .198, .130, .146), (.96, .182, .122, .130))])
        b = fundir(torso(fem, .010, 0, .92) + [m[0] for m in ms] + [saia], cor="branco"); dobras(b, .003); abrir_gola(b, fem, "branco"); reduzir(b, 3000)
        for m in ms: cortar_manga(b, m)
        cortar(b, (0, 0, .60), (0, 0, -1));
        v = placa(b, [(-.004, 1.17), (.004, 1.17), (.052, 1.47), (-.052, 1.47)], "cima", .003)
        lap = [placa(b, [(s * .002, 1.15), (s * .055, 1.33), (s * .085, 1.36), (s * .068, 1.475), (s * .050, 1.475)], "branco", .008, esp=.006) for s in lados]
        fresta = placa(b, [(-.003, .60), (.003, .60), (.003, 1.16), (-.003, 1.16)], "detalhe", .002)
        bol = [placa(b, [(s * .06, .80), (s * .14, .80), (s * .14, .92), (s * .06, .92)], "branco", .006, esp=.005) for s in lados]
        pecas = [b, pescoco(fem), v, fresta, *lap, *bol, calca(fem, tris_=1500), *sapatos("tenis", fem), *[braco(s, fem, .97) for s in lados]]
    return finalizar(pecas, nome)


# ---------------------------------------------------------------- cabeça
def cabeca(nome, fem, queixo=1.0, nariz=1.0, comprido=0.0, bochecha=0.0, labio=1.0, sobr=1.0, idoso=0.0, olhos=1.0):
    pele = reduzir(ilhas(P["Pele"], lambda lo, hi: lo.z < 1.5 and hi.z > 1.7, "pele"), 2100, True)
    palp = reduzir(ilhas(P["Pele"], lambda lo, hi: lo.z > 1.6, "pele"), 420)
    olho = reduzir(ilhas(P["Olho"], lambda lo, hi: True, "olho"), 260)
    iris = reduzir(ilhas(P["Iris"], lambda lo, hi: True, "iris"), 90)
    pup = reduzir(ilhas(P["Pupila"], lambda lo, hi: lo.z > 1.6, "pupila"), 60)
    lab = reduzir(ilhas(P["Labios"], lambda lo, hi: hi.x - lo.x > .01, "labio"), 260)
    boca = reduzir(ilhas(P["Boca"], lambda lo, hi: True, "boca"), 60)
    sob = reduzir(ilhas(P["Cabelo"], lambda lo, hi: hi.x - lo.x < .06, "cabelo"), 260)
    for v in sob.data.vertices:
        if v.co.z >= 1.695: v.co.z = 1.705 + (v.co.z - 1.705) * sobr
    for v in lab.data.vertices: v.co.z = 1.619 + (v.co.z - 1.619) * labio; v.co.y = -.094 + (v.co.y + .094) * (1 + (labio - 1) * .6)
    o = juntar([pele, palp, olho, iris, pup, lab, boca, sob], nome)
    for v in o.data.vertices:
        c = v.co; frente = max(0.0, min(1.0, -c.y / .06))
        # queixo e mandíbula
        q = max(0.0, min(1.0, (1.655 - c.z) / .06)) * max(0.0, min(1.0, (c.z - 1.52) / .04))
        c.x *= 1 + (queixo - 1) * q
        if fem and c.z < 1.60 and c.y < -.02: c.z += (1.60 - c.z) * .10 * q
        # nariz: só o que sai do plano do rosto
        if abs(c.x) < .022 and 1.632 < c.z < 1.695 and c.y < -.096:
            c.y = -.096 + (c.y + .096) * nariz; c.x *= .5 + .5 * nariz
        # maçãs do rosto cheias ou fundas
        d = Vector((abs(c.x) - .055, (c.y + .055) * .7, c.z - 1.64)).length
        c.x += math.copysign(bochecha * math.exp(-(d / .028) ** 2), c.x)
        # pescoço
        p = max(0.0, min(1.0, (1.585 - c.z) / .05))
        k = 1 - (.17 if fem else .04) * p
        c.x *= k; c.y = .012 + (c.y - .012) * k
        if p > 0 and c.y < -.03: c.y += (.006 if fem else .003) * p * math.exp(-(c.x / .02) ** 2) # pomo de adão
        c.z += comprido * max(0.0, min(1.0, (1.66 - c.z) / .06)) * (1 if c.z > 1.54 else max(0.0, (c.z - 1.46) / .08))
        if olhos != 1.0 and abs(c.z - 1.685) < .03 and c.y < -.06 and abs(c.x) > .008:
            c.z = 1.685 + (c.z - 1.685) * olhos
        if idoso:
            c.z -= idoso * .006 * math.exp(-(Vector((abs(c.x) - .045, c.z - 1.60)).length / .025) ** 2) * frente
            c.x += math.copysign(idoso * .004 * math.exp(-(Vector((abs(c.x) - .055, c.z - 1.595)).length / .02) ** 2), c.x)
    return finalizar([o], nome, lambda c: PES.em(c) if c.z < 1.59 else {"Head": 1.0}, suave=1)


CRANIO = ilhas(P["Pele"], lambda lo, hi: lo.z < 1.5 and hi.z > 1.7, "cabelo", "cranio")


def linha_cabelo(c, alto=0.0, nuca=1.605):
    """> 0 onde nasce cabelo (em metros a partir da linha)."""
    g = math.degrees(math.atan2(abs(c.x), -(c.y - .005))) # 0 = testa, 180 = nuca
    pts = [(0, 1.752 + alto), (28, 1.756 + alto), (48, 1.742 + alto * .6), (62, 1.712), (78, 1.690), (92, 1.690), (100, 1.712), (112, 1.690), (125, 1.640), (150, nuca), (180.1, nuca)]
    for (g0, z0), (g1, z1) in zip(pts, pts[1:]):
        if g <= g1: return c.z - (z0 + (z1 - z0) * (g - g0) / (g1 - g0))
    return c.z - nuca


def orelha(c): return abs(c.x) > .078 and -.022 < c.y < .05 and 1.63 < c.z < 1.715


def capa(esp, alto=0.0, nuca=1.605, topo=0.0, cacho=0.0, careca=False, alvo=900, freq=60):
    """Casca de cabelo sobre o crânio, afinando na linha do cabelo."""
    o = CRANIO.copy(); o.data = CRANIO.data.copy(); bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update()
    d = {}
    for v in bm.verts:
        d[v] = linha_cabelo(v.co, alto, nuca)
        if careca: d[v] = min(d[v], 1.742 - max(0, v.co.y) * .2 - v.co.z)
    fora = [v for v in bm.verts if d[v] < -.006 or orelha(v.co)]; morre = set(fora)
    ficam = [v for v in bm.verts if v not in morre]
    for v in ficam:
        q = max(0.0, min(1.0, (d[v] + .004) / .022)); q = q * q * (3 - 2 * q)
        e = (esp + topo * max(0.0, (v.co.z - 1.74) / .06)) * q - .0015 * (1 - q)
        if cacho: e += cacho * q * (.4 + noise.noise(v.co * freq) + .5 * noise.noise(v.co * freq * 2.1))
        v.co += v.normal * e
    bmesh.ops.delete(bm, geom=fora, context='VERTS')
    bm.to_mesh(o.data); bm.free()
    mod(o, 'SMOOTH', factor=.4, iterations=2 if not cacho else 1)
    return reduzir(pintar(o, "cabelo"), alvo)


def cortina(ate, larg=.0, abre=52, esp=.016, boca=0.0):
    """Cabelo solto: arco em volta da cabeça, da coroa até `ate`."""
    an = []; n = 14
    zs = [1.760, 1.748, 1.72, 1.67, 1.62] + [z for z in (1.57, 1.52, 1.47, 1.42, 1.37) if z > ate + .01] + [ate]
    for i, z in enumerate(zs):
        k = {0: .80, 1: .90, 2: .98}.get(i, 1.0); q = max(0.0, (1.62 - z))
        rx = (.094 + larg) * k + q * boca; ryt = (.118 + larg) * k - (q * .10 if ate < 1.5 else q * .25)
        ab = math.radians(abre + (8 if i > 3 else 0) + q * 90)
        fora, dentro = [], []
        for j in range(n + 1):
            a = ab + (math.tau - 2 * ab) * j / n
            u = Vector((math.sin(a), -math.cos(a), 0)); pont = .4 + .6 * max(0.0, math.sin(math.pi * j / n)) ** .4
            b = Vector((u.x * rx * (1 + .015 * math.sin(j * 2.6 + z * 30)), .012 + u.y * (ryt if u.y > 0 else .098 * k), z))
            fora.append(b + u * esp * .5 * pont); dentro.append(b - u * esp * .5 * pont)
        an.append(fora + dentro[::-1])
    return loft(an, "cabelo")


def peso_cabelo(c):
    q = max(0.0, min(1.0, (1.60 - c.z) / .14))
    return {"Head": 1 - q * .75, "Neck": q * .3, "Chest": q * .45}


def cabelos():
    so_cabeca = lambda c: {"Head": 1.0}
    finalizar([capa(.0035, alvo=700)], "cabelo_raspado", so_cabeca)
    finalizar([capa(.008, topo=.010, alvo=900)], "cabelo_curto", so_cabeca)
    finalizar([capa(.015, topo=.016, nuca=1.585, cacho=.004, freq=38, alvo=1200)], "cabelo_medio", so_cabeca)
    finalizar([capa(.024, topo=.018, nuca=1.59, cacho=.013, freq=52, alvo=1700)], "cabelo_cacheado", so_cabeca)
    finalizar([capa(.005, careca=True, alvo=600)], "cabelo_calvo", so_cabeca)
    def solto(nome, ate, **k):
        o = fundir([cortina(ate, **k)], .006, 2, "cabelo")
        dobras(o, .0035, None, (70, 70, 5)); finalizar([reduzir(o, 800), capa(.016, topo=.010, nuca=1.60, alvo=700)], nome, peso_cabelo)
    solto("cabelo_longo", 1.36, boca=.03); solto("cabelo_chanel", 1.565, larg=.006, boca=.10, esp=.022)
    rabo = tubo([(0, .118, 1.745), (0, .150, 1.750), (0, .172, 1.715), (0, .172, 1.64), (0, .160, 1.55), (0, .150, 1.46), (0, .148, 1.42)], [.016, .024, .031, .034, .030, .020, .006], "cabelo", 12, .8)
    finalizar([capa(.007, topo=.004, nuca=1.60, alvo=900), dobras(rabo, .003, None, (70, 70, 6)), tubo([(0, .118, 1.742), (0, .134, 1.748)], [.019, .019], "extra", 12)], "cabelo_rabo", peso_cabelo)
    finalizar([capa(.007, topo=.004, nuca=1.60, alvo=900), dobras(bola((0, .128, 1.715), .040, "cabelo", (1, .85, 1), 20), .004, None, (60, 60, 60))], "cabelo_coque", so_cabeca)
    # barba: mandíbula e buço, sem lábios
    o = CRANIO.copy(); o.data = CRANIO.data.copy(); bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update()
    def barba(c):
        if orelha(c): return -1
        g = math.degrees(math.atan2(abs(c.x), -(c.y - .005)))
        topo = 1.648 if g < 22 else 1.628 + max(0, g - 22) * .0010
        d = min(topo - c.z, c.z - (1.572 + max(0, g - 40) * .0006), (84 - g) * .001)
        return min(d, Vector((c.x * .62, (c.z - 1.619) * 1.1)).length - .0175)
    d = {v: barba(v.co) for v in bm.verts}
    for v in bm.verts: q = max(0.0, min(1.0, (d[v] + .002) / .010)); v.co += v.normal * (.0050 * q - .001)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if d[v] < -.004], context='VERTS')
    bm.to_mesh(o.data); bm.free(); finalizar([reduzir(pintar(o, "cabelo"), 700)], "barba", so_cabeca)


# ---------------------------------------------------------------- acessórios
def acessorios():
    cab = lambda c: {"Head": 1.0}
    alto = lambda lo, hi: lo.z > 1.6 and hi.z - lo.z > .05
    finalizar([reduzir(ilhas(P["Calca"], alto, "extra"), 420),
               reduzir(ilhas(P["Calca"], lambda lo, hi: lo.z > 1.6 and not alto(lo, hi) and lo.y < -.12, "extra"), 260),
               reduzir(ilhas(P["Calca"], lambda lo, hi: lo.z > 1.6 and not alto(lo, hi) and lo.y >= -.12, "extra"), 200)], "bone", cab)
    pc = []
    for s in (1, -1):
        c = Vector((s * .034, -.106, 1.683))
        r = [c + Vector((math.cos(a) * .023, abs(math.cos(a)) * .003 * (1 if math.cos(a) * s > 0 else 0), math.sin(a) * .017)) for a in [math.tau * i / 18 for i in range(19)]]
        pc.append(tubo(r, [.0019] * 19, "pupila", 5))
        pc.append(tubo([(s * .057, -.103, 1.688), (s * .078, -.075, 1.689), (s * .090, .0, 1.690), (s * .091, .028, 1.680)], [.0018] * 4, "pupila", 5))
    pc.append(tubo([(-.012, -.109, 1.687), (0, -.112, 1.690), (.012, -.109, 1.687)], [.0018] * 3, "pupila", 5))
    finalizar(pc, "oculos", cab)
    m = [loft([anel((0, .185, z), rx, ry, n=20, p=4.0) for z, rx, ry in ((1.055, .10, .05), (1.065, .13, .068), (1.12, .14, .076), (1.28, .138, .072), (1.38, .122, .062), (1.425, .09, .045), (1.435, .05, .025))], "extra"),
         loft([anel((0, .262, z), rx, ry, n=16, p=4.0) for z, rx, ry in ((1.09, .08, .012), (1.10, .10, .024), (1.21, .10, .024), (1.225, .08, .012))], "extra"),
         tubo([(-.03, .15, 1.43), (-.025, .15, 1.465), (.025, .15, 1.465), (.03, .15, 1.43)], [.006] * 4, "detalhe", 6)]
    for s in (1, -1):
        m.append(tubo([(s * .085, .135, 1.40), (s * .095, .085, 1.475), (s * .100, .0, 1.496), (s * .108, -.075, 1.448), (s * .118, -.128, 1.34), (s * .128, -.118, 1.22), (s * .165, -.03, 1.13), (s * .125, .12, 1.10)], [.019] * 6 + [.012] * 2, "extra", 8, .28))
    finalizar(m, "mochila", lambda c: {"Chest": 1.0})


# ---------------------------------------------------------------- colega PM: a mesma farda do policial, mais leve
def farda(nome, fem):
    tudo = lambda lo, hi: True
    baixo = lambda lo, hi: hi.z < 1.55
    pecas = [reduzir(ilhas(P[m], f, cor), n) for m, f, cor, n in (
        ("Camisa", tudo, "pm_camisa", 1500), ("Calca", baixo, "pm_calca", 1500), ("Colete", tudo, "pm_colete", 1500), ("Webbing", tudo, "pm_cadarco", 1000),
        ("Polimero", tudo, "pm_polimero", 700), ("Couro", tudo, "pm_couro", 1500), ("Sola", tudo, "pm_sola", 240), ("TxFrente", tudo, "pm_TxFrente", 160),
        ("TxCostas", tudo, "pm_TxCostas", 200), ("TxNome", tudo, "pm_TxNome", 48), ("BandeiraSP", tudo, "pm_BandeiraSP", 60), ("LogoPMESP", tudo, "pm_LogoPMESP", 120))]
    pecas += [pintar(braco(s, fem, .30), "pm_pele") for s in (1, -1)]
    o = juntar(pecas, nome)
    if fem: # ombros e cintura mais estreitos, sem mexer nas juntas
        for v in o.data.vertices:
            c = v.co
            if abs(c.x) < .235 and .9 < c.z < 1.56:
                q = math.exp(-((c.z - 1.12) / .11) ** 2)
                c.x *= .95 - .05 * q; c.y = .006 + (c.y - .006) * (.95 - .04 * q)
            elif c.z <= .9: c.x = math.copysign(.11 + (abs(c.x) - .11) * (.95 if c.z < .75 else .98), c.x) if abs(c.x) > .02 else c.x
    finalizar([o], nome, 'originais', manter_uv=True)


farda("pm_m", False); farda("pm_f", True)
finalizar([reduzir(ilhas(P["Calca"], lambda lo, hi: lo.z > 1.6, "pm_calca"), 900), reduzir(ilhas(P["Dourado"], lambda lo, hi: True, "pm_dourado"), 140)],
          "pm_bone", lambda c: {"Head": 1.0}, manter_uv=True)
for g, fem in (("m", False), ("f", True)):
    for t in ("camiseta_calca", "camiseta_bermuda", "social", "uniforme", "avental", "jaleco") + (("vestido",) if fem else ()):
        corpo("%s_%s" % (g, t), fem, t)
corpo("m_idoso", False, "social", .035)
cabeca("cabeca_m0", False)
cabeca("cabeca_m1", False, queixo=.92, nariz=1.15, comprido=-.004, bochecha=-.002, sobr=.8)
cabeca("cabeca_m2", False, queixo=1.07, nariz=.85, bochecha=.005, labio=1.3, sobr=1.1)
cabeca("cabeca_m3", False, queixo=1.03, nariz=1.05, comprido=.004, bochecha=.008, sobr=1.2, olhos=.9)
cabeca("cabeca_m_idoso", False, queixo=1.02, nariz=1.2, bochecha=-.002, sobr=1.3, idoso=1.0, olhos=.88)
cabeca("cabeca_f0", True, queixo=.86, nariz=.72, bochecha=.002, labio=1.25, sobr=.55, olhos=1.08)
cabeca("cabeca_f1", True, queixo=.90, nariz=.82, comprido=-.003, bochecha=.006, labio=1.4, sobr=.65, olhos=1.05)
cabeca("cabeca_f2", True, queixo=.84, nariz=.90, comprido=.002, bochecha=-.001, labio=1.1, sobr=.5, olhos=1.02)
cabeca("cabeca_f_idoso", True, queixo=.93, nariz=.95, bochecha=.003, labio=.9, sobr=.6, idoso=1.0, olhos=.92)
cabelos(); acessorios()

for o in list(bpy.data.objects):
    if o is not ARM and o not in prontos: bpy.data.objects.remove(o)
for o in prontos:
    o.parent = ARM; m = o.modifiers.new("Esqueleto", 'ARMATURE'); m.object = ARM
bpy.ops.object.select_all(action='SELECT')
os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath="D:/pmsp_ferramentas/tmp/pessoas.blend")
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format='GLB', use_selection=True, export_animations=False, export_yup=True,
                          export_vertex_color='ACTIVE', export_all_vertex_colors=False)
print("total", sum(tris(o) for o in prontos), "KB", os.path.getsize(SAIDA) // 1024)
