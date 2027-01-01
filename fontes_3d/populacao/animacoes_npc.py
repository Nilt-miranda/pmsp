"""Poses e gestos de civis → jogo/populacao/modelos/gestos.glb. Usa o boneco de fontes_3d/jogador/poses.py.
python ferramentas/jogo.py blender fontes_3d/populacao/animacoes_npc.py"""
import bpy, math, sys
sys.path.insert(0, 'D:/pmsp/fontes_3d/jogador')
from mathutils import Vector
from poses import *

SAIDA = 'D:/pmsp/jogo/populacao/modelos/gestos.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = FPS
bpy.ops.import_scene.gltf(filepath='D:/pmsp/jogo/jogador/modelos/policial.glb', bone_heuristic='BLENDER')
arm = bpy.data.objects['PolicialPM']; arm.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
for o in list(bpy.data.objects):
    if o is not arm: bpy.data.objects.remove(o)
for b in arm.pose.bones: b.rotation_mode = 'QUATERNION'
R = Rig(arm); L, D = 'Left', 'Right'; X = {L: 1, D: -1}; TAU = 2 * math.pi
s_ = lambda p, k=1, f=0: math.sin(TAU * (p * k + f))


def base(p, quadril=(0, 0, 0), tronco=0, cabeca=I, aberto=.10, peso=1.0, bracos=True, pernas=True, resp=1.0):
    """Em pé, respirando, com o peso passando de uma perna para a outra."""
    r = s_(p) * resp; q = Vector(quadril) + Vector((.014 * peso * s_(p, 1, .1), 0, -.012 + .002 * r))
    pose = Pose(R, q, ry(1.2 * peso * s_(p, 1, .1)) @ rx(tronco * .4))
    pose.tronco(rx(tronco * .35) @ ry(-.8 * peso * s_(p, 1, .1)), rx(tronco * .35 - r), I, cabeca @ rx(-tronco * .5), ry(-r), ry(r))
    for l in (L, D):
        x = X[l]
        if pernas: pose.perna(l, (x * aberto, .015 - .02 * x, .10), rz(x * 10), (x * .18, -1, 0))
        if bracos: pose.braco_fk(l, 3 + r, 14, 15 + 1.5 * r, 22)
    return pose


def reto(l, p, palma, dedos, polegar, cotovelo=None):
    p.braco(l, palma, dedos, polegar, cotovelo); return p


ciclo(R, 'ParadoCivil', 4, lambda p: base(p, cabeca=rz(5 * s_(p, 1, .3))))


def olhar(p):
    a = 48 * s_(p) * min(1, abs(s_(p)) * 1.6)
    q = base(p, cabeca=rz(a * .7) @ rx(2 * s_(p, 2)))
    return q
ciclo(R, 'OlharEmVolta', 5, olhar)


def maos_cabeca(q, x_=.050):
    for l in (L, D): x = X[l]; q.braco(l, (x * x_, .135, 1.70 + (q.P['Hips'].z - .95)), (-x * .75, .15, .45), (0, .1, -1), (x, .05, .1))
    return q
ciclo(R, 'MaosCabeca', 3, lambda p: maos_cabeca(base(p, cabeca=rx(6), bracos=False, aberto=.15)))


def maos_alto(p):
    q = base(p, bracos=False, aberto=.12, cabeca=rz(3 * s_(p)))
    for l in (L, D): x = X[l]; q.braco(l, (x * .33, -.14, 1.80 + .006 * s_(p, 2)), (x * .1, -.1, 1), (-x, .1, 0), (x, .1, -.6))
    return q
ciclo(R, 'MaosAlto', 3, maos_alto)


def ajoelhado(p, maos=True):
    q = base(p, (0, .03, -.475), 4, pernas=False, bracos=not maos, peso=.3)
    for l in (L, D): x = X[l]; q.perna(l, (x * .12, .40, .085), rx(-72), (x * .1, -1, -.3))
    return maos_cabeca(q) if maos else q
ciclo(R, 'Ajoelhado', 3, ajoelhado)


def algemado(p, tronco=3):
    q = base(p, tronco=tronco, bracos=False, cabeca=rx(7) @ rz(6 * s_(p)))
    for l in (L, D): x = X[l]; q.braco(l, (x * .035, .185, .985), (-x * .35, .05, -1), (-x * .2, 1, .1), (x, .55, -.1))
    return q
ciclo(R, 'Algemado', 4, algemado)


def revistado(p):
    q = base(p, tronco=6, bracos=False, aberto=.29, cabeca=rx(4))
    return maos_cabeca(q)
ciclo(R, 'Revistado', 3, revistado)


def conversar(p):
    q = base(p, cabeca=rz(5 * s_(p)) @ rx(4 * s_(p, 3)))
    g = max(0, s_(p, 2)); h = max(0, -s_(p, 2, .06))
    q.braco(D, (-.20 - .05 * g, -.27 - .05 * g, 1.10 + .10 * g), (.3 - .5 * g, -1, .25), (.1, .25, 1), (-.6, .4, -1))
    if h > .02: q.braco(L, (.22, -.22 - .06 * h, .98 + .10 * h), (-.2, -1, .1 + .2 * h), (-.2, .1, 1), (.6, .4, -1))
    else: q.braco(L, (.22, -.22, .98), (-.2, -1, .1), (-.2, .1, 1), (.6, .4, -1))
    return q
