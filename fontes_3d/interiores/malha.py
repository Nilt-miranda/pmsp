"""Núcleo de malha dos interiores: primitivas chanfradas com normais corretas, em coordenadas do Godot (Y para cima)."""
import math, random


def cor(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def _mm(a, b):
    return tuple(tuple(sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)) for i in range(3))


def _mv(m, v):
    return tuple(m[i][0] * v[0] + m[i][1] * v[1] + m[i][2] * v[2] for i in range(3))


def _rot(rx, ry, rz):
    """Matriz R = Ry * Rx * Rz (graus)."""
    a, b, c = (math.radians(v) for v in (rx, ry, rz))
    ca, sa, cb, sb, cc, sc = math.cos(a), math.sin(a), math.cos(b), math.sin(b), math.cos(c), math.sin(c)
    X = ((1, 0, 0), (0, ca, -sa), (0, sa, ca))
    Y = ((cb, 0, sb), (0, 1, 0), (-sb, 0, cb))
    Z = ((cc, -sc, 0), (sc, cc, 0), (0, 0, 1))
    return _mm(_mm(Y, X), Z)


def _norm(v):
    d = math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2) or 1.0
    return (v[0] / d, v[1] / d, v[2] / d)


def _cruz(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _soma(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


class Superficie:
    def __init__(self):
        self.v, self.n, self.c, self.uv, self.f = [], [], [], [], []


class Malha:
    """Acumula superfícies por material. `em(...)` empilha uma transformação para montar peças locais."""

    def __init__(self, semente=7):
        self.s = {}
        self.colisoes = []  # (centro, tamanho, giro_y em graus)
        self.R, self.T, self.giro = _rot(0, 0, 0), (0, 0, 0), 0.0
        self.rng = random.Random(semente)

    def em(self, x, y, z, ry=0.0, rx=0.0, rz=0.0):
        return _Em(self, x, y, z, ry, rx, rz)

    def _p(self, v):
        return _soma(_mv(self.R, v), self.T)

    def _add(self, mat, c, vs, ns, uvs, fs):
        """Orienta cada face pela média das normais dos vértices e guarda já transformado."""
        if isinstance(c, str):
            c = cor(c)
        s = self.s.setdefault(mat, Superficie())
        b = len(s.v)
        s.v += [self._p(v) for v in vs]
        s.n += [_mv(self.R, n) for n in ns]
        s.uv += uvs
        s.c += [c] * len(vs)
        for f in fs:
            p, q, r = vs[f[0]], vs[f[1]], vs[f[2]]
            g = _cruz([q[i] - p[i] for i in range(3)], [r[i] - p[i] for i in range(3)])
            m = [sum(ns[k][i] for k in f) for i in range(3)]
            f = tuple(b + i for i in f)
            s.f.append(f if g[0] * m[0] + g[1] * m[1] + g[2] * m[2] >= 0 else tuple(reversed(f)))

    def col(self, tam, pos, ry=0.0):
        """Caixa de colisão. pos = centro da base, como em `caixa`."""
        self.colisoes.append((self._p((pos[0], pos[1] + tam[1] / 2, pos[2])), tuple(tam), self.giro + ry))

    def caixa(self, mat, c, tam, pos, b=0.008, rx=0.0, ry=0.0, rz=0.0, col=False):
        """Caixa chanfrada; pos = centro da base (gira em torno do próprio centro)."""
        h = [max(t / 2, 0.0005) for t in tam]
        b = min(b, *(x * 0.8 for x in h))
        R = _rot(rx, ry, rz)
        cen = (pos[0], pos[1] + h[1], pos[2])
        vs, ns, uvs, idx = [], [], [], {}
        du, dv = self.rng.random() * 3, self.rng.random() * 3
        for e in range(3):
            o = [i for i in range(3) if i != e]
            if h[o[0]] < h[o[1]]:
                o.reverse()
            for s in (-1, 1):
                for sa in (-1, 1):
                    for sb in (-1, 1):
                        p, n, k = [0.0] * 3, [0.0] * 3, [0] * 3
                        p[e], p[o[0]], p[o[1]] = s * h[e], sa * (h[o[0]] - b), sb * (h[o[1]] - b)
                        n[e] = float(s)
                        k[e], k[o[0]], k[o[1]] = s, sa, sb
                        idx[(e, tuple(k))] = len(vs)
                        vs.append(_soma(_mv(R, p), cen))
                        ns.append(_mv(R, n))
                        uvs.append((p[o[0]] + du, p[o[1]] + dv))
        fs = []
        for e in range(3):
            o = [i for i in range(3) if i != e]

            def k(eixo_normal, s, sa, sb):
                t = [0] * 3
                t[e], t[o[0]], t[o[1]] = s, sa, sb
                return idx[(eixo_normal, tuple(t))]
            for s in (-1, 1):
                fs.append(tuple(k(e, s, sa, sb) for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))))
            for sa in (-1, 1):
                for sb in (-1, 1):
                    fs.append((k(o[0], -1, sa, sb), k(o[0], 1, sa, sb), k(o[1], 1, sa, sb), k(o[1], -1, sa, sb)))
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    fs.append(tuple(idx[(e, (sx, sy, sz))] for e in range(3)))
        self._add(mat, c, vs, ns, uvs, fs)
        if col:
            self.col(tam, pos, ry)

    def torno(self, mat, c, perfil, pos, n=16, rx=0.0, ry=0.0, rz=0.0):
        """Sólido de revolução em torno de Y. perfil = [(raio, altura)...] de baixo para cima, por fora."""
        R = _rot(rx, ry, rz)
        k, nn = len(perfil), []
        for i in range(k):
            segs = []
            for a, b in ((i - 1, i), (i, i + 1)):
                if 0 <= a and b < k:
                    dr, dy = perfil[b][0] - perfil[a][0], perfil[b][1] - perfil[a][1]
                    d = math.hypot(dr, dy)
                    if d > 1e-7:
                        segs.append((d, dy / d, -dr / d))
            if len(segs) == 2 and max(segs[0][0], segs[1][0]) < 2.2 * min(segs[0][0], segs[1][0]):
                m = (segs[0][1] + segs[1][1], segs[0][2] + segs[1][2])
                d = math.hypot(*m) or 1
                nn.append((m[0] / d, m[1] / d))
            else:
                nn.append(max(segs)[1:])
        vs, ns, uvs, fs = [], [], [], []
        for j in range(n + 1):
            a = 2 * math.pi * j / n
            ca, sa = math.cos(a), math.sin(a)
            for (r, y), m in zip(perfil, nn):
                vs.append(_soma(_mv(R, (r * ca, y, r * sa)), pos))
                ns.append(_mv(R, _norm((m[0] * ca, m[1], m[0] * sa))))
                uvs.append((a * max(r, 0.02), y))
        for j in range(n):
            for i in range(k - 1):
                a, b, d, e = j * k + i, j * k + i + 1, (j + 1) * k + i + 1, (j + 1) * k + i
                if perfil[i][0] < 1e-6 and perfil[i + 1][0] < 1e-6:
                    continue
                fs.append((a, b, d) if perfil[i][0] < 1e-6 else (a, b, e) if perfil[i + 1][0] < 1e-6 else (a, b, d, e))
        self._add(mat, c, vs, ns, uvs, fs)

    def cil(self, mat, c, r, h, pos, n=16, b=0.004, r2=None, rx=0.0, ry=0.0, rz=0.0):
        """Cilindro chanfrado; pos = centro da base. r2 = raio do topo."""
        r2 = r if r2 is None else r2
        b = min(b, r * 0.4, r2 * 0.4, h * 0.3)
        self.torno(mat, c, [(0, 0), (r - b, 0), (r, b), (r2, h - b), (r2 - b, h), (0, h)], pos, n, rx, ry, rz)

    def tubo(self, mat, c, pts, r=0.012, n=8, fechado=False):
        """Tubo ao longo de uma linha."""
        pts = [tuple(map(float, p)) for p in pts]
        if fechado:
            pts.append(pts[0])
        vs, ns, uvs, fs = [], [], [], []
        ref, dist, ult = None, 0.0, len(pts) - 1

        def dif(a, b):
            return [b[k] - a[k] for k in range(3)]
        for i, p in enumerate(pts):
            a, b = pts[max(i - 1, 0)], pts[min(i + 1, ult)]
            if fechado and i in (0, ult):
                a, b = pts[-2], pts[1]
            t = _norm(dif(a, b))
            if ref is None:
                ref = (0, 1, 0) if abs(t[1]) < 0.9 else (1, 0, 0)
            lado = _norm(_cruz(t, ref))
            ref = _cruz(lado, t)
            aj = 1.0
            if 0 < i:
                d1 = _norm(dif(pts[i - 1], p))
                aj = 1 / max(0.6, sum(d1[k] * t[k] for k in range(3)))
                dist += math.dist(p, pts[i - 1])
            for j in range(n + 1):
                g = 2 * math.pi * j / n
                d = tuple(lado[k] * math.cos(g) + ref[k] * math.sin(g) for k in range(3))
                vs.append(tuple(p[k] + d[k] * r * aj for k in range(3)))
                ns.append(d)
                uvs.append((dist, g * r))
        m = n + 1
        for i in range(ult):
            for j in range(n):
                fs.append((i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j))
        if not fechado:
            for i, s, t in ((0, -1, dif(pts[0], pts[1])), (ult, 1, dif(pts[-2], pts[-1]))):
                t = _norm(t)
                base = len(vs)
                for j in range(n):
                    vs.append(vs[i * m + j])
                    ns.append(tuple(s * t[k] for k in range(3)))
                    uvs.append((0, 0))
                fs.append(tuple(range(base, base + n)))
        self._add(mat, c, vs, ns, uvs, fs)

    def almofada(self, mat, c, tam, pos, r=None, k=3, rx=0.0, ry=0.0, rz=0.0, estufa=0.0):
        """Caixa bem arredondada (estofado, pão, travesseiro). estufa = barriga de cima e de baixo, em metros."""
        h = [t / 2 for t in tam]
        r = min(min(h) * 0.999, r or min(h))
        R = _rot(rx, ry, rz)
        cen = (pos[0], pos[1] + h[1], pos[2])
        vs, ns, uvs, fs = [], [], [], []
        lat = [(-90 + 90 * i / k, -1) for i in range(k + 1)] + [(90 * i / k, 1) for i in range(k + 1)]
        lon = [(90 * q + 90 * i / k, sx, sz) for q, (sx, sz) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1)))
               for i in range(k + 1)]
        lon.append(lon[0])
        for g, sx, sz in lon:
            for t, sy in lat:
                a, b = math.radians(g), math.radians(t)
                d = (math.cos(b) * math.cos(a), math.sin(b), math.cos(b) * math.sin(a))
                p = (sx * (h[0] - r) + d[0] * r, sy * (h[1] - r) + d[1] * r, sz * (h[2] - r) + d[2] * r)
                vs.append(_soma(_mv(R, p), cen))
                ns.append(_mv(R, d))
                uvs.append((p[0] + p[1], p[2] + p[1]))
        m = len(lat)
        for i in range(len(lon) - 1):
            for j in range(m - 1):
                fs.append((i * m + j, i * m + j + 1, (i + 1) * m + j + 1, (i + 1) * m + j))
        for j, s in ((0, -1), (m - 1, 1)):  # tampas, com ponto central que pode estufar
            b = len(vs)
            vs.append(_soma(_mv(R, (0, s * (h[1] + estufa), 0)), cen))
            ns.append(_mv(R, (0, s, 0)))
            uvs.append((0, 0))
            for i in range(len(lon) - 1):
                fs.append((b, i * m + j, (i + 1) * m + j))
        self._add(mat, c, vs, ns, uvs, fs)

    def quad(self, mat, c, larg, alt, pos, uv=(0, 0, 1, 1), rx=0.0, ry=0.0, rz=0.0):
        """Retângulo virado para +Z local, centrado em pos. uv = (u0, v do topo, u1, v da base), v para baixo."""
        R = _rot(rx, ry, rz)
        vs = [_soma(_mv(R, (a * larg / 2, b * alt / 2, 0)), pos) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        uvs = [(uv[0], 1 - uv[3]), (uv[2], 1 - uv[3]), (uv[2], 1 - uv[1]), (uv[0], 1 - uv[1])]
        self._add(mat, c, vs, [_mv(R, (0, 0, 1))] * 4, uvs, [(0, 1, 2, 3)])

    def plano(self, mat, c, origem, u, v, n, us, vs_, buraco):
        """Grade com furos: us/vs_ = cortes ao longo de u e v; buraco(uc, vc) diz se a célula fica de fora."""
        P, N, U, F, nu = [], [], [], [], len(us)
        for b in vs_:
            for a in us:
                P.append(tuple(origem[k] + u[k] * a + v[k] * b for k in range(3)))
                N.append(n)
                U.append((a, b))
        for j in range(len(vs_) - 1):
            for i in range(nu - 1):
                if not buraco((us[i] + us[i + 1]) / 2, (vs_[j] + vs_[j + 1]) / 2):
                    a = j * nu + i
                    F.append((a, a + 1, a + nu + 1, a + nu))
        usados = sorted({i for f in F for i in f})
        m = {v: i for i, v in enumerate(usados)}
        self._add(mat, c, [P[i] for i in usados], [N[i] for i in usados], [U[i] for i in usados],
                  [tuple(m[i] for i in f) for f in F])


class _Em:
    def __init__(self, m, x, y, z, ry, rx, rz):
        self.m, self.a = m, (x, y, z, ry, rx, rz)

    def __enter__(self):
        m = self.m
        self.antes = (m.R, m.T, m.giro)
        x, y, z, ry, rx, rz = self.a
        m.T = m._p((x, y, z))
        m.R = _mm(m.R, _rot(rx, ry, rz))
        m.giro += ry
        return m

    def __exit__(self, *_):
        self.m.R, self.m.T, self.m.giro = self.antes
