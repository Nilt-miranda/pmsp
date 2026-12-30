"""HT da PM visto de frente, para a tela do rádio. Saída: jogo/copom/imagens/ht.png (alfa).
Unidade: 1 = 10 mm. Frente = -Y. O visor fica liso e apagado; o jogo escreve por cima."""
import bpy, math
from mathutils import Vector
SAIDA = "D:/pmsp/jogo/copom/imagens/ht.png"
FONTE = "D:/pmsp/jogo/comum/fontes/Overpass.ttf"
bpy.ops.wm.read_factory_settings(use_empty=True)
cena = bpy.context.scene


def cor(h):
    h = h.lstrip("#")
    return tuple(((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (0, 2, 4)) + (1,)


def material(nome, hexa, rug, metal=0.0, grao=0.0):
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = cor(hexa)
    b.inputs["Roughness"].default_value = rug
    b.inputs["Metallic"].default_value = metal
    if grao:
        n = m.node_tree.nodes.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = 34
        n.inputs["Detail"].default_value = 3
        c = m.node_tree.nodes.new("ShaderNodeBump")
        c.inputs["Strength"].default_value = grao
        c.inputs["Distance"].default_value = .02
        g = m.node_tree.nodes.new("ShaderNodeNewGeometry")
        m.node_tree.links.new(g.outputs["Position"], n.inputs["Vector"])
        m.node_tree.links.new(n.outputs["Fac"], c.inputs["Height"])
        m.node_tree.links.new(c.outputs["Normal"], b.inputs["Normal"])
    return m


CORPO = material("corpo", "#1d1f21", .52, grao=.35)
BORRACHA = material("borracha", "#101112", .8, grao=.5)
PRETO = material("moldura", "#08090a", .16)
VISOR = material("visor", "#26301f", .3)
TECLA = material("tecla", "#33373a", .6, grao=.2)
TINTA = material("tinta", "#d9d6cc", .6)
LARANJA = material("emergencia", "#d8641c", .5)
METAL = material("metal", "#8b8e90", .3, 1.0)
ETIQ = material("etiqueta", "#cfc8b4", .75, grao=.3)
TINTA_ETIQ = material("tinta_etiqueta", "#1b1e21", .8)


def pronto(o, mat, chanfro, seg=4):
    o.data.materials.append(mat)
    if chanfro:
        b = o.modifiers.new("chanfro", "BEVEL")
        b.width, b.segments, b.limit_method = chanfro, seg, "ANGLE"
    for p in o.data.polygons:
        p.use_smooth = True
    n = o.modifiers.new("normais", "WEIGHTED_NORMAL")
    n.keep_sharp = True
    return o


def caixa(x, y, z, lx, ly, lz, mat, chanfro=.06, afina=1.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z))
    o = bpy.context.object
    o.scale = (lx, ly, lz)
    bpy.ops.object.transform_apply(location=False, scale=True)
    for v in o.data.vertices:
        if v.co.z < 0:
            v.co.x *= afina
    return pronto(o, mat, chanfro)


def cilindro(x, y, z, r, h, mat, chanfro=.05, r2=None, lados=48, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cone_add(vertices=lados, radius1=r, radius2=r if r2 is None else r2, depth=h, location=(x, y, z), rotation=rot)
    return pronto(bpy.context.object, mat, chanfro, 3)


def texto(t, x, y, z, tam, mat, giro=0.0):
    c = bpy.data.curves.new("t", "FONT")
    c.body, c.size, c.align_x, c.align_y, c.extrude = t, tam, "CENTER", "CENTER", .004
    c.font = bpy.data.fonts.load(FONTE, check_existing=True)
    o = bpy.data.objects.new("t", c)
    o.location, o.rotation_euler = (x, y, z), (math.radians(90), giro, 0)
    c.materials.append(mat)
    cena.collection.objects.link(o)


# Corpo: 68 mm de largura; z = 0 é o topo do corpo, desce até sair do quadro.
caixa(0, 0, -5.6, 6.8, 3.2, 11.2, CORPO, .42, .94)
for s in (-1, 1):                                      # laterais emborrachadas
    caixa(s * 3.36, .1, -5.6, .3, 2.3, 9.4, BORRACHA, .1)
    for i in range(9):
        caixa(s * 3.52, 0, -6.2 - i * .5, .08, 1.7, .2, BORRACHA, .03)
caixa(-3.58, -.2, -2.6, .22, 1.3, 2.2, BORRACHA, .1)   # PTT
caixa(0, -1.62, -3.42, 6.24, .16, 5.1, CORPO, .07)     # degrau do painel
caixa(0, -1.70, -3.44, 6.02, .12, 4.5, PRETO, .05)     # vidro
caixa(0, -1.765, -3.44, 5.7, .02, 4.16, VISOR, 0)
for i in range(11):                                    # alto-falante
    caixa(-1.72 + i * .25, -1.61, -.52, .1, .06, .3, BORRACHA, .03)
# Topo: antena, emergência, seletor de canal e volume
caixa(-2.2, .1, .16, 1.5, 1.8, .5, CORPO, .16)
cilindro(-2.2, .1, .75, .5, .8, BORRACHA, .08)
cilindro(-2.2, .1, 2.5, .36, 3.2, BORRACHA, .12, .29)
for i in range(10):
    bpy.ops.mesh.primitive_torus_add(major_radius=.365 - i * .006, minor_radius=.028, location=(-2.2, .1, 1.35 + i * .27),
                                     major_segments=40, minor_segments=8)
    pronto(bpy.context.object, BORRACHA, 0)
cilindro(-.75, .1, .2, .3, .5, LARANJA, .09)
for x, r, h in ((.72, .62, 1.05), (2.25, .52, .8)):
    cilindro(x, .1, .12, r + .1, .26, CORPO, .06)
    cilindro(x, .1, .2 + h / 2, r, h, BORRACHA, .1, r * .93)
    for i in range(22):
        a = math.tau * i / 22
        o = caixa(x + math.cos(a) * r * .97, .1 + math.sin(a) * r * .97, .2 + h / 2, .07, .07, h * .74, BORRACHA, .02)
        o.rotation_euler.z = a
    caixa(x, .1 - r * .97, .2 + h * .62, .06, .08, h * .42, TINTA, .02)
for s in (-1, 1):
    cilindro(s * 3.0, -1.5, -.5, .09, .1, METAL, .02, rot=(math.radians(90), 0, 0))
# Teclas de função e teclado
for i in range(3):
    caixa(-1.95 + i * 1.95, -1.64, -6.36, 1.5, .24, .44, TECLA, .1)
    for k in range(i + 1):
        caixa(-1.95 + i * 1.95 + (k - i / 2) * .16, -1.77, -6.36, .07, .02, .16, TINTA, 0)
letras = ["", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ"]
for i in range(9):
    x, z = -1.95 + (i % 3) * 1.95, -7.15 - (i // 3) * .84
    caixa(x, -1.64, z, 1.6, .26, .62, TECLA, .12)
    texto(str(i + 1), x - (.28 if letras[i] else 0), -1.78, z, .46, TINTA)
    if letras[i]:
        texto(letras[i], x + .32, -1.78, z, .2, TINTA)
# Etiqueta de almoxarifado, meio torta
e = caixa(2.05, -1.62, -.5, 1.5, .02, .42, ETIQ, .005)
e.rotation_euler.y = math.radians(-1.6)
texto("57º BPM/M  0143", 2.05, -1.64, -.5, .175, TINTA_ETIQ, math.radians(-1.6))

# Câmera frontal ortográfica: 100 px por unidade, topo do quadro em z = 4,2.
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cena.collection.objects.link(cam)
cam.data.type = "ORTHO"
cam.data.ortho_scale = 13.2
cam.location, cam.rotation_euler = (0, -30, -2.4), (math.radians(90), 0, 0)
cena.camera = cam


def luz(x, y, z, forca, tam, h):
    l = bpy.data.lights.new("l", "AREA")
    l.energy, l.size, l.color = forca, tam, cor(h)[:3]
    o = bpy.data.objects.new("l", l)
    o.location = (x, y, z)
    o.rotation_euler = (Vector((0, 0, -3)) - o.location).to_track_quat("-Z", "Y").to_euler()
    cena.collection.objects.link(o)


luz(-9, -11, 9, 2500, 5, "#fff3e2")
luz(11, -7, 3, 900, 4, "#cfe0ee")
luz(3, -2, 12, 700, 3, "#ffffff")
w = bpy.data.worlds.new("w")
cena.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = cor("#8a949c")
w.node_tree.nodes["Background"].inputs[1].default_value = .35
r = cena.render
r.engine = "CYCLES"
cena.cycles.device = "CPU"
cena.cycles.samples = 40
cena.cycles.use_denoising = True
r.threads_mode, r.threads = "FIXED", 6
r.film_transparent = True
cena.view_settings.view_transform = "Standard"
r.resolution_x, r.resolution_y = 832, 1320
r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGBA"
r.filepath = SAIDA
bpy.ops.render.render(write_still=True)
