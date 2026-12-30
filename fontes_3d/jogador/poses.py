"""Boneco por matemática: monta poses do esqueleto padrão (FK + IK) e grava como ações do Blender.
Espaço do personagem: frente = -Y, esquerda dele = +X, cima = +Z. Ângulos em graus.
Cada osso guarda G (giro em relação à pose de repouso, em eixos do personagem) e P (posição da cabeça do osso)."""
import bpy, math
from mathutils import Matrix, Vector, Quaternion

I = Matrix.Identity(3)
FRENTE = Vector((0, -1, 0))
def rx(a): return Matrix.Rotation(math.radians(a), 3, 'X')
def ry(a): return Matrix.Rotation(math.radians(a), 3, 'Y')
def rz(a): return Matrix.Rotation(math.radians(a), 3, 'Z')
def eixo(v, a): return Matrix.Rotation(math.radians(a), 3, Vector(v))


def quadro(u, n):
    """Matriz com u na 1ª coluna e n ortogonalizado na 2ª."""
    u = u.normalized(); n = (n - u * n.dot(u)).normalized()
    return Matrix((u, n, u.cross(n))).transposed()


class Rig:
    def __init__(s, arm):
        s.arm = arm
        s.nomes = [b.name for b in arm.data.bones]
        s.pai = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}
        s.M = {b.name: b.matrix_local.copy() for b in arm.data.bones}
        s.H = {n: m.to_translation() for n, m in s.M.items()}
        # direção dos dedos, lado do polegar e centro da palma em repouso
        s.dedos = {l: (s.H[l + 'Hand'] - s.H[l + 'LowerArm']).normalized() for l in ('Left', 'Right')}
        s.polegar = {l: Vector((0, -1, 0)) for l in ('Left', 'Right')}
        s.palma = {}
        for l in ('Left', 'Right'):
            f = s.dedos[l]; dentro = Vector((-1 if l == 'Left' else 1, 0, 0))
            dentro = (dentro - f * dentro.dot(f)).normalized()
            s.palma[l] = f * .085 + dentro * .028

    def orient(s, lado, dedos, polegar):
        """G da mão com os dedos apontando para `dedos` e o polegar para `polegar`."""
        return quadro(Vector(dedos), Vector(polegar)) @ quadro(s.dedos[lado], s.polegar[lado]).transposed()


class Pose:
    def __init__(s, rig, quadril=(0, 0, 0), giro=I):
        s.r = rig; s.G = {'Hips': giro}; s.P = {'Hips': rig.H['Hips'] + Vector(quadril)}

    def pos(s, b):
        p = s.r.pai[b]
        return s.P[p] + s.G[p] @ (s.r.H[b] - s.r.H[p])

    def osso(s, b, D=I):
        """Gira o osso em relação ao pai."""
        s.P[b] = s.pos(b); s.G[b] = s.G[s.r.pai[b]] @ D

    def abs(s, b, G):
        s.P[b] = s.pos(b); s.G[b] = G

    def tronco(s, spine=I, chest=I, neck=I, head=I, ombro_e=I, ombro_d=I):
        for b, D in (('Spine', spine), ('Chest', chest), ('Neck', neck), ('Head', head), ('LeftShoulder', ombro_e), ('RightShoulder', ombro_d)):
            s.osso(b, D)

    def _ik(s, b1, b2, b3, alvo, polo, n_ref):
        """Dois ossos até `alvo`, com a dobra apontando para `polo`."""
        H = s.r.H; s.P[b1] = s.pos(b1); o = s.P[b1]
        a = (H[b2] - H[b1]).length; b = (H[b3] - H[b2]).length
        d = alvo - o; L = max(abs(a - b) + .01, min(d.length, (a + b) * .9985)); d.normalize()
        k = polo - d * polo.dot(d)
        k = k.normalized() if k.length > 1e-4 else FRENTE
        ca = (a * a + L * L - b * b) / (2 * a * L)
        dobra = o + d * a * ca + k * a * math.sqrt(max(0, 1 - ca * ca))
        fim = o + d * L; n = d.cross(-k)
        u0 = (H[b2] - H[b1]).normalized(); f0 = (H[b3] - H[b2]).normalized()
        s.G[b1] = quadro(dobra - o, n) @ quadro(u0, u0.cross(n_ref)).transposed()
        s.P[b2] = dobra
        s.G[b2] = quadro(fim - dobra, n) @ quadro(f0, u0.cross(n_ref)).transposed()
        s.P[b3] = fim

    def perna(s, lado, tornozelo, pe=I, joelho=None, dedos=None):
        s._ik(lado + 'UpperLeg', lado + 'LowerLeg', lado + 'Foot', Vector(tornozelo), Vector(joelho or (0, -1, 0)), Vector((0, 1, 0)))
        s.G[lado + 'Foot'] = pe; s.P[lado + 'Toes'] = s.pos(lado + 'Toes'); s.G[lado + 'Toes'] = pe if dedos is None else dedos

    def braco(s, lado, palma, dedos, polegar, cotovelo=None):
        """Leva o centro da palma até `palma`."""
        G = s.r.orient(lado, dedos, polegar)
        pulso = Vector(palma) - G @ s.r.palma[lado]
        x = 1 if lado == 'Left' else -1
        a, b, c = lado + 'UpperArm', lado + 'LowerArm', lado + 'Hand'
        s._ik(a, b, c, pulso, Vector(cotovelo or (x * .35, .25, -1)), Vector((0, -1, 0)))
        rel = (s.G[b].transposed() @ G).to_quaternion(); ax = s.r.dedos[lado]
        ang = 2 * math.atan2(Vector((rel.x, rel.y, rel.z)).dot(ax), rel.w)
        ang = (ang + math.pi) % (2 * math.pi) - math.pi
        s.G[b] = s.G[b] @ Matrix.Rotation(ang * .6, 3, ax)
        s.G[c] = G

    def braco_fk(s, lado, frente=0, fecha=11, cotovelo=14, giro=10, mao=I):
        x = 1 if lado == 'Left' else -1; H = s.r.H
        a, b, c = lado + 'UpperArm', lado + 'LowerArm', lado + 'Hand'
        u0 = (H[b] - H[a]).normalized(); n0 = u0.cross(FRENTE).normalized()
        s.osso(a, rx(-frente) @ ry(x * fecha) @ eixo(u0, x * giro))
        s.osso(b, eixo(n0, cotovelo)); s.osso(c, mao)

    def basis(s):
        """Transformação local (loc, quat) de cada osso para gravar no Blender."""
        r = s.r; W = {}; saida = {}
        for b in r.nomes:
            if b not in s.G: s.osso(b)
        for b in r.nomes:
            W[b] = Matrix.Translation(s.P[b]) @ (s.G[b] @ r.M[b].to_3x3()).to_4x4()
        for b in r.nomes:
            p = r.pai[b]
            m = (r.M[p].inverted() @ r.M[b]).inverted() @ (W[p].inverted() @ W[b]) if p else r.M[b].inverted() @ W[b]
            saida[b] = (m.to_translation(), m.to_quaternion())
        return saida


