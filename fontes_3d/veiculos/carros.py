"""Gera os carros: jogo.py blender fontes_3d/veiculos/carros.py [tipo ...] [--foto]"""
import sys, pathlib
sys.path.insert(0, str(pathlib.Path(__file__).parent))
from lib import *
from mathutils import Euler
from perfis import *
from perfis import portas as medir_portas

J = 15  # pontos por meia seção


class Carro:
    def __init__(s, tipo):
        s.tipo, s.p, s.d = tipo, P[tipo], TIPOS[tipo]
        s.C, s.L, s.A = s.d["comprimento"], s.d["largura"], s.d["altura"]
        s.W = s.L / 2
        s.R = s.d["raio"]
        s.yd = s.C / 2 - s.d["balanco"]
        s.yt = s.yd - s.d["entre_eixos"]
        s.alto = s.A > 1.6
        s.piso = .24 if s.alto else .19
        s.pol = s.p.get("policia", False)
        s.cara = s.p.get("cara", "")
        s.tinta = "Branca" if s.pol else "Pintura"

    # --- lataria de baixo -------------------------------------------------------------------
    def secao(s, y):
        W, C2, p = s.W, s.C / 2, s.p
        df, dt = C2 - y, y + C2  # distância até a frente e até a traseira
        def fim(d, r, minimo, e=2.5):
            return 1 if d >= r else minimo + (1 - minimo) * (1 - (1 - max(d, 0) / r) ** e) ** (1 / e)
        w = W * fim(df, p["nariz"], .80) * fim(dt, p["cauda"] + .15, .86)
        zf = s.piso + .10 * (1 - fim(df, .5, 0)) + .12 * (1 - fim(dt, .5, 0))
        zs = interp(p["cintura"], y)
        zt = interp(p["topo"], y)
        zs, zt = min(zs, zt - .012), zt
        q = [(0, zf), (.55 * w, zf), (.88 * w, zf), (.965 * w, zf + .045), (.99 * w, zf + .13), (w, mistura(zf, zs, .45)),
             (.997 * w, mistura(zf, zs, .68)), (.990 * w, mistura(zf, zs, .86)), (.978 * w, zs - .03), (.95 * w, zs - .004)]
        for x in (.88, .70, .46, .22, 0):
            q.append((x * w, zs + (zt - zs) * math.sin(math.pi / 2 * min(1, (1 - x) * 1.7 + .12))))
        return q

    def inclina(s, y, z):
        """Rosto do carro recua para cima e por baixo do para-choque."""
        C2 = s.C / 2
        f = max(0, 1 - (C2 - y) / .55)
        t = max(0, 1 - (y + C2) / .45)
        zb = .52 if s.alto else .45
        r = lambda k: k * max(0, z - zb) ** 1.35 + .35 * max(0, .32 - z)
        return y - f * r(.34 if s.alto else .62) + t * r(.12)

    def baixo(s):
        C2 = s.C / 2
        n = 40
        ys = []
        for i in range(n + 1):  # mais seções nas pontas
            u = 2 * i / n - 1
            ys.append(C2 * (abs(u) ** .78 if abs(u) > 0 else 0) * (1 if u >= 0 else -1))
        bm = bmesh.new()
        S = []
        def anel(q, y0):
            a = [bm.verts.new((x, s.inclina(y0, z), z)) for x, z in q]
            b = [a[0]] + [bm.verts.new((-x, s.inclina(y0, z), z)) for x, z in q[1:-1]] + [a[-1]]
            return a, b
        def pano(A, B):
            for l in (0, 1):
                for j in range(J - 1):
                    v = (A[l][j], B[l][j], B[l][j + 1], A[l][j + 1])
                    v = list(dict.fromkeys(v))
                    if len(v) > 2:
                        bm.faces.new(v if l == 0 else v[::-1])
        for y in ys:
            S.append(anel(s.secao(y), y))
        for A, B in zip(S, S[1:]):
            pano(A, B)
        for sinal, A, yb in ((1, S[-1], C2), (-1, S[0], -C2)):  # frente e traseira abauladas
            q = s.secao(yb)
            cz = (q[0][1] + q[-1][1]) / 2
            ant = A
            for k, avanco in ((.94, .022), (.78, .040), (.45, .052), (.12, .056)):
                novo = anel([(x * k, cz + (z - cz) * k) for x, z in q], yb)
                for v in {*novo[0], *novo[1]}:
                    v.co.y += sinal * avanco
                pano(ant, novo)
                ant = novo
            borda = ant[0] + ant[1][1:-1][::-1]
            bm.faces.new(borda)
        corrigir_normais(bm)
        # materiais: 0 pintura, 1 preto, 2 lateral, 3 frente/capô, 4 traseira
        zp = s.piso + (.17 if s.p["arco"] == "largo" else .05)
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, zp), plane_no=(0, 0, 1), dist=1e-4)
        for f in bm.faces:
            c, nn = f.calc_center_median(), f.normal
            if nn.z < -.6 or c.z < zp:
                f.material_index = 1
            elif s.pol:
                f.material_index = 2
        if s.pol:  # cada face usa o pedaço da folha que olha para ela
            uv = bm.loops.layers.uv.verify()
            for f in bm.faces:
                c, nn = f.calc_center_median(), f.normal
                for l in f.loops:
                    x, y, z = l.vert.co
                    if nn.z > .55 and c.y > s.p["para"] - .35:
                        q = folha_capo(s.p, s.C, x, y)
                    elif abs(nn.y) > .62 and abs(nn.y) > abs(nn.x):
                        q = folha_ponta(FRENTE if c.y > 0 else TRAS, x, z)
                    else:
                        q = folha_lado(s.C, c.x > 0, y, z)
                    l[uv].uv = (q[0] / FOLHA[0], 1 - q[1] / FOLHA[1])
        o = objeto("baixo", bm, [s.tinta, "Preto", s.lateral() if s.pol else s.tinta])
        return o

    def lateral(s):
        return mat("Lateral_" + s.tipo, RAIZ / f"fontes_3d/veiculos/texturas/{s.tipo}/pintura.png")

    # --- cabine -----------------------------------------------------------------------------
    def cabine(s):
        p = s.p
        W = s.W
        wb, wt = W * .955, p["wt"] / .86 * W
        zb, zt = p["base"] - .02, s.A - .075
        fr = [0, .28, .55, .80, .95]
        jan = list(p["janelas"])
        if s.pol:  # vidro da porta até a quina: coluna fina, que não tapa a calçada de quem vai sentado
            jan[0] = (0, jan[0][1])
        cortes = sorted({0, 1, *[v for j in jan for v in j]})
        lado = []
        for a, b in zip(cortes, cortes[1:]):
            n = max(1, round((b - a) / .13))
            lado += [mistura(a, b, i / n) for i in range(n)]
        lado.append(1)
        def ponto_anel(h):
            hh = min(h, 1)
            yf = mistura(p["para"], p["y1"], hh) + .035 * math.sin(math.pi * hh)
            yr = mistura(p["vig"], p["y2"], hh) - .03 * math.sin(math.pi * hh)
            w = mistura(wb, wt, hh ** 1.2) + .022 * math.sin(math.pi * hh)
            z = mistura(zb, zt, h)
            bow, bor = .17 * mistura(1, .55, hh), .07
            rc = .07 if s.pol else .10
            q = []
            for x in fr:
                xx = x * (w - rc * .55)
                q.append(("f", xx, yf - bow * (xx / w) ** 2.2))
            y0 = yf - bow - rc * .9
            y1 = yr + bor + rc * .8
            q.append(("cf", w - rc * .16, y0 + rc * .42))
            for f in lado:
                q.append(("l", w, mistura(y0, y1, f)))
            q.append(("ct", w - rc * .16, y1 - rc * .40))
            for x in fr[::-1]:
                xx = x * (w - rc * .55)
                q.append(("t", xx, yr + bor * (xx / w) ** 2.2))
            return q, z
        hs = [0, .10, .36, .62, .86, .945, 1]
        bm = bmesh.new()
        aneis = []
        def anel(q, z, k=1, dz=0, cy=0, mostra=None):
            a = [bm.verts.new((x * k, cy + (y - cy) * k, z + dz)) for _, x, y in q]
            b = [a[0]] + [bm.verts.new((-x * k, cy + (y - cy) * k, z + dz)) for _, x, y in q[1:-1]] + [a[-1]]
            return a, b
        for h in hs:
            q, z = ponto_anel(h)
            aneis.append(anel(q, z))
        q, z = ponto_anel(1)
        cy = (p["y1"] + p["y2"]) / 2
        H = s.A - zt
        for k, dz in ((.972, .30), (.92, .52), (.80, .74), (.55, .92), (.25, .99)):
            aneis.append(anel(q, z, k, H * dz, cy))
        N = len(q)
        nq = [t for t, _, _ in q]
        vid = {}
        i0 = nq.index("l")
        for r, (A, B) in enumerate(zip(aneis, aneis[1:])):
            for l in (0, 1):
                for j in range(N - 1):
                    v = list(dict.fromkeys((A[l][j], A[l][j + 1], B[l][j + 1], B[l][j])))
                    if len(v) < 3:
                        continue
                    f = bm.faces.new(v if l == 0 else v[::-1])
                    if 1 <= r <= 3:
                        if nq[j] == "f" and nq[j + 1] == "f":
                            vid[f] = "para"
                        elif nq[j] == "t" and nq[j + 1] == "t" and not p.get("furgao"):
                            vid[f] = "vigia"
                        elif nq[j] == "l" and nq[j + 1] == "l":
                            m = (lado[j - i0] + lado[j - i0 + 1]) / 2
                            for k, (a, b) in enumerate(jan):
                                if a < m < b:
                                    vid[f] = f"jan{k}{l}"
        ult = aneis[-1]
        bm.faces.new(ult[0] + ult[1][1:-1][::-1])
        corrigir_normais(bm)
        # Casca inteira, ainda sem vidro separado, serve de molde para os adesivos.
        molde = bm.copy()
        grupos = {}
        for f, g in vid.items():
            grupos.setdefault(g, []).append(f)
        vidros = set()
        for g, fs in grupos.items():
            r = bmesh.ops.inset_region(bm, faces=fs, thickness=.020, depth=-.006, use_even_offset=True)
            for f in r["faces"]:
                f.material_index = 1
            vidros |= set(fs)
        for f in vidros:
            f.material_index = 2
        # Forro: avesso da cabine, para não se ver através do teto.
        forro = bm.copy()
        bmesh.ops.delete(forro, geom=[f for f in forro.faces if f.material_index == 2], context="FACES")
        for v in forro.verts:
            v.co -= v.normal * (.012 if s.pol else .022)
        bmesh.ops.reverse_faces(forro, faces=forro.faces)
        for f in forro.faces:  # teto de tecido, colunas e molduras escuras
            f.material_index = int(s.pol and f.calc_center_median().z < mistura(zb, zt, .93))
        bv = bm.copy()
        bmesh.ops.delete(bv, geom=[f for f in bv.faces if f.material_index != 2], context="FACES")
        for f in bv.faces:
            f.material_index = 0
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index == 2], context="FACES")
        s.vidros = objeto("Vidros", bv, ["Vidro"], suave=60)
        s.forro = objeto("forro", forro, ["Teto", "Coluna"] if s.pol else ["Forro"], suave=60)
        s.molde_cab = objeto("molde", molde, ["Preto"])
        if s.pol:
            s.pintar_cabine(bm)
        return objeto("cabine", bm, [s.tinta, "Preto", "Cinza", "Vermelho"], suave=50)

    def pintar_cabine(s, bm):
        """Teto e colunas da frente brancos, colunas de trás cinza, com o fecho vermelho da onda subindo até o teto."""
        p = s.p
        v = onda(p, s.d)[-1][0]  # onde a onda chega ao vidro
        xt = p["wt"] / .86 * s.W * .80
        cortes = [((0, y, 0), (0, 1, 0)) for y in (v - .042, v - .022, v + .022)] + [((l * xt, 0, 0), (1, 0, 0)) for l in (1, -1)] + [((0, p["y2"] + .16, 0), (0, 1, 0))]
        for co, no in cortes:
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, dist=1e-4)
        for f in bm.faces:
            if f.material_index:
                continue
            c = f.calc_center_median()
            if abs(c.x) < xt and c.z > s.A - .12 and c.y > p["y2"] + .16:
                continue
            if v - .022 < c.y < v + .022:
                f.material_index = 3
            elif c.y < v - .042:
                f.material_index = 2

    # --- montagem ---------------------------------------------------------------------------
    def montar(s):
        baixo = s.baixo()
        cab = s.cabine()
        s.casca = Casca([baixo, s.molde_cab])
        s.casca_baixo = Casca([baixo])
        det = bmesh.new()  # 0 preto, 1 metal, 2 pintura, 3 borracha
        s.frisos(det)
        s.frente(det)
        s.traseira(det)
        s.miudezas(det)
        ref = Liso(baixo)
        s.abrir(baixo)
        s.arcos(baixo, det)
        ref.aplicar(baixo)
        partes = [baixo, cab, objeto("det", det, ["Preto", "Metal", s.tinta, "Borracha"], suave=45)]
        bpy.data.objects.remove(s.molde_cab)
        s.carroceria = juntar("Carroceria", partes)
        s.interior()
        s.roda()
        if s.pol:
            s.policia()
        s.placas()

    def abrir(s, baixo):
        """Tira a tampa sob a cabine e recorta a caçamba."""
        p = s.p
        bm = bmesh.new()
        bm.from_mesh(baixo.data)
        fora = []
        for f in bm.faces:
            c = f.calc_center_median()
            if f.normal.z > .6 and c.z > .6 and p["vig"] + .12 < c.y < p["para"] - .16 - .17 * (abs(c.x) / s.W) ** 2 and abs(c.x) < s.W * .88:
                fora.append(f)
        bmesh.ops.delete(bm, geom=fora, context="FACES")
        bm.to_mesh(baixo.data)
        bm.free()
        if p.get("cacamba"):
            c = bmesh.new()
            y0, y1 = -s.C / 2 + .10, p["vig"] - .10
            caixa(c, (0, (y0 + y1) / 2, 1.25), (s.L * .84, y1 - y0, .82), .04, 0)
            # Recorte simples: a tampa de cima já é um painel plano, o fundo fica acima das caixas de roda.
            boleano(baixo, objeto("corte", c, ["Preto"]))

    def arcos(s, baixo, det):
        largo = s.p["arco"] == "largo"
        r = s.R + (.075 if s.alto else .055)
        for y in (s.yd, s.yt):
            for l in (1, -1):
                bm = bmesh.new()
                bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=r, radius2=r, depth=.42)
                bmesh.ops.transform(bm, matrix=Matrix.Translation((l * (s.W - .12), y, s.R)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), verts=bm.verts)
                boleano(baixo, objeto("roda", bm, ["Preto"]))
                # Moldura do arco, acompanhando a curva da lateral.
                esp = .055 if largo else .022
                ant = None
                for k in range(27):
                    a = math.radians(-14 + 208 * k / 26)
                    tir = []
                    for rr, fora in ((r - .004, .004), (r + .004, .016 if largo else .008), (r + esp * .8, .014 if largo else .006), (r + esp, -.004)):
                        yy, zz = y + rr * math.cos(a), s.R + rr * math.sin(a)
                        h, n = s.casca_baixo.raio((l * 3, y + max(rr, r + .01) * math.cos(a), max(zz, s.piso + .03)), (-l, 0, 0))
                        tir.append(None if h is None or zz < s.piso - .0 else det.verts.new((h.x + l * fora, yy, zz)))
                    if ant and all(tir) and all(ant):
                        for i in range(3):
                            f = det.faces.new((ant[i], ant[i + 1], tir[i + 1], tir[i]))
                            f.material_index = 0 if largo else 2
                            f.normal_update()
                            if f.normal.x * l < 0:
                                f.normal_flip()
                    ant = tir

    def frisos(s, bm):
        """Vão de porta, capô, tampa e para-choques, maçaneta e friso lateral."""
        p, c = s.p, s.casca
        W = s.W
        zb = s.piso + .10
        y0 = p["para"] - .17 - .10
        y1 = p["vig"] + .07 + .08
        sy = lambda f: mistura(y0, y1, f)
        jan = p["janelas"]
        za = p["base"] + .0
        portas = medir_portas(p, s.yt)
        s.portas = portas
        for l in (1, -1):
            for i, (a, b) in enumerate(portas):
                ztopo = lambda y: interp(p["cintura"], y) - .005
                if i == 0:
                    c.linha(bm, [(a, ztopo(a)), (a - .015, .62), (a - .05, zb + .08), (a - .12, zb)], l)
                fim = [(b, ztopo(b)), (b, .62), (b, zb)]
                if i == 1 and s.yt + s.R + .10 > b:  # porta traseira contorna a roda
                    rr = s.R + .15
                    fim = [(b, ztopo(b)), (b, s.R + .42)] + [(s.yt + rr * math.cos(t), s.R + rr * math.sin(t)) for t in (1.15, .85, .55, .30)] + [(s.yt + rr + .02, zb)]
                c.linha(bm, fim, l)
                c.linha(bm, [(a - .12 if i == 0 else a, zb), (fim[-1][0], zb)], l)
                # maçaneta
                yh = b + .17
                h, n = c.raio((l * 3, yh, za - .115), (-l, 0, 0))
                if h:
                    caixa(bm, h + n * .016, (.022, .17, .026), .010, 0 if s.alto else 2)
            # friso de borracha na soleira das janelas
            c.linha(bm, [(sy(.02), za + .012), (sy(.98), za + .012)], l, .020, .004)
            if not s.pol:
                c.linha(bm, [(portas[0][0] - .05, .47 if not s.alto else .55), (portas[-1][1] + .05, .47 if not s.alto else .55)], l, .045, .006)
        C2 = s.C / 2
        yc = p["para"] + .02
        yn = C2 - (.30 if s.alto else .38)
        cima = (0, 0, -1)
        for l in (1, -1):  # capô
            c.linha(bm, [(l * W * .86, yc - .10, 0), (l * W * .84, (yc + yn) / 2, 0), (l * W * .74, yn, 0)], 1, .009, .0015, 0, cima)
        c.linha(bm, [(x * W * .74, yn + .05 * (1 - x * x), 0) for x in (-1, -.6, -.2, .2, .6, 1)], 1, .009, .0015, 0, cima)
        if s.tipo == "sedan":
            c.linha(bm, [(x * W * .80, p["vig"] - .06, 0) for x in (-1, 0, 1)], 1, .009, .0015, 0, cima)

    def rosto(s, bm, sinal, cantos, **k):
        return s.casca_baixo.remendo(bm, cantos, (0, -sinal, 0), **k)

    def frente_viatura(s, bm):
        """Rosto da Duster (grade larga entre faróis baixos) ou da Trailblazer (grade alta em dois andares). Sem emblema de marca."""
        W, dus = s.W, s.cara == "duster"
        zc = interp(s.p["topo"], s.C / 2)
        R = lambda *a, **k: s.rosto(bm, 1, *a, **k)
        faixa = lambda z0, z1, w0, w1: [(-w0, z0), (w0, z0), (w1, z1), (-w1, z1)]
        g1 = zc - .045
        g0 = g1 - (.175 if dus else .30)
        gl = W * (.52 if dus else .50)
        R(faixa(g0 - .018, g1 + .010, gl * .95, gl * 1.04), mi=1, n=10, m=2, redondo=.10, afasta=.003)
        R(faixa(g0, g1, gl * .92, gl), mi=0, n=10, m=2, redondo=.10, afasta=.008)
        if dus:
            for k in range(3):  # colmeia: gomos em três fileiras desencontradas
                z = mistura(g0, g1, (k + .5) / 3)
                for i in range(-4, 5):
                    x = (i + (.5 if k == 1 else 0)) * gl * .205
                    if .045 < abs(x) < gl * .90:
                        R([(x - .030, z - .014), (x + .030, z - .014), (x + .030, z + .014), (x - .030, z + .014)], mi=3, n=1, m=1, redondo=0, afasta=.014, borda=.006)
            R([(0, g0 + .005), (.052, (g0 + g1) / 2), (0, g1 - .003), (-.052, (g0 + g1) / 2)], mi=1, n=4, m=4, redondo=0, afasta=.022)
        else:
            for z in (g0 + .035, g0 + .075, g0 + .115, g1 - .030, g1 - .060):
                R(faixa(z - .006, z + .006, gl * .90, gl * .92), mi=3, n=10, m=1, redondo=0, afasta=.014, borda=.006)
            zm = g1 - .125
            R(faixa(zm - .030, zm + .030, gl * 1.0, gl * 1.0), mi=2, n=10, m=1, redondo=0, afasta=.014)
            R(faixa(zm - .034, zm - .027, gl * 1.0, gl * 1.0), mi=1, n=10, m=1, redondo=0, afasta=.018, borda=.006)
            R(faixa(zm - .022, zm + .022, .085, .085), mi=1, n=6, m=3, redondo=.25, afasta=.021)
        # para-choque: boca de baixo, protetor claro e nichos de neblina
        z0 = s.piso + .10
        R(faixa(z0 + .02, z0 + .125, W * .46, W * .52), mi=0, n=10, m=2, redondo=.12, afasta=.004)
        for k in range(2):
            z = z0 + .05 + .04 * k
            R(faixa(z - .005, z + .005, W * .44, W * .46), mi=3, n=8, m=1, redondo=0, afasta=.010, borda=.005)
        R(faixa(z0 - .035, z0 - .002, W * .42, W * .46), mi=1, n=8, m=1, redondo=.1, afasta=.006)
        fa = bmesh.new()
        se = {1: bmesh.new(), -1: bmesh.new()}
        for l in (1, -1):
            def Q(pts):  # cantos dados do lado direito, na ordem de dentro para fora
                return pts if l > 0 else [(-pts[k][0], pts[k][1]) for k in (1, 0, 3, 2)]
            a, b = gl * 1.05, W * .975
            h0, h1 = g1 - (.165 if dus else .150), g1 + (.012 if dus else .020)
            q = [(a, h0 + (.012 if dus else .030)), (b, h0 + .045), (b, h1 + .015), (a, h1)]
            R(Q(q), mi=0, afasta=.005, redondo=.18, n=10, m=3)
            def m(f, g):
                x = mistura(a, b, f)
                return x, mistura(mistura(q[0][1], q[1][1], f), mistura(q[3][1], q[2][1], f), g)
            cel = lambda f0, f1, g0_, g1_: Q([m(f0, g0_), m(f1, g0_), m(f1, g1_), m(f0, g1_)])
            for f0, f1 in ((.10, .36), (.42, .68)):  # dois blocos cromados com a lente no meio
                R(cel(f0, f1, .30, .88), mi=1, afasta=.008, redondo=.35, n=5, m=3)
                s.rosto(fa, 1, cel(f0 + .035, f1 - .035, .38, .80), afasta=.013, redondo=.6, n=5, m=4)
            s.rosto(fa, 1, cel(.06, .72, .12, .20), afasta=.011, redondo=.1, n=8, m=1)  # luz diurna
            s.rosto(se[l], 1, cel(.77, .90, .30, .74), afasta=.010, redondo=.4, n=5, m=4)
            xn = W * .72
            R(Q([(xn - .085, z0 + .035), (xn + .085, z0 + .045), (xn + .085, z0 + .145), (xn - .085, z0 + .125)]), mi=0, n=4, m=3, redondo=.3, afasta=.006)
            R(Q([(xn - .035, z0 + .055), (xn + .035, z0 + .055), (xn + .035, z0 + .120), (xn - .035, z0 + .120)]), mi=1, n=4, m=4, redondo=1, afasta=.012)
        objeto("Farois", fa, ["Farol"])
        s._se = se
        s.zplaca_d = z0 + .075

    def frente(s, bm):
        if s.cara:
            return s.frente_viatura(bm)
        W, alto = s.W, s.alto
        zc = interp(s.p["topo"], s.C / 2)
        g0, g1 = zc - (.27 if alto else .20), zc - (.05 if alto else .06)
        gl = W * (.60 if alto else .52)
        # grade com filetes
        s.rosto(bm, 1, [(-gl * .92, g0), (gl * .92, g0), (gl, g1), (-gl, g1)], mi=0, n=10, m=4, redondo=.12, afasta=.004)
        for k in range(3 if alto else 2):
            z = mistura(g0, g1, (k + 1) / (4 if alto else 3))
            s.rosto(bm, 1, [(-gl * .93, z - .008), (gl * .93, z - .008), (gl * .93, z + .008), (-gl * .93, z + .008)], mi=1, n=10, m=1, redondo=0, afasta=.013, borda=.008)
        s.rosto(bm, 1, [(-.055, (g0 + g1) / 2 - .04), (.055, (g0 + g1) / 2 - .04), (.055, (g0 + g1) / 2 + .04), (-.055, (g0 + g1) / 2 + .04)], mi=1, n=8, m=6, redondo=1, afasta=.020)
        # tomada de ar e protetor de baixo
        z0 = s.piso + .13
        s.rosto(bm, 1, [(-W * .56, z0), (W * .56, z0), (W * .50, z0 + .13), (-W * .50, z0 + .13)], mi=0, n=10, m=2, redondo=.15, afasta=.003)
        fa = bmesh.new()
        se = {1: bmesh.new(), -1: bmesh.new()}
        for l in (1, -1):
            a, b = gl * 1.05, W * .97
            h0, h1 = g1 - (.17 if alto else .135), g1 + .012
            q = [(l * a, h0 + .015), (l * b, h0 + .045), (l * b, h1 + .02), (l * a, h1)]
            q = q if l > 0 else [q[1], q[0], q[3], q[2]]
            s.rosto(bm, 1, q, mi=0, afasta=.004, redondo=.3, n=10, m=6)
            m = lambda f, g: ((q[0] if l > 0 else q[1])[0] * (1 - f) + (q[1] if l > 0 else q[0])[0] * f, mistura(h0 + .03, h1 - .005, g))
            for f in (.24, .56):
                x, z = m(f, .50)
                rr = .038 if not alto else .046
                s.rosto(bm, 1, [(x - rr * 1.2, z - rr * 1.15), (x + rr * 1.2, z - rr * 1.15), (x + rr * 1.2, z + rr * 1.15), (x - rr * 1.2, z + rr * 1.15)], mi=1, afasta=.007, redondo=1, n=6, m=6)
                s.rosto(fa, 1, [(x - rr, z - rr), (x + rr, z - rr), (x + rr, z + rr), (x - rr, z + rr)], afasta=.012, redondo=1, n=6, m=6)
            x, z = m(.86, .5)
            s.rosto(se[l], 1, [(x - .024, z - .038), (x + .024, z - .038), (x + .024, z + .038), (x - .024, z + .038)], afasta=.009, redondo=.5, n=5, m=5)
            # farol de neblina
            s.rosto(bm, 1, [(l * W * .74 - .055, z0 + .05), (l * W * .74 + .055, z0 + .05), (l * W * .74 + .055, z0 + .13), (l * W * .74 - .055, z0 + .13)], mi=0, n=6, m=4, redondo=.8)
        objeto("Farois", fa, ["Farol"])
        s._se = se
        s.zplaca_d = z0 + .075

    def traseira(s, bm):
        W, C2, p = s.W, s.C / 2, s.p
        zc = interp(p["topo"], -C2)
        la, re = bmesh.new(), bmesh.new()
        for l in (1, -1):
            if s.cara == "trailblazer":  # lanterna larga, que entra na tampa
                z0, z1, x0 = zc - .30, zc - .10, W * .60
            elif s.cara == "duster":
                z0, z1, x0 = zc - .30, zc - .085, W * .70
            elif s.alto or s.tipo == "hatch":
                z0, z1, x0 = zc - .33, zc - .055, W * .73
            else:
                z0, z1, x0 = zc - .24, zc - .085, W * .48
            q = [(l * x0, z0), (l * W * .935, z0 + .01), (l * W * .935, z1), (l * x0, z1 - .01)]
            q = q if l > 0 else [q[1], q[0], q[3], q[2]]
            s.rosto(bm, -1, [(x + (.012 if x > min(a[0] for a in q) + .01 else -.012), z + (.012 if z > (z0 + z1) / 2 else -.012)) for x, z in q], mi=0, n=8, m=6, redondo=.25, afasta=.004)
            s.rosto(la, -1, q, n=8, m=6, redondo=.25, afasta=.012)
            xm = l * (x0 + W * .935) / 2
            hz = z0 + (z1 - z0) * .24
            s.rosto(re, -1, [(xm - .05, hz - .022), (xm + .05, hz - .022), (xm + .05, hz + .022), (xm - .05, hz + .022)], n=4, m=2, redondo=.4, afasta=.017)
            hz = z0 + (z1 - z0) * .50
            s.rosto(s._se[l], -1, [(xm - .05, hz - .022), (xm + .05, hz - .022), (xm + .05, hz + .022), (xm - .05, hz + .022)], n=4, m=2, redondo=.4, afasta=.017)
        objeto("Lanternas", la, ["Lanterna"])
        objeto("Re", re, ["Farol"])
        for l, n in ((1, "SetaD"), (-1, "SetaE")):
            objeto(n, s._se[l], ["Seta"])
        # nicho da placa, vão da tampa, para-choque
        s.zplaca_t = zc - (.21 if s.alto else .16 if s.tipo != "sedan" else .20)
        if s.tipo == "pickup":
            s.zplaca_t = s.piso + .26
        if s.pol:  # desce a placa: em cima dela vai o POLÍCIA MILITAR
            s.zplaca_t = zc - .315
        z = s.zplaca_t
        s.rosto(bm, -1, [(-.25, z - .09), (.25, z - .09), (.25, z + .09), (-.25, z + .09)], mi=0, n=6, m=3, redondo=.1)
        s.rosto(bm, -1, [(-.09, z + .10), (.09, z + .10), (.09, z + .125), (-.09, z + .125)], mi=1, n=4, m=1, redondo=.1, afasta=.012)
        zp = s.piso + .30
        c = s.casca_baixo
        c.linha(bm, [(x * W * .93, 0, zp + .03) for x in (-1, -.5, 0, .5, 1)], 1, .010, .0015, 0, (0, 1, 0))
        s.rosto(bm, -1, [(-W * .60, s.piso + .13), (W * .60, s.piso + .13), (W * .56, s.piso + .22), (-W * .56, s.piso + .22)], mi=0, n=8, m=2, redondo=.2)
        for l in (1, -1):
            xt = l * W * (.62 if s.cara == "duster" else .82 if s.cara else .66 if s.alto or s.tipo == "hatch" else .44)
            if s.tipo != "sedan":
                c.linha(bm, [(xt, 0, zc - .02), (xt, 0, zp + .03)], 1, .008, .0015, 0, (0, 1, 0))
        tubo(bm, [(W * .55, -C2 + .25, s.piso + .02), (W * .55, -C2 - .02, s.piso + .02)], .028, 1, 10)

    def miudezas(s, bm):
        p, W = s.p, s.W
        zb = p["base"]
        for l in (1, -1):  # retrovisores
            ye = p["para"] - .36
            h, n = s.casca.raio((l * 3, ye, zb + .06), (-l, 0, 0))
            x = h.x if h else l * W * .94
            t = 1.2 if s.alto else 1
            elipsoide(bm, (x + l * .115, ye + .015, zb + .085), (.095 * t, .055, .066 * t), 0 if s.pol else 2, *((10, 7) if s.pol else (14, 10)))
            caixa(bm, (x + l * .115, ye - .038, zb + .085), (.155 * t, .012, .095 * t), .005, 1)
            tubo(bm, [(x - l * .02, ye + .01, zb + .02), (x + l * .06, ye + .01, zb + .06)], .018, 0, 6)
            # limpador
            tubo(bm, [(l * .05 + .22 * l, p["para"] + .0, zb + .035), (l * .05 - .22, p["para"] - .055, zb + .10)], .007, 0, 4)
            if p.get("rack"):
                a, b = p["y1"] - .22, p["y2"] + .22
                xr = p["wt"] / .86 * W * .86
                q = [(l * xr, a + .06, s.A - .035), (l * xr, a, s.A + .012), (l * xr, (a + b) / 2, s.A + .022), (l * xr, b, s.A + .012), (l * xr, b - .06, s.A - .035)]
                tubo(bm, q, .016, 0, 6)
            if p.get("estribo"):
                caixa(bm, (l * (W * .96), (s.yd + s.yt) / 2, s.piso + .05), (.16, s.yd - s.yt - 2 * s.R - .26, .045), .018, 0)
        tubo(bm, [(0, p["y2"] + .12, s.A - .03), (0, p["y2"] - .02, s.A + (.14 if not s.alto else .10))], [.012, .003], 0, 5)
        if p.get("quebra_mato"):
            C2, z0 = s.C / 2, s.piso
            for l in (1, -1):  # duas chapas curvas em pé, com borracha na frente
                for a, b, m, r in ((0, .030, 0, .030), (.024, .012, 3, .020)):
                    tubo(bm, [(l * W * .40, C2 + .06 + a, z0 + .10), (l * W * .41, C2 + .15 + a, z0 + .24), (l * W * .41, C2 + .165 + a, z0 + .52), (l * W * .40, C2 + .13 + a, z0 + .72), (l * W * .39, C2 + .02 + a, z0 + .82)], r, m, 6)
            for z, k in ((.70, .15), (.44, .17), (.20, .13)):
                tubo(bm, [(-W * .40, C2 + k, z0 + z), (0, C2 + k + .015, z0 + z), (W * .40, C2 + k, z0 + z)], .021, 0, 6)
            for l in (1, -1):  # abas que protegem os faróis
                tubo(bm, [(l * W * .40, C2 + .13, z0 + .68), (l * W * .72, C2 + .02, z0 + .64), (l * W * .80, C2 - .08, z0 + .52), (l * W * .74, C2 + .02, z0 + .34), (l * W * .41, C2 + .15, z0 + .30)], .018, 0, 6)

    def interior(s):
        p, d, W = s.p, s.d, s.W
        b, z = d["banco"], -d["banco_z"]
        g = 1 if s.pol else 2  # a viatura gasta triângulos no painel: chanfro simples no resto
        bm = bmesh.new()  # 0 tecido, 1 painel
        x = s.L * .215
        zf = max(s.piso + .06, b - .36)
        y0, y1 = p["vig"] + .12, p["para"] - .05
        # cuba: assoalho e forros de porta
        caixa(bm, (0, (y0 + y1) / 2, zf), (W * 1.72, y1 - y0, .02), 0, 1)
        for l in (1, -1):
            caixa(bm, (l * W * .87, (y0 + y1) / 2, (zf + p["base"]) / 2), (.03, y1 - y0, p["base"] - zf), .01, 1, None, g)
        caixa(bm, (0, y0, (zf + p["base"]) / 2), (W * 1.72, .03, p["base"] - zf), 0, 1)
        if s.pol:  # peitoril: do forro da porta ao vidro, para a lataria branca não aparecer por dentro
            for l in (1, -1):
                caixa(bm, (l * W * .885, (y0 + y1) / 2 - .03, p["base"] + .008), (W * .135, y1 - y0 - .06, .038), 0, 4)
                caixa(bm, (l * W * .74, p["para"] - .205, p["base"] + .014), (W * .40, .21, .060), 0, 4)  # pé da coluna
            caixa(bm, (0, p["para"] - .12, p["base"] + .004), (W * 1.78, .16, .030), 0, 4)
        def banco(cx, y, larg, enc=True):
            caixa(bm, (cx, y + .06, b - .075), (larg, .50, .15), .05, 0, None, g)
            G = Euler((math.radians(14), 0, 0))
            caixa(bm, (cx, y - .24, b + .27), (larg * .96, .13, .60), .05, 0, G, g)
            if enc:
                caixa(bm, (cx, y - .335, b + .655), (larg * .48, .09, .17), .035, 0, G, g)
        for l in (1, -1):
            banco(l * x, z, .50)
        if "banco_tras_z" in d:
            yt = -d["banco_tras_z"]
            banco(0, yt, W * 1.5, False)
            for l in (1, -1):
                caixa(bm, (l * x, yt - .335, b + .62), (.22, .08, .13), .03, 0, None, g)
        # painel, console e capelinha
        yp = p["para"] - .30
        caixa(bm, (0, yp + .05, p["base"] - .10), (W * 1.70, .46, .26), .07, 1)
        caixa(bm, (-x, yp - .17, p["base"] + .015), (.34, .14, .07), .03, 1)
        caixa(bm, (0, yp - .30, b - .08), (.22, .60, .22), .04, 1, None, g)
        caixa(bm, (0, yp - .185, p["base"] - .10), (.24, .02, .13), .008, 0, None, g)
        if s.pol:
            caixa(bm, (.02, yp - .15, p["base"] + .06), (.22, .03, .15), .01, 0, None, 1)  # terminal da viatura
            caixa(bm, (.02, yp - .1665, p["base"] + .06), (.195, .004, .125), 0, 2)
            vazio("Terminal", (.02, yp - .170, p["base"] + .06))
            caixa(bm, (-x, yp - .2415, p["base"] + .018), (.27, .004, .052), 0, 2)  # mostrador atrás do volante
            vazio("Visor", (-x, yp - .245, p["base"] + .018))
            for cx in (-x - .19, -x + .19, .02 - .085, .02 + .085, x, W * .74):  # saídas de ar
                if abs(cx) < W * .80:
                    caixa(bm, (cx, yp - .183, p["base"] - .035), (.115, .012, .055), .010, 0, None, 1)
                    caixa(bm, (cx, yp - .190, p["base"] - .035), (.100, .006, .005), 0, 3)
            caixa(bm, (x, yp - .185, p["base"] - .135), (.38, .010, .085), .012, 1, None, 1)  # porta-luvas
            caixa(bm, (0, yp - .200, p["base"] - .135), (.17, .012, .050), .006, 0, None, 1)  # rádio
            for l in (1, -1):
                tubo(bm, [(l * .062, yp - .205, p["base"] - .135), (l * .062, yp - .222, p["base"] - .135)], .012, 3, 6)
            tubo(bm, [(0, yp - .36, b + .02), (.0, yp - .35, b + .11)], .010, 3, 6)  # câmbio
            elipsoide(bm, (0, yp - .35, b + .13), (.022, .026, .030), 0, 7, 5)
        o = objeto("interior", bm, ["Tecido", "Painel", "Tela", "Metal"] + ["Coluna"] * s.pol, suave=50)
        juntar("Interior", [o, s.forro])
        # volante
        vy, vz = z + .40, b + .30
        eixo = vazio("Volante", (-x, vy, vz), None, (math.radians(-22), 0, 0))
        v = bmesh.new()
        n = 24
        tubo(v, [(.172 * math.cos(t), 0, .172 * math.sin(t)) for t in (math.tau * k / n for k in range(n))], .015, 0, 7, circular=True)
        caixa(v, (0, -.005, 0), (.13, .045, .10), .02, 0)
        for a in (0, math.pi, -math.pi / 2):
            tubo(v, [(0, 0, 0), (.165 * math.cos(a), 0, .165 * math.sin(a))], .012, 0, 5)
        corrigir_normais(v)
        objeto("AroVolante", v, ["Couro"], eixo)
        for nome, l in (("PegaE", -1), ("PegaD", 1)):
            vazio(nome, (l * .172 * .97, 0, .035), eixo)

    def roda(s):
        R = s.R
        larg = .225 if s.alto else .19
        a = R * (.66 if s.alto else .68)  # raio do aro
        h = larg / 2
        bm = bmesh.new()  # face de fora em +X; 0 borracha, 1 aro, 2 preto
        torno(bm, [(-h * .80, a, 0), (-h, a + .012, 0), (-h, R - .035, 0), (-h * .80, R - .006, 0), (0, R, 0),
                   (h * .80, R - .006, 0), (h, R - .035, 0), (h * 1.02, a + .03, 0), (h * .93, a + .004, 1), (h * .90, a - .012, 1),
                   (h * .55, a - .022, 1), (-h * .5, a - .03, 2), (-h * .55, 0, 2)], 24)
        n = 6 if s.cara == "trailblazer" else 5
        xe = h * .74
        if s.cara == "duster":  # roda de aço da versão de frota: disco com furos e calota só no cubo
            xe = h * .50
            torno(bm, [(h * .55, a - .022, 1), (h * .30, a - .045, 1), (h * .34, a * .52, 1), (h * .62, a * .40, 1), (h * .60, a * .22, 1), (h * .60, 0, 1)], 24)
            for k in range(8):
                t = math.tau * k / 8
                c = Vector((h * .335, a * .72 * math.sin(t), a * .72 * math.cos(t)))
                e1, e2 = Vector((0, math.cos(t), -math.sin(t))), Vector((0, math.sin(t), math.cos(t)))
                vs = [bm.verts.new(c + e1 * .030 * math.cos(u) + e2 * .021 * math.sin(u) + Vector((.0035, 0, 0))) for u in (math.tau * i / 10 for i in range(10))]
                bm.faces.new(vs if (vs[1].co - vs[0].co).cross(vs[2].co - vs[1].co).x > 0 else vs[::-1]).material_index = 2
            n = 0
        for k in range(n):  # raios duplos
            for dlt in (-.17, .17):
                t = math.tau * k / n + dlt
                t2 = math.tau * k / n + dlt * .45
                p0 = Vector((xe + .005, .05 * math.sin(t2), .05 * math.cos(t2)))
                p1 = Vector((h * .82, (a - .012) * math.sin(t), (a - .012) * math.cos(t)))
                dd = (p1 - p0)
                lado = Vector((0, dd.z, -dd.y)).normalized()
                w0, w1 = .019, .024
                v = []
                for pp, w in ((p0, w0), (p1, w1)):
                    v.append([bm.verts.new(pp + lado * w * a_ + Vector((x_, 0, 0))) for a_, x_ in ((-1, -.028), (-.8, 0), (.8, 0), (1, -.028))])
                for i in range(3):
                    bm.faces.new((v[0][i], v[0][i + 1], v[1][i + 1], v[1][i])).material_index = 1
        torno(bm, [(xe - .03, .070, 1), (xe + .004, .064, 1), (xe + .014, .040, 1), (xe + .018, 0, 1)], 16)
        torno(bm, [(-h * .1, a * .74, 2), (h * .12, a * .74, 2), (h * .12, 0, 2)], 18)  # disco
        corrigir_normais(bm)
        # raios são abertos por trás: garante a face para fora
        for f in bm.faces:
            if f.material_index == 1 and len(f.verts) == 4 and abs(f.normal.x) > .5 and f.normal.x < 0 and f.calc_center_median().x > h * .4:
                f.normal_flip()
        # Trailblazer de patrulha roda com aro preto
        objeto("Roda", bm, ["Borracha", "AroPreto" if s.cara == "trailblazer" else "Aro", "Preto"], suave=32)

    def placas(s):
        # Vazios com a face voltada para fora; no jogo o +Z local vira a face da placa.
        for nome, sinal, z in (("PlacaD", 1, s.zplaca_d), ("PlacaT", -1, s.zplaca_t)):
            h, n = s.casca_baixo.raio((0, sinal * 5, z), (0, -sinal, 0))
            rz = math.atan2(n.z, math.hypot(n.x, n.y))
            if sinal > 0 and s.p.get("quebra_mato"):  # com o quebra-mato, a placa vai presa nele
                h, n = Vector((0, s.C / 2 + .165, s.piso + .32)), Vector((0, 1, 0))
            o = vazio(nome, h + n * (.034 if sinal > 0 else .020))
            # No glTF (y para cima) um objeto sem rotação tem +Z = -Y do Blender (traseira).
            o.rotation_euler = (-rz, 0, math.pi if sinal > 0 else 0)

    def policia(s):
        # giroflex em barra, com os dois lados piscando separados
        y = mistura(s.p["y1"], s.p["y2"], .20)
        z = s.A + .02
        w = s.W * 1.22
        base = bmesh.new()
        caixa(base, (0, y, z + .018), (w * .98, .25, .036), .014, 0, None, 1)
        for l in (1, -1):
            caixa(base, (l * w * .36, y, z - .02), (.05, .20, .06), .01, 0, None, 1)
        caixa(base, (0, y, z + .068), (.20, .25, .075), .02, 0)
        juntar("Carroceria", [s.carroceria, objeto("base", base, ["Preto"])])
        for l, n in ((-1, "GiroE"), (1, "GiroD")):
            bm = bmesh.new()
            m = (w * .5 + .10) / 2
            caixa(bm, (l * m, y, z + .074), (w * .5 - .10, .235, .082), .032, 0, None, 3)
            objeto(n, bm, ["Rubi" if l < 0 else "Azul"])  # vermelho do lado do motorista, azul do outro
        c = s.casca_baixo
        # prefixo: quarto traseiro dos dois lados, tampa (à direita da placa) e teto
        for nome, l in (("PrefixoD", 1), ("PrefixoE", -1)):
            h, n = c.raio((l * 3, s.yt - .20, s.p["base"] - .085), (-l, 0, 0))
            o = vazio(nome, h + n * .004)
            o.rotation_euler = (0, 0, l * math.pi / 2)
        h, n = c.raio((.39, -5, s.zplaca_t - .065), (0, 1, 0))  # abaixo da linha da lanterna, que é saltada e esconderia o fim
        vazio("PrefixoT", h + n * .012)
        h, n = s.casca.raio((0, mistura(s.p["y1"], s.p["y2"], .55), 5), (0, 0, -1))
        o = vazio("PrefixoC", h + n * .006)
        o.rotation_euler = (-math.pi / 2, 0, 0)  # lido por quem olha de trás e de cima
        # bandeira do Estado na coluna de trás
        bm = bmesh.new()
        yb = mistura(s.p["vig"], s.p["y2"], .42) + .175
        zb = s.p["base"] + .13
        for l in (1, -1):
            q = [(yb - .062, zb - .038), (yb + .062, zb - .038), (yb + .062, zb + .038), (yb - .062, zb + .038)]
            s.casca.remendo(bm, q if l > 0 else [q[1], q[0], q[3], q[2]], (-l, 0, 0), afasta=.003, n=3, m=3, redondo=0, borda=0, uv=True)
        lay = bm.loops.layers.uv.verify()
        x, y, w, h = BANDEIRA
        for f in bm.faces:
            for lp in f.loops:
                u, v = lp[lay].uv
                lp[lay].uv = ((x + u * w) / FOLHA[0], 1 - (y + (1 - v) * h) / FOLHA[1])
        s.carroceria = juntar("Carroceria", [s.carroceria, objeto("bandeira", bm, [s.lateral()])])


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    for tipo in [x for x in a if not x.startswith("--")] or list(P):
        limpar()
        c = Carro(tipo)
        c.montar()
        exportar(tipo)
        if "--foto" in a:
            # No Blender as rodas aparecem nos quatro cantos só para a foto.
            r = bpy.data.objects["Roda"]
            for l in (1, -1):
                for y in (c.yd, c.yt):
                    o = r.copy()
                    o.location = (l * c.d["bitola"] / 2, y, c.R)
                    o.rotation_euler = (0, 0, 0 if l > 0 else math.pi)
                    bpy.context.scene.collection.objects.link(o)
            r.hide_render = True
            retratar(f"D:/pmsp/capturas/veiculo_{tipo}", c.C, c.A * .45)
