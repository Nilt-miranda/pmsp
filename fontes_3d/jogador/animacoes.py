"""Gera jogador/modelos/animacoes.glb: a biblioteca de animações de todos os personagens.
python ferramentas/jogo.py blender fontes_3d/jogador/animacoes.py [fotos [Nome ...]]
Ciclos de locomoção duram 1 s, pé esquerdo toca o chão em t=0. Passada em metros por ciclo: ver PASSADA."""
import bpy, math, sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from mathutils import Vector
from poses import *

SAIDA = 'D:/pmsp/jogo/jogador/modelos/animacoes.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.scene.render.fps = FPS
bpy.ops.import_scene.gltf(filepath='D:/pmsp/jogo/jogador/modelos/policial.glb', bone_heuristic='BLENDER')
arm = bpy.data.objects['PolicialPM']; corpo = bpy.data.objects['Corpo']
arm.animation_data_clear()
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
bpy.data.objects.remove(bpy.data.objects['Icosphere'])
for b in arm.pose.bones: b.rotation_mode = 'QUATERNION'
R = Rig(arm); L, D = 'Left', 'Right'; X = {L: 1, D: -1}
TAU = 2 * math.pi
cos = lambda p, f=0: math.cos(TAU * (p - f)); sen = lambda p, f=0: math.sin(TAU * (p - f))


# ---------- locomoção ----------
def pe_no_ciclo(lado, p, c):
    """Tornozelo, giro do pé e dos dedos na fase p do próprio pé (0 = toca o chão)."""
    S, d = c['passada'], c['apoio']; dirx, diry = c['dir']; x = X[lado]
    giro = rz(c['pelve'] + x * c['ponta'])
    base = rz(c['pelve']) @ Vector((x * c['largura'], 0, 0))
    T0 = Vector((0, 0, .10)); BOLA = Vector((0, -.12, 0)); CALC = Vector((0, .055, 0))
    vai = Vector((dirx, diry, 0))
    def apoio(q):
        """posição do tornozelo apoiado; q em [0, d]"""
        s = S * (d * c['centro'] - q)
        cai = max(0, 1 - q / (d * .22)); sobe = max(0, (q / d - c['descola']) / (1 - c['descola']))
        a = c['calcanhar'] * cai - c['impulso'] * suave(min(1, sobe))  # + = ponta para cima
        piv = CALC if a > 0 else BOLA
        return base + vai * s + giro @ (piv + rx(-a) @ (T0 - piv)), a
    if p < d:
        t, a = apoio(p); ded = giro if a <= 0 else giro @ rx(-a)
        return t, giro @ rx(-a), ded
    u = (p - d) / (1 - d); t0, a0 = apoio(d); t1, a1 = apoio(0); v = -vai * S * (1 - d)
    h = ((1 + 2 * u) * (1 - u) ** 2, u * (1 - u) ** 2, u * u * (3 - 2 * u), u * u * (u - 1))
    t = t0 * h[0] + v * h[1] * c['solta'] + t1 * h[2] + v * h[3] * c['solta']
    t.z = t0.z * (1 - suave(u)) + t1.z * suave(u) + c['levanta'] * math.sin(math.pi * u ** c['cedo']) ** 1.5
    a = a0 * (1 - suave(min(1, u * 1.35))) + a1 * suave(max(0, (u - .45) / .55)) - c['pendura'] * math.sin(math.pi * min(1, u * 1.4))
    G = giro @ rx(-a)
    return t, G, G


