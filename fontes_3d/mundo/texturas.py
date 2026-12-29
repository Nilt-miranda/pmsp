"""Texturas repetíveis do mundo. Rode com o python do venv de D:/pmsp_ferramentas."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import random, math

SAIDA = "D:/pmsp/jogo/mundo/texturas/"
rng = np.random.default_rng(7)
N = 512


def fbm(f0, oitavas, ganho=0.5):
    """Ruído periódico: soma de grades aleatórias interpoladas com volta."""
    total = np.zeros((N, N)); amp = 1; soma = 0
    for o in range(oitavas):
        f = f0 * 2 ** o
        g = rng.random((f, f))
        x = np.arange(N) * f / N
        i = x.astype(int); t = x - i; t = t * t * (3 - 2 * t)
        a = g[i % f]; b = g[(i + 1) % f]
        c = a * (1 - t[:, None]) + b * t[:, None]
        total += amp * (c[:, i % f] * (1 - t) + c[:, (i + 1) % f] * t)
        soma += amp; amp *= ganho
    total /= soma
    return (total - total.min()) / (total.max() - total.min())


def trincas():
    p = rng.random((26, 2)) * N
    y, x = np.mgrid[0:N, 0:N].astype(float)
    x += (fbm(8, 4) - .5) * 50; y += (fbm(8, 4) - .5) * 50
    d = []
    for q in p:
        dx = np.abs(x - q[0]) % N; dy = np.abs(y - q[1]) % N
        d.append(np.hypot(np.minimum(dx, N - dx), np.minimum(dy, N - dy)))
    d = np.sort(np.array(d), 0)
    v = np.clip(1 - (d[1] - d[0]) / 2.2, 0, 1)
    return v * (fbm(4, 2) > .5)


r = fbm(4, 6); g = fbm(64, 3, .8); b = trincas(); a = rng.random((N, N))
Image.fromarray((np.dstack([r, g, b, a]) * 255).astype("uint8"), "RGBA").save(SAIDA + "ruido.png")


def folhagem(nome, comprida, tons, semente):
    """Ramo com folhas miúdas, para os cartões das árvores."""
    random.seed(semente); T = 1024
    im = Image.new("RGBA", (T, T), (*tons[0], 0)); dr = ImageDraw.Draw(im)
    for camada in range(3):
        for _ in range(210):
            ang = random.random() * math.tau; raio = T * .43 * math.sqrt(random.random())
            cx, cy = T / 2 + math.cos(ang) * raio, T / 2 + math.sin(ang) * raio
            dire = ang + random.uniform(-.9, .9); L = T * (.075 if comprida else .055) * random.uniform(.7, 1.25); W = L * (.2 if comprida else .42)
            base = tons[min(camada, len(tons) - 1)]; k = random.uniform(.75, 1.2)
            cor = tuple(min(255, int(c * k)) for c in base) + (255,)
            pts = []
            for s in range(13):
                t = s / 12; w = W * math.sin(math.pi * t) ** .8
                pts.append((t * L - L / 2, w))
            pts += [(px, -py) for px, py in reversed(pts)]
            ca, sa = math.cos(dire), math.sin(dire)
            dr.polygon([(cx + px * ca - py * sa, cy + px * sa + py * ca) for px, py in pts], fill=cor)
    im = im.resize((512, 512), Image.LANCZOS)
    # Cor preenchida atrás do recorte, para não aparecer borda escura.
    arr = np.array(im).astype(float); alfa = arr[..., 3:] / 255
    arr[..., :3] = arr[..., :3] * alfa + np.array(tons[0]) * (1 - alfa)
    Image.fromarray(arr.astype("uint8"), "RGBA").save(SAIDA + nome)


folhagem("folha.png", False, [(44, 62, 26), (66, 90, 36), (92, 116, 50)], 3)
print("texturas ok")
