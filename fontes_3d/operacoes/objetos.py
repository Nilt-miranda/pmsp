"""Objetos da blitz: cone, cavalete, placa, torre de luz, bafometro, bastao.
Uso: python D:/pmsp/ferramentas/jogo.py blender D:/pmsp/fontes_3d/operacoes/objetos.py
Eixos: Blender Z para cima; frente do objeto = +Y (vira -Z no Godot). Origem no chao, no centro."""
import bpy, math, pathlib
from mathutils import Vector

SAIDA = pathlib.Path("D:/pmsp/jogo/operacoes/modelos")
FONTE = "D:/pmsp/jogo/comum/fontes/Overpass.ttf"
SAIDA.mkdir(parents=True, exist_ok=True)


def cor(hexa):
    v = [int(hexa[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in v] + [1.0]


MATS = {}


def mat(nome, hexa, rug=0.6, metal=0.0, brilho=0.0):
    if nome in MATS:
        return MATS[nome]
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = cor(hexa)
    b.inputs["Roughness"].default_value = rug
    b.inputs["Metallic"].default_value = metal
    if brilho:
        b.inputs["Emission Color"].default_value = cor(hexa)
        b.inputs["Emission Strength"].default_value = brilho
    MATS[nome] = m
    return m


def limpar():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def acabar(o, m, chanfro=0.0, seg=2, suave=True):
    o.data.materials.clear()
    o.data.materials.append(m)
    if chanfro:
        b = o.modifiers.new("Chanfro", "BEVEL")
        b.width = chanfro
        b.segments = seg
        b.limit_method = "ANGLE"
        b.angle_limit = math.radians(35)
        b.harden_normals = False
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    for md in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=md.name)
    if suave:
        for p in o.data.polygons:
            p.use_smooth = True
        o.data.set_sharp_from_angle(angle=math.radians(40))
    o.select_set(False)
    return o


def caixa(tam, pos, m, chanfro=0.006, rot=(0, 0, 0), seg=2):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos, rotation=rot)
    o = bpy.context.object
    o.scale = tam
    return acabar(o, m, chanfro, seg)


def cil(r, h, pos, m, chanfro=0.004, rot=(0, 0, 0), lados=20, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, vertices=lados, location=pos, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(radius1=r, radius2=r2, depth=h, vertices=lados, location=pos, rotation=rot)
    return acabar(bpy.context.object, m, chanfro)


def tubo(a, b, r, m, lados=8):
    a, b = Vector(a), Vector(b)
    d = b - a
    q = d.to_track_quat("Z", "Y")
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=d.length, vertices=lados, location=(a + b) / 2, rotation=q.to_euler())
    return acabar(bpy.context.object, m)


def texto(t, pos, tam, m, rot=(math.pi / 2, 0, math.pi), peso=0.012):
    """Texto virado para +Y (frente)."""
    c = bpy.data.curves.new("t", "FONT")
    c.body = t
    c.font = bpy.data.fonts.load(FONTE, check_existing=True)
    c.size = tam
    c.align_x = "CENTER"
    c.align_y = "CENTER"
    c.extrude = 0.0
    c.offset = peso * tam
    c.resolution_u = 1
    o = bpy.data.objects.new("texto", c)
    bpy.context.collection.objects.link(o)
    o.location = pos
    o.rotation_euler = rot
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return acabar(bpy.context.object, m, 0, suave=False)


def exportar(nome):
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.name = nome
    o.data.name = nome
    o.data.calc_loop_triangles()
    print("OBJETO", nome, len(o.data.loop_triangles), "tri", len(o.data.materials), "mat", [round(v, 2) for v in o.dimensions])
    bpy.ops.export_scene.gltf(filepath=str(SAIDA / (nome + ".glb")), export_format="GLB", use_selection=True, export_apply=True)


LARANJA = lambda: mat("LaranjaSinal", "#D9531E", 0.55)
REFLET = lambda: mat("Refletivo", "#E9E8E4", 0.35, 0.0, 0.12)
PRETO = lambda: mat("Borracha", "#17191B", 0.85)
METAL = lambda: mat("MetalPintado", "#8B8F92", 0.45, 0.7)


