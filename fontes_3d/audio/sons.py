"""Sintetiza todos os sons do jogo (numpy puro, nada baixado) e confere cada arquivo.
  D:/pmsp_ferramentas/venv/Scripts/python.exe D:/pmsp/fontes_3d/audio/sons.py [nome ...]
Laços são periódicos por construção: ruído feito no domínio da frequência e convolução circular.
Grava jogo/audio/sons/*.wav (16 bits, mono).
"""
import pathlib, struct, sys, zlib
import numpy as np

SAIDA = pathlib.Path("D:/pmsp/jogo/audio/sons")
SONS = {}


def som(nome, var=1, laco=False, sr=32000, pico=0.8):
    def deco(f):
        SONS[nome] = dict(f=f, var=var, laco=laco, sr=sr, pico=pico)
        return f
    return deco


class S:
    """Oficina de um som: taxa, gerador aleatório próprio e as peças de síntese."""
    def __init__(s, sr, semente):
        s.sr, s.r = sr, np.random.default_rng(semente)

    def n(s, seg): return int(round(seg * s.sr))
    def t(s, seg): return np.arange(s.n(seg)) / s.sr
    def zeros(s, seg): return np.zeros(s.n(seg))

    def ruido(s, seg, ganho):
        """Ruído periódico com espectro dado por ganho(f). RMS 1."""
        n = s.n(seg)
        f = np.fft.rfftfreq(n, 1 / s.sr)
        e = ganho(np.maximum(f, 1e-3)) * np.exp(2j * np.pi * s.r.random(len(f)))
        e[0] = 0
        x = np.fft.irfft(e, n)
        return x / (np.sqrt(np.mean(x * x)) + 1e-12)

    def faixa(s, seg, a, b, ordem=3):
        return s.ruido(seg, banda(a, b, ordem))

    def filtrar(s, x, ganho):
        """Filtro circular de fase zero."""
        f = np.fft.rfftfreq(len(x), 1 / s.sr)
        return np.fft.irfft(np.fft.rfft(x) * ganho(np.maximum(f, 1e-3)), len(x))

    def modos(s, seg, lista):
        """Soma de senos amortecidos: (freq, amplitude, tempo de queda)."""
        t = s.t(seg)
        return sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / q) for f, a, q in lista)

    def pancada(s, seg, f0, f1, queda):
        t = s.t(seg)
        f = f1 + (f0 - f1) * np.exp(-t / (queda * 0.4))
        return np.sin(2 * np.pi * np.cumsum(f) / s.sr) * np.exp(-t / queda)

    def sala(s, x, seg=0.25, mix=0.15, brilho=5000):
        """Soma uma cauda curta de ambiente."""
        h = s.faixa(seg, 200, brilho) * np.exp(-s.t(seg) / (seg / 5))
        h /= np.sqrt(np.sum(h * h))
        n = len(x) + len(h)
        y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(h, n), n) * mix
        y[:len(x)] += x
        return y


def banda(a, b, ordem=3):
    return lambda f: 1 / np.sqrt((1 + (a / f) ** (2 * ordem)) * (1 + (f / b) ** (2 * ordem)))


def res(fc, q, g=1.0):
    return lambda f: g / np.sqrt(1 + (q * (f / fc - fc / f)) ** 2)


def soma(*gs): return lambda f: sum(g(f) for g in gs)


def por(x, y, ini, sr, g=1.0, circular=False):
    """Soma y em x a partir de ini segundos."""
    i = int(ini * sr)
    if circular:
        np.add.at(x, (i + np.arange(len(y))) % len(x), y * g)
    else:
        m = min(len(y), len(x) - i)
        if m > 0:
            x[i:i + m] += y[:m] * g
    return x


def env(t, ataque, queda): return np.minimum(t / ataque, 1.0) * np.exp(-np.maximum(t - ataque, 0) / queda)
def satura(x, g): return np.tanh(x * g) / np.tanh(g)
def norm(x): return x / (np.max(np.abs(x)) + 1e-12)
def rampa(t, d, a, b): return np.clip(np.minimum(t / a, (d - t) / b), 0, 1)


# ---------- Passos ----------
def _passo(s, seg, grave, sola, dur_sola, chiado, g_grave, ponta):
    t = s.t(seg)
    j = 1 + s.r.uniform(-0.12, 0.12)
    x = s.pancada(seg, grave * 1.6 * j, grave * j, 0.028) * g_grave
    x += s.faixa(seg, *sola) * env(t, 0.002, dur_sola * j) * 0.30
    graos = np.abs(s.ruido(seg, banda(20, 180, 2))) ** 1.6
    por(x, s.faixa(seg, *chiado) * graos * env(t, 0.012, 0.035), ponta * s.r.uniform(0.85, 1.15), s.sr, 0.07)
    return x


som("passo_asfalto", 5, pico=0.6)(lambda s: _passo(s, 0.28, 75, (500, 3200), 0.016, (1500, 7000), 0.55, 0.075))


@som("passo_piso", 5, pico=0.6)
def _(s):
    x = _passo(s, 0.26, 115, (900, 4200), 0.009, (2500, 7500), 0.5, 0.07)
    x += s.modos(0.26, [(410, .10, .018), (930, .08, .012), (1720, .05, .008)])
    return s.sala(x, 0.22, 0.20)


@som("passo_grama", 5, pico=0.5)
def _(s):
    g = np.abs(s.ruido(0.34, banda(30, 260, 2))) ** 1.4
    return s.faixa(0.34, 1200, 8000, 2) * g * env(s.t(0.34), 0.03, 0.06) * 0.25 + s.pancada(0.34, 90, 55, 0.03) * 0.35