def mistura(a, b, t):
    return {k: (a[k][0].lerp(b[k][0], t), a[k][1].slerp(b[k][1], t)) for k in a}


def suave(t): return t * t * (3 - 2 * t)


FPS = 30
def gravar(rig, nome, quadros):
    """quadros: lista de basis, um por quadro (30 fps)."""
    act = bpy.data.actions.new(nome); act.use_fake_user = True
    slot = act.slots.new('OBJECT', rig.arm.name)
    cb = act.layers.new('base').strips.new(type='KEYFRAME').channelbag(slot, ensure=True)
    n = len(quadros)
    for b in rig.nomes:
        ant = None; qs = []
        for q in quadros:
            v = q[b][1].copy()
            if ant and ant.dot(v) < 0: v.negate()
            ant = v; qs.append(v)
        canais = [('rotation_quaternion', i, [q[i] for q in qs]) for i in range(4)]
        if b == 'Hips': canais += [('location', i, [q[b][0][i] for q in quadros]) for i in range(3)]
        for prop, i, vals in canais:
            fc = cb.fcurves.new(f'pose.bones["{b}"].{prop}', index=i, group_name=b)
            fc.keyframe_points.add(n)
            fc.keyframe_points.foreach_set('co', [x for k, v in enumerate(vals) for x in (k, v)])
            fc.keyframe_points.foreach_set('interpolation', [1] * n)
            fc.update()
    return act


def ciclo(rig, nome, segundos, f):
    """f(p) com p em [0,1): laço perfeito (último quadro = primeiro)."""
    n = round(segundos * FPS)
    qs = [f(i / n).basis() for i in range(n)]
    return gravar(rig, nome, qs + [qs[0]])


def chaves(rig, nome, lista):
    """lista: [(segundos, Pose)], interpolada com aceleração suave entre poses."""
    ks = [(t, p.basis()) for t, p in lista]; qs = []
    for i in range(round(ks[-1][0] * FPS) + 1):
        t = i / FPS; j = max(k for k in range(len(ks)) if ks[k][0] <= t + 1e-6)
        if j == len(ks) - 1: qs.append(ks[j][1]); continue
        a, b = ks[j], ks[j + 1]
        qs.append(mistura(a[1], b[1], suave((t - a[0]) / (b[0] - a[0]))))
    return gravar(rig, nome, qs)