ciclo(R, 'Conversar', 4, conversar)


def discutir(p):
    q = base(p, tronco=7 + 3 * s_(p, 2), peso=2, cabeca=rz(8 * s_(p, 1)) @ rx(5 * s_(p, 3)))
    for l in (L, D):
        x = X[l]; g = .5 + .5 * s_(p, 2, 0 if l == D else .22)
        q.braco(l, (x * (.24 + .12 * g), -.30 - .08 * g, 1.08 + .26 * g), (x * .5 * g - x * .2, -1, .5), (-x * .3, .3, 1), (x * .8, .3, -1))
    return q
ciclo(R, 'Discutir', 2.4, discutir)


def cruzados(p):
    q = base(p, tronco=-2, bracos=False, cabeca=rz(4 * s_(p)))
    q.braco(D, (.135, -.165, 1.20), (1, .15, .12), (0, -.1, 1), (-.7, -.1, -1))
    q.braco(L, (-.125, -.205, 1.235), (-1, .25, .05), (0, -.1, 1), (.7, -.1, -1))
    return q
ciclo(R, 'BracosCruzados', 4, cruzados)


def nervoso(p):
    q = base(p, tronco=5, peso=2.4, bracos=False, cabeca=rz(16 * s_(p, 1, .2)) @ rx(8 + 3 * s_(p, 3)))
    t = .012 * s_(p, 6)
    q.braco(D, (-.025 + t, -.235, 1.02), (.75, -.5, -.35), (0, -.4, 1), (-.8, .3, -1))
    q.braco(L, (.030 - t, -.255, 1.03), (-.75, -.5, -.25), (0, -.4, 1), (.8, .3, -1))
    return q
ciclo(R, 'Nervoso', 3, nervoso)


def medo(p):
    t = .006 * s_(p, 5)
    q = base(p, (t, .10, -.44), 48, pernas=False, bracos=False, peso=0, cabeca=rx(18))
    for l in (L, D): x = X[l]; q.perna(l, (x * .13, .02 + x * .07, .10), rz(x * 14), (x * .35, -1, .1))
    c = q.P['Head'] + q.G['Head'] @ Vector((0, 0, .13))
    for l in (L, D): x = X[l]; q.braco(l, c + Vector((x * .07, .06, .05)), (-x * .8, .3, .3), (0, .3, -1), (x, -.6, .1))
    return q
ciclo(R, 'Medo', 1.6, medo)


def refem(p):
    q = base(p, tronco=-7, peso=.5, bracos=False, cabeca=rx(-6) @ rz(4 * s_(p, 2)))
    for l in (L, D): x = X[l]; q.braco(l, (x * .20, -.24, 1.34 + .008 * s_(p, 4)), (x * .1, -.15, 1), (-x, 0, .1), (x * .7, .2, -1))
    return q
ciclo(R, 'Refem', 2, refem)


def celular(p):
    q = base(p, cabeca=rx(26) @ rz(2 * s_(p)))
    q.braco(D, (-.055, -.27, 1.17), (.35, -.75, .55), (.35, -.1, 1), (-.7, .3, -1))
    return q
ciclo(R, 'Celular', 4, celular)


def telefone(p):
    q = base(p, cabeca=ry(5) @ rz(10 * s_(p)))
    c = q.P['Head'] + q.G['Head'] @ Vector((-.105, -.015, .10))
    q.braco(D, c, (.12, .15, 1), (.15, -1, .1), (-.8, -.4, -1))
    return q
ciclo(R, 'Telefone', 4, telefone)


def filmar(p):
    q = base(p, bracos=False, peso=.5)
    q.braco(D, (-.04, -.40, 1.60 + .004 * s_(p, 2)), (.25, -.35, 1), (1, 0, -.2), (-.6, .1, -1))
    q.braco(L, (.045, -.385, 1.565), (-.35, -.3, 1), (-1, 0, .1), (.6, .1, -1))
    return q
ciclo(R, 'Filmar', 3, filmar)


def sentar_chao(p):
    q = base(p, (0, .12, -.845), 22, pernas=False, bracos=False, peso=0, cabeca=rx(6) @ rz(6 * s_(p)))
    for l in (L, D):
        x = X[l]; q.perna(l, (x * .14, -.42, .10), rz(x * 8), (x * .3, -.4, 1))
        k = q.P[l + 'LowerLeg']; q.braco(l, k + Vector((-x * .02, -.06, .035)), (-x * .4, -1, -.35), (-x, .2, .2), (x, .3, -.3))
    return q
ciclo(R, 'SentarChao', 4, sentar_chao)


def chorar(p):
    q = base(p, tronco=16 + 2 * s_(p, 4), bracos=False, cabeca=rx(20))
    c = q.P['Head'] + q.G['Head'] @ Vector((0, -.135, .10))
    for l in (L, D): x = X[l]; q.braco(l, c + q.G['Head'] @ Vector((x * .035, 0, 0)), q.G['Head'] @ Vector((-x * .25, -.05, 1)), (x, .1, .1), (x * .5, -.3, -1))
    return q