# ---------- Portas e objetos ----------
def _trinco(s, seg=0.12):
    x = s.modos(seg, [(1850, .5, .008), (3120, .35, .006), (4700, .2, .004), (760, .4, .012)])
    return x + s.faixa(seg, 1500, 8000) * np.exp(-s.t(seg) / 0.004) * 0.2


@som("porta", 2)
def _(s):
    x = s.zeros(1.05)
    por(x, _trinco(s), 0.0, s.sr, 0.45)
    t = s.t(0.45)  # rangido: atrito em pulsos irregulares passando por ressonâncias de madeira
    f = 38 + 30 * np.sin(np.pi * t / 0.45) + s.ruido(0.45, banda(1, 9)) * 3
    p = np.maximum(np.sin(2 * np.pi * np.cumsum(f) / s.sr), 0) ** 12
    rangido = s.filtrar(p, soma(res(620, 9), res(1130, 11, .7), res(1900, 9, .3)))
    por(x, norm(rangido) * np.sin(np.pi * t / 0.45) ** 2, 0.10, s.sr, 0.13)
    por(x, s.pancada(0.3, 170, 72, 0.045), 0.68, s.sr)
    por(x, s.faixa(0.2, 150, 1800) * np.exp(-s.t(0.2) / 0.02), 0.68, s.sr, 0.22)
    por(x, _trinco(s), 0.70, s.sr, 0.5)
    return s.sala(x, 0.3, 0.2)


@som("porta_carro", 2)
def _(s):
    x = s.zeros(0.55)
    por(x, s.pancada(0.4, 150, 62, 0.055), 0.03, s.sr)
    por(x, s.faixa(0.25, 200, 2600) * np.exp(-s.t(0.25) / 0.014), 0.03, s.sr, 0.35)
    por(x, _trinco(s), 0.0, s.sr, 0.35)
    return por(x, _trinco(s), 0.055, s.sr, 0.25)


@som("portao")
def _(s):
    t = s.t(1.3)
    rola = np.maximum(np.sin(2 * np.pi * np.cumsum(23 + 6 * np.sin(2 * np.pi * 0.7 * t)) / s.sr), 0) ** 6
    x = s.faixa(1.3, 300, 3500, 2) * (0.25 + rola) * rampa(t, 1.1, .1, .05) * 0.10
    por(x, s.modos(0.6, [(212, .5, .12), (487, .4, .1), (911, .3, .09), (1530, .2, .06), (2310, .12, .04)]), 0.68, s.sr, 0.7)
    return s.sala(x, 0.4, 0.2)


@som("algema", 2, pico=0.6)
def _(s):
    x = s.zeros(0.95)
    ini = 0.02
    for i in range(11):
        c = s.modos(0.08, [(3300 * s.r.uniform(.97, 1.03), .4, .006), (5200, .3, .005), (7400, .2, .003), (1450, .25, .006)])
        por(x, c, ini, s.sr, 0.5 + 0.04 * i)
        ini += 0.052 - 0.002 * i + s.r.uniform(-.004, .004)
    por(x, s.modos(0.35, [(2150, .5, .03), (3480, .4, .05), (5630, .25, .035), (880, .4, .015)]), ini + 0.09, s.sr)
    return s.sala(x, 0.15, 0.25)


@som("papel", 3, pico=0.5)
def _(s):
    d = 0.55
    g = np.maximum(s.ruido(d, banda(4, 60, 1)), 0) ** 2
    return s.faixa(d, 1800, 9000, 2) * g * np.sin(np.pi * s.t(d) / d) ** 1.2 * 0.2


@som("carimbo", pico=0.7)
def _(s):
    x = s.zeros(0.55)
    por(x, s.faixa(0.1, 300, 2500) * np.exp(-s.t(0.1) / 0.01), 0.0, s.sr, 0.12)
    por(x, s.pancada(0.3, 190, 85, 0.035), 0.20, s.sr)
    por(x, s.faixa(0.12, 400, 3500) * np.exp(-s.t(0.12) / 0.008), 0.20, s.sr, 0.30)
    por(x, s.modos(0.2, [(330, .3, .03), (710, .15, .02)]), 0.20, s.sr)
    return s.sala(x, 0.2, 0.2)


@som("talher", 3, pico=0.45)
def _(s):
    x = s.zeros(0.7)
    for i in range(s.r.integers(1, 3)):
        b = s.r.uniform(1900, 2700)
        ini = 0.01 + i * s.r.uniform(0.13, 0.2)
        por(x, s.modos(0.5, [(b, .5, .09), (b * 2.76, .35, .06), (b * 5.4, .15, .03), (b * 1.51, .15, .05)]), ini, s.sr, 0.6)
        por(x, s.modos(0.4, [(1240, .25, .05), (2890, .2, .04)]), ini, s.sr, 0.5)
    return x


@som("xicara", 2, pico=0.45)
def _(s):
    b = s.r.uniform(1500, 1900)
    x = s.modos(0.5, [(b, .5, .05), (b * 2.3, .4, .035), (b * 3.9, .2, .02), (420, .3, .015)])
    return x + s.faixa(0.5, 1000, 7000) * np.exp(-s.t(0.5) / 0.004) * 0.1


@som("comer", 2, pico=0.45)
def _(s):
    x = s.zeros(1.2)
    d = 0.22
    for i in range(3):
        g = np.maximum(s.ruido(d, banda(15, 90, 1)), 0) ** 2
        por(x, s.faixa(d, 500, 4000, 2) * g * np.sin(np.pi * s.t(d) / d), 0.02 + i * 0.38 + s.r.uniform(0, .04), s.sr, 0.12)
    return x


