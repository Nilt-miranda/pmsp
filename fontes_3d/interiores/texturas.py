"""Texturas de superfície (cinza, multiplicadas pela cor do vértice), normais e a vista das janelas.
uso: D:/pmsp_ferramentas/venv/Scripts/python texturas.py"""
import pathlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = pathlib.Path(__file__).resolve().parents[2] / "jogo/interiores/texturas"
S.mkdir(parents=True, exist_ok=True)
R = np.random.default_rng(11)
N = 512


def ruido(esc, n=N, ex=1.0, ey=1.0):
    """Ruído periódico, 0..1, com manchas de ~esc pixels."""
    f = np.fft.rfft2(R.standard_normal((n, n)))
    ky, kx = np.meshgrid(np.fft.fftfreq(n), np.fft.rfftfreq(n), indexing="ij")
    f *= np.exp(-((kx * esc * ex) ** 2 + (ky * esc * ey) ** 2) * 8)
    r = np.fft.irfft2(f, (n, n))
    r = (r - r.mean()) / (r.std() * 5) + 0.5
    return np.clip(r, 0, 1)


def cinza(nome, a):
    Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8"), "L").convert("RGB").save(S / f"{nome}.png")


def normal(nome, h, forca):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * forca
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * forca
    z = np.ones_like(h)
    d = np.sqrt(dx ** 2 + dy ** 2 + 1)
    v = np.stack([-dx / d, dy / d, z / d], -1) * 0.5 + 0.5
    Image.fromarray((v * 255).astype("uint8")).save(S / f"{nome}_n.png")


def pecas(nx, ny, junta, variacao, amarrado=False):
    """Altura 0 na junta, 1 na peça; e um tom por peça."""
    y, x = np.mgrid[0:N, 0:N] / N
    ly = np.floor(y * ny).astype(int)
    xs = (x * nx + (ly % 2) * 0.5) if amarrado else x * nx
    lx = np.floor(xs).astype(int) % nx
    fx, fy = xs % 1, (y * ny) % 1
    d = np.minimum(np.minimum(fx, 1 - fx) / nx, np.minimum(fy, 1 - fy) / ny) * N
    h = np.clip((d - junta / 2) / 1.5, 0, 1)
    tom = R.random((ny, nx))[ly % ny, lx] * variacao
    return h, tom


# reboco pintado a rolo
h = ruido(3) * .7 + ruido(14) * .6
cinza("parede", .93 + (ruido(90) - .5) * .12)
normal("parede", h, 1.6)
# piso cerâmico 45 cm (2x2 peças = 0,9 m)
h, t = pecas(2, 2, 5, .05)
cinza("ceramica", (.55 + .40 * h) - t + (ruido(26) - .5) * .10 * h)
normal("ceramica", h, 2.0)
# azulejo 15 cm (4x4 = 0,6 m)
h, t = pecas(4, 4, 4, .04)
cinza("azulejo", .66 + .33 * h - t * h)
normal("azulejo", h + ruido(60) * .5, 2.2)
# granilite: grânulos + junta de latão a cada 1 m
base = np.full((N, N), .86) + (ruido(40) - .5) * .08
im = Image.fromarray((base * 255).astype("uint8"), "L")
d = ImageDraw.Draw(im)
for _ in range(5200):
    x, y = R.random(2) * N
    r = R.uniform(.8, 3.0)
    c = int(R.choice([95, 130, 165, 235, 250], p=[.22, .2, .2, .2, .18]))
    g = R.random(5) * 6.283
    pol = [(x + r * R.uniform(.7, 1.3) * np.cos(a), y + r * R.uniform(.7, 1.3) * np.sin(a)) for a in np.sort(g)]
    d.polygon(pol, fill=c)