def locomocao(**k):
    c = dict(dir=(0, -1), pelve=0, passada=1.4, apoio=.62, largura=.095, ponta=6, centro=.52, calcanhar=18, impulso=38, descola=.52,
             levanta=.07, cedo=.8, solta=1, pendura=8, baixa=.03, sobe=.016, fase_z=.31, balanco=.018, gira=6, incl=3, curva=2,
             braco=22, br0=2, cot=20, cot_v=10, cot_giro=14, fecha=11, cai=3, cabeca=1)
    c.update(k)
    def f(p):
        pose = Pose(R, (c['balanco'] * cos(p, .30), 0, -c['baixa'] + c['sobe'] * math.cos(2 * TAU * (p - c['fase_z']))),
                    rz(c['pelve']) @ rz(-c['gira'] * cos(p)) @ ry(c['cai'] * sen(p, .05)) @ rx(c['incl']))
        # o peito compensa a pelve e aponta para a frente do personagem
        sp = rz(-c['pelve'] * .5) @ rz(c['gira'] * cos(p)) @ ry(-c['cai'] * .6 * sen(p, .05)) @ rx(c['curva'])
        pose.tronco(sp, rz(-c['pelve'] * .5) @ rz(c['gira'] * .9 * cos(p)) @ rx(c['curva']))
        Gh = rz(c['gira'] * .25 * cos(p)) @ rx(c['incl'] * .3 + c['cabeca'] * math.cos(2 * TAU * (p - .1)))
        pose.abs('Neck', pose.G['Chest'].lerp(Gh, .5).to_quaternion().to_matrix()); pose.abs('Head', Gh)
        for l in (L, D):
            q = p if l == L else (p + .5) % 1
            t, G, ded = pe_no_ciclo(l, q, c)
            pose.perna(l, t, G, rz(c['pelve']) @ Vector((X[l] * .12, -1, 0)), ded)
            b = -cos(q, .04)  # braço oposto à perna
            pose.braco_fk(l, c['br0'] + c['braco'] * b, c['fecha'], c['cot'] + c['cot_v'] * b, c['cot_giro'])
        return pose
    return f


# metros por ciclo de cada clipe (copiado em jogo/jogador/animacoes.gd)
PASSADA = dict(Andar=1.42, Trote=2.35, Correr=3.55, AndarTras=1.15, AndarEsquerda=1.2, AndarDireita=1.2, AgachadoAndar=1.05)
ciclo(R, 'Andar', 1, locomocao(passada=1.42))
ciclo(R, 'Trote', 1, locomocao(passada=2.35, apoio=.40, largura=.075, ponta=3, centro=.46, calcanhar=8, impulso=48, descola=.45, levanta=.17, cedo=.75,
      pendura=22, baixa=.055, sobe=-.028, fase_z=.20, balanco=.010, gira=8, incl=7, curva=3, braco=30, br0=2, cot=78, cot_v=12, cot_giro=20, fecha=9, cai=3))
ciclo(R, 'Correr', 1, locomocao(passada=3.55, apoio=.29, largura=.055, ponta=2, centro=.42, calcanhar=4, impulso=55, descola=.40, levanta=.30, cedo=.72,
      pendura=30, baixa=.065, sobe=-.036, fase_z=.145, balanco=.006, gira=11, incl=12, curva=3, braco=46, br0=4, cot=92, cot_v=16, cot_giro=20, fecha=8, cai=3))
ciclo(R, 'AndarTras', 1, locomocao(dir=(0, 1), passada=1.15, centro=.45, calcanhar=-14, impulso=-10, descola=.7, levanta=.06, incl=1, braco=-10, cot=22, cot_v=4, gira=-4))
for nome, s in (('AndarEsquerda', 1), ('AndarDireita', -1)):
    ciclo(R, nome, 1, locomocao(dir=(s, 0), pelve=s * 48, passada=1.2, largura=.10, calcanhar=8, impulso=26, levanta=.06, braco=9, gira=3, cot=22, incl=2))