@som("beber", pico=0.45)
def _(s):
    x = s.zeros(1.1)
    d = 0.13
    t = s.t(d)
    for i in range(3):
        sino = np.sin(np.pi * t / d) ** 2
        por(x, np.sin(2 * np.pi * np.cumsum(210 + 260 * (t / d) ** 2) / s.sr) * sino, 0.05 + i * 0.34, s.sr, 0.5)
        por(x, s.faixa(d, 300, 1500) * sino, 0.05 + i * 0.34, s.sr, 0.05)
    return x


def _bip(s, f, d):
    t = s.t(d)
    return (np.sin(2 * np.pi * f * t) + .25 * np.sin(6 * np.pi * f * t)) * rampa(t, d, .004, .004)


@som("maquina_cartao", pico=0.4)
def _(s):
    x = s.zeros(2.6)
    for i in range(4):
        por(x, _bip(s, 2100, 0.06), 0.05 + i * 0.21, s.sr, 0.35)
    por(x, _bip(s, 1760, 0.11), 1.15, s.sr, 0.5)
    por(x, _bip(s, 2350, 0.18), 1.29, s.sr, 0.5)
    d = 0.95
    t = s.t(d)
    linhas = 0.35 + 0.65 * (np.sin(2 * np.pi * 27 * t) > -0.2)
    return por(x, s.faixa(d, 900, 5500, 2) * linhas * rampa(t, d, .02, .02), 1.6, s.sr, 0.07)


@som("chaves", 2, pico=0.4)
def _(s):
    x = s.zeros(0.7)
    for i in range(9):
        b = s.r.uniform(3000, 6500)
        por(x, s.modos(0.15, [(b, .5, .02), (b * 1.6, .3, .012), (b * 2.1, .15, .008)]), s.r.uniform(0, .5), s.sr, s.r.uniform(.2, .8))
    return x


@som("bola_sinuca", 3, pico=0.6)
def _(s):
    b = s.r.uniform(2300, 2700)
    return s.modos(0.16, [(b, .7, .006), (b * 1.9, .5, .004), (b * 2.8, .25, .002), (640, .2, .008)])


@som("bola_cacapa", pico=0.6)
def _(s):
    x = s.zeros(0.9)
    por(x, s.pancada(0.25, 160, 95, 0.04), 0, s.sr, 0.8)
    t = s.t(.6)
    por(x, s.faixa(.6, 150, 900, 2) * np.exp(-t / 0.25) * (0.6 + 0.4 * np.sin(2 * np.pi * 17 * t)), 0.08, s.sr, 0.12)
    return por(x, s.modos(0.1, [(1900, .5, .006), (820, .4, .01)]), 0.62, s.sr, 0.4)


@som("ferro_academia", 3, pico=0.6)
def _(s):
    b = s.r.uniform(480, 640)
    x = s.modos(0.9, [(b, .4, .12), (b * 2.32, .5, .1), (b * 4.25, .35, .07), (b * 6.6, .2, .04)])
    return s.sala(x + s.pancada(0.9, 140, 70, 0.04) * 0.7, 0.35, 0.2)


@som("vidro_quebrando")
def _(s):
    x = s.zeros(1.3)
    por(x, s.faixa(0.3, 1500, 12000, 2) * np.exp(-s.t(0.3) / 0.03), 0, s.sr, 0.35)
    for i in range(45):
        b = s.r.uniform(2500, 9500)
        ini = s.r.exponential(0.2)
        por(x, s.modos(0.12, [(b, .5, .015), (b * 1.7, .3, .008)]), min(ini, 1.15), s.sr, 0.5 * np.exp(-ini / 0.5))
    return x


# ---------- Motores: três camadas no mesmo giro de referência (2000 rpm = tom 1,0) ----------
def _motor(s, pulsos, camada, diesel):
    seg, ciclos = 2.4, 40  # 40 ciclos completos de 720 graus a 2000 rpm: fecha o laço
    n = s.n(seg)
    trem = np.zeros(n)
    forca = 1 + s.r.uniform(-0.10, 0.10, pulsos)
    m = ciclos * pulsos
    for i in range(m):
        pos = (i + s.r.normal(0, 0.012)) / m * n
        k = int(np.floor(pos))
        a = forca[i % pulsos] * (1 + s.r.normal(0, 0.05))
        trem[k % n] += a * (1 - pos + k)
        trem[(k + 1) % n] += a * (pos - k)
    c = ["lenta", "media", "alta"].index(camada)
    # cada explosão soa como um golpe curto com ressonâncias de escape e bloco (resposta causal, sem pico seco)
    golpe = s.modos(.12, [(68, .35, .022), (97, .6, .018), (185, 1, .012), (262, .9, .009), (560, [.40, .7, .8][c], .005),
                          (980, [.12, .4, .6][c], .003), (1620, [.03, .16, .45][c], .002)])
    x = norm(np.fft.irfft(np.fft.rfft(trem) * np.fft.rfft(golpe, n), n))
    mod = 0.45 + 0.55 * np.maximum(np.cos(2 * np.pi * np.arange(n) / n * m), 0) ** 2  # sopro modulado pela explosão
    x += s.faixa(seg, 250, [1200, 2600, 5000][c], 2) * mod * [.035, .06, .11][c]
    if diesel:
        bate = s.modos(.02, [(1700, .6, .0022), (2900, .4, .0014)])
        x += norm(np.fft.irfft(np.fft.rfft(trem) * np.fft.rfft(bate, n), n)) * [.30, .24, .16][c]
    return satura(norm(x), [1.0, 1.5, 2.4][c])