def cone():
    limpar()
    caixa((0.38, 0.38, 0.035), (0, 0, 0.0175), PRETO(), 0.012)
    # Corpo em secoes para as faixas refletivas casarem com a inclinacao.
    perfil = [(0.035, 0.135, 0), (0.22, 0.1075, 0), (0.33, 0.0911, 1), (0.42, 0.0777, 0), (0.50, 0.0658, 1), (0.70, 0.036, 0)]
    # Cada item: altura do topo da secao anterior ate aqui; indice 1 = faixa clara.
    for i in range(1, len(perfil)):
        z0, r0, _ = perfil[i - 1]
        z1, r1, claro = perfil[i]
        cil(r0, z1 - z0, (0, 0, (z0 + z1) / 2), REFLET() if claro else LARANJA(), 0.0, lados=24, r2=r1)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.031, minor_radius=0.006, major_segments=20, minor_segments=6, location=(0, 0, 0.70))
    acabar(bpy.context.object, LARANJA())
    cil(0.026, 0.004, (0, 0, 0.697), PRETO(), 0.0)
    exportar("cone")


def cavalete():
    limpar()
    aco = METAL()
    for x in (-0.78, 0.78):
        tubo((x, 0.27, 0.02), (x, 0.015, 1.02), 0.018, aco)
        tubo((x, -0.27, 0.02), (x, -0.015, 1.02), 0.018, aco)
        tubo((x, 0.19, 0.30), (x, -0.19, 0.30), 0.011, aco)
        for y in (0.275, -0.275):
            caixa((0.05, 0.07, 0.025), (x, y, 0.0125), PRETO(), 0.008)
    for z, y in ((0.86, 0.075), (0.56, 0.155)):
        for lado in (1, -1):
            inc = -lado * math.atan2(0.255, 1.0)
            # Regua listrada: tacos alternados, cada um chanfrado, sem textura.
            n = 6
            larg = 1.72 / n
            for i in range(n):
                caixa((larg, 0.022, 0.2), (-0.86 + larg * (i + 0.5), lado * y, z), LARANJA() if i % 2 == 0 else REFLET(), 0.004, (-inc, 0, 0), 1)
    exportar("cavalete")


def placa():
    limpar()
    aco = METAL()
    amarelo = mat("AmareloSinal", "#E3B23C", 0.45, 0.0, 0.10)
    tinta = PRETO()
    inc = math.radians(12)
    caixa((1.1, 0.02, 1.15), (0, 0.10, 0.86), amarelo, 0.012, (inc, 0, 0))
    # Moldura
    def na_placa(x, z, f=0.0125):
        """Ponto da face da placa: z medido a partir do centro."""
        return (x, 0.10 + f * math.cos(inc) - z * math.sin(inc), 0.86 + f * math.sin(inc) + z * math.cos(inc))
    for x, z, lx, lz in ((0, 0.53, 1.02, 0.018), (0, -0.53, 1.02, 0.018), (0.51, 0, 0.018, 1.07), (-0.51, 0, 0.018, 1.07)):
        caixa((lx, 0.004, lz), na_placa(x, z, 0.011), tinta, 0.0, (inc, 0, 0))
    r = (math.pi / 2 - inc, 0, math.pi)
    texto("POLÍCIA", na_placa(0, 0.34), 0.31, tinta, r, 0.022)
    texto("OPERAÇÃO", na_placa(0, 0.07), 0.235, tinta, r, 0.02)
    texto("Reduza e baixe", na_placa(0, -0.19), 0.175, tinta, r, 0.014)
    texto("os faróis", na_placa(0, -0.38), 0.175, tinta, r, 0.014)
    for x in (-0.45, 0.45):
        tubo((x, 0.225, 0.02), (x, -0.03, 1.40), 0.016, aco)
        tubo((x, -0.36, 0.02), (x, -0.03, 1.40), 0.016, aco)
        for y in (0.225, -0.36):
            caixa((0.05, 0.07, 0.025), (x, y, 0.0125), tinta, 0.008)
    tubo((-0.45, -0.22, 0.6), (0.45, -0.22, 0.6), 0.010, aco)
    # Saco de areia segurando o pe
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=7, radius=1, location=(0, -0.22, 0.08))
    o = bpy.context.object
    o.scale = (0.33, 0.14, 0.09)
    acabar(o, mat("Lona", "#8A8064", 0.95))
    exportar("placa_blitz")