def parado(p, amp=1.0, aberto=.115):
    resp = math.sin(TAU * p)
    pose = Pose(R, (.008 * math.sin(TAU * p + 1), 0, -.012 + .002 * resp), ry(.6 * math.sin(TAU * p + 1)))
    pose.tronco(rx(1), rx(-1.0 * resp * amp), I, rz(2.5 * math.sin(TAU * p + 2)) @ rx(1.0 * resp), ry(-1.2 * resp), ry(1.2 * resp))
    for l in (L, D):
        x = X[l]
        pose.perna(l, (x * aberto, .02 - .02 * x, .10), rz(x * 10), (x * .18, -1, 0))
        pose.braco_fk(l, 3 + .8 * resp, 11, 17 + 1.5 * resp, 22)
    return pose
ciclo(R, 'Parado', 4, parado)


def agachado(p):
    r = math.sin(TAU * p)
    pose = Pose(R, (0, .06, -.36 + .003 * r), rx(16))
    pose.tronco(rx(10), rx(6 - r), rx(-10), rx(-18))
    pose.perna(L, (.13, -.20, .10), rz(8), (.25, -1, 0)); pose.perna(D, (-.13, .20, .145), rz(-12) @ rx(24), (-.3, -1, 0), rz(-12))
    pose.braco_fk(L, 30, 6, 62, 30); pose.braco_fk(D, 22, 6, 58, 30)
    return pose
ciclo(R, 'Agachado', 4, agachado)


def agachado_andar(p):
    c = dict(dir=(0, -1), pelve=0, passada=1.05, apoio=.64, largura=.12, ponta=8, centro=.55, calcanhar=8, impulso=30, descola=.5, levanta=.09, cedo=.8, solta=1, pendura=5)
    pose = Pose(R, (.015 * cos(p, .3), .03, -.33 + .012 * math.cos(2 * TAU * (p - .3))), rz(-5 * cos(p)) @ rx(18))
    pose.tronco(rz(5 * cos(p)) @ rx(10), rz(4 * cos(p)) @ rx(6), rx(-12), rx(-18))
    for l in (L, D):
        q = p if l == L else (p + .5) % 1
        t, G, ded = pe_no_ciclo(l, q, c); pose.perna(l, t, G, (X[l] * .25, -1, 0), ded)
        pose.braco_fk(l, 26 - 12 * cos(q), 6, 58, 30)
    return pose
ciclo(R, 'AgachadoAndar', 1, agachado_andar)


# Pulo e PuloCorrendo não tocam sozinhos: corpo.gd escolhe o instante pela velocidade vertical (0 = saindo do chão, 0,5 = no alto, 1 = quase no chão).
def no_ar(incl, tronco, pe_e, pe_d, br_e, br_d, cabeca=-6):
    """pe = (tornozelo, giro do pé); br = (frente, abre, cotovelo)."""
    pose = Pose(R, (0, 0, 0), rx(incl)); pose.tronco(rx(tronco), rx(tronco * .6), I, rx(cabeca))
    for l, (t, a), (f, ab, c) in ((L, pe_e, br_e), (D, pe_d, br_d)):
        pose.perna(l, t, rx(a), (X[l] * .12, -1, 0)); pose.braco_fk(l, f, ab, c, 16)
    return pose
chaves(R, 'Pulo', [
    (0, no_ar(4, 0, ((.10, .03, .07), 42), ((-.10, .07, .07), 46), (78, -2, 38), (72, -2, 38), -8)),
    (.5, no_ar(10, 5, ((.13, -.20, .36), 14), ((-.12, .20, .30), 48), (48, -14, 46), (28, -16, 46), -4)),
    (1, no_ar(5, 4, ((.13, -.13, .13), 6), ((-.13, .06, .12), 18), (30, -22, 34), (22, -22, 34), 8))])
chaves(R, 'PuloCorrendo', [
    (0, no_ar(13, 3, ((.08, -.32, .46), 6), ((-.08, .42, .20), 62), (-34, 2, 70), (62, 2, 80), -8)),
    (.5, no_ar(12, 5, ((.09, -.46, .40), -6), ((-.09, .46, .42), 74), (-26, -12, 56), (58, -10, 62), -8)),
    (1, no_ar(8, 4, ((.09, -.34, .15), -12), ((-.09, .34, .34), 58), (-6, -16, 48), (34, -16, 52), 2))])