for _tipo, _p, _d in [("carro", 4, False), ("diesel", 4, True), ("moto", 2, False)]:
    for _c in ["lenta", "media", "alta"]:
        som(f"motor_{_tipo}_{_c}", laco=True, sr=32000, pico=0.6)(lambda s, p=_p, d=_d, c=_c: _motor(s, p, c, d))


@som("motor_partida", pico=0.6)
def _(s):
    d = 1.3
    t = s.t(d)
    giro = np.sin(2 * np.pi * 9 * t) * .5 + .5
    x = (s.faixa(d, 250, 2200, 2) * .12 + .25 * np.sin(2 * np.pi * 340 * t + 1.2 * np.sin(2 * np.pi * 9 * t))) * (.4 + .6 * giro)
    x *= rampa(t, .75, .02, .05)
    pulso = np.maximum(np.sin(2 * np.pi * np.cumsum(30 + 35 * np.exp(-np.maximum(t - .75, 0) / .2)) / s.sr), 0) ** 5
    return x + norm(s.filtrar(pulso, soma(banda(40, 500, 1.5), res(110, 3)))) * rampa(t - .7, .6, .08, .25) * .8


@som("freada", laco=True, sr=32000, pico=0.5)
def _(s):
    x = s.ruido(1.5, soma(res(880, 28), res(1310, 30, .7), res(2240, 26, .35), lambda f: .02 * banda(400, 5000)(f)))
    return x * (1 + .25 * s.ruido(1.5, banda(2, 25, 1)))


@som("batida", 2, pico=0.9)
def _(s):
    x = s.zeros(1.2)
    por(x, s.pancada(0.5, 130, 42, 0.09), 0, s.sr)
    por(x, s.faixa(0.7, 150, 5000, 1) * np.exp(-s.t(0.7) / 0.07), 0, s.sr, .4)
    por(x, s.modos(0.8, [(317, .3, .09), (743, .3, .07), (1190, .2, .06), (2075, .15, .04)]), 0.005, s.sr, .6)
    for i in range(10):
        por(x, s.modos(0.1, [(s.r.uniform(1800, 6000), .4, .012)]), s.r.uniform(.1, .9), s.sr, .25)
    return satura(x, 1.4)


# ---------- Sirene e buzina ----------
def _sirene(s, seg, ciclos, a, b, sobe):
    """Varredura a-b Hz. A fase total é ajustada para um número inteiro de voltas."""
    n = s.n(seg)
    u = (np.arange(n) / n * ciclos) % 1.0
    v = np.where(u < sobe, .5 - .5 * np.cos(np.pi * u / sobe), .5 + .5 * np.cos(np.pi * (u - sobe) / (1 - sobe)))
    f = a * (b / a) ** v
    voltas = np.sum(f) / s.sr
    fase = 2 * np.pi * np.cumsum(f * round(voltas) / voltas) / s.sr
    x = sum(np.sin(k * fase) * g for k, g in [(1, 1), (2, .28), (3, .42), (4, .12), (5, .2), (7, .09)])
    x = s.filtrar(satura(x, 1.2), soma(banda(480, 3600, 2), res(1500, 2, .5)))
    h = np.zeros(n)  # eco de rua, convolução circular
    h[0] = 1
    for d, g in [(.063, .22), (.117, .16), (.196, .10), (.31, .06)]:
        h[int(d * s.sr)] += g
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(h), n)


som("sirene_wail", laco=True, sr=32000, pico=0.7)(lambda s: _sirene(s, 9.6, 2, 620, 1480, .42))
som("sirene_yelp", laco=True, sr=32000, pico=0.7)(lambda s: _sirene(s, 2.88, 9, 640, 1500, .55))


def _buzina(s, seg, notas):
    t = s.t(seg)
    x = sum(sum(np.sin(2 * np.pi * f * k * t + k) * g for k, g in enumerate([1, .7, .8, .5, .45, .3, .25, .15], 1)) for f in notas)
    return s.filtrar(satura(x / 3, 1.5), soma(banda(300, 4000, 2), res(2100, 3, .6))) * rampa(t, seg, .012, .05)


som("buzina", pico=0.7)(lambda s: s.sala(_buzina(s, .55, [405, 508]), .35, .2))
som("buzina_moto", pico=0.6)(lambda s: _buzina(s, .35, [470]))


# ---------- Rádio ----------
def _chiado(s, d, sai=.015):
    x = s.faixa(d, 450, 3000, 4) * rampa(s.t(d), d, .003, sai) * .25
    x[:s.n(.004)] += .4 * s.r.uniform(-1, 1, s.n(.004))
    return x


som("radio_chiado", 2, pico=0.35)(lambda s: _chiado(s, .32))
som("radio_abre", 2, pico=0.35)(lambda s: por(por(s.zeros(.24), s.modos(.05, [(1500, .5, .005), (2700, .3, .003)]), 0, s.sr, .6), _chiado(s, .2, .06), .03, s.sr))
som("radio_fecha", 2, pico=0.35)(lambda s: por(por(s.zeros(.48), _bip(s, 1250, .11), 0, s.sr, .55), _chiado(s, .30, .10), .12, s.sr))
som("radio_bipe", pico=0.35)(lambda s: por(por(s.zeros(.30), _bip(s, 1050, .11), 0, s.sr), _bip(s, 1400, .11), .11, s.sr))
som("radio_chamada", pico=0.4)(lambda s: por(por(s.zeros(.50), _bip(s, 1320, .14), 0, s.sr), _bip(s, 1320, .14), .24, s.sr))
som("radio_erro", pico=0.35)(lambda s: s.filtrar(satura(_bip(s, 235, .28), 1.8), banda(150, 1800, 2)))
som("radio_tecla", pico=0.3)(lambda s: s.modos(.06, [(1750, .5, .005), (3400, .25, .003), (620, .3, .006)]))