ciclo(R, 'Chorar', 3, chorar)


def entregar(e):
    def f():
        q = base(0, tronco=4 * e, cabeca=rx(6 * e), bracos=True)
        a = q.basis()
        q2 = base(0, tronco=4 * e, cabeca=rx(6 * e)); q2.braco(D, (-.13, -.50, 1.16), (.1, -1, .1), (.6, .1, 1), (-.6, .3, -1))
        return mistura(a, q2.basis(), e)
    return f()
gravar(R, 'EntregarDocumento', [entregar(suave(min(1, i / 18))) for i in range(30)])


def acenar(p):
    q = base(p)
    e = suave(min(1, 4 * p)) * suave(min(1, 4 * (1 - p)))
    a = q.basis(); q2 = base(p); q2.braco(D, (-.36 + .05 * s_(p, 3), -.18, 1.62), (.25 * s_(p, 3), 0, 1), (1, .1, 0), (-.8, .1, -1))
    return mistura(a, q2.basis(), e)
gravar(R, 'Acenar', [acenar(i / 54) for i in range(55)])


def chamar(p):
    """Os dois braços esticados acima da cabeça, abrindo e fechando: tem de ser visto de dentro da viatura, a 30 m."""
    q = base(p, tronco=-2, peso=2.2, cabeca=rx(-3))
    for l in (L, D):
        x = X[l]; a = math.radians(30 + 34 * s_(p, 2)); o = q.P[l + 'UpperArm']
        d = Vector((x * math.sin(a), -.22, math.cos(a))).normalized()
        q.braco(l, o + d * .515, d, (-x * math.cos(a), 0, math.sin(a)), (x, .3, .1))
    return q
ciclo(R, 'Chamar', 1.8, chamar)


def apontar(p):
    q = base(p, tronco=3, cabeca=rz(3 * s_(p)))
    g = .02 * max(0, s_(p, 2))
    q.braco(D, (-.15, -.49 - g, 1.40 + g), (.05, -1, .03), (.5, 0, 1), (-.7, .2, -1))
    return q
ciclo(R, 'Apontar', 2.4, apontar)


def chutar(t):
    """Perna direita arma atrás, bate e volta."""
    arma = suave(min(1, t / .3)) * (1 - suave(min(1, max(0, t - .3) / .2))); bate = suave(min(1, max(0, t - .3) / .2)) * (1 - suave(min(1, max(0, t - .6) / .4)))
    q = base(0, (0, .03 * arma - .05 * bate, -.03), 4 * arma - 7 * bate, pernas=False, peso=0)
    q.perna(L, (.10, 0, .10), rz(8), (.15, -1, 0))
    q.perna(D, (-.10, .015 + .42 * arma - .46 * bate, .10 + .17 * arma + .14 * bate), rx(38 * arma - 14 * bate), (-.12, -1, 0))
    return q.basis()
gravar(R, 'Chutar', [chutar(i / 15) for i in range(16)])


def imobilizado(p):
    """De bruços, braços presos nas costas."""
    q = Pose(R, (0, -.05, -.83), rx(88)); q.tronco(rx(-3 + s_(p)), rx(-4), rx(-6), rz(62) @ rx(-10))
    for l in (L, D):
        x = X[l]; q.osso(l + 'UpperLeg', ry(-x * 5)); q.osso(l + 'LowerLeg', I); q.osso(l + 'Foot', rx(-55)); q.osso(l + 'Toes', I)
        c = q.P['Spine'] + Vector((x * .035, .02, .165)); q.braco(l, c, (-x * .5, .8, 0), (-x * .2, .1, 1), (x, 0, .35))
    return q
ciclo(R, 'Imobilizado', 2, imobilizado)

# malha mínima com um triângulo por osso: só para o Godot reconhecer o esqueleto
me = bpy.data.meshes.new('Ossos'); vs = []; fs = []
for i, b in enumerate(R.nomes): h = R.H[b]; vs += [h, h + Vector((.001, 0, 0)), h + Vector((0, 0, .001))]; fs.append((3 * i, 3 * i + 1, 3 * i + 2))
me.from_pydata(vs, [], fs); o = bpy.data.objects.new('Ossos', me); bpy.context.scene.collection.objects.link(o); o.parent = arm
for i, b in enumerate(R.nomes): o.vertex_groups.new(name=b).add([3 * i, 3 * i + 1, 3 * i + 2], 1, 'REPLACE')
o.modifiers.new('a', 'ARMATURE').object = arm
arm.animation_data_create(); arm.animation_data.action = bpy.data.actions['ParadoCivil']; arm.animation_data.action_slot = bpy.data.actions['ParadoCivil'].slots[0]
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format='GLB', use_selection=True, export_animations=True, export_animation_mode='ACTIONS',
                          export_force_sampling=True, export_optimize_animation_size=True, export_skins=True)
print("gestos:", sorted(a.name for a in bpy.data.actions))