def torre():
    limpar()
    aco, preto = METAL(), PRETO()
    am = mat("AmareloSinal", "#E3B23C", 0.45, 0.0, 0.10)
    luz = mat("LuzTorre", "#FFF1D6", 0.3, 0.0, 6.0)
    caixa((0.62, 0.42, 0.34), (0, 0, 0.36), am, 0.03, seg=3)
    caixa((0.46, 0.01, 0.16), (0, 0.213, 0.38), preto, 0.004)
    for i in range(5):
        caixa((0.42, 0.012, 0.012), (0, 0.22, 0.32 + i * 0.03), aco, 0.002, seg=1)
    for x in (-0.30, 0.30):
        for y in (-0.24, 0.24):
            tubo((x, y, 0.03), (x, y, 0.58), 0.013, aco)
        tubo((x, -0.24, 0.58), (x, 0.24, 0.58), 0.013, aco)
        cil(0.09, 0.05, (x * 1.12, -0.12, 0.09), preto, 0.012, (0, math.pi / 2, 0))
    for y in (-0.24, 0.24):
        tubo((-0.30, y, 0.58), (0.30, y, 0.58), 0.013, aco)
    tubo((0, 0, 0.5), (0, 0, 1.5), 0.026, aco)
    tubo((0, 0, 1.4), (0, 0, 2.55), 0.018, aco)
    cil(0.034, 0.07, (0, 0, 1.47), preto, 0.006)
    tubo((-0.42, 0, 2.55), (0.42, 0, 2.55), 0.016, aco)
    for x in (-0.29, 0.29):
        g = math.radians(-28)
        caixa((0.36, 0.07, 0.26), (x, 0.05, 2.58), preto, 0.014, (g, 0, 0))
        n = Vector((0, math.cos(g), math.sin(g)))
        caixa((0.31, 0.012, 0.21), Vector((x, 0.05, 2.58)) + n * 0.034, luz, 0.003, (g, 0, 0), 1)
    exportar("torre_luz")


def bafometro():
    limpar()
    preto = PRETO()
    corpo = mat("PlasticoCinza", "#42474B", 0.5)
    visor = mat("VisorVerde", "#9BC27E", 0.25, 0.0, 0.8)
    caixa((0.072, 0.034, 0.150), (0, 0, 0.075), corpo, 0.010, seg=3)
    caixa((0.054, 0.004, 0.040), (0, 0.0175, 0.112), preto, 0.0015)
    caixa((0.046, 0.002, 0.030), (0, 0.0200, 0.112), visor, 0.0008, seg=1)
    for i, x in enumerate((-0.018, 0, 0.018)):
        cil(0.0062, 0.005, (x, 0.018, 0.070), mat("AmareloSinal", "#E3B23C", 0.45) if i == 1 else preto, 0.001, (math.pi / 2, 0, 0), 14)
    for z in (0.02, 0.03, 0.04):
        caixa((0.05, 0.003, 0.003), (0, 0.0175, z), preto, 0.0008, seg=1)
    cil(0.0065, 0.055, (0.018, 0, 0.172), mat("Refletivo", "#E9E8E4", 0.35), 0.0012, lados=14)
    cil(0.011, 0.012, (0.018, 0, 0.152), preto, 0.002, lados=14)
    exportar("bafometro")


def bastao():
    limpar()
    verm = mat("LuzBastao", "#FF3A1E", 0.35, 0.0, 3.0)
    cil(0.017, 0.15, (0, 0, 0.075), PRETO(), 0.004)
    for z in (0.03, 0.055, 0.08, 0.105):
        cil(0.0185, 0.008, (0, 0, z), PRETO(), 0.002)
    cil(0.021, 0.02, (0, 0, 0.155), PRETO(), 0.004)
    cil(0.019, 0.30, (0, 0, 0.315), verm, 0.008)
    exportar("bastao")


for f in (cone, cavalete, placa, torre, bafometro, bastao):
    f()