@som("radio_fundo", laco=True, sr=22050, pico=0.25)
def _(s): return s.faixa(4.0, 450, 2800, 4) * (1 + .25 * s.ruido(4.0, banda(.5, 6, 1)))


# ---------- Armas ----------
def _tiro(s, seg, estalo, corpo, grave, queda, eco):
    x = s.zeros(seg)
    t = s.t(seg)
    por(x, np.linspace(1, -.8, s.n(.0009)), 0, s.sr, 1.1)
    x += s.faixa(seg, 900, 11000, 1) * np.exp(-t / estalo) * .55
    x += s.faixa(seg, 180, 2600, 1) * np.exp(-t / corpo) * .5
    x += s.pancada(seg, grave * 2.4, grave, queda) * .9
    seco = satura(x, 2.2)
    x = seco.copy()
    abafado = s.filtrar(seco, banda(120, 2200, 1))
    for d, g in [(.075, .16), (.142, .12), (.235, .09), (.36, .06), (.52, .035)]:  # paredes da rua
        por(x, abafado, d * s.r.uniform(.92, 1.08), s.sr, g * eco)
    return x + s.faixa(seg, 120, 1500, 1) * np.exp(-t / (seg / 5)) * .045 * eco * np.minimum(1, t / .05)


som("tiro_pistola", 3, pico=0.95)(lambda s: _tiro(s, 1.4, .007, .026, 88, .035, 1.0))
som("tiro_fuzil", 3, pico=0.98)(lambda s: _tiro(s, 2.0, .011, .042, 62, .060, 1.5))
som("tiro_revolver", 2, pico=0.95)(lambda s: _tiro(s, 1.5, .008, .032, 74, .045, 1.15))
som("tiro_longe", 2, pico=0.5)(lambda s: s.filtrar(_tiro(s, 1.8, .012, .06, 60, .07, 2.5), banda(70, 900, 2)))
som("clique_vazio", pico=0.5)(lambda s: s.modos(.14, [(2600, .5, .006), (4300, .35, .004), (1150, .4, .009)]) + s.faixa(.14, 2000, 9000) * np.exp(-s.t(.14) / .002) * .2)


def _metal(s, base):
    return (s.modos(.18, [(base, .5, .014), (base * 1.83, .4, .010), (base * 3.1, .25, .006), (base * .41, .5, .014)])
            + s.faixa(.18, 1200, 9000) * np.exp(-s.t(.18) / .006) * .15)


def _recarga(s, seg, golpes, roca, ini_roca):
    x = s.zeros(seg)
    for ini, b, g in golpes:
        por(x, _metal(s, b), ini, s.sr, g)
    por(x, s.faixa(roca, 800, 4000) * np.sin(np.pi * s.t(roca) / roca) ** 2, ini_roca, s.sr, .04)
    return s.sala(x, .15, .3)


som("recarga_pistola", pico=0.6)(lambda s: _recarga(s, 1.65, [(.05, 2100, .5), (.75, 1500, .8), (.79, 2500, .5), (1.28, 1750, .6), (1.40, 1350, 1)], .3, .10))
som("recarga_fuzil", pico=0.65)(lambda s: _recarga(s, 2.3, [(.08, 1500, .7), (1.05, 1050, 1), (1.10, 1900, .5), (1.72, 1250, .7), (1.90, 980, 1), (1.92, 2300, .5)], .45, .20))
som("sacar_arma", pico=0.4)(lambda s: por(s.faixa(.4, 700, 4500, 2) * np.sin(np.pi * s.t(.4) / .4) ** 3 * .1, _metal(s, 2300), .03, s.sr, .3))


@som("impacto_bala", 3, pico=0.6)
def _(s):
    x = s.faixa(.35, 600, 8000, 1) * np.exp(-s.t(.35) / .012) * .5 + s.pancada(.35, 260, 110, .02) * .6
    for i in range(6):
        por(x, s.faixa(.03, 2000, 9000) * np.exp(-s.t(.03) / .003), s.r.uniform(.05, .3), s.sr, .07)
    return x


som("arma_guardar", pico=0.35)(lambda s: por(por(s.zeros(.4), s.faixa(.3, 600, 3600, 2) * np.sin(np.pi * s.t(.3) / .3) ** 2 * .1, 0, s.sr), _metal(s, 1900), .27, s.sr, .3))


@som("capsula", 3, pico=0.35)
def _(s):
    x = s.zeros(.9)
    f = s.r.uniform(4200, 5400)
    ini, salto = 0.0, s.r.uniform(.20, .27)
    for i in range(5):  # quica cada vez mais rápido
        por(x, s.modos(.12, [(f, .5, .02), (f * 1.62, .3, .013), (f * .55, .2, .012)]), ini, s.sr, .62 ** i)
        ini += salto
        salto *= .58
    return x