def flexao(quadril, incl, tronco, br, pe_y=.03):
    """Joelhos dobrados com os pés no chão: 0 = tomando impulso, 1 = amortecendo a queda."""
    pose = Pose(R, quadril, rx(incl)); pose.tronco(rx(tronco), rx(tronco * .6), rx(-tronco * .5), rx(-incl * .6))
    for l in (L, D):
        x = X[l]; pose.perna(l, (x * .13, pe_y - .04 * x, .10), rz(x * 10), (x * .25, -1, 0)); pose.braco_fk(l, *br, 16)
    return pose
chaves(R, 'Flexao', [(0, flexao((0, .10, -.20), 22, 8, (-42, 2, 24))), (1, flexao((0, .12, -.27), 24, 9, (34, -10, 44)))])


# ---------- em pé, só tronco ----------
def base(giro=0, inclina=0, quadril=(0, 0, -.02), abre=.12, avanco=.06):
    """Pernas em base estável, pé esquerdo um pouco à frente."""
    pose = Pose(R, quadril, rz(giro * .3))
    pose.tronco(rz(giro * .3) @ rx(inclina * .5), rz(giro * .4) @ rx(inclina * .5))
    pose.abs('Neck', rx(inclina * .4)); pose.abs('Head', rx(2))
    pose.perna(L, (abre, .02 - avanco, .10), rz(8), (.15, -1, 0)); pose.perna(D, (-abre, .02 + avanco, .10), rz(-14), (-.2, -1, 0))
    return pose

def pistola(pose, palma, frente=(0, -1, 0), cima=(0, 0, 1), esquerda=True):
    f = Vector(frente).normalized(); c = Vector(cima); c = (c - f * c.dot(f)).normalized()
    p = Vector(palma)
    pose.braco(D, p, f, c, (-1, .1, -.55))
    if esquerda: pose.braco(L, p + f * .022 - c * .012 + Vector((.030, 0, 0)), f * .92 + Vector((-.38, 0, -.10)), c, (1, .1, -.55))
    return pose

def mirar(r=0, recuo=0):
    pose = base(0, 6)
    pose.osso('LeftShoulder', rz(-16) @ ry(-13)); pose.osso('RightShoulder', rz(16) @ ry(13))
    return pistola(pose, (0, -.51 + recuo, 1.685 - .079 + .0015 * r))
ciclo(R, 'Mirar', 2, lambda p: mirar(math.sin(TAU * p)))

def arma_baixa(r=0):
    pose = base(0, 3); pose.osso('LeftShoulder', rz(-8)); pose.osso('RightShoulder', rz(8))
    return pistola(pose, (0, -.36, 1.13 + .002 * r), (0, -.72, -.69), (0, -.69, .72))
ciclo(R, 'ArmaBaixa', 3, lambda p: arma_baixa(math.sin(TAU * p)))

def fuzil(pose, palma, frente, cima=(0, 0, 1)):
    f = Vector(frente).normalized(); c = Vector(cima); c = (c - f * c.dot(f)).normalized(); dir_ = f.cross(c)  # direita dele
    p = Vector(palma)
    pose.braco(D, p, f, c, (-.8, .15, -.8))
    # mão esquerda por baixo do guarda-mão: palma para cima, dedos para a frente e a direita
    pose.braco(L, p + f * .24 + c * .03, f * .75 + dir_ * .45 + c * .35, dir_ * -.75 + c * .5, (.35, -.1, -1))
    return pose

def mirar_fuzil(r=0):
    pose = base(-24, 7); pose.osso('LeftShoulder', rz(-16) @ ry(-10)); pose.osso('RightShoulder', rz(6) @ ry(9))
    pose.abs('Head', ry(-7) @ rx(6))
    return fuzil(pose, (0, -.345, 1.685 - .1385 + .0015 * r), (0, -1, 0))