a = np.asarray(im.filter(ImageFilter.GaussianBlur(.5)), float) / 255
a[:2, :] = a[-2:, :] = a[:, :2] = a[:, -2:] = .5
cinza("granilite", a)
# taco: réguas de 10 cm, com veio
h, t = pecas(2, 10, 2, .26, True)
veio = ruido(5, ex=9, ey=.6)
cinza("taco", (.55 + .40 * h) - t + (veio - .5) * .28)
normal("taco", h, 1.0)
# madeira
v = ruido(6, ex=11, ey=.6) * .6 + ruido(2, ex=22, ey=.7) * .4
cinza("madeira", .90 + (v - .5) * .3)
# cimento queimado
c = .82 + (ruido(70) - .5) * .34 + (ruido(16) - .5) * .12 + (ruido(2) - .5) * .08
cinza("cimento", c)
normal("cimento", ruido(4) * .5, 1.2)
# borracha salpicada
c = np.full((N, N), .82) + (ruido(3) - .5) * .2
c[R.random((N, N)) > .992] = 1.0
h, _ = pecas(1, 1, 3, 0)
cinza("borracha", c * (.8 + .2 * h))
normal("borracha", ruido(2) + h, 1.6)
# vinílico hospitalar
cinza("vinilico", .92 + (ruido(9) - .5) * .14 + (ruido(2) - .5) * .06)
# tecido
y, x = np.mgrid[0:N, 0:N]
t = (np.sin(x * 2 * np.pi / 8) * np.sin(y * 2 * np.pi / 8)) * .5 + .5
cinza("tecido", .90 + (t - .5) * .12 + (ruido(30) - .5) * .10)
normal("tecido", t, .9)


# vista da rua, desfocada como atrás de vidro (metade de cima = céu e telhados; de baixo = rua)
def rua(noite):
    W, H = 1024, 512
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    a, b = ((16, 20, 34), (74, 56, 44)) if noite else ((176, 200, 220), (236, 236, 228))
    for y in range(H):
        k = min(1, y / 270)
        d.line([(0, y), (W, y)], fill=tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3)))
    r = np.random.default_rng(4)
    muros = [(185, 143, 78), (127, 163, 154), (192, 134, 114), (211, 199, 172), (166, 90, 58), (200, 200, 196)]
    x = -20
    while x < W:
        w, alt = int(r.integers(90, 190)), int(r.integers(120, 230))
        c = muros[int(r.integers(len(muros)))]
        e = .16 if noite else r.uniform(.78, 1.0)
        c = tuple(int(v * e) for v in c)
        topo = 400 - alt
        d.rectangle([x, topo, x + w, 400], fill=c)
        d.rectangle([x - 5, topo - 12, x + w + 5, topo + 3], fill=tuple(int(v * e) for v in (140, 75, 51)))
        for jx in range(x + 16, x + w - 26, 48):
            for jy in range(topo + 22, 330, 62):
                ac = noite and r.random() < .45
                d.rectangle([jx, jy, jx + 26, jy + 32], fill=(255, 200, 120) if ac else tuple(int(v * e) for v in (70, 84, 92)))
        if r.random() < .5:
            d.rectangle([x + w // 2 - 16, topo - 40, x + w // 2 + 16, topo - 12], fill=tuple(int(v * e) for v in (52, 104, 160)))
        x += w
    e = .22 if noite else 1
    d.rectangle([0, 400, W, 428], fill=tuple(int(v * e) for v in (150, 146, 138)))
    d.rectangle([0, 428, W, H], fill=tuple(int(v * e) for v in (74, 75, 77)))
    for px in (150, 610, 960):
        d.rectangle([px, 60, px + 11, 415], fill=tuple(int(v * e) for v in (128, 124, 116)))
    for k in range(4):
        d.line([(0, 78 + k * 13), (380, 98 + k * 13), (780, 90 + k * 13), (W, 76 + k * 13)], fill=(20, 20, 24) if noite else (70, 74, 78), width=2)
    for cx, c in ((330, (180, 40, 40)), (760, (220, 220, 216))):
        c = tuple(int(v * e) for v in c)
        d.rounded_rectangle([cx, 392, cx + 150, 440], 14, fill=c)
        d.rounded_rectangle([cx + 28, 362, cx + 118, 400], 14, fill=tuple(int(v * .7) for v in c))
    if noite:
        for px in (150, 610, 960):
            d.ellipse([px - 30, 58, px + 30, 100], fill=(255, 190, 110))
            d.ellipse([px - 70, 400, px + 80, 450], fill=(120, 84, 48))
    return im.filter(ImageFilter.GaussianBlur(7))


rua(False).save(S / "rua_dia.png")
rua(True).save(S / "rua_noite.png")
print("texturas prontas")