@som("apito", pico=0.6)
def _(s):
    d = .62
    t = s.t(d)
    trino = np.sin(2 * np.pi * 34 * t)  # a bolinha girando dentro do apito
    x = np.sin(2 * np.pi * np.cumsum(2850 + 130 * trino) / s.sr) * (.75 + .25 * trino) + .3 * np.sin(2 * np.pi * np.cumsum(3420 + 150 * trino) / s.sr)
    return s.sala((x + s.faixa(d, 2000, 8000, 2) * .12) * rampa(t, d, .025, .05), .35, .2)


@som("etilometro", pico=0.35)
def _(s):
    x = s.faixa(2.0, 500, 4500, 1) * (1 + .15 * s.ruido(2.0, banda(2, 12, 1))) * rampa(s.t(2.0), 1.5, .12, .2) * .12
    return por(por(x, _bip(s, 1900, .12), 1.62, s.sr, .4), _bip(s, 1900, .12), 1.80, s.sr, .4)


# ---------- Corpo ----------
som("bloqueio", 2, pico=0.6)(lambda s: s.pancada(.22, 230 * s.r.uniform(.9, 1.1), 105, .022) + s.faixa(.22, 500, 3000, 2) * np.exp(-s.t(.22) / .009) * .45)
som("soco", 3, pico=0.75)(lambda s: satura(s.pancada(.3, 170 * s.r.uniform(.9, 1.1), 65, .035) + s.faixa(.3, 250, 2200, 2) * np.exp(-s.t(.3) / .013) * .4, 1.6))


@som("queda", 2, pico=0.75)
def _(s):
    x = s.zeros(.9)
    for ini, g in [(0, .7), (.13, 1.0), (.31, .35)]:
        por(x, s.pancada(.35, 115, 48, .05), ini, s.sr, g)
        por(x, s.faixa(.25, 180, 1800, 2) * np.exp(-s.t(.25) / .025), ini, s.sr, .22 * g)
    return por(x, s.faixa(.5, 900, 5000, 2) * np.exp(-s.t(.5) / .12), .15, s.sr, .035)


# ---------- Água, chapa ----------
@som("chuveiro", laco=True, sr=32000, pico=0.4)
def _(s):
    seg = 6.0
    x = s.ruido(seg, soma(banda(700, 7500, 1), res(420, 4, .25))) * (1 + .08 * s.ruido(seg, banda(.4, 4, 1)))
    for i in range(420):  # pingos no piso
        por(x, s.modos(.03, [(s.r.uniform(900, 3200), 1, .006)]), s.r.uniform(0, seg), s.sr, s.r.uniform(.3, 1.4), True)
    return x


@som("chapa", laco=True, sr=32000, pico=0.4)
def _(s):
    seg = 5.0
    x = s.ruido(seg, banda(2200, 12000, 1)) * (1 + .22 * s.ruido(seg, banda(.5, 9, 1))) * .5
    for i in range(650):  # estalos de gordura
        por(x, s.faixa(.012, 1800, 11000, 1) * np.exp(-s.t(.012) / .0015), s.r.uniform(0, seg), s.sr, min(s.r.pareto(2.5) * .7, 4), True)
    return satura(x / 5, 1.2)


@som("cafe_maquina", pico=0.4)
def _(s):
    d = 2.6
    t = s.t(d)
    vapor = s.faixa(d, 1800, 10000, 1) * rampa(t, 1.5, .15, .25) * .12
    return vapor + s.faixa(d, 250, 1600, 2) * (.4 + np.maximum(s.ruido(d, banda(6, 22, 1)), 0)) * rampa(t - 1.2, 1.4, .2, .3) * .10


# ---------- Interface ----------
def _toques(s, seg, notas):
    x = s.zeros(seg)
    for ini, f, g, q in notas:
        t = s.t(seg - ini)
        por(x, (np.sin(2 * np.pi * f * t) + .2 * np.sin(4 * np.pi * f * t)) * env(t, .006, q), ini, s.sr, g)
    return x


som("notificacao", pico=0.28)(lambda s: _toques(s, .6, [(0, 784, .7, .10), (.09, 1047, .6, .13)]))
som("notificacao_ruim", pico=0.28)(lambda s: _toques(s, .7, [(0, 392, .8, .11), (.12, 330, .8, .15)]))
som("promocao", pico=0.35)(lambda s: _toques(s, 1.6, [(0, 523, .6, .16), (.14, 659, .6, .16), (.28, 784, .6, .20), (.44, 1047, .7, .30)]))
som("celular_toque", pico=0.35)(lambda s: _toques(s, 2.0, [(i * .16 + b, f, .6, .07) for b in (0, 1) for i, f in enumerate([988, 1175, 988, 1319])]))
som("ui_foco", pico=0.12)(lambda s: s.modos(.05, [(1900, .5, .004), (950, .3, .005)]))
som("ui_ok", pico=0.25)(lambda s: s.modos(.09, [(1250, .5, .010), (2500, .2, .005), (420, .3, .012)]))
som("ui_erro", pico=0.25)(lambda s: s.filtrar(por(por(s.zeros(.3), _bip(s, 260, .08), 0, s.sr), _bip(s, 220, .12), .11, s.sr), banda(120, 1500, 2)))


@som("celular_vibra", pico=0.35)
def _(s):
    t = s.t(.9)
    return sum(np.sin(2 * np.pi * 165 * k * t) / k for k in (1, 2, 3, 5)) * (rampa(t, .35, .02, .02) + rampa(t - .5, .35, .02, .02))