ciclo(R, 'MirarFuzil', 2, lambda p: mirar_fuzil(math.sin(TAU * p)))

def fuzil_baixo(r=0):
    pose = base(-10, 2); pose.osso('LeftShoulder', rz(-8)); pose.osso('RightShoulder', rz(3))
    return fuzil(pose, (-.10, -.27, 1.17 + .002 * r), (.42, -.62, -.66), (.25, -.45, .85))
ciclo(R, 'FuzilBaixo', 3, lambda p: fuzil_baixo(math.sin(TAU * p)))

def solta(pose, l=L):
    pose.braco_fk(l, 6, 9, 30, 20); return pose
def no_coldre():
    pose = base(-6, 4); pose.osso('RightShoulder', rx(6))
    solta(pose); pose.braco(D, (-.245, .02, 1.02), (0, -.45, -.9), (0, -.9, .45), (-.6, 1, .1)); return pose
def saque_meio(): return pistola(base(0, 5), (-.06, -.28, 1.30), (0, -.95, -.15))
chaves(R, 'Sacar', [(0, solta(solta(base()), D)), (.22, no_coldre()), (.38, saque_meio()), (.6, mirar())])

def recarga(palma_e, dedos=(-.2, -.3, .9), pol=(0, -1, .2), incl=0):
    pose = base(0, 5); pose.abs('Head', rx(16))
    pose.osso('LeftShoulder', rz(-8)); pose.osso('RightShoulder', rz(12))
    pistola(pose, (-.03, -.36, 1.42 + incl), (.25, -.9, .35), (-.35, .25, .9), False)
    pose.braco(L, palma_e, dedos, pol, (.6, .2, -1))
    return pose
chaves(R, 'Recarregar', [(0, mirar()), (.3, recarga((.05, -.34, 1.33))), (.7, recarga((.17, -.13, 1.03), (.0, -.2, -1), (-.5, -1, 0))),
                         (1.05, recarga((.03, -.32, 1.30))), (1.2, recarga((.005, -.345, 1.365), incl=.012)), (1.4, recarga((.02, -.33, 1.36))), (1.8, mirar())])

def guarda(giro=-22, me=(.10, -.33, 1.50), md=(-.07, -.24, 1.46), incl=8, fe=(-.2, -.75, .6), fd=(.25, -.7, .65)):
    pose = base(giro, incl, (0, 0, -.05), .14, .14); pose.osso('LeftShoulder', rz(-8)); pose.osso('RightShoulder', rz(8)); pose.abs('Head', rx(8))
    pose.braco(L, me, fe, (-.7, .2, .6), (.35, .0, -1)); pose.braco(D, md, fd, (.7, .2, .6), (-.35, .0, -1)); return pose
cruzado = lambda: guarda(20, (.13, -.22, 1.48), (.0, -.60, 1.50), 12, fd=(.1, -1, .05))
jab = lambda: guarda(-34, (.02, -.60, 1.52), (-.09, -.20, 1.46), 10, fe=(-.05, -1, .05))
chaves(R, 'Soco', [(0, guarda()), (.13, jab()), (.30, guarda()), (.40, guarda(-28)), (.55, cruzado()), (.80, guarda()), (1.0, guarda())])
bloq = lambda r=0: guarda(-8, (.075, -.24, 1.62 + .003 * r), (-.075, -.24, 1.61 + .003 * r), 14, fe=(-.05, .05, 1), fd=(.05, .05, 1))
ciclo(R, 'Bloquear', 2, lambda p: bloq(math.sin(TAU * p)))