# ---------- Ambientes ----------
def _transito(s, seg, carros, g):
    x = s.ruido(seg, lambda f: banda(35, 260, 1)(f) / np.sqrt(f)) * .5
    x *= 1 + .18 * s.ruido(seg, banda(.08, .4, 1))
    t = s.t(seg)
    for i in range(carros):  # carro passando: janela em sino, circular
        d = np.abs((t - s.r.uniform(0, seg)) % seg - seg / 2)
        x += s.faixa(seg, 90, s.r.uniform(350, 1100), 1) * np.exp(-(d / s.r.uniform(1.0, 2.4)) ** 2) * s.r.uniform(.25, .8) * g
    return x


def _piado(s):
    x = s.zeros(1.0)
    f0 = s.r.uniform(2700, 4400)
    for i in range(s.r.integers(2, 6)):
        d = s.r.uniform(.05, .11)
        t = s.t(d)
        f = f0 * (1 + s.r.uniform(-.18, .22) * np.sin(np.pi * t / d))
        por(x, np.sin(2 * np.pi * np.cumsum(f) / s.sr) * np.sin(np.pi * t / d) ** 2, i * .14, s.sr)
    return x


@som("ambiente_dia", laco=True, sr=22050, pico=0.5)
def _(s):
    seg = 22.0
    x = _transito(s, seg, 9, 1.0)
    for i in range(15):
        por(x, _piado(s), s.r.uniform(0, seg), s.sr, s.r.uniform(.08, .28), True)
    longe = norm(s.filtrar(np.concatenate([_buzina(s, .3, [420, 520]), s.zeros(.3)]), banda(250, 1300, 2)))
    por(x, longe, 9.0, s.sr, .22, True)
    return por(x, longe, 9.45, s.sr, .18, True)


som("ambiente_noite", laco=True, sr=22050, pico=0.35)(lambda s: _transito(s, 22.0, 3, .8) * .8 + s.faixa(22.0, 900, 3000, 1) * .018)


@som("grilo", laco=True, sr=22050, pico=0.25)
def _(s):
    x = s.zeros(6.0)
    d = .022
    t = s.t(d)
    for f, per, g, desl in [(4350, .75, .8, 0), (4680, 1.0, .5, .3), (4120, 1.5, .35, .9)]:
        for k in range(int(round(6.0 / per))):
            for p in range(4):
                por(x, np.sin(2 * np.pi * f * t) * np.sin(np.pi * t / d) ** 2, k * per + desl + p * .034, s.sr, g, True)
    return x


@som("cachorro_longe", 3, sr=22050, pico=0.4)
def _(s):
    x = s.zeros(2.6)
    f0 = s.r.uniform(330, 520)
    ini = .02
    for i in range(s.r.integers(2, 5)):
        d = s.r.uniform(.13, .19)
        t = s.t(d)
        fase = 2 * np.pi * np.cumsum(f0 * (1 + .55 * np.sin(np.pi * np.minimum(t / d * 1.3, 1)))) / s.sr
        v = sum(np.sin(k * fase) / k ** .6 for k in range(1, 9)) + s.faixa(d, 500, 3000) * .5
        por(x, v * env(t, .012, d / 2.5) * np.minimum(1, (d - t) / .02), ini, s.sr)
        ini += s.r.uniform(.28, .55)
    return s.sala(s.filtrar(x, soma(banda(300, 1500, 2), res(900, 4, .8))), .5, .35, 1500)


def _vozerio(s, seg, vozes):
    """Conversa indistinta: fonte de voz com sílabas e formantes que mudam, sem palavras."""
    n = s.n(seg)
    x = np.zeros(n)
    for v in range(vozes):
        f = s.r.uniform(95, 230) * (1 + .10 * s.ruido(seg, banda(.3, 3, 1)))
        voltas = np.sum(f) / s.sr
        fase = 2 * np.pi * np.cumsum(f * round(voltas) / voltas) / s.sr
        fonte = sum(np.sin(k * fase) / k for k in range(1, 14))
        voz = np.zeros(n)
        for f1, f2 in [(700, 1250), (420, 2000), (330, 2300), (480, 900), (360, 750)]:
            voz += s.filtrar(fonte, soma(res(f1, 6), res(f2, 9, .5))) * np.maximum(s.ruido(seg, banda(1.5, 5, 1)), 0)
        x += norm(voz * np.clip(s.ruido(seg, banda(.08, .5, 1)) + .4, 0, 1)) * s.r.uniform(.3, 1)
    return norm(s.filtrar(x, banda(150, 2300, 1)))


def _tilintar(s, x, seg, quantos, a, b, g):
    for i in range(quantos):
        f = s.r.uniform(a, b)
        por(x, s.modos(.3, [(f, .5, .045), (f * 2.45, .3, .028)]), s.r.uniform(0, seg), s.sr, s.r.uniform(.3, 1) * g, True)
    return x


som("ambiente_bar", laco=True, sr=22050, pico=0.5)(lambda s: _tilintar(s, _vozerio(s, 20.0, 13) + s.ruido(20.0, banda(60, 500, 1)) * .03, 20.0, 9, 1900, 3400, .2))
som("ambiente_padaria", laco=True, sr=22050, pico=0.4)(lambda s: _tilintar(s, _vozerio(s, 18.0, 5) * .5 + s.ruido(18.0, banda(80, 700, 1)) * .03, 18.0, 16, 1500, 2800, .3))


@som("ambiente_academia", laco=True, sr=22050, pico=0.45)
def _(s):
    seg, tempo = 15.36, .48  # 32 tempos a 125 bpm: música abafada da caixa de som
    x = s.ruido(seg, banda(70, 600, 1)) * .04 + _vozerio(s, seg, 3) * .10
    t = s.t(.3)
    for i in range(32):
        por(x, s.pancada(.25, 120, 50, .06), i * tempo, s.sr, .55, True)
        por(x, s.faixa(.1, 1500, 4000) * np.exp(-s.t(.1) / .02), (i + .5) * tempo, s.sr, .02, True)
        por(x, np.sin(2 * np.pi * [55, 55, 65.4, 49][i // 8] * t) * env(t, .01, .06), (i + .5) * tempo, s.sr, .3, True)
    for i in range(7):
        b = s.r.uniform(450, 700)
        por(x, s.modos(.6, [(b, .4, .1), (b * 2.3, .5, .08), (b * 4.2, .3, .05)]), s.r.uniform(0, seg), s.sr, s.r.uniform(.08, .25), True)
    return x


@som("ambiente_interno", laco=True, sr=22050, pico=0.25)
def _(s):
    t = s.t(12.0)
    zumbido = sum(np.sin(2 * np.pi * 60 * k * t + k) * g for k, g in [(1, .5), (2, 1), (3, .25), (4, .3)])
    return zumbido * .05 * (1 + .1 * s.ruido(12.0, banda(.1, 1, 1))) + s.ruido(12.0, lambda f: banda(60, 900, 1)(f) / np.sqrt(f)) * .25


@som("esteira", laco=True, sr=22050, pico=0.35)
def _(s):
    x = s.ruido(2.0, soma(banda(80, 900, 1), res(240, 8, 2))) * .12
    for i in range(6):
        por(x, s.pancada(.2, 110, 60, .035), i / 3, s.sr, .5, True)
    return x


# ---------- Gravação e conferência ----------
def gravar(caminho, x, sr, laco):
    d = np.round(np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    partes = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, sr, sr * 2, 2, 16)
    if laco:  # trecho smpl: o Godot detecta o laço sozinho ao importar
        partes += b"smpl" + struct.pack("<I9I6I", 60, 0, 0, int(1e9 / sr), 60, 0, 0, 0, 1, 0, 0, 0, 0, len(x) - 1, 0, 0)
    partes += b"data" + struct.pack("<I", len(d)) + d
    caminho.write_bytes(b"RIFF" + struct.pack("<I", 4 + len(partes)) + b"WAVE" + partes)


def conferir(x, laco, pico):
    e = []
    if not np.all(np.isfinite(x)): return ["NaN"], 0
    p = np.max(np.abs(x))
    if abs(p - pico) > .01: e.append(f"pico {p:.2f}")
    if abs(np.mean(x)) > .01: e.append(f"nível contínuo {np.mean(x):.3f}")
    rms = np.sqrt(np.mean(x * x))
    if rms < .004: e.append(f"quase mudo rms {rms:.4f}")
    if laco:  # emenda: salto e quebra de inclinação comparados com o resto do próprio som
        ponta = np.concatenate([x[-3:], x[:3]])
        for ordem in (1, 2):
            if np.abs(np.diff(ponta, ordem)).max() > np.percentile(np.abs(np.diff(x, ordem)), 99.9) * 1.3:
                e.append("estalo na emenda")
                break
        m = len(x) // 20
        a, b = np.sqrt(np.mean(x[:m] ** 2)), np.sqrt(np.mean(x[-m:] ** 2))
        blocos = [np.sqrt(np.mean(b * b)) for b in np.array_split(x, 100)]
        pulsado = np.mean(np.array(blocos) < rms * .05) > .1  # som com pausas (grilo) não tem volume constante
        if not pulsado and max(a, b) > 3.0 * min(a, b) + .03: e.append(f"degrau de volume {a:.3f}/{b:.3f}")
    elif abs(x[-1]) > .004:
        e.append(f"termina em {x[-1]:.3f}")
    return e, rms


def main():
    sys.stdout.reconfigure(encoding="utf8")
    SAIDA.mkdir(parents=True, exist_ok=True)
    so = set(sys.argv[1:])
    total = falhas = 0
    for nome, d in SONS.items():
        if so and nome not in so:
            continue
        for v in range(d["var"]):
            s = S(d["sr"], zlib.crc32(f"{nome}{v}".encode()))
            x = np.asarray(d["f"](s), float)
            corta_grave = lambda f: f / np.sqrt(f * f + 400)
            if d["laco"]:
                x = s.filtrar(x, corta_grave)
            else:
                x = s.filtrar(np.concatenate([x, s.zeros(.3)]), corta_grave)[:len(x) + s.n(.03)]
                m = min(s.n(.03), len(x) // 4)
                x[-m:] *= np.linspace(1, 0, m) ** 2
                x[:12] *= np.linspace(0, 1, 12)
            x = norm(x) * d["pico"]
            arq = SAIDA / (nome + (f"_{v + 1}" if d["var"] > 1 else "") + ".wav")
            gravar(arq, x, d["sr"], d["laco"])
            erros, rms = conferir(x, d["laco"], d["pico"])
            total += arq.stat().st_size
            falhas += bool(erros)
            esp = np.abs(np.fft.rfft(x)) ** 2
            centro = np.sum(esp * np.fft.rfftfreq(len(x), 1 / d["sr"])) / np.sum(esp)
            print(f"{'RUIM' if erros else 'ok  '} {arq.name:26s}{len(x) / d['sr']:6.2f}s pico {np.max(np.abs(x)):.2f} rms {rms:.3f} centro {centro:5.0f} Hz {'laço ' if d['laco'] else ''}{'; '.join(erros)}")
    print(f"{total / 1e6:.1f} MB, {falhas} com problema")
    sys.exit(falhas > 0)


main()