def algemar(k):
    pose = base(0, 12, (0, 0, -.03)); pose.abs('Head', rx(24)); pose.osso('LeftShoulder', rz(-10)); pose.osso('RightShoulder', rz(10))
    pose.braco(L, (.07 - .01 * k, -.42, 1.03), (-.35, -.9, -.15), (-.3, 0, 1))
    pose.braco(D, (-.07 + .03 * k, -.42 + .02 * k, 1.05 + .03 * k), (.35, -.9, -.2 - .3 * k), (.3, -.1, 1)); return pose
chaves(R, 'Algemar', [(0, algemar(0)), (.5, algemar(1)), (.8, algemar(.1)), (1.3, algemar(.8)), (1.6, algemar(-.2)), (2, algemar(0))])

def radio(r=0):
    pose = base(0, 2); pose.abs('Head', rz(6) @ rx(8)); solta(pose, D); pose.osso('LeftShoulder', rz(-6))
    pose.braco(L, (.050, -.215, 1.525 + .002 * r), (-.62, -.28, .73), (-.35, .9, .1), (.55, -.1, -1)); return pose
ciclo(R, 'Radio', 2, lambda p: radio(math.sin(TAU * p)))


# ---------- corpo inteiro ----------
def imobilizar(k=0):
    pose = Pose(R, (0, .10, -.52 + .01 * k), rx(34)); pose.tronco(rx(14), rx(10), rx(-14), rx(-6), rz(-10), rz(10))
    pose.perna(L, (.20, -.16, .10), rz(16), (.4, -1, 0)); pose.perna(D, (-.14, .38, .16), rz(-6) @ rx(62), (-.15, -1, -.3), rz(-6) @ rx(10))
    pose.braco(L, (.10, -.52, .34 + .01 * k), (-.1, -.75, -.6), (-1, 0, .1)); pose.braco(D, (-.11, -.50, .33 - .01 * k), (.1, -.75, -.6), (1, 0, .1)); return pose
ciclo(R, 'Imobilizar', 2, lambda p: imobilizar(math.sin(TAU * p)))

# Sentar, Dirigir, Pilotar e Garupa: contato com o banco 0,45 m acima da origem.
def sentado(r=0):
    pose = Pose(R, (0, .02, -.405), rx(-6)); pose.tronco(rx(3), rx(3 - r), rx(1), rx(1 + .5 * r))
    for l in (L, D):
        x = X[l]; pose.perna(l, (x * .13, -.44, .10), rz(x * 8), (x * .12, -1, .6))
        pose.braco(l, (x * .135, -.30, .655), (-x * .15, -.95, -.22), (-x, -.1, .15), (x * .7, .6, -.6))
    return pose
ciclo(R, 'Sentar', 4, lambda p: sentado(math.sin(TAU * p)))

def dirigindo(r=0):
    pose = Pose(R, (0, .03, -.40), rx(-17)); pose.tronco(rx(4), rx(5 - r), rx(5), rx(6), rz(-5), rz(5))
    for l in (L, D):
        x = X[l]; pose.perna(l, (x * .12, -.68, .27), rz(x * 6) @ rx(-22), (x * .14, -1, 1))
        pose.braco(l, (x * .165, -.41, .78), (-x * .35, -.8, .45), (-x * .35, .15, 1), (x * .7, .1, -1))
    return pose
ciclo(R, 'Dirigir', 4, lambda p: dirigindo(math.sin(TAU * p)))

def moto(r=0, garupa=False):
    pose = Pose(R, (0, .02, -.40), rx(4 if garupa else 13)); pose.tronco(rx(3), rx(4 - r), rx(-6), rx(-3 if garupa else -9), rz(-6), rz(6))
    for l in (L, D):
        x = X[l]; pose.perna(l, (x * .19, .02 if not garupa else -.05, .15 if not garupa else .20), rz(x * 5) @ rx(4), (x * .35, -1, .5))
        if garupa: pose.braco(l, (x * .16, -.26, .64), (-x * .1, -.95, -.3), (-x, -.1, .1), (x * .8, .6, -.5))
        else: pose.braco(l, (x * .32, -.52, .75), (-x * .12, -.95, -.25), (-x, -.1, .1), (x * .9, .3, -.5))
    return pose
ciclo(R, 'Pilotar', 3, lambda p: moto(math.sin(TAU * p)))
ciclo(R, 'Garupa', 3, lambda p: moto(math.sin(TAU * p), True))

def deitado(r=0):
    """De costas, cabeça para trás da origem; o apoio (cama) é z = 0."""
    pose = Pose(R, Vector((0, 0, .125 - .95)), rx(-90)); pose.tronco(rx(1), rx(1 - .8 * r), rx(8), rz(12) @ rx(6))
    pose.perna(L, (.12, -.84, .10), rx(-68) @ rz(14), (.35, 0, 1)); pose.perna(D, (-.12, -.80, .10), rx(-66) @ rz(-18), (-.5, 0, 1))
    pose.braco(L, (.07, .13, .255 + .006 * r), (-.9, -.3, -.1), (0, .8, .4), (1, .2, -.4)); pose.braco_fk(D, -2, 2, 22, 40); return pose
ciclo(R, 'Dormir', 5, lambda p: deitado(math.sin(TAU * p)))

def supino(k):
    """k 0 = barra no peito, 1 = braços estendidos. Banco em z = 0."""
    pose = Pose(R, Vector((0, 0, .125 - .95)), rx(-90)); pose.tronco(rx(-3), rx(-4), rx(6), rx(2))
    for l in (L, D):
        x = X[l]; pose.perna(l, (x * .24, -.42, -.35), rz(x * 14), (x * .3, -1, .6))
        pose.braco(l, (x * .34, .40 + .06 * k, .33 + .33 * k), (-x * .1, .12, 1), (-x, 0, 0), (x * 1, -.45, -.3))
    return pose
ciclo(R, 'Supino', 2.6, lambda p: supino(suave(.5 - .5 * math.cos(TAU * p))))

def agacha(k):
    pose = Pose(R, (0, .16 * k, -.015 - .40 * k), rx(2 + 26 * k)); pose.tronco(rx(3 + 4 * k), rx(2), rx(-8 * k), rx(-14 * k))
    c = pose.pos('Neck') + pose.G['Chest'] @ Vector((0, .10, .0))
    for l in (L, D):
        x = X[l]; pose.perna(l, (x * .17, .03, .10), rz(x * 18), (x * .4, -1, 0))
        pose.braco(l, c + pose.G['Chest'] @ Vector((x * .34, -.03, -.0)), (-x * .1, -.2, 1), (-x, 0, 0), (x * .4, .5, -1))
    return pose
ciclo(R, 'Agachamento', 3, lambda p: agacha(suave(.5 - .5 * math.cos(TAU * p))))

def caido():
    pose = Pose(R, Vector((0, 0, .135 - .95)), rz(12) @ rx(84) @ rz(14)); pose.tronco(rx(4), rx(-4) @ rz(-4), rx(-6), rz(46) @ rx(-4))
    pose.perna(L, (.24, .72, .09), rx(118), (.6, -.6, -.6)); pose.perna(D, (-.05, .84, .08), rx(124) @ rz(8), (-.2, 0, -1))
    pose.braco(L, (.42, -.72, .05), (-.1, -.9, -.1), (-1, .1, .1), (1, 0, .3)); pose.braco(D, (-.40, -.28, .05), (-.4, -.8, -.1), (1, -.4, 0), (-1, .5, .3)); return pose
def joelhos():
    pose = Pose(R, (0, .10, -.50), rx(24)); pose.tronco(rx(14), rx(8), rx(12), rx(10))
    pose.perna(L, (.14, .34, .15), rx(62), (.2, -1, -.4), rx(8)); pose.perna(D, (-.13, .38, .15), rx(62), (-.2, -1, -.4), rx(8))
    pose.braco_fk(L, 20, 0, 50, 30); pose.braco_fk(D, 10, 0, 40, 30); return pose
def queda():
    pose = Pose(R, (0, -.14, -.66), rz(6) @ rx(62)); pose.tronco(rx(6), rx(4), rx(-6), rz(20) @ rx(-10))
    pose.perna(L, (.2, .55, .12), rx(90), (.4, -1, -.6)); pose.perna(D, (-.1, .62, .12), rx(95), (-.2, -1, -.6))
    pose.braco(L, (.34, -.68, .10), (-.1, -.9, -.4), (-1, .1, .1), (1, 0, .3)); pose.braco(D, (-.36, -.50, .12), (0, -.9, -.4), (1, 0, 0), (-1, .5, .3)); return pose
chaves(R, 'Caido', [(0, parado(0)), (.45, joelhos()), (.8, queda()), (1.05, caido()), (1.3, caido())])


# ---------- saída ----------
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
if args and args[0] == 'fotos':
    N = 4
    sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'; sh = sc.display.shading
    sh.color_type = 'MATERIAL'; sh.show_cavity = True; sh.background_type = 'VIEWPORT'; sh.background_color = (.45, .5, .55); sh.show_shadows = True
    for m in bpy.data.materials:
        bs = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
        if bs: c = bs.inputs['Base Color'].default_value; m.diffuse_color = (c[0] ** .6, c[1] ** .6, c[2] ** .6, 1)
    bpy.ops.mesh.primitive_plane_add(size=6)
    cam = bpy.data.cameras.new('c'); co = bpy.data.objects.new('c', cam); sc.collection.objects.link(co); sc.camera = co; cam.lens = 62
    sc.render.resolution_x = sc.render.resolution_y = 300
    vistas = {'lado': (3.6, -1.2, 1.2), 'frente': (-1.6, -3.4, 1.4)}
    for nome in args[1:] or [a.name for a in bpy.data.actions]:
        a = bpy.data.actions[nome]; arm.animation_data_create(); arm.animation_data.action = a; arm.animation_data.action_slot = a.slots[0]
        f1 = a.frame_range[1]; lig = nome in PASSADA
        for v, p in vistas.items():
            for i in range(N):
                sc.frame_set(round(f1 * i / (N if lig else N - 1)))
                co.location = p; co.rotation_euler = (Vector((0, 0, .9)) - Vector(p)).to_track_quat('-Z', 'Y').to_euler()
                sc.render.filepath = f'D:/pmsp/capturas/jogador/anim/{nome}_{v}_{i}.png'; bpy.ops.render.render(write_still=True)
else:
    # malha mínima com um triângulo por osso: só para o Godot reconhecer o esqueleto
    bpy.data.objects.remove(corpo)
    me = bpy.data.meshes.new('Ossos'); vs = []; fs = []
    for i, b in enumerate(R.nomes):
        h = R.H[b]; vs += [h, h + Vector((.001, 0, 0)), h + Vector((0, 0, .001))]; fs.append((3 * i, 3 * i + 1, 3 * i + 2))
    me.from_pydata(vs, [], fs); o = bpy.data.objects.new('Ossos', me); bpy.context.scene.collection.objects.link(o); o.parent = arm
    for i, b in enumerate(R.nomes): o.vertex_groups.new(name=b).add([3 * i, 3 * i + 1, 3 * i + 2], 1, 'REPLACE')
    o.modifiers.new('a', 'ARMATURE').object = arm
    arm.animation_data_create(); arm.animation_data.action = bpy.data.actions['Parado']; arm.animation_data.action_slot = bpy.data.actions['Parado'].slots[0]
    bpy.ops.export_scene.gltf(filepath=SAIDA, export_animation_mode='ACTIONS', export_yup=True, export_optimize_animation_size=True, export_force_sampling=True)
    print('OK', SAIDA, len(bpy.data.actions), 'clipes')
