"""Mobília de cada interior: uma função por lugar, com o id dele, que recebe a Obra. Medidas em plantas.py."""
from pecas import *


def folhinha(o, sala, lado, pos, y=1.62):
    """Calendário da padaria; o mês e os dias são escritos pelo jogo (interior.gd) no marcador deixado aqui."""
    with o.parede(sala, lado, pos) as m:
        cartaz(m, "calendario", .34, 0, y)
        m.cil("metal", ACO, .006, .02, (0, y + .245, 0), 8, .001, rx=90)
        o.marca("folhinha", m, 0, y - .099, .014)


def casa(o):
    s, q, b = o.salas["sala"], o.salas["quarto"], o.salas["banheiro"]
    # estar
    with s.em(-1.9, 0, 3.5, ry=180) as m:
        sofa(m)
    with s.em(-1.9, 0, -.76) as m:
        rack_tv(m)
        with m.em(.55, .46, .02):
            vaso_planta(m, .35, "#E4DFD2")
    s.caixa("tecido", "#7A4A3A", (2.1, .014, 1.4), (-1.9, 0, 1.75), .004)
    s.caixa("tecido", "#C9A878", (1.8, .016, 1.1), (-1.9, 0, 1.75), .004)
    with o.parede("sala", "s", -1.7) as m:
        m.tubo("inox", CROMO, [(-1.05, 2.25, .07), (1.05, 2.25, .07)], .01, 8)
        cortina(m, .5, .85, 2.24, "#A9B7A6", -.8, .07, 6)
        cortina(m, .5, .85, 2.24, "#A9B7A6", .8, .07, 6)
    with o.parede("sala", "o", 1.5) as m:
        cartaz(m, "quadro_serra", .75, 0, 1.6, moldura=MAD_ESC)
    with s.em(-2.72, 0, -.35) as m:
        vaso_planta(m, 1.0)
        m.col((.3, .9, .3), (0, 0, 0))
    # cozinha
    with s.em(3.24, 0, -.58, ry=-90) as m:
        geladeira(m)
        for i, (n, x, y, w, g) in enumerate((("ima_pizza", -.05, 1.48, .1, 4), ("ima_gas", .1, 1.41, .1, -3), ("ima_chaveiro", .2, 1.53, .09, 6),
                                             ("conta_luz", .02, .98, .12, -2), ("bilhete", .19, .94, .1, 5))):
            h = cartaz(m, n, w, x, y, .3175, rz=g)
            if i > 2:
                m.cil("brilho", ("#B3202A", "#E3B23C")[i - 3], .013, .008, (x, y + h / 2 - .012, .316), 12, .002, rx=90)
        with m.em(-.12, 1.67, -.05):
            m.torno("madeira", MAD_CLARA, [(0, 0), (.13, 0), (.17, .09), (.16, .09), (.12, .015), (0, .015)], (0, 0, 0), 22)
            for k, (x, z) in enumerate(((-.05, .02), (.05, .04), (0, -.05))):
                m.almofada("brilho", ("#C8402E", "#E0A83A", "#D9722B")[k], (.08, .075, .08), (x, .03, z), .037)
    with s.em(3.29, 0, .3, ry=-90) as m:
        fogao(m)
        with m.em(-.13, .912, -.13):
            panela(m, .1, .12)
        with m.em(.13, .912, .11, ry=20):
            m.torno("metal", "#24272A", [(0, 0), (.1, 0), (.13, .04), (.125, .04), (.098, .008), (0, .008)], (0, 0, 0), 22)
            m.caixa("brilho", PRETO, (.2, .018, .026), (.22, .03, 0), .008, rz=6)
    with s.em(3.31, 0, 1.56, ry=-90) as m:
        bancada(m, 1.9, cuba=.2)
        with m.em(-.62, .88, -.05):  # escorredor
            for k in range(6):
                m.torno("brilho", "#EFEDE4", [(0, 0), (.09, 0), (.11, .012), (0, .01)], (-.12 + k * .045, .13, 0), 18, rz=82)
            m.caixa("inox", CROMO, (.36, .012, .26), (0, 0, 0), .004)
        with m.em(.72, .88, -.08):  # filtro de barro
            m.torno("pintura", "#B4623C", [(0, 0), (.095, 0), (.1, .02), (.1, .16), (.095, .17), (.1, .18), (.1, .34), (.07, .365), (0, .37)], (0, 0, 0), 24)
            m.cil("brilho", "#E9E6DC", .012, .05, (0, .05, .095), 8, rx=90)
        with m.em(-.24, .88, .12):
            pessoa_mesa(m, [("copo", 0, 0), ("xicara", .1, -.05)])
    with s.em(3.6, 1.86, -.12, ry=-90) as m:
        armario_aereo(m, 1.45, .52, n=3)
    with s.em(3.36, 0, 2.78, ry=-90) as m:
        botijao(m)
    with s.em(1.45, 0, 1.55) as m:
        mesa(m, .8, .8, tampo="madeira", c=MAD_CLARA)
        with m.em(0, .75, 0):
            m.almofada("tecido", "#E9E2CF", (.5, .006, .5), (0, 0, 0), .002, 1, ry=45)
            pessoa_mesa(m, [("xicara", -.18, .12), ("prato", .1, -.1)])
            pao_frances(m, .1, .018, -.1, 20)
            papelada(m, .2, .22, 2, 12)
            garrafa(m, -.05, .006, -.24, "#1F1A17", .95, "#B3202A")
    for x, z, r in ((.88, 1.55, 90), (1.45, .97, 0)):
        with s.em(x, 0, z, ry=r) as m:
            cadeira(m)
    folhinha(o, "sala", "n", 1.05)
    with o.parede("sala", "s", 1.72) as m:
        interruptor(m, 0)
        o.marca("interruptor_sala", m, 0, 1.2, .1)
    with o.parede("sala", "s", 2.15) as m:  # porta-chaves
        m.caixa("madeira", MAD, (.26, .09, .018), (0, 1.5, .009), .006)
        for x in (-.08, 0, .08):
            m.tubo("inox", CROMO, [(x, 1.52, .018), (x, 1.51, .035), (x, 1.525, .04)], .003, 5)
        m.tubo("metal", "#C9A13A", [(-.08, 1.51, .04), (-.085, 1.44, .035)], .006, 5)
    relogio(s, o, "sala", 2.75, 2.15, 3.995, 180)
    with s.em(.2, 0, 3.72, ry=170) as m:
        coturnos(m)
    # quarto
    with q.em(0, 0, -4.12) as m:
        cama(m)
    with q.em(-.95, 0, -4.94) as m:
        criado_mudo(m)
        with m.em(0, .52, 0):  # abajur e celular
            m.cil("brilho", "#8C4B33", .05, .02, (-.08, 0, -.04), 18)
            m.cil("brilho", "#8C4B33", .012, .16, (-.08, .02, -.04), 10)
            m.torno("tecido", "#E9DCC0", [(.09, .15), (.06, .29), (.058, .29), (.088, .15)], (-.08, 0, -.04), 20)
            m.caixa("brilho", PRETO, (.07, .009, .145), (.12, 0, .07), .003, ry=15)
    with q.em(-1.9, 0, -1.44, ry=180) as m:
        guarda_roupa(m)
    with o.parede("quarto", "o", -3.0) as m:
        farda(m)
    ventilador(q, o, "coluna", -2.6, -4.72, 60)
    q.caixa("tecido", "#6E7F86", (.7, .014, 1.3), (-1.25, 0, -3.75), .004)
    with o.parede("quarto", "n", -1.95) as m:
        m.tubo("inox", CROMO, [(-.85, 2.25, .07), (.85, 2.25, .07)], .01, 8)
        cortina(m, .4, .85, 2.24, "#C7B99A", -.62, .07, 5)
        cortina(m, .4, .85, 2.24, "#C7B99A", .62, .07, 5)
    with o.parede("quarto", "n", 0) as m:
        cartaz(m, "foto_turma", .5, 0, 1.65, moldura=PRETO)
    with o.parede("quarto", "s", -.4) as m:
        interruptor(m, 0)
        o.marca("interruptor_quarto", m, 0, 1.2, .1)
    # banheiro
    with b.em(1.68, 0, -3.7) as m:
        privada(m)
        m.cil("pintura", "#F4F2EA", .055, .1, (.36, .62, -.3), 16)
    with o.parede("banheiro", "l", -1.85) as m:
        with m.em(0, 0, .21):
            lavatorio(m)
            m.almofada("brilho", "#9CC3A5", (.08, .03, .05), (.17, .83, -.1), .014)
        espelho(m, .5, .65, 1.15)
        m.caixa("vidro", BR, (.5, .01, .12), (0, 1.06, .06), .003)
        m.cil("brilho", "#CFE0E6", .03, .09, (.12, 1.07, .06), 14)
        for k, c in enumerate(("#2A6FA8", "#B3202A")):
            m.caixa("brilho", c, (.009, .15, .012), (.115 + k * .015, 1.1, .06), .003, rz=8 - 16 * k)
    b.caixa("granilite", "#8E8B84", (1.0, .06, .05), (3.1, 0, -3.1), .01)
    b.caixa("vidro", BR, (.5, 1.85, .01), (3.35, .06, -3.1), .003)
    b.col((.5, 1.9, .03), (3.35, 0, -3.1))
    b.caixa("vidro", BR, (.01, 1.85, .9), (2.6, .06, -3.58), .003)
    b.caixa("granilite", "#8E8B84", (.05, .06, .92), (2.6, 0, -3.59), .01)
    b.col((.03, 1.9, .92), (2.6, 0, -3.59))
    for x, z in ((2.6, -3.1), (3.1, -3.1)):
        b.caixa("inox", CROMO, (.025, 1.95, .025), (x, 0, z), .004)
    b.tubo("inox", CROMO, [(2.6, 1.94, -4.04), (2.6, 1.94, -3.1), (3.59, 1.94, -3.1)], .011, 6)
    with o.parede("banheiro", "n", 3.1) as m:  # chuveiro elétrico
        m.tubo("inox", CROMO, [(0, 2.12, 0), (0, 2.12, .32)], .012, 8)
        m.torno("brilho", "#EDEBE3", [(0, 1.95), (.075, 1.955), (.085, 1.97), (.075, 2.05), (.04, 2.1), (0, 2.11)], (0, 0, .34), 20)
        m.tubo("brilho", "#EDEBE3", [(.04, 2.08, .32), (.08, 2.16, .12), (.08, 2.3, .01)], .005, 5)
        m.cil("inox", CROMO, .03, .05, (0, 1.15, 0), 14, rx=90)
        m.caixa("vidro", BR, (.3, .008, .1), (.28, 1.2, .05), .003)
        m.cil("brilho", "#2F6B4A", .03, .17, (.2, 1.21, .05), 12)
        m.cil("brilho", "#E9E2CF", .03, .15, (.3, 1.21, .05), 12)
    with o.parede("banheiro", "o", -2.75) as m:
        m.tubo("inox", CROMO, [(-.28, 1.35, 0), (-.28, 1.35, .06), (.28, 1.35, .06), (.28, 1.35, 0)], .009, 8)
        m.almofada("tecido", "#4E7F95", (.42, .7, .035), (0, .68, .062), .015)
    b.caixa("tecido", "#8FA7A9", (.6, .016, .4), (3.0, 0, -2.72), .004)
    with o.parede("banheiro", "s", 2.5) as m:
        interruptor(m, 0)
        o.marca("interruptor_banheiro", m, 0, 1.2, .1)


def batalhao(o):
    s, c, v, r = (o.salas[k] for k in ("saguao", "corredor", "vestiario", "rancho"))
    p, a, rs, k, cd = (o.salas[x] for x in ("prelecao", "armaria", "reserva", "comando", "cadeia"))
    # saguão: guarda, escala e avisos
    with s.em(-1.75, 0, 5.2, ry=90) as m:
        m.caixa("madeira", MAD, (1.9, 1.02, .5), (0, 0, 0), .012)
        m.caixa("granilite", "#5E6063", (2.0, .035, .62), (0, 1.02, 0), .01)
        m.caixa("madeira", MAD_CLARA, (1.7, .8, .012), (0, .12, .255), .006)
        m.quad("logomarca", BR, .62, .62, (0, .54, .268))
        m.col((2.0, 1.05, .62), (0, 0, 0))
        with m.em(.5, 1.055, -.02, ry=180):
            computador(m)
        cartaz(m, "livro_ponto", .4, -.35, 1.062, .05, 180, -90)
        m.tubo("brilho", "#1F4E79", [(-.1, 1.068, -.02), (-.22, 1.068, .06)], .004, 6)
        with m.em(-.8, 1.055, -.05):  # rádio de mesa
            m.caixa("brilho", PRETO, (.24, .1, .2), (0, 0, 0), .01)
            m.quad("brilho", "#9BC27E", .1, .035, (.04, .065, -.102), ry=180)
            m.tubo("brilho", PRETO, [(-.09, .1, -.05), (-.09, .34, -.05)], .004, 5)
    with s.em(-2.75, 0, 5.75, ry=125) as m:
        cadeira_escritorio(m)
    with o.parede("saguao", "n", 2.7) as m:
        m.caixa("brilho", "#42474B", (1.8, 1.27, .03), (0, .93, .015), .008)
        h = cartaz(m, "escala", 1.7, 0, 1.565, .032)
        o.marca("escala", m, -.8, 1.565 + h / 2 - .245, .036)
        m.caixa("brilho", ACO, (1.7, .02, .05), (0, .92, .04), .004)
    with o.parede("saguao", "n", -2.7) as m:
        quadro_avisos(m, 1.75, 1.1, 1.6, [("aviso_1", -.62, .18, .36, 2), ("aviso_2", -.2, .22, .34, -2), ("aviso_5", .24, .16, .36, 1),
                                         ("aviso_3", .64, .26, .3, -3), ("aviso_4", .64, -.2, .32, 2), ("aviso_4", -.24, -.3, .26, -2)][:5])
    with o.parede("saguao", "n", 0) as m:
        cartaz(m, "lema", 1.9, 0, 2.7, .02)
    with o.parede("saguao", "o", 7.4) as m:
        with m.em(0, 1.75, .01):
            m.quad("logomarca", BR, 1.15, 1.15, (0, 0, .004))
    with s.em(3.62, 0, 4.45, ry=-100) as m:
        bandeira(m, "bandeira_sp")
    with s.em(3.62, 0, 6.3, ry=-90) as m:
        longarina(m, 4)
    with s.em(3.6, 0, 8.55) as m:
        vaso_planta(m, 1.25)
    with s.em(-3.6, 0, 8.55) as m:
        vaso_planta(m, 1.15)
    relogio(s, o, "saguao", 0, 2.72, 8.995, 180)
    s.caixa("tecido", "#2F3133", (1.6, .014, .9), (0, 0, 8.1), .004)
    # corredor
    with o.parede("corredor", "n", 1.2) as m:
        cartaz(m, "codigo_q", .62, -.12, 1.6, moldura=PRETO)
    with o.parede("corredor", "n", 6.0) as m:
        cartaz(m, "fonetico", .72, 0, 1.6, moldura=PRETO)
    with o.parede("corredor", "s", -3.4) as m:
        with m.em(0, 0, .2):
            banco(m, 1.7)
        m.quad("bandeira_sp", BR, .9, .59, (0, 1.75, .012))
    with o.parede("corredor", "s", 3.6) as m:
        with m.em(0, 0, .18):
            bebedouro(m)
    with o.parede("corredor", "n", -8.2) as m:
        extintor(m)
    with o.parede("corredor", "l", 1.725) as m:
        cartaz(m, "sala_patio", .8, 0, 2.55)
    with o.parede("corredor", "s", 9.2) as m:
        cartaz(m, "mapa", .8, 0, 1.6, moldura=MAD_ESC)
    with c.em(-10.55, 0, 1.7) as m:
        vaso_planta(m, 1.2)
    # vestiário
    with v.em(-7.58, 0, 8.72, ry=180) as m:
        armarios_vestiario(m, 15, aberto=7)
    with v.em(-4.42, 0, 6.6, ry=-90) as m:
        armarios_vestiario(m, 8)
    with v.em(-7.6, 0, 6.0) as m:
        banco(m, 3.2)
        m.almofada("tecido", "#42474B", (.42, .28, .26), (-1.1, .45, 0), .08)
        m.almofada("tecido", "#D8D4C6", (.34, .05, .26), (.7, .45, 0), .02)
        with m.em(1.25, 0, .12, ry=25):
            coturnos(m)
    for z in (4.2, 5.0, 5.8):
        with o.parede("vestiario", "o", z) as m:
            with m.em(0, 0, .21):
                lavatorio(m, False)
                m.tubo("brilho", "#E4E2DA", [(0, .72, -.05), (0, .5, -.05), (0, .46, -.2)], .02, 8)
    with o.parede("vestiario", "o", 5.0) as m:
        espelho(m, 2.3, .55, 1.0)
    with o.parede("vestiario", "o", 7.4) as m:
        for x in (-.5, 0, .5):
            m.cil("inox", CROMO, .018, .06, (x, 1.7, 0), 10, rx=90)
        m.almofada("tecido", "#C9CFCC", (.36, .75, .05), (-.5, .98, .05), .022)
        with m.em(.5, 0, 0):
            farda(m, 1.72)
    # rancho
    with r.em(7.4, 0, 8.38, ry=180) as m:
        m.caixa("inox", INOX, (4.0, .86, .66), (0, .04, 0), .012)
        m.caixa("inox", INOX, (4.1, .03, .74), (0, .9, 0), .008)
        m.tubo("inox", CROMO, [(-2.05, .8, .5), (2.05, .8, .5)], .014, 8)
        m.tubo("inox", CROMO, [(-2.05, .8, .42), (2.05, .8, .42)], .014, 8)
        for i, cc in enumerate(("#F1EDE2", "#5A2E1C", "#B8743A", "#4F7F45", "#D9A13A", "#C8402E")):
            x = -1.65 + i * .56
            m.caixa("inox", "#9CA1A4", (.48, .02, .5), (x, .925, 0), .006)
            m.almofada("pintura", cc, (.42, .06, .44), (x, .92, 0), .025, estufa=.014)
            m.tubo("inox", CROMO, [(x + .1, .97, .02), (x + .14, 1.08, .26)], .007, 6)
        for x in (-1.95, 1.75):
            m.tubo("inox", CROMO, [(x, .93, -.2), (x, 1.4, -.2), (x, 1.4, .1)], .012, 8)
        m.caixa("vidro", BR, (3.75, .3, .01), (-.1, 1.12, .16), .003, rx=-25)
        with m.em(1.85, .93, 0):
            for q in range(10):
                m.torno("brilho", "#EFEDE4", [(0, 0), (.07, 0), (.12, .016), (0, .006)], (0, q * .012, 0), 18)
        m.col((4.0, .95, .74), (0, 0, 0))
    for x in (6.95, 9.3):
        with r.em(x, 0, 5.25) as m:
            mesa(m, 1.9, .75, tampo="brilho", c="#D9D5C6")
            with m.em(0, .75, 0):
                pessoa_mesa(m, [("prato", -.5, .15), ("copo", -.32, .05), ("copo", .5, -.1)])
                garrafa(m, .1, 0, 0, "#B3202A", .7)
        for dz in (-.62, .62):
            with r.em(x, 0, 5.25 + dz) as m:
                banco(m, 1.7)
    with r.em(10.62, 0, 3.45, ry=-90) as m:
        geladeira(m, "#C6CACC")
    with r.em(10.68, 0, 5.2, ry=-90) as m:
        bebedouro(m)
    with o.parede("rancho", "n", 8.8) as m:
        with m.em(0, 1.75, .14):
            tv(m, 1.0, True)
        m.caixa("brilho", PRETO, (.2, .2, .1), (0, 1.95, .06), .006)
    folhinha(o, "rancho", "n", 7.6)
    with o.parede("rancho", "n", 5.1) as m:
        cartaz(m, "aviso_1", .5, 0, 1.6)
    # preleção
    with o.parede("prelecao", "n", -7.3) as m:
        m.caixa("metal", ALUM, (2.66, 1.29, .025), (0, .95, .012), .008)
        cartaz(m, "lousa_prelecao", 2.6, 0, 1.6, .028)
        m.caixa("metal", ALUM, (1.2, .02, .07), (0, .94, .05), .004)
        for i, cc in enumerate(("#1F3E79", "#B3202A", PRETO)):
            m.cil("brilho", cc, .008, .12, (-.3 + i * .16, .97, .05), 8, rz=90)
    with p.em(-7.3, 0, -4.72) as m:  # púlpito, virado para a tropa
        m.caixa("madeira", MAD, (.6, 1.02, .4), (0, 0, 0), .012)
        m.caixa("madeira", MAD, (.68, .03, .48), (0, 1.03, 0), .008, rx=-8)
        m.quad("logomarca", BR, .4, .4, (0, .62, .204))
        papelada(m, 0, 0, 1)
        m.col((.62, 1.08, .44), (0, 0, 0))
    for z in (-2.6, -1.3):
        for x in (-9.6, -7.85, -6.75, -5.0):
            with p.em(x, 0, z, ry=180) as m:
                cadeira_universitaria(m)
    with o.parede("prelecao", "l", -3.7) as m:
        cartaz(m, "mapa", 1.25, 0, 1.65, moldura=MAD_ESC)
    with o.parede("prelecao", "l", -1.9) as m:
        cartaz(m, "fonetico", .75, .5, 1.6, moldura=PRETO)
        cartaz(m, "codigo_q", .75, -.45, 1.6, moldura=PRETO)
    with p.em(-10.4, 0, -5.9, ry=20) as m:
        bandeira(m, "bandeira_sp")
    with o.parede("prelecao", "n", -4.6) as m:
        with m.em(0, 2.3, 0):
            ar_condicionado(m)
    # armaria: lado de fora
    with a.em(.95, 0, -1.45) as m:  # caixa de areia para manejo
        m.caixa("madeira", MAD_ESC, (.6, .75, .5), (0, 0, 0), .012)
        m.caixa("cimento", "#C9B286", (.5, .02, .4), (0, .745, 0), .006)
        cartaz(m, "tiro_areia", .42, 0, .45, .256)
        m.col((.6, .78, .5), (0, 0, 0))
    with o.parede("armaria", "n", .35) as m:
        cartaz(m, "regras_armaria", .6, .55, 1.65, moldura=VERM_)
    with o.parede("armaria", "o", -.75) as m:
        with m.em(0, 0, .2):
            banco(m, 1.3)
    with o.parede("armaria", "l", -.6) as m:
        extintor(m)
    # reserva de armas, vista pelo guichê
    with rs.em(-1.3, 0, -2.28, ry=180) as m:
        bancada(m, 1.9, .36, .98, "#5E6A6E", portas=4)
        with m.em(.55, .98, 0):
            papelada(m, 0, 0, 2, 90)
            pistola(m, -.45, .02, 0, 20)
            m.caixa("brilho", PRETO, (.03, .02, .12), (-.7, 0, .02), .004)
    with o.parede("reserva", "n", -1.0) as m:
        m.caixa("madeira", MAD_ESC, (3.4, .1, .34), (0, .28, .17), .008)
        m.caixa("madeira", MAD_ESC, (3.4, .06, .1), (0, 1.02, .06), .008)
        m.caixa("tecido", "#3A4A40", (3.3, 1.2, .015), (0, .4, .008), .004)
        for i in range(11):
            fuzil(m, -1.5 + i * .3, .74, .13)
        m.tubo("metal", "#B08A3A", [(-1.7, .9, .2), (1.7, .9, .2)], .006, 5)
        for y in (1.55, 1.9):
            m.caixa("madeira", MAD_ESC, (3.4, .03, .3), (0, y, .15), .006)
        for i in range(9):
            m.caixa("brilho", "#2B2E31", (.28, .12, .22), (-1.5 + i * .37, 1.58, .15), .02)
        for i in range(12):
            m.caixa("pintura", ("#7A6A3C", "#5E6A4E")[i % 2], (.2, .1, .16), (-1.52 + i * .27, 1.93, .14), .005)
        m.col((3.4, 2.1, .36), (0, 0, 0))
    with rs.em(-3.2, 0, -4.4, ry=90) as m:
        armarios_vestiario(m, 6, "#5E6A6E")
    with rs.em(1.2, 0, -4.4, ry=-90) as m:
        for y in estante(m, 2.4, 1.9, .5, 4):
            for i in range(4):
                if y < .9:
                    m.almofada("tecido", PRETO, (.46, .16, .38), (-.87 + i * .58, y, 0), .05)
                else:
                    m.almofada("brilho", "#2B2E31", (.27, .2, .32), (-.87 + i * .58, y, 0), .09)
    # comando
    with k.em(4.0, 0, -3.95, ry=180) as m:
        mesa_escritorio(m, 1.7, .78, MAD)
        with m.em(-.45, .75, 0):
            computador(m)
        with m.em(.25, .75, 0):
            papelada(m, 0, 0, 3)
        with m.em(.62, .75, -.2, ry=180):
            m.caixa("madeira", MAD_ESC, (.3, .07, .05), (0, 0, 0), .008)
            m.caixa("metal", "#C9A13A", (.26, .045, .004), (0, .012, .027), .001)
    with k.em(4.05, 0, -5.55, ry=8) as m:
        cadeira_escritorio(m, PRETO)
    for x, g in ((3.1, 172), (4.9, 188)):
        with k.em(x, 0, -2.75, ry=g) as m:
            cadeira(m, MAD_ESC, "#3A4A40")
    with k.em(1.9, 0, -3.4, ry=90) as m:
        for y in estante(m, 2.0, 2.0, .36, 5, MAD, "madeira"):
            livros(m, -.92, .1 if y > 1 else .5, y, 0)
            if y > 1:
                m.torno("metal", "#C9A13A", [(0, 0), (.06, 0), (.05, .02), (.012, .05), (.012, .1), (.06, .16), (.07, .24), (.062, .24), (0, .16)], (.55, y, 0), 18)
    for x, g in ((2.35, 25), (5.75, -25)):
        with k.em(x, 0, -6.05, ry=g) as m:
            bandeira(m, "bandeira_sp")
    with o.parede("comando", "l", -4.6) as m:
        m.quad("logomarca", BR, .9, .9, (0, 1.75, .012))
    with k.em(5.95, 0, -1.7, ry=-90) as m:
        sofa(m, 1.7, "#4A3228")
    with o.parede("comando", "l", -1.7) as m:
        cartaz(m, "foto_turma", .9, 0, 1.7, moldura=MAD_ESC)
    with o.parede("comando", "n", 5.6, 2.35) as m:
        ar_condicionado(m)
    with k.em(1.98, 0, -.2) as m:
        vaso_planta(m, 1.2)
    # permanência disciplinar: duas camas, luz e nada mais
    with cd.em(8.775, 0, -3.2) as m:
        grade(m, 4.45, 3.0, porta=(-.275, .95))
        m.col((4.45, 3.0, .08), (0, 0, 0))
    with cd.em(7.02, 0, -5.4) as m:
        beliche(m)
    with o.parede("cadeia", "n", 10.4) as m:
        with m.em(0, 0, .34):
            privada(m, "#B9BCBA")
    with o.parede("cadeia", "l", -4.6) as m:
        with m.em(0, 0, .21):
            lavatorio(m, True, "#C9CCCA")
    with o.parede("cadeia", "n", 8.9) as m:
        with m.em(0, 0, .2):
            banco(m, 1.1, "#8D8A80")
    with cd.em(10.3, 0, -1.55, ry=-90) as m:
        mesa_escritorio(m, 1.2, .6)
        with m.em(-.1, .75, 0):
            cartaz(m, "livro_ponto", .36, 0, .006, 0, 0, -90)
    with cd.em(9.6, 0, -1.55, ry=-75) as m:
        cadeira(m, MAD_ESC)
    with o.parede("cadeia", "o", -1.4) as m:
        cartaz(m, "direitos", .55, 0, 1.65, moldura=PRETO)


def padaria(o):
    s = o.salas["salao"]
    F = "#7A2F17"
    # balcão de lanche: frente de azulejo, tampo de granito
    with s.em(-3.6, 0, -1.83) as m:
        m.caixa("azulejo", "#E9E1CC", (2.8, .98, .6), (0, .1, -.03), .006)
        m.caixa("brilho", F, (2.8, .1, .56), (0, 0, -.04), .004)
        m.caixa("granilite", "#4A4642", (2.86, .04, .78), (0, 1.08, 0), .012)
        m.tubo("inox", CROMO, [(-1.38, .22, .36), (1.38, .22, .36)], .016, 8)
        for x in (-1.2, 0, 1.2):
            m.tubo("inox", CROMO, [(x, .22, .27), (x, .22, .36)], .01, 6)
        m.col((2.8, 1.12, .76), (0, 0, 0))
        with m.em(.55, 1.12, 0):
            pessoa_mesa(m, [("xicara", 0, .15), ("prato", -.25, .12)])
            pao_frances(m, -.25, .012, .12, 15)
        for x in (-1.0, .9):  # porta-guardanapo e açucareiro
            m.caixa("inox", INOX, (.12, .12, .07), (x, 1.12, .1), .006)
            m.caixa("pintura", "#F4F2EA", (.1, .02, .05), (x, 1.235, .1), .003)
            m.cil("vidro", BR, .035, .12, (x + .16, 1.12, .1), 14)
            m.cil("inox", CROMO, .036, .02, (x + .16, 1.24, .1), 14)
        with m.em(-.45, 1.12, -.1):  # estufa de salgados
            m.caixa("inox", INOX, (.8, .06, .4), (0, 0, 0), .008)
            m.caixa("inox", INOX, (.8, .03, .4), (0, .42, 0), .008)
            m.caixa("luz", "#FFD9A3", (.7, .012, .03), (0, .405, .1), .002)
            for x in (-.385, .385):
                m.caixa("inox", INOX, (.02, .36, .38), (x, .06, 0), .004)
            m.caixa("metal", ALUM, (.74, .008, .34), (0, .23, 0), .002)
            m.quad("vidro", BR, .75, .35, (0, .24, .195))
            for i in range(6):
                m.torno("pintura", "#C98A45", [(0, 0), (.028, .004), (.036, .025), (.024, .055), (.006, .08), (0, .082)], (-.3 + i * .12, .06, .09), 12)
                m.almofada("pintura", "#D9A860", (.09, .035, .07), (-.3 + i * .12, .238, .08), .016, 2)
    # vitrine de pães e doces
    with s.em(-.15, 0, -1.83) as m:
        w = 4.1
        m.caixa("azulejo", "#E9E1CC", (w, .42, .68), (0, .1, 0), .006)
        m.caixa("brilho", F, (w, .1, .6), (0, 0, 0), .004)
        m.caixa("inox", INOX, (w, .03, .4), (0, 1.27, -.16), .006)
        m.caixa("brilho", "#E9E8E4", (w, .74, .03), (0, .52, -.34), .004)
        m.quad("vidro", BR, w - .04, .76, (0, .9, .28), rx=-9)
        m.quad("vidro", BR, w - .04, .42, (0, 1.27, .13), rx=-82)
        for x in (-w / 2 + .015, w / 2 - .015, 0):
            m.caixa("inox", INOX, (.03, .76, .56), (x, .52, -.05), .006)
        m.caixa("luz", "#FFE3B8", (w - .1, .02, .03), (0, 1.235, .0), .004)
        for y, d in ((.53, .62), (.86, .46)):
            m.caixa("vidro" if y > .6 else "inox", BR if y > .6 else INOX, (w - .06, .012, d), (0, y, -.02 if y < .6 else -.08), .002)
        for i in range(9):  # embaixo: bandejas de pão
            x = -1.82 + i * .455
            if i == 4:
                continue
            m.caixa("metal", ALUM, (.4, .015, .5), (x, .545, -.03), .004)
            for a in range(3):
                for b in range(3):
                    if i % 4 == 0:
                        pao_frances(m, x - .1 + a * .1, .56, -.17 + b * .15, 90)
                    elif i % 4 == 1:
                        m.almofada("pintura", "#D9A24E", (.1, .06, .1), (x - .12 + a * .12, .56, -.18 + b * .14), .029, 2)
                    elif i % 4 == 2:
                        m.torno("pintura", "#B8743A", [(.018, .01), (.05, 0), (.058, .02), (.05, .045), (.018, .036)], (x - .12 + a * .12, .56, -.18 + b * .14), 12)
                    else:
                        m.almofada("pintura", "#E8C27A", (.13, .05, .07), (x - .12 + a * .12, .56, -.18 + b * .14), .024, 2, ry=20)
        for i in range(6):  # em cima: bolos e tortas
            x = -1.7 + i * .68
            cc, topo = (("#5A2E1C", "#3A1C10"), ("#E3B23C", "#F0D080"), ("#F1E6D0", "#C8402E"))[i % 3]
            m.cil("brilho", "#F4F2EA", .14, .012, (x, .875, -.08), 24)
            m.cil("pintura", cc, .115, .07, (x, .887, -.08), 24, .012)
            m.cil("brilho", topo, .11, .014, (x, .955, -.08), 24, .006)
            if i % 3 == 2:
                for q in range(6):
                    m.almofada("brilho", "#B3202A", (.022, .02, .022), (x + .08 * math.cos(q * 1.047), .967, -.08 + .08 * math.sin(q * 1.047)), .0099, 2)
        for i in range(4):
            cartaz(m, f"etiqueta_{i}", .13, -1.6 + i * 1.05, .62, .315, rx=-9)
        m.col((w, 1.3, .72), (0, 0, 0))
        with m.em(1.2, 1.3, -.16):  # baleiro
            m.torno("vidro", BR, [(0, 0), (.09, 0), (.1, .03), (.1, .2), (.05, .25), (0, .25)], (0, 0, 0), 18)
            for q in range(26):
                a, rr = q * 2.4, .07 * math.sqrt((q % 13) / 13)
                m.almofada("brilho", ("#B3202A", "#E3B23C", "#2F6B4A", "#1F4E99")[q % 4], (.03, .02, .02), (rr * math.cos(a), .01 + (q // 13) * .03, rr * math.sin(a)), .009, 1, ry=q * 40)
            m.cil("brilho", "#B3202A", .055, .025, (0, .25, 0), 16)
    for x in (-4.4, -3.55, -2.7):
        with s.em(x, 0, -1.08) as m:
            banqueta(m, F)
    # fundo: bancada, chapa, café e cestos
    with s.em(-1.3, 0, -4.3) as m:
        bancada(m, 7.3, .58, .9, "#D9CFB8", cuba=.4)
        with m.em(-2.7, .9, 0):  # chapa
            m.caixa("inox", INOX, (.9, .16, .5), (0, 0, 0), .01)
            m.caixa("metal", "#2A2826", (.84, .02, .42), (0, .16, -.02), .004)
            for x in (-.25, 0, .25):
                m.cil("brilho", PRETO, .02, .03, (x, .08, .25), 12, rx=90)
            for x in (-.22, .02):
                m.almofada("pintura", "#C98A45", (.16, .025, .075), (x, .18, .02), .012, 2)
            m.caixa("inox", CROMO, (.09, .004, .12), (.28, .182, .05), .001)
            m.caixa("madeira", MAD_ESC, (.025, .02, .14), (.28, .19, .17), .006)
        with m.em(-1.5, .9, 0):  # máquina de café
            m.caixa("inox", INOX, (.72, .42, .42), (0, .06, -.04), .03)
            m.caixa("brilho", "#B3202A", (.72, .1, .02), (0, .36, .175), .008)
            m.caixa("inox", "#8E9396", (.68, .05, .5), (0, 0, .02), .006)
            for x in (-.17, .17):
                m.cil("inox", CROMO, .035, .05, (x, .21, .2), 16)
                m.tubo("brilho", PRETO, [(x, .2, .22), (x, .18, .36)], .013, 8)
            m.tubo("inox", CROMO, [(.3, .3, .19), (.33, .2, .24), (.33, .09, .24)], .006, 6)
            for q in range(8):
                m.torno("brilho", "#F2F0E8", [(0, 0), (.025, 0), (.035, .05), (.03, .05), (0, .006)], (-.28 + q % 4 * .08, .48, -.12 + q // 4 * .09), 12)
        with m.em(-.75, .9, 0):  # coador e garrafas térmicas
            for x, cc in ((0, "#B3202A"), (.2, "#2B2E31")):
                m.torno("brilho", cc, [(0, 0), (.07, 0), (.075, .02), (.075, .24), (.045, .3), (0, .3)], (x, 0, 0), 18)
                m.cil("brilho", "#E9E8E4", .04, .04, (x, .3, 0), 14)
        with m.em(.95, .9, 0):  # espremedor de laranja e laranjas
            m.cil("inox", INOX, .09, .26, (0, 0, 0), 20, .01)
            m.torno("inox", INOX, [(.05, .26), (.12, .3), (.12, .34), (.1, .34), (.03, .28)], (0, 0, 0), 20)
            for q in range(9):
                m.almofada("pintura", "#E08A2A", (.085, .08, .085), (.3 + (q % 3) * .09, (q // 9) * .07, -.09 + (q // 3) * .09), .0399, 3)
    with o.parede("salao", "n", 1.05) as m:  # cestos inclinados de pão
        for k in range(3):
            y = 1.25 + k * .38
            for x in (-.85, 0, .85):
                with m.em(x, y, .2, rx=16):
                    m.caixa("madeira", MAD_CLARA, (.8, .02, .4), (0, 0, 0), .004)
                    for z in (-.2, .2):
                        m.caixa("madeira", MAD_CLARA, (.8, .1, .018), (0, 0, z), .005)
                    for xx in (-.4, .4):
                        m.caixa("madeira", MAD_CLARA, (.018, .1, .4), (xx, 0, 0), .005)
                    for q in range(12 if k < 2 else 5):
                        if k == 2:
                            m.almofada("pintura", "#A9682E", (.13, .1, .3), (-.3 + q * .15, .02, 0), .048, 2)
                        else:
                            pao_frances(m, -.3 + (q % 6) * .12, .02 + .02 * (q % 2), -.09 + (q // 6) * .18, 78 + (q * 37) % 24, 1.05)
    with o.parede("salao", "n", -3.3) as m:
        cartaz(m, "cardapio_padaria", 1.05, 0, 2.05, moldura=MAD_ESC)
    with o.parede("salao", "n", -1.55) as m:
        cartaz(m, "fornada", .8, 0, 2.2, moldura=F)
        for y in (1.62,):
            m.caixa("madeira", MAD, (1.6, .03, .22), (0, y, .11), .005)
            for q in range(9):
                m.cil("brilho", ("#7A3B22", "#E3B23C", "#2F6B4A")[q % 3], .045, .13, (-.7 + q * .17, y + .03, .11), 14)
    with o.parede("salao", "n", 1.05) as m:
        cartaz(m, "letreiro_padaria", 2.4, 0, 2.72, moldura=F)
    # caixa
    with s.em(3.75, 0, 1.0, ry=-90) as m:
        m.caixa("madeira", MAD, (1.7, .95, .52), (0, 0, 0), .012)
        m.caixa("azulejo", "#E9E1CC", (1.66, .75, .02), (0, .12, .262), .004)
        m.caixa("granilite", "#4A4642", (1.78, .035, .62), (0, .95, 0), .01)
        with m.em(.35, .985, 0, ry=180):
            caixa_registradora(m)
        with m.em(-.15, .985, .05):
            maquininha(m, 0, 0, 10)
        for q in range(12):
            m.caixa("brilho", ("#B3202A", "#E3B23C", "#5B2F86", "#2A6FA8")[q % 4], (.09, .018, .035), (-.62 + (q % 3) * .1, .985 + (q // 6) * .02, .1 + (q // 3 % 2) * .05), .004)
        cartaz(m, "caixa", .5, 0, .55, .275)
        m.col((1.78, 1.0, .62), (0, 0, 0))
    with s.em(4.62, 0, -1.6, ry=-90) as m:
        expositor_bebidas(m)
    with s.em(4.6, 0, 3.4, ry=-90) as m:  # sorvetes
        m.caixa("brilho", "#E9E8E4", (1.2, .82, .62), (0, .06, 0), .03)
        m.caixa("vidro", "#BFD8E0", (1.1, .02, .54), (0, .88, 0), .004)
        m.caixa("brilho", "#2A6FA8", (1.2, .2, .01), (0, .5, .313), .004)
        m.col((1.2, .9, .62), (0, 0, 0))
    folhinha(o, "salao", "l", -.35)
    with o.parede("salao", "l", 1.0) as m:
        cartaz(m, "filmado", .42, -.4, 1.75)
        cartaz(m, "fumar", .42, .35, 1.75)
    relogio(s, o, "salao", 4.985, 2.4, .35, -90)
    # mesas
    for x in (-3.2, -.6):
        with s.em(x, 0, 2.0) as m:
            m.cil("granilite", "#E2DDD0", .36, .03, (0, .73, 0), 32, .008)
            m.cil("brilho", PORTAO, .035, .72, (0, .01, 0), 14)
            m.torno("brilho", PORTAO, [(0, 0), (.24, 0), (.24, .02), (.05, .06), (0, .06)], (0, 0, 0), 24)
            m.col((.6, .76, .6), (0, 0, 0))
            with m.em(0, .76, 0):
                pessoa_mesa(m, [("xicara", .15, .05), ("prato", -.1, .12)])
                m.caixa("inox", INOX, (.1, .1, .06), (0, 0, -.14), .006)
        for dx, dz, g in ((-.68, .1, 90), (.68, .1, -90), (0, .72, 180)):
            with s.em(x + dx, 0, 2.0 + dz, ry=g) as m:
                cadeira(m, MAD_ESC, "#A9472E")
    with s.em(-4.6, 0, 4.55) as m:
        vaso_planta(m, 1.3)
    with s.em(.1, 0, 4.7) as m:
        lixeira(m)
    with o.parede("salao", "o", 1.4) as m:
        cartaz(m, "quadro_serra", 1.2, 0, 1.95, moldura=MAD_ESC)
    with o.parede("salao", "o", 3.2) as m:
        m.caixa("madeira", MAD, (.36, .5, .1), (0, 1.0, .05), .008)
        cartaz(m, "jornal", .28, 0, 1.4, .105)
    ventilador_teto(s, o, "salao", -1.6, 3.1, 1.2)


def delegacia(o):
    e, c, k = o.salas["espera"], o.salas["cartorio"], o.salas["custodia"]
    CZ = "#5E6455"
    with e.em(-2.15, 0, 1.48) as m:
        m.caixa("madeira", MAD, (4.9, 1.05, .46), (0, 0, 0), .012)
        for i in range(6):
            m.caixa("madeira", MAD_CLARA, (.72, .78, .012), (-2.02 + i * .81, .14, .234), .008)
        m.caixa("granilite", "#4E504C", (5.0, .04, .64), (0, 1.05, 0), .012)
        m.col((5.0, 1.09, .64), (0, 0, 0))
        for x in (-1.3, .75):
            with m.em(x, 1.09, 0, ry=180):
                computador(m)
        cartaz(m, "balcao_dp", 1.1, -.05, .62, .246)
        with m.em(.1, 1.09, .08):
            papelada(m, 0, 0, 3, 8)
            m.tubo("brilho", "#1F4E79", [(.16, .008, -.05), (.18, .008, .08)], .004, 6)
        with m.em(2.0, 1.09, .1):
            m.cil("brilho", "#B3202A", .07, .1, (0, 0, 0), 18)
        cartaz(m, "senha", .3, 2.0, 1.32, .1)
        for x in (-2.3, 2.3):
            m.tubo("inox", CROMO, [(x, 1.09, -.1), (x, 1.75, -.1)], .012, 8)
        m.quad("vidro", BR, 4.6, .55, (0, 1.45, -.1))
    for x in (-3.4, -1.4):
        with e.em(x, 0, .35, ry=165) as m:
            cadeira_escritorio(m)
    with o.parede("espera", "n", -1.3) as m:
        cartaz(m, "letreiro_dp", 2.6, .1, 2.62, moldura=PRETO)
        m.quad("bandeira_sp", BR, 1.0, .656, (.1, 1.85, .012))
    with o.parede("espera", "n", -5.4) as m:
        with m.em(.1, 0, .3):
            arquivo_aco(m)
    with e.em(-5.62, 0, 3.4, ry=90) as m:
        longarina(m, 4)
    with e.em(2.62, 0, 3.6, ry=-90) as m:
        longarina(m, 5)
    with o.parede("espera", "o", 3.4) as m:
        cartaz(m, "bo_internet", .55, -.75, 1.75)
        cartaz(m, "disque_180", .55, 0, 1.75)
        cartaz(m, "disque_181", .55, .75, 1.78)
    with o.parede("espera", "l", 3.6) as m:
        quadro_avisos(m, 1.7, .95, 1.75, [("disque_180", -.55, 0, .45, 1), ("bo_internet", 0, 0, .45, -2), ("aviso_4", .52, .18, .4, 2), ("aviso_3", .55, -.24, .34, -3)])
    folhinha(o, "espera", "l", 1.6)
    with o.parede("espera", "l", 5.8) as m:
        extintor(m)
    with e.em(-5.7, 0, 5.6, ry=90) as m:
        bebedouro(m)
    with e.em(2.6, 0, 5.2) as m:
        lixeira(m)
    with e.em(-5.6, 0, 1.0) as m:
        vaso_planta(m, 1.1)
    relogio(e, o, "espera", 1.0, 2.55, -.585, 0)
    ventilador_teto(e, o, "espera", -1.5, 3.0, 3.2)
    # cartório
    for x, z in ((-3.4, -3.6), (-1.1, -3.6)):
        with c.em(x, 0, z, ry=180) as m:
            mesa_escritorio(m, 1.4, .7)
            with m.em(-.3, .75, 0):
                computador(m)
            with m.em(.4, .75, .05):
                papelada(m, 0, 0, 6, 4)
        with c.em(x + .35, 0, z + .95, ry=175) as m:
            cadeira(m, MAD_ESC, "#5B5F4E")
    with c.em(-1.1, 0, -4.55, ry=6) as m:
        cadeira_escritorio(m)
    for i in range(4):
        with c.em(-5.7, 0, -5.15 + i * .47, ry=90) as m:
            arquivo_aco(m, 4, "#8A8F7E")
    with c.em(-2.3, 0, -5.28) as m:
        for y in estante(m, 1.5, 1.9, .36, 5):
            livros(m, -.7, .7, y, 0)
    with o.parede("cartorio", "l", -2.2) as m:
        cartaz(m, "mapa", .95, 0, 1.65, moldura=MAD_ESC)
    with o.parede("cartorio", "n", -.6, 2.35) as m:
        ar_condicionado(m)
    # custódia
    with k.em(4.95, 0, -1.7, ry=-90) as m:
        mesa_escritorio(m, 1.35, .68)
        with m.em(-.35, .75, 0, ry=180):
            computador(m)
        cartaz(m, "livro_ponto", .36, .2, .757, .08, 0, -90)
        m.torno("metal", CROMO, [(.03, 0), (.038, .004), (.038, .012), (.03, .016)], (.48, .75, .1), 16)
        m.torno("metal", CROMO, [(.03, 0), (.038, .004), (.038, .012), (.03, .016)], (.56, .755, .1), 16)
    with k.em(2.275, 0, -3.0) as m:
        grade(m, 4.25, 3.0, porta=(.35, .95))
        m.col((4.25, 3.0, .08), (0, 0, 0))
    with k.em(4.4, 0, -4.25, ry=90) as m:
        grade(m, 2.5, 3.0)
        m.col((2.5, 3.0, .08), (0, 0, 0))
    with o.parede("custodia", "n", 2.2) as m:
        m.caixa("cimento", "#A9A79F", (2.6, .45, .5), (0, 0, .25), .015)
        m.col((2.6, .45, .5), (0, 0, .25))
        for x, y, g in ((-.6, 1.4, 4), (.3, 1.25, -5), (.8, 1.5, 3)):  # riscos na parede
            for q in range(5):
                m.caixa("pintura", "#77756E", (.006, .08, .002), (x + q * .025, y, .002), .0005, rz=g + (62 if q == 4 else 0))
    with o.parede("custodia", "o", -4.9) as m:
        with m.em(0, 0, .34):
            privada(m, "#B9BCBA")
    with o.parede("custodia", "n", 5.5) as m:
        with m.em(0, 0, .28):
            armarios_vestiario(m, 4, "#66706A", 1.8)
    with o.parede("custodia", "l", -3.4) as m:
        cartaz(m, "direitos", .7, 0, 1.75, moldura=PRETO)
    with o.parede("custodia", "s", 4.0) as m:
        with m.em(0, 0, .2):
            banco(m, 1.5, "#8D8A80")
    with o.parede("custodia", "s", 5.8) as m:
        extintor(m)


FERRO, GASTO = "#33373A", "#7C7F80"


def anilha(m, x, y, z, r=.2, e=.035, c=FERRO, rz=90, rx=0):
    """Disco com furo aparente; eixo ao longo de x por padrão."""
    with m.em(x, y, z, rz=rz, rx=rx):
        m.torno("metal", c, [(0, -e / 2), (r * .3, -e / 2), (r * .32, -e * .3), (r * .8, -e * .3), (r * .84, -e / 2), (r - .006, -e / 2), (r, -e * .3),
                             (r, e * .3), (r - .006, e / 2), (r * .84, e / 2), (r * .8, e * .3), (r * .32, e * .3), (r * .3, e / 2), (0, e / 2)], (0, 0, 0), 24)


def barra(m, y, z, w=1.9, discos=((.2, .74), (.15, .785)), x=0.0):
    m.cil("metal", GASTO, .014, w, (x + w / 2, y, z), 10, .003, rz=90)
    for r, d in discos:
        for s in (-1, 1):
            anilha(m, x + s * d, y, z, r)


def supino(m, inclinado=False):
    """Pés do banco em +z; suporte da barra em -z. No reto a barra é peça solta: vai na mão de quem treina."""
    with m.em(0, 0, -.62):
        for x in (-.52, .52):
            m.caixa("brilho", FERRO, (.06, 1.05, .06), (x, 0, 0), .008)
            m.caixa("brilho", FERRO, (.07, .05, .6), (x, 0, 0), .01)
            m.tubo("metal", GASTO, [(x, .98, .03), (x, .96, .1), (x, 1.02, .12)], .014, 6)
            m.col((.08, 1.1, .5), (x, 0, 0))
        m.caixa("brilho", FERRO, (1.04, .05, .05), (0, .2, -.02), .008)
        if inclinado:
            barra(m, 1.0, .08)
    for z in (-.35, .55):
        m.caixa("brilho", FERRO, (.05, .4, .05), (0, 0, z), .008)
        m.caixa("brilho", FERRO, (.4, .04, .05), (0, 0, z), .008)
    m.caixa("brilho", FERRO, (.06, .05, 1.2), (0, .36, .05), .008)
    if inclinado:
        m.almofada("brilho", "#7A2420", (.3, .07, .4), (0, .41, .45), .03)
        m.almofada("brilho", "#7A2420", (.3, .07, .85), (0, .56, -.1), .03, rx=28)
    else:
        m.almofada("brilho", "#7A2420", (.3, .07, 1.25), (0, .4, .02), .03)
    m.col((.32, .47, 1.25), (0, 0, .02))


def esteira_ergometrica(m):
    """Console em +z."""
    m.caixa("brilho", "#2B2E31", (.74, .12, 1.65), (0, .03, 0), .03)
    m.caixa("borracha", PRETO, (.5, .012, 1.5), (0, .15, -.03), .003)
    for x in (-1, 1):
        m.caixa("metal", GASTO, (.09, .02, 1.55), (x * .31, .15, -.03), .006)
        m.tubo("brilho", ACO, [(x * .34, .1, .6), (x * .34, 1.1, .74)], .024, 8)
        m.tubo("borracha", PRETO, [(x * .34, 1.08, .74), (x * .34, 1.0, .25)], .02, 8)
    m.caixa("brilho", "#2B2E31", (.74, .3, .06), (0, 1.08, .74), .02, rx=-25)
    m.quad("tela", "#9BC27E", .3, .1, (0, 1.27, .70), (.5, .985, .505, .99), ry=180, rx=25)
    m.caixa("brilho", "#B3202A", (.05, .05, .02), (.22, 1.12, .70), .006, rx=-25)
    m.col((.74, .15, 1.65), (0, 0, 0))
    m.col((.74, 1.4, .1), (0, 0, .76))


def academia(o):
    s = o.salas["salao"]
    # espelho de parede inteira atrás dos pesos
    with o.parede("salao", "o", -2.4) as m:
        for k in range(4):
            m.quad("espelho", "#DDE4E6", 1.58, 1.9, ((k - 1.5) * 1.6, 1.35, .008))
        m.caixa("metal", GASTO, (6.42, .03, .02), (0, .37, .01), .004)
        m.caixa("metal", GASTO, (6.42, .03, .02), (0, 2.3, .01), .004)
    with s.em(-4.0, 0, -2.62) as m:
        supino(m)
    barra(o.solto("barra_supino", -4.0, 1.0, -3.16), 0, 0)
    with s.em(-2.1, 0, -2.62) as m:
        supino(m, True)
    with s.em(-5.6, 0, 1.7, ry=90) as m:  # gaiola de agachamento, aberta para leste
        for x in (-.62, .62):
            for z in (-.5, .3):
                m.caixa("brilho", FERRO, (.07, 2.25, .07), (x, 0, z), .008)
                m.col((.08, 2.25, .08), (x, 0, z))
            m.caixa("brilho", FERRO, (.07, .07, .85), (x, 2.2, -.1), .008)
            m.caixa("brilho", FERRO, (.07, .05, .85), (x, 0, -.1), .008)
            m.caixa("metal", GASTO, (.04, .04, .16), (x, 1.36, .4), .006)
            for y in range(12):
                m.cil("pintura", PRETO, .009, .003, (x, .5 + y * .12, .335), 6, .0005, rx=90)
        m.caixa("brilho", FERRO, (1.3, .07, .07), (0, 2.2, -.5), .008)
        m.caixa("brilho", FERRO, (1.3, .07, .07), (0, 2.2, .3), .008)
        m.col((2.1, .4, .06), (0, 1.23, .42))
        for x, r in ((-.7, .2), (.7, .15)):
            for i in range(3):
                anilha(m, x + (i * .04) * (1 if x > 0 else -1), .9, -.5, r)
    barra(o.solto("barra_agachamento", -5.18, 1.415, 1.7, 90), 0, 0, 2.1, ((.22, .84), (.22, .885), (.15, .925)))
    # halteres
    with s.em(-6.62, 0, 4.3, ry=90) as m:
        for y, z in ((.32, .1), (.72, -.02)):
            m.caixa("brilho", FERRO, (2.3, .04, .3), (0, y, z), .006, rx=14)
            for i in range(8):
                r = .045 + .007 * (i if y < .5 else 7 - i)
                x = -1.0 + i * .285
                with m.em(x, y + .05 + r, z, rx=14):
                    m.cil("metal", GASTO, .014, .22, (0, 0, -.11), 8, rx=90)
                    for sz in (-1, 1):
                        m.cil("metal", FERRO, r, .07, (0, 0, sz * .085 - .035), 6, .01, rx=90)
        for x in (-1.1, 1.1):
            m.caixa("brilho", FERRO, (.05, .8, .4), (x, 0, .03), .008)
        m.col((2.3, .9, .45), (0, 0, .03))
    with s.em(-6.6, 0, -5.4) as m:  # árvore de anilhas
        m.caixa("brilho", FERRO, (.5, .05, .5), (0, 0, 0), .01)
        m.caixa("brilho", FERRO, (.06, 1.2, .06), (0, .04, 0), .008)
        for i, (y, r) in enumerate(((.35, .2), (.7, .17), (1.05, .12))):
            for sx in (-1, 1):
                for q in range(3 - i % 2):
                    anilha(m, sx * (.08 + q * .04), y, 0, r)
        m.col((.5, 1.2, .45), (0, 0, 0))
    for x, z, n in ((-2.95, -1.3, 2), (-6.45, 2.9, 3)):  # anilhas largadas no chão
        for q in range(n):
            m2 = s
            anilha(m2, x + q * .015, .02 + q * .036, z, .2 - q * .03, rz=0)
    for x in (-1.25, -.1, 1.05):
        with s.em(x, 0, 4.45) as m:
            esteira_ergometrica(m)
    # tatame com parede de proteção
    x0, z0, lado = -.8, -5.95, .96
    for i in range(6):
        for j in range(5):
            s.caixa("borracha", ("#8E3A34", "#3E5E78")[(i in (0, 5) or j in (0, 4)) * 1], (lado - .006, .03, lado - .006), (x0 + (i + .5) * lado, 0, z0 + (j + .5) * lado), .006)
    with o.parede("salao", "n", 2.08) as m:
        for k in range(6):
            m.almofada("brilho", "#3E5E78", (.94, 1.3, .06), ((k - 2.5) * .96, .05, .035), .025)
        m.quad("bandeira_sp", BR, .9, .59, (1.6, 2.5, .012))
        cartaz(m, "letreiro_academia", 3.0, -1.0, 2.6, .02, moldura=PRETO)
    with o.parede("salao", "l", -3.4) as m:
        cartaz(m, "aulas", .95, -1.7, 1.95, moldura=PRETO)
        cartaz(m, "faixas_judo", .88, -.55, 1.95, moldura=PRETO)  # mesma escala do quadro do jiu-jitsu
        cartaz(m, "faixas", 1.0, .6, 1.95, moldura=PRETO)
        for i, cc in enumerate(("#F1EDE2", "#1F4E99", "#5B2F86", "#5E3A22", PRETO)):  # faixas penduradas
            m.cil("inox", CROMO, .008, .05, (1.4 + i * .12, 1.9, 0), 8, rx=90)
            for d in (-.012, .012):
                m.caixa("tecido", cc, (.04, .8 + d * 6, .008), (1.4 + i * .12 + d, 1.06, .03 + d * .3), .003, rz=d * 60)
    # saco de pancada
    with s.em(5.4, 0, -1.28) as m:
        m.caixa("brilho", FERRO, (.5, .04, .1), (0, 3.55, 0), .006)
        for a in range(4):
            g = a * math.pi / 2
            m.tubo("metal", GASTO, [(0, 2.45, 0), (.13 * math.cos(g), 1.98, .13 * math.sin(g))], .006, 5)
        m.tubo("metal", GASTO, [(0, 3.55, 0), (0, 2.45, 0)], .009, 6)
        m.torno("brilho", "#7A2420", [(0, .72), (.15, .72), (.17, .76), (.175, 1.3), (.17, 1.94), (.15, 1.98), (0, 1.98)], (0, 0, 0), 24)
        for y in (1.0, 1.62):
            m.torno("brilho", PRETO, [(.176, y), (.179, y + .01), (.179, y + .05), (.176, y + .06)], (0, 0, 0), 24)
        m.col((.34, 1.3, .34), (0, .7, 0))
    with o.parede("salao", "l", -.6) as m:  # luvas
        m.caixa("madeira", MAD, (.7, .08, .02), (0, 1.6, .01), .006)
        for x, cc in ((-.2, "#B3202A"), (.02, "#B3202A"), (.24, "#1F4E99")):
            m.almofada("brilho", cc, (.13, .2, .11), (x, 1.36, .07), .05)
            m.caixa("brilho", "#F1EDE2", (.09, .08, .08), (x, 1.53, .06), .02)
    # recepção
    with s.em(5.4, 0, 2.6, ry=-90) as m:
        m.caixa("madeira", MAD_ESC, (1.9, 1.02, .5), (0, 0, 0), .012)
        m.caixa("granilite", "#4E504C", (2.0, .035, .64), (0, 1.02, 0), .01)
        cartaz(m, "planos", .8, -.35, .6, .256)
        with m.em(.45, 1.055, 0, ry=180):
            computador(m)
        with m.em(-.35, 1.055, .1):
            maquininha(m, 0, 0, -12)
        cartaz(m, "livro_ponto", .3, -.7, 1.063, .02, 0, -90)
        m.col((2.0, 1.05, .64), (0, 0, 0))
    with s.em(6.62, 0, 1.0, ry=-90) as m:
        expositor_bebidas(m, "#2F6B4A")
    with o.parede("salao", "l", 2.9) as m:
        m.caixa("madeira", MAD, (1.3, .03, .24), (0, 1.55, .12), .006)
        for q in range(5):
            cc = ("#15171A", "#B3202A", "#E3B23C")[q % 3]
            m.cil("brilho", cc, .075, .2, (-.5 + q * .25, 1.58, .12), 18, .012)
            m.cil("brilho", PRETO, .07, .03, (-.5 + q * .25, 1.78, .12), 18)
        m.quad("impresso", BR, .6, .3, (0, 2.1, .012), REG["guarde_pesos"][:4])
    with o.parede("salao", "s", 2.75) as m:
        cartaz(m, "cartaz_treino", .75, 0, 1.75, moldura=PRETO)
    with o.parede("salao", "s", -5.9) as m:
        cartaz(m, "guarde_pesos", 1.1, 0, 2.0)
    with s.em(3.1, 0, 5.72, ry=180) as m:
        bebedouro(m)
    with s.em(6.65, 0, 5.4, ry=-90) as m:
        banco(m, .9)
    relogio(s, o, "salao", 6.985, 2.8, 1.0, -90)
    for i, (x, z) in enumerate(((-3.0, .6), (3.4, 1.2))):
        ventilador_teto(s, o, f"s{i}", x, 3.6, z, "#3A3E42")


def bar(o):
    s = o.salas["salao"]
    V = "#3F6B5C"
    with s.em(-1.6, 0, -2.42) as m:
        m.caixa("azulejo", "#D9CFA8", (5.7, .98, .5), (0, .08, 0), .006)
        m.caixa("brilho", "#2B2A28", (5.7, .08, .46), (0, 0, 0), .004)
        m.caixa("madeira", MAD_ESC, (5.8, .05, .68), (0, 1.06, .02), .014)
        m.tubo("metal", "#B08A3A", [(-2.8, .2, .36), (2.8, .2, .36)], .018, 8)
        for x in (-2.6, -.9, .9, 2.6):
            m.tubo("metal", "#B08A3A", [(x, .2, .25), (x, .2, .36)], .01, 6)
        m.col((5.8, 1.11, .66), (0, 0, .01))
        with m.em(-1.6, 1.11, 0):
            pessoa_mesa(m, [("copo", 0, .15), ("copo", .12, .1)])
            garrafa(m, .22, 0, .12)
        with m.em(1.0, 1.11, 0):  # estufa do bar
            m.caixa("inox", INOX, (.7, .05, .36), (0, 0, 0), .008)
            m.caixa("inox", INOX, (.7, .03, .36), (0, .33, 0), .008)
            for x in (-.34, .34):
                m.caixa("inox", INOX, (.02, .3, .34), (x, .04, 0), .004)
            m.quad("vidro", BR, .66, .28, (0, .19, .175))
            m.caixa("luz", "#FFD9A3", (.6, .01, .03), (0, .318, .08), .002)
            for q in range(10):
                m.almofada("pintura", ("#B8743A", "#8C4B1F")[q % 2], (.075, .05, .06), (-.26 + (q % 5) * .13, .05, -.06 + (q // 5) * .12), .024, 2)
        with m.em(2.3, 1.11, 0, ry=180):
            caixa_registradora(m)
        with m.em(-2.45, 1.11, .05):  # vidro de ovos coloridos
            m.torno("vidro", BR, [(0, 0), (.09, 0), (.095, .02), (.095, .24), (.07, .28), (0, .28)], (0, 0, 0), 18)
            m.cil("brilho", "#B3202A", .075, .03, (0, .28, 0), 18)
            for q in range(12):
                a = q * 2.1
                m.almofada("brilho", "#C46A8E", (.045, .055, .045), (.045 * math.cos(a), .01 + (q // 4) * .06, .045 * math.sin(a)), .022, 2)
    for x in (-3.9, -3.0, -.35, .55):
        with s.em(x, 0, -1.72) as m:
            banqueta(m, V, .76)
    # prateleira de garrafas com espelho
    with o.parede("salao", "n", -1.7) as m:
        m.quad("espelho", "#D8CFB8", 3.6, 1.1, (0, 1.95, .012))
        for y in (1.05, 1.45, 1.85, 2.25):
            m.caixa("madeira", MAD_ESC, (3.8, .035, .24), (0, y, .12), .006)
            for q in range(22 if y > 1.1 else 0):
                cc = ("#4A2A12", "#2F5A34", "#C9A25A", "#D8DDDA", "#6B1F1A")[m.rng.randrange(5)]
                garrafa(m, -1.75 + q * .166, y + .035, .12 + m.rng.uniform(-.02, .02), cc, m.rng.uniform(.95, 1.12), m.rng.choice(["#E9E2CF", "#B3202A", "#E3B23C", "#1F4E79"]), 8)
        for x in (-1.9, 1.9):
            m.caixa("madeira", MAD_ESC, (.05, 1.75, .26), (x, .92, .13), .008)
        m.caixa("madeira", MAD_ESC, (3.9, .92, .42), (0, 0, .21), .01)
        for q in range(8):
            m.caixa("madeira", MAD, (.45, .74, .016), (-1.68 + q * .48, .1, .425), .008)
        for q in range(14):
            m.torno("vidro", "#DDE8EA", [(.028, 0), (.036, .13), (.033, .13), (.026, .01), (0, .01)], (-1.7 + q * .1, 1.085, .1 + (q % 2) * .06), 10)
        m.col((3.9, 2.3, .42), (0, 0, 0.21))
    with s.em(-4.05, 0, -4.62) as m:
        m.caixa("inox", INOX, (.8, .9, .6), (0, 0, 0), .02)
        m.col((.8, .9, .6), (0, 0, 0))
    with o.parede("salao", "o", -4.0) as m:
        cartaz(m, "cardapio_bar", 1.15, 0, 1.95, moldura=MAD_ESC)
    for x, cc in ((1.35, "#E3B23C"), (2.15, "#B3202A")):
        with s.em(x, 0, -4.66) as m:
            expositor_bebidas(m, cc)
    for x, z, n, g in ((3.0, -4.7, 4, 4), (3.5, -4.72, 3, -6), (4.2, -2.9, 5, 88), (4.2, -2.4, 2, 95)):
        for q in range(n):
            with s.em(x, q * .275, z, ry=g + (q * 5) % 7 - 3) as m:
                engradado(m, ("#B3202A", "#E3B23C", "#2F6B4A")[(q + n) % 3], q >= n - 2)
        s.col((.42, n * .275, .34), (x, 0, z), g)
    # sinuca
    with s.em(1.9, 0, .25) as m:
        w, d = 1.25, 2.2
        for x in (-1, 1):
            for z in (-1, 1):
                m.torno("madeira", MAD_ESC, [(0, 0), (.05, 0), (.055, .1), (.075, .55), (.08, .62), (0, .62)], (x * (w / 2 - .14), 0, z * (d / 2 - .16)), 14)
        m.caixa("madeira", MAD, (w - .04, .2, d - .04), (0, .58, 0), .02)
        m.caixa("tecido", "#2F6B4A", (w - .16, .02, d - .16), (0, .775, 0), .003)
        for x in (-1, 1):
            m.caixa("madeira", MAD_ESC, (.1, .07, d), (x * (w / 2 - .05), .76, 0), .014)
            m.almofada("tecido", "#2F6B4A", (.05, .045, d / 2 - .16), (x * (w / 2 - .12), .782, d / 4 - .01), .02, 2)
            m.almofada("tecido", "#2F6B4A", (.05, .045, d / 2 - .16), (x * (w / 2 - .12), .782, -d / 4 + .01), .02, 2)
            m.caixa("madeira", MAD_ESC, (w - .2, .07, .1), (0, .76, x * (d / 2 - .05)), .014)
            m.almofada("tecido", "#2F6B4A", (w - .36, .045, .05), (0, .782, x * (d / 2 - .12)), .02, 2)
            for z in (-1, 0, 1):
                m.cil("pintura", "#0C0D0E", .055, .006, (x * (w / 2 - .11), .794, z * (d / 2 - .11)), 16, .001)
        for q, (x, z) in enumerate(((0, -.5), (-.035, -.56), (.035, -.56), (-.07, -.62), (0, -.62), (.07, -.62), (.28, .1), (-.25, .35), (.1, .62))):
            m.almofada("brilho", ("#E3B23C", "#1F4E99", "#B3202A", "#5B2F86", "#15171A", "#2F6B4A", "#D9722B", "#7A2420", "#F4F2EA")[q], (.054, .054, .054), (x, .796, z), .0269, 4)
        m.torno("madeira", MAD_CLARA, [(0, 0), (.014, 0), (.005, 1.4), (0, 1.4)], (.2, .86, .95), 10, rx=-83, ry=12)
        m.col((w, .84, d), (0, 0, 0))
    with o.parede("salao", "l", 1.2) as m:  # taqueira e placar
        m.caixa("madeira", MAD_ESC, (.7, .08, .06), (0, .55, .03), .01)
        m.caixa("madeira", MAD_ESC, (.7, .06, .06), (0, 1.35, .03), .01)
        for q in range(4):
            m.torno("madeira", MAD_CLARA if q % 2 else MAD, [(0, 0), (.015, 0), (.006, 1.42), (0, 1.42)], (-.24 + q * .16, .5, .045), 10)
        m.caixa("pintura", "#20302A", (.8, .45, .02), (1.1, 1.4, .01), .008)
        for q in range(9):
            m.caixa("pintura", "#E8E6DC", (.006, .12, .002), (.85 + q % 5 * .035, 1.65 - (q // 5) * .17, .022), .0005, rz=60 if q % 5 == 4 else 3)
    # mesas de bar
    for z in (.75, 3.2):
        with s.em(-3.5, 0, z) as m:
            m.almofada("brilho", "#E3B23C", (.7, .035, .7), (0, .7, 0), .016)
            for x in (-1, 1):
                for zz in (-1, 1):
                    m.caixa("brilho", "#E3B23C", (.05, .7, .05), (x * .29, 0, zz * .29), .014, rz=2 * x)
            m.col((.7, .74, .7), (0, 0, 0))
            with m.em(0, .735, 0):
                garrafa(m, .08, 0, -.05)
                pessoa_mesa(m, [("copo", -.08, .1), ("copo", .2, .12), ("prato", -.15, -.12)])
                for q in range(6):
                    m.almofada("pintura", "#C98A45", (.05, .035, .035), (-.2 + (q % 3) * .05, .012, -.15 + (q // 3) * .05), .016, 2)
                m.caixa("inox", INOX, (.1, .1, .06), (.0, 0, -.22), .006)
        for dz, g in ((-.66, 0), (.66, 180)):
            with s.em(-3.5, 0, z + dz, ry=g + 6) as m:
                cadeira_plastica(m, "#E3B23C")
    with o.parede("salao", "o", 2.0) as m:
        with m.em(0, 2.25, .22, rx=12):
            tv(m, .95, True, 0)
        m.caixa("brilho", PRETO, (.1, .1, .2), (0, 2.45, .1), .006)
        cartaz(m, "flamula", .42, 1.3, 1.95)
        cartaz(m, "cartaz_cerveja", .55, -1.45, 1.95, moldura=PRETO)
    with o.parede("salao", "o", -.75) as m:
        cartaz(m, "menor", .6, 0, 1.9)
    with o.parede("salao", "l", -1.2) as m:
        cartaz(m, "fiado", .7, 0, 2.0)
        cartaz(m, "fumar", .4, .75, 1.95)
        cartaz(m, "cartaz_cerveja", .5, -.75, 1.95, moldura=PRETO)
    folhinha(o, "salao", "s", .15)
    relogio(s, o, "salao", 0, 2.72, -4.985, 0)
    with s.em(4.1, 0, 4.6) as m:
        lixeira(m)
    ventilador_teto(s, o, "salao", -2.4, 3.1, .6, "#6B4A2E")


def gondola(m, comp, dupla=True, faces=16, h=1.65, niveis=(.12, .5, .88, 1.26), itens=None, cc="#B3202A", cc2="#E3B23C"):
    """Prateleira ao longo de z; produtos nas duas faces (ou só em +x).
    itens: [(impresso, cor da embalagem, é frasco)]; sem isso, os produtos do mercado."""
    m.caixa("brilho", "#E4E2DA", (.05, h, comp), (0 if dupla else -.2, 0, 0), .008)
    lados = (1, -1) if dupla else (1,)
    for lado in lados:
        cx = 0 if dupla else -.2
        m.caixa("brilho", "#C9C7BF", (.42, .12, comp), (cx + lado * .22, 0, 0), .008)
        for k, y in enumerate(niveis):
            prof = .42 if k == 0 else .34
            m.caixa("brilho", "#E4E2DA", (prof, .025, comp), (cx + lado * (prof / 2 + .01), y, 0), .005)
            m.caixa("brilho", cc2 if k % 2 else cc, (.012, .04, comp - .02), (cx + lado * (prof + .012), y - .008, 0), .003)
            z, xf = -comp / 2 + .06, cx + lado * (prof - .02)
            while z < comp / 2 - .12:
                p = m.rng.randrange(len(itens) if itens else 16)
                w, a = m.rng.choice([(.1, .2), (.13, .24), (.12, .17), (.15, .22)])
                n = m.rng.randint(2, 3)
                for q in range(n):
                    if z + w > comp / 2 - .04:
                        break
                    if m.rng.random() < .93 and itens:
                        rotulo, fundo, frasco = itens[p]
                        corpo = a * (.84 if frasco else 1)
                        fd = min(.1, w * .7) if frasco else prof * .7
                        m.caixa("brilho", fundo, (fd, corpo, w - .008 - .012 * frasco), (xf - lado * fd / 2, y + .025, z + w / 2), .02 if frasco else .006)
                        if frasco:
                            m.cil("brilho", "#F4F4F0", w * .22, a - corpo, (xf - lado * .05, y + .025 + corpo, z + w / 2), 8, .003)
                        m.quad("impresso", BR, w - .03 - .016 * frasco, corpo - .03, (xf + lado * .0008, y + .025 + corpo / 2, z + w / 2), REG[rotulo][:4], ry=90 * lado)
                    elif not itens:
                        fundo = (("#F4F0E2", "#7A3B22", "#2B1A12", "#FFFFFF", "#DDEBF5", "#E9C23C", "#E8C64A", "#B3202A", "#D9722B", "#2A6FA8", "#5FA85A", "#F1F1EE", "#EFE3C4", "#F0C64A", "#5A2B17", "#CFE3EE"))[p]
                        m.caixa("brilho", fundo, (prof * .7, a, w - .008), (xf - lado * prof * .35, y + .025, z + w / 2), .006)
                        u0, v0, u1, v1, _ = REG[f"rotulo_{p}"]
                        m.quad("impresso", BR, w - .02, a - .012, (xf + lado * .0008, y + .025 + a / 2, z + w / 2), (u0, v0, u1, v1), ry=90 * lado)
                    z += w
                z += .012
    if dupla:
        for z in (-1, 1):
            m.caixa("brilho", cc, (.86, .1, .03), (0, h - .02, z * comp / 2), .006)
            m.caixa("brilho", "#E4E2DA", (.8, h - .02, .02), (0, 0, z * comp / 2), .006)
    m.col((.9 if dupla else .48, h, comp + .03), (0 if dupla else -.0, 0, 0))


def mercado(o):
    s = o.salas["salao"]
    teto = o.luzes["salao"]  # placas penduradas ficam com as luminárias, que não fazem sombra
    for i, x in enumerate((-3.1, -.4, 2.3)):
        with s.em(x, 0, -1.35) as m:
            gondola(m, 4.4)
            for sz in (-1, 1):
                cartaz(m, f"oferta_{(i * 2 + (sz > 0)) % 6}", .6, 0, 1.05, sz * 2.22, 0 if sz > 0 else 180)
        with teto.em(x + 1.35 if i < 2 else x - 4.05, 2.75, .6) as m:
            cartaz(m, f"setor_{i}", 1.3, 0, 0, .012)
            cartaz(m, f"setor_{i}", 1.3, 0, 0, -.012, 180)
            m.caixa("brilho", VERM_, (1.34, .32, .018), (0, -.16, 0), .004)
            for xx in (-.5, .5):
                m.tubo("metal", ACO, [(xx, .15, 0), (xx, .65, 0)], .004, 5)
    with s.em(-6.75, 0, -1.3) as m:
        gondola(m, 7.2, False)
    # geladeiras abertas de frios, ao fundo
    with s.em(-.6, 0, -5.55) as m:
        w = 9.6
        m.caixa("brilho", "#E9E8E4", (w, 2.1, .12), (0, 0, -.36), .01)
        m.caixa("brilho", "#E9E8E4", (w, .5, .8), (0, 0, 0), .02)
        m.caixa("brilho", "#3A3E42", (w, .08, .78), (0, 0, .02), .004)
        m.caixa("brilho", "#2A6FA8", (w, .22, .72), (0, 1.95, -.04), .02)
        m.caixa("luz", "#EAF3FF", (w - .2, .02, .04), (0, 1.93, .22), .004)
        for y, d in ((.5, .7), (.95, .5), (1.4, .42)):
            m.caixa("metal", ALUM, (w - .06, .02, d), (0, y, -.02 - (.7 - d) / 2), .004)
            q = -w / 2 + .15
            while q < w / 2 - .2:
                t, ww = m.rng.randrange(5), .14
                for _ in range(m.rng.randint(2, 4)):
                    if q > w / 2 - .2:
                        break
                    z = -.02 - (.7 - d) / 2 + d / 2 - .14
                    if t == 0:
                        m.caixa("brilho", "#DDEBF5", (.09, .2, .09), (q, y + .02, z), .01)
                        m.caixa("brilho", "#1F4E79", (.092, .07, .092), (q, y + .08, z), .004)
                    elif t == 1:
                        m.cil("brilho", "#F4F2EA", .045, .11, (q, y + .02, z), 12, .01)
                        m.cil("brilho", "#B3202A", .047, .012, (q, y + .13, z), 12)
                    elif t == 2:
                        m.almofada("pintura", "#E8C24A", (.12, .09, .16), (q, y + .02, z), .02, 2)
                    elif t == 3:
                        m.almofada("brilho", "#A8433C", (.13, .05, .19), (q, y + .02, z), .02, 2)
                        m.caixa("brilho", "#F4F2EA", (.135, .015, .2), (q, y + .02, z), .006)
                    else:
                        m.cil("brilho", "#C96A1E", .036, .23, (q, y + .02, z), 10, .02)
                    q += ww
                q += .03
        m.col((w, 2.15, .84), (0, 0, 0))
        cartaz(m, "setor_4", 1.7, -2.5, 2.5, .0)
        cartaz(m, "setor_5", 1.7, 2.5, 2.5, .0)
    with o.parede("salao", "n", -.6) as m:
        cartaz(m, "letreiro_mercado", 2.6, 0, 2.95, moldura=VERM_)
    # hortifrúti
    with s.em(5.9, 0, -2.0, ry=-90) as m:
        w = 4.2
        m.caixa("madeira", MAD_CLARA, (w, .6, .9), (0, 0, 0), .012)
        cores = ("#C8402E", "#E3B23C", "#E08A2A", "#4F7F45", "#C98A45", "#7E3B5A")
        for i in range(6):
            for k in range(2):
                x = -w / 2 + .35 + i * .7
                with m.em(x, .66 + k * .22, .2 - k * .45, rx=16):
                    m.caixa("madeira", MAD, (.66, .02, .44), (0, 0, 0), .004)
                    for z in (-.22, .22):
                        m.caixa("madeira", MAD, (.66, .12, .02), (0, 0, z), .005)
                    for xx in (-.33, .33):
                        m.caixa("madeira", MAD, (.02, .12, .44), (xx, 0, 0), .005)
                    cc = cores[(i + k * 3) % 6]
                    for a in range(5):
                        for b in range(3):
                            j = m.rng.uniform(-.01, .01)
                            if (i + k * 3) % 6 == 1:
                                m.almofada("pintura", cc, (.05, .05, .17), (-.24 + a * .12 + j, .05 + j, -.11 + b * .11), .024, 2, ry=25)
                            else:
                                m.almofada("pintura", cc, (.1, .09, .1), (-.24 + a * .12 + j, .04 + j, -.13 + b * .13), .044, 2)
        m.col((w, .95, .95), (0, 0, 0))
    with teto.em(5.9, 2.6, -2.0, ry=-90) as m:
        cartaz(m, "setor_3", 1.6, 0, 0, .012)
        m.caixa("brilho", VERM_, (1.64, .38, .018), (0, -.19, 0), .004)
        for xx in (-.6, .6):
            m.tubo("metal", ACO, [(xx, .18, 0), (xx, .8, 0)], .004, 5)
    with o.parede("salao", "l", -2.0) as m:
        cartaz(m, "oferta_4", .75, 0, 1.7)
    # caixas
    for x, aberto in ((.72, True), (-2.6, False)):
        with s.em(x, 0, 3.3) as m:
            m.caixa("brilho", "#E4E2DA", (.72, .82, 2.0), (0, 0, 0), .02)
            m.caixa("brilho", VERM_, (.74, .12, 2.02), (0, .55, 0), .02)
            m.caixa("borracha", PRETO, (.46, .015, 1.15), (.06, .82, -.35), .004)
            m.caixa("inox", INOX, (.5, .012, .7), (.04, .822, .62), .004)
            m.caixa("vidro", "#5A6A70", (.2, .008, .2), (.04, .834, .36), .002)
            with m.em(-.22, .83, .3, ry=-90):
                caixa_registradora(m)
            m.tubo("inox", CROMO, [(.3, .8, .95), (.3, 2.05, .95)], .018, 8)
            cartaz(m, "caixa_rapido", .42, .3, 2.15, .96)
            cartaz(m, "caixa_rapido", .42, .3, 2.15, .94, 180)
            m.col((.74, .85, 2.02), (0, 0, 0))
            if aberto:
                with m.em(.22, .835, .3):
                    maquininha(m, 0, 0, 90)
                for q, p in enumerate((0, 2, 5)):
                    m.caixa("brilho", ("#F4F0E2", "#2B1A12", "#E9C23C")[q], (.08, .2, .13), (.05, .836, -.75 + q * .2), .008)
                    m.quad("impresso", BR, .115, .19, (.0908, .936, -.75 + q * .2), REG[f"rotulo_{p}"][:4], ry=90)
            else:
                m.tubo("metal", ACO, [(.4, .75, -.9), (.75, .7, -.9), (1.1, .75, -.9)], .008, 5)
            for k in range(3):  # gôndola de doces, ao alcance da criança
                y = .1 + k * .15
                m.caixa("inox", INOX, (.12, .008, .84), (.42, y, -.42), .002)
                m.caixa("brilho", VERM_, (.008, .03, .84), (.48, y, -.42), .002)
                for q in range(9):
                    m.caixa("brilho", ("#5A2B17", "#2F6B4A", "#E3B23C", "#5B2F86", "#D9722B")[(q // 2 + k * 2) % 5], (.09, .055 + .02 * (q % 2), .078), (.42, y + .008, -.79 + q * .093), .008)
    for x in (-.35, -3.6):
        with s.em(x, 0, 3.85, ry=170) as m:
            m.cil("brilho", PRETO, .16, .03, (0, 0, 0), 18)
            m.cil("inox", CROMO, .02, .55, (0, .02, 0), 10)
            m.almofada("brilho", PRETO, (.36, .06, .36), (0, .56, 0), .028)
    # carrinhos
    for q in range(4):
        with s.em(-5.6 + q * .24, 0, 5.2, ry=90) as m:
            for x in (-.24, .24):
                m.tubo("inox", CROMO, [(x, .12, .4), (x, .3, .35), (x, .42, -.35), (x, 1.0, -.42)], .01, 6)
                for z in (-.38, .38):
                    m.cil("brilho", PRETO, .05, .025, (x - .012, .05, z), 10, rz=-90)
            m.tubo("brilho", VERM_, [(-.24, 1.0, -.42), (.24, 1.0, -.42)], .016, 8)
            for y in (.45, .6, .75, .9):
                m.tubo("inox", CROMO, [(-.24, y, -.38), (-.2, y, .38), (.2, y, .38), (.24, y, -.38)], .004, 4)
            for k in range(7):
                m.tubo("inox", CROMO, [(-.21 + k * .07, .45, -.36), (-.2 + k * .066, .45, .38), (-.2 + k * .066, .9, .38)], .003, 4)
    s.col((1.7, 1.0, .55), (-5.25, 0, 5.2))
    for i, (x, y) in enumerate(((3.05, 1.9), (6.45, 1.9))):
        with o.parede("salao", "s", x) as m:
            cartaz(m, ("filmado", "fumar")[i], .5, 0, y)
    with s.em(2.9, 0, 5.72, ry=180) as m:
        m.tubo("metal", ACO, [(-.2, 0, 0), (-.2, 1.0, 0), (.2, 1.0, 0), (.2, 0, 0)], .012, 6)
        for q in range(5):  # cestinhas
            m.caixa("brilho", VERM_, (.42, .05, .3), (0, .05 + q * .055, 0), .012)
        m.col((.45, .5, .32), (0, 0, 0))
    relogio(s, o, "salao", 6.985, 2.6, 1.4, -90)
    with o.parede("salao", "l", 3.2) as m:
        quadro_avisos(m, 1.3, .8, 1.85, [("ima_pizza", -.35, .1, .3, 3), ("ima_chaveiro", .05, .12, .3, -4), ("ima_gas", .4, -.05, .28, 2), ("bilhete", -.1, -.2, .2, 5)])


def remedio(m, k, x, y, z, w=.12, h=.06, d=.09):
    """Caixinha de remédio, só as faces que se veem (frente em +z): são centenas."""
    u0, v0, u1, v1, _ = REG[f"remedio_{k}"]
    m.quad("impresso", BR, w, h, (x, y + h / 2, z), (u0, v0, u1, v1))
    liso = (u0 + (u1 - u0) * .95, v0 + (v1 - v0) * .06) * 2  # canto branco do impresso
    m.quad("impresso", "#E4E2DA", w, d, (x, y + h, z - d / 2), liso, rx=-90)
    for s in (-1, 1):
        m.quad("impresso", "#DAD8D0", d, h, (x + s * w / 2, y + h / 2, z - d / 2), liso, ry=90 * s)


def remedios(m, x0, x1, y, z, alto=3):
    """Fileira de caixinhas empilhadas, em grupos do mesmo remédio."""
    x = x0 + .065
    while x < x1 - .06:
        k = m.rng.randrange(10)
        for _ in range(m.rng.randint(1, 3)):
            if x > x1 - .06:
                break
            for q in range(m.rng.randint(1, alto)):
                remedio(m, k, x + m.rng.uniform(-.003, .003), y + q * .061, z - m.rng.uniform(0, .012))
            x += .126
        x += m.rng.choice((.01, .01, .05))


def farmacia(o):
    s, teto = o.salas["salao"], o.luzes["salao"]
    VF, BRANCO = "#1F7A4D", "#F1F2EE"
    farma = ("#3E8FA8", "#F1DDE4", "#F4F4F0", "#BFE0EC", "#F4F4F0", "#F0A030", "#E8C9A0", "#FFFFFF", "#E8801E", "#E6EFD8", "#2B3A55", "#DDEFE6")

    def setor(*ks):
        return [(f"farma_{k}", farma[k], k in (0, 5, 8, 9, 10)) for k in ks]
    # prateleira de remédios na parede do fundo: gavetas embaixo, caixinhas em cima
    with s.em(-1.65, 0, -3.8) as m:
        w = 5.6
        m.caixa("brilho", BRANCO, (w, .8, .4), (0, 0, 0), .008)
        for i in range(8):
            for y in (.08, .44):
                m.caixa("brilho", "#E3E6E0", (w / 8 - .03, .33, .012), (-w / 2 + (i + .5) * w / 8, y, .204), .006)
                m.caixa("inox", CROMO, (.14, .012, .016), (-w / 2 + (i + .5) * w / 8, y + .27, .214), .003)
        m.caixa("brilho", BRANCO, (w, 1.5, .02), (0, .8, -.18), .004)
        for i in range(5):
            m.caixa("brilho", BRANCO, (.025, 1.5, .28), (-w / 2 + .0125 + i * (w - .025) / 4, .8, -.05), .004)
        for k in range(6):
            y = .8 + k * .285
            m.caixa("brilho", BRANCO, (w, .02, .29), (0, y, -.045), .004)
            m.caixa("brilho", VF, (w, .03, .008), (0, y - .006, .102), .002)
            if k < 5:
                for i in range(4):
                    a = -w / 2 + i * w / 4
                    remedios(m, a + .04, a + w / 4 - .02, y + .02, .08)
        m.col((w, 2.3, .42), (0, 0, 0))
    with o.parede("salao", "n", -1.65) as m:
        cartaz(m, "letreiro_farmacia", 2.9, .25, 2.68, .02, moldura=VF)
        for tam in ((.5, .17, .05), (.17, .5, .05)):  # cruz acesa
            m.caixa("brilho", BRANCO, (tam[0] + .05, tam[1] + .05, .04), (-1.75, 2.68 - tam[1] / 2 - .025, .025), .006)
            m.caixa("luz", "#35C486", tam, (-1.75, 2.68 - tam[1] / 2, .03), .006)
    # balcão, com mostruário de vidro na parte do atendimento
    with s.em(-1.6, 0, -1.75) as m:
        w = 5.8
        m.caixa("brilho", "#3A3E42", (w, .1, .5), (0, 0, -.04), .004)
        m.caixa("brilho", BRANCO, (w, .9, .4), (0, .1, -.12), .008)
        m.caixa("granilite", "#5C6663", (w + .03, .04, .72), (0, 1.0, 0), .012)
        m.caixa("brilho", BRANCO, (1.9, .9, .24), (1.95, .1, .2), .008)  # trecho do caixa
        m.caixa("brilho", VF, (1.9, .16, .012), (1.95, .72, .322), .004)
        m.caixa("brilho", BRANCO, (.5, .9, .24), (-2.65, .1, .2), .008)
        m.caixa("brilho", VF, (.5, .16, .012), (-2.65, .72, .322), .004)
        x0, x1 = -2.4, 1.0
        for y in (.1, .4, .7):
            m.caixa("brilho", BRANCO, (x1 - x0, .02, .22), ((x0 + x1) / 2, y, .19), .004)
            remedios(m, x0 + .05, x1 - .05, y + .02, .26, 2 if y > .5 else 3)
        m.caixa("luz", "#EAF3FF", (x1 - x0 - .1, .012, .02), ((x0 + x1) / 2, .985, .27), .002)
        for k in range(4):
            m.caixa("inox", INOX, (.025, .9, .025), (x0 + .0125 + k * (x1 - x0 - .025) / 3, .1, .31), .004)
        m.quad("vidro", BR, x1 - x0, .88, ((x0 + x1) / 2, .55, .318))
        m.col((w, 1.04, .7), (0, 0, 0))
        with m.em(-1.35, 1.04, -.12, ry=180):
            computador(m)
        with m.em(2.0, 1.04, -.1, ry=180):
            caixa_registradora(m)
        with m.em(1.5, 1.04, .12):
            maquininha(m, 0, 0)
        with m.em(2.45, 1.04, .16, rx=-8):  # placa de mesa do caixa
            m.caixa("brilho", "#7A2F17", (.27, .1, .012), (0, 0, -.008), .003)
            cartaz(m, "caixa", .26, 0, .05, 0)
        with m.em(-.1, 1.04, .18, rx=-8):
            m.caixa("brilho", VERM_, (.25, .15, .012), (0, 0, -.008), .003)
            cartaz(m, "farma_receita", .24, 0, .076, 0)
        for xx in (.595, .905):  # expositor de pastilhas
            m.caixa("brilho", VF, (.01, .27, .26), (xx, 1.04, .13), .003)
        for i in range(3):
            m.caixa("brilho", VF, (.3, .012, .1), (.75, 1.045 + i * .09, .2 - i * .07), .003)
            for q in range(6):
                m.caixa("brilho", ("#E8801E", "#3E8FA8", "#A8436B")[(q // 2 + i) % 3], (.042, .065, .02), (.626 + q * .05, 1.057 + i * .09, .215 - i * .07), .004)
        papelada(m, -2.3, -.05, 2, 8)
        m.cil("brilho", "#3A3E42", .035, .1, (-2.05, 1.04, .1), 14)
        for q, c in enumerate(("#1F4E79", "#B3202A", PRETO)):
            m.cil("brilho", c, .004, .15, (-2.06 + q * .012, 1.06, .1), 6, .001, rz=-8 + q * 8)
    # gôndolas do meio, baixas: do balcão se vê a porta
    for x, ks, n in ((-1.75, (0, 1, 2, 9, 10), 0), (1.75, (3, 4, 1, 3, 0), 1)):
        with s.em(x, 0, 1.4) as m:
            gondola(m, 2.4, h=1.3, niveis=(.12, .5, .88), itens=setor(*ks), cc=VF, cc2=VF)
            cartaz(m, "farma_oferta", .5, 0, .78, 1.222)
            cartaz(m, "farma_generico", .6, 0, .82, -1.222, 180)
        with teto.em(x, 2.5, 1.4) as m:
            cartaz(m, f"farma_setor_{n}", 1.1, 0, 0, .012)
            cartaz(m, f"farma_setor_{n}", 1.1, 0, 0, -.012, 180)
            m.caixa("brilho", VF, (1.14, .26, .018), (0, -.13, 0), .004)
            for xx in (-.45, .45):
                m.tubo("metal", ACO, [(xx, .12, 0), (xx, .6, 0)], .004, 5)
    for lado, x, ry, ks, n in (("o", -4.27, 0, (0, 9, 5, 10, 2), 3), ("l", 4.27, 180, (4, 6, 7, 11), 2)):
        with s.em(x, 0, 1.2, ry=ry) as m:
            gondola(m, 2.8, False, itens=setor(*ks) + (setor(8, 11) if n == 3 else []), cc=VF, cc2=VF)
        with o.parede("salao", lado, 1.2) as m:
            cartaz(m, f"farma_setor_{n}", 1.3, 0, 1.95, moldura=VF)
    # gerência: mesa no canto, à vista do salão
    with s.em(3.35, 0, -2.4) as m:
        mesa_escritorio(m, 1.5, .7)
        with m.em(-.3, .75, -.05, ry=180):
            computador(m)
        with m.em(.35, .75, 0):
            papelada(m, 0, 0, 3, 170)
    with s.em(4.2, 0, -3.66) as m:
        arquivo_aco(m, 3)
    with o.parede("salao", "n", 3.3) as m:
        cartaz(m, "farma_gerente", .6, 0, 2.25, moldura=VF)
    with o.parede("salao", "l", -2.3) as m:
        quadro_avisos(m, 1.1, .7, 1.7, [("aviso_1", -.35, .06, .28, 2), ("aviso_4", 0, .05, .28, -2), ("aviso_3", .34, .02, .26, 3)])
    with o.parede("salao", "l", -.75) as m:
        with m.em(0, 2.45, 0):
            ar_condicionado(m)
    # canto de medir a pressão
    with s.em(-4.1, 0, 3.3, ry=90) as m:
        cadeira(m, "#8D9296", VF)
    with s.em(-3.45, 0, 3.62) as m:
        mesa(m, .46, .46, .72, "brilho", BRANCO)
        m.caixa("brilho", "#E4E6E2", (.14, .09, .11), (-.05, .72, .02), .012)
        m.quad("brilho", "#9BC27E", .09, .045, (-.05, .775, .0755))
        m.tubo("borracha", PRETO, [(.02, .75, .02), (.08, .735, .08), (.13, .74, .02)], .005, 6)
        m.almofada("tecido", "#33506B", (.13, .06, .1), (.14, .72, -.04), .025)
    with o.parede("salao", "o", 3.3) as m:
        cartaz(m, "farma_pressao", .5, 0, 1.75, moldura=VF)
    # balança
    with s.em(4.0, 0, 3.35, ry=-90) as m:
        m.caixa("brilho", BRANCO, (.4, .08, .55), (0, 0, 0), .015)
        m.caixa("borracha", PRETO, (.34, .008, .36), (0, .08, .06), .003)
        m.caixa("brilho", BRANCO, (.1, 1.25, .07), (0, .08, -.22), .015)
        m.caixa("brilho", BRANCO, (.32, .22, .09), (0, 1.33, -.22), .02)
        m.quad("brilho", "#9BC27E", .2, .07, (0, 1.46, -.174))
        m.col((.4, 1.5, .55), (0, 0, 0))
    with s.em(1.5, 0, 3.74, ry=180) as m:  # cestinhas
        for q in range(4):
            m.caixa("brilho", VF, (.42, .05, .3), (0, .02 + q * .055, 0), .012)
        m.tubo("metal", ACO, [(-.14, .24, 0), (-.12, .34, 0), (.12, .34, 0), (.14, .24, 0)], .006, 6)
        m.col((.42, .3, .3), (0, 0, 0))
    with s.em(-1.5, 0, 3.72) as m:
        lixeira(m, "#3A3E42", .5)
        m.col((.32, .5, .32), (0, 0, 0))
    with o.parede("salao", "s", 1.5) as m:
        cartaz(m, "filmado", .42, 0, 1.75)
    with o.parede("salao", "s", -1.5) as m:
        cartaz(m, "fumar", .36, 0, 1.75)
    with o.parede("salao", "o", -.75) as m:
        extintor(m)
    relogio(s, o, "salao", 4.485, 2.5, 3.2, -90)


def leito(m, cc="#8FB0A8"):
    """Cabeceira em -z."""
    for x in (-.4, .4):
        for z in (-.9, .9):
            m.cil("metal", ACO, .018, .5, (x, .08, z), 8)
            m.cil("brilho", PRETO, .05, .03, (x - .015, .05, z), 12, rz=-90)
    m.caixa("brilho", "#E4E6E4", (.88, .06, 2.0), (0, .44, 0), .015)
    m.almofada("tecido", "#EDEFEC", (.86, .13, 1.94), (0, .5, 0), .05)
    m.almofada("tecido", cc, (.9, .1, 1.1), (0, .55, .36), .045)
    m.almofada("tecido", "#F6F6F2", (.55, .1, .36), (0, .61, -.72), .045, estufa=.02)
    for z, h in ((-1.02, 1.0), (1.02, .8)):
        m.caixa("brilho", "#C9D2CF", (.88, h - .4, .035), (0, .4, z), .02)
    for x in (-1, 1):
        m.tubo("inox", CROMO, [(x * .46, .5, -.55), (x * .46, .8, -.52), (x * .46, .8, .15), (x * .46, .5, .18)], .012, 8)
        m.tubo("inox", CROMO, [(x * .46, .65, -.53), (x * .46, .65, .17)], .008, 6)
    m.col((.94, .7, 2.06), (0, 0, 0))


def soro(m):
    for a in range(5):
        with m.em(0, 0, 0, ry=a * 72):
            m.caixa("metal", ACO, (.24, .025, .025), (.12, .05, 0), .005)
            m.cil("brilho", PRETO, .024, .02, (.24, .025, -.01), 8, rx=90)
    m.cil("inox", CROMO, .012, 1.85, (0, .05, 0), 8)
    m.tubo("inox", CROMO, [(-.1, 1.93, 0), (-.08, 1.88, 0), (.08, 1.88, 0), (.1, 1.93, 0)], .005, 6)
    m.almofada("vidro", "#E8F2F6", (.11, .2, .04), (.09, 1.66, 0), .018)
    m.caixa("pintura", "#FFFFFF", (.07, .08, .002), (.09, 1.72, .021), .0005)
    m.tubo("vidro", BR, [(.09, 1.66, 0), (.1, 1.3, .03), (.05, .95, .1)], .003, 4)


def hospital(o):
    r, e, t = o.salas["recepcao"], o.salas["enfermaria"], o.salas["triagem"]
    VD = "#2F6B6B"
    with r.em(1.8, 0, 1.7) as m:
        m.caixa("brilho", "#E9ECE8", (3.0, 1.02, .5), (0, 0, 0), .03)
        m.caixa("brilho", VD, (3.02, .14, .52), (0, .7, 0), .02)
        m.caixa("granilite", "#9AA5A2", (3.1, .035, .66), (0, 1.02, 0), .012)
        m.col((3.1, 1.06, .66), (0, 0, 0))
        for x in (-.8, .8):
            with m.em(x, 1.055, 0, ry=180):
                computador(m)
        with m.em(0, 1.055, .1):
            papelada(m, 0, 0, 4, 5)
            m.torno("vidro", BR, [(0, 0), (.035, 0), (.035, .12), (.01, .14), (.01, .17), (0, .17)], (.3, 0, .05), 12)
            m.caixa("brilho", VD, (.05, .015, .02), (.3, .17, .06), .004)
        cartaz(m, "sala_recepcao", .8, 0, .42, .256)
        m.quad("vidro", BR, 2.6, .5, (0, 1.4, .05))
        for x in (-1.3, 1.3):
            m.tubo("inox", CROMO, [(x, 1.05, .05), (x, 1.68, .05)], .012, 8)
    with r.em(1.0, 0, .85, ry=170) as m:
        cadeira_escritorio(m, "#33585A")
    with o.parede("recepcao", "n", 1.7) as m:
        cartaz(m, "letreiro_ps", 2.8, 0, 2.62, moldura=VD)
        cartaz(m, "atendimento_sus", 1.0, .1, 2.15)
    with o.parede("recepcao", "n", 2.95) as m:
        with m.em(0, 0, .3):
            arquivo_aco(m, 3, "#C9D2CF")
    for z in (2.6, 4.0):
        with r.em(-4.1, 0, z, ry=0 if z < 3 else 180) as m:
            longarina(m, 5, "#3E7A78")
    with r.em(5.62, 0, 4.4, ry=-90) as m:
        longarina(m, 4, "#3E7A78")
    with o.parede("recepcao", "l", 3.6) as m:
        cartaz(m, "risco", .85, -.8, 1.75, moldura=VD)
        cartaz(m, "vacina", .55, .15, 1.8)
        cartaz(m, "aviso_3", .5, .85, 1.8)
    with o.parede("recepcao", "o", 3.2) as m:
        with m.em(0, 1.8, .12):
            tv(m, 1.05, True)
        cartaz(m, "disque_180", .55, -1.3, 1.75)
        cartaz(m, "lave_maos", .55, 1.3, 1.75)
    with r.em(-5.72, 0, 5.7, ry=90) as m:
        bebedouro(m)
    with r.em(-5.6, 0, .6) as m:
        vaso_planta(m, 1.3)
    with r.em(5.5, 0, 5.9) as m:
        vaso_planta(m, 1.2)
    with r.em(1.9, 0, 6.2) as m:
        lixeira(m, "#E9ECE8")
    with r.em(-1.55, 0, 6.05, ry=200) as m:  # cadeira de rodas
        for x in (-1, 1):
            pts = [(x * .3, .3 + .29 * math.sin(a * math.pi / 10), -.05 + .29 * math.cos(a * math.pi / 10)) for a in range(20)]
            m.tubo("borracha", PRETO, pts, .014, 6, True)
            m.tubo("inox", CROMO, [(p[0] + x * .03, .3 + (p[1] - .3) * .88, -.05 + (p[2] + .05) * .88) for p in pts], .006, 5, True)
            for a in range(8):
                g = a * math.pi / 4
                m.tubo("inox", CROMO, [(x * .3, .3, -.05), (x * .3, .3 + .28 * math.sin(g), -.05 + .28 * math.cos(g))], .002, 4)
            m.tubo("inox", CROMO, [(x * .24, .5, .25), (x * .24, .5, -.2), (x * .24, .95, -.28), (x * .24, .95, -.4)], .012, 6)
            m.tubo("inox", CROMO, [(x * .24, .72, -.2), (x * .24, .72, .15), (x * .24, .15, .3)], .012, 6)
            m.cil("brilho", PRETO, .06, .03, (x * .24 - .015, .06, .3), 12, rz=-90)
            m.caixa("brilho", PRETO, (.05, .03, .28), (x * .24, .72, -.03), .01)
            m.caixa("brilho", PRETO, (.14, .015, .16), (x * .11, .12, .4), .005)
        m.almofada("brilho", "#1F3E55", (.46, .05, .42), (0, .48, 0), .02)
        m.almofada("brilho", "#1F3E55", (.46, .42, .04), (0, .52, -.24), .018, rx=-6)
        m.col((.65, .95, .8), (0, 0, 0))
    relogio(r, o, "recepcao", -.6, 2.6, .015, 0)
    # enfermaria
    for i, x in enumerate((-4.4, -1.5, 1.4)):
        with e.em(x, 0, -5.38) as m:
            leito(m, ("#8FB0A8", "#9DB4C6", "#8FB0A8")[i])
        with e.em(x + .68, 0, -6.1) as m:
            soro(m)
        with e.em(x - .72, 0, -6.2) as m:
            m.caixa("brilho", "#D9DEDB", (.4, .7, .4), (0, .06, 0), .012)
            m.caixa("brilho", "#8FB0A8", (.36, .2, .015), (0, .48, .2), .005)
            m.col((.4, .76, .4), (0, 0, 0))
            with m.em(0, .76, 0):
                pessoa_mesa(m, [("copo", .08, .05)])
        with o.parede("enfermaria", "n", x) as m:  # régua de gases e luz
            m.caixa("brilho", "#E9ECE8", (1.5, .16, .06), (0, 1.35, .03), .012)
            for q, cc in enumerate(("#4F7F45", "#E3B23C", "#5A6A70")):
                m.cil("brilho", cc, .025, .03, (-.4 + q * .16, 1.43, .06), 14, rx=90)
            m.caixa("luz", "#EAF3FF", (.5, .03, .02), (.3, 1.5, .06), .004)
            with m.em(.5, 1.62, .12):  # monitor
                m.caixa("brilho", "#C9D2CF", (.34, .27, .1), (0, 0, 0), .02)
                m.quad("brilho", "#0E1A1C", .28, .19, (0, .15, .051))
                for q, cc in enumerate(("#7BE07B", "#E3B23C", "#6FC3E0")):
                    pts = [(-.13 + k * .026, .2 - q * .055 + (.025 if k % 5 == 2 else -.012 if k % 5 == 3 else 0), .054) for k in range(11)]
                    m.tubo("luz", cc, pts, .0015, 4)
    for x in (-2.95, -.05):  # cortinas entre leitos
        with e.em(x, 0, -5.2, ry=90) as m:
            m.tubo("inox", CROMO, [(-1.25, 2.3, .06), (1.0, 2.3, .06)], .012, 8)
            for xx in (-1.2, .95):
                m.tubo("inox", CROMO, [(xx, 2.3, .06), (xx, 3.0, .06)], .006, 5)
            cortina(m, .75, .35, 2.28, "#A9C8C2", -.85, .06, 9)
    with o.parede("enfermaria", "s", .6) as m:
        with m.em(0, 0, .3):
            bancada(m, 2.4, .56, .9, "#E9ECE8", ("inox", INOX), cuba=.7)
            with m.em(-.5, .9, 0):
                for q in range(5):
                    m.cil("brilho", ("#E9E8E4", "#7A4A1E", "#DDEBF5")[q % 3], .035, .14, (q * .1 - .3, 0, 0), 12, .01)
                m.caixa("inox", INOX, (.34, .03, .22), (.35, 0, .05), .008)
        with m.em(0, 1.5, 0):
            armario_aereo(m, 2.4, .6, .3, "#E9ECE8", 5)
        cartaz(m, "lave_maos", .4, 1.45, 1.75)
    with o.parede("enfermaria", "s", -4.7) as m:
        cartaz(m, "silencio", .8, 0, 1.75)
        with m.em(0, 0, .3):
            longarina(m, 3, "#3E7A78")
    # triagem
    with t.em(4.9, 0, -4.9, ry=-60) as m:
        mesa_escritorio(m, 1.3, .65, "#D9DEDB")
        with m.em(-.3, .75, 0, ry=180):
            computador(m)
        with m.em(.35, .75, .1):
            m.caixa("brilho", "#33585A", (.12, .06, .1), (0, 0, 0), .015)
            m.almofada("tecido", "#1F3E55", (.24, .05, .12), (.02, 0, .16), .02)
    for x, z, g in ((3.9, -4.3, 120), ):
        with t.em(x, 0, z, ry=g) as m:
            cadeira(m, "#9AA5A2", "#3E7A78")
    with t.em(5.55, 0, -5.55, ry=-60) as m:
        cadeira_escritorio(m, "#33585A")
    with t.em(5.45, 0, -2.0) as m:
        leito(m, "#9DB4C6")
    with t.em(2.95, 0, -5.9, ry=0) as m:  # balança
        m.caixa("brilho", "#E9ECE8", (.4, .07, .5), (0, 0, .1), .012)
        m.caixa("borracha", "#3A3E42", (.34, .008, .4), (0, .07, .12), .003)
        m.caixa("brilho", "#E9ECE8", (.07, 1.35, .06), (0, .05, -.14), .01)
        m.caixa("brilho", "#E9ECE8", (.34, .12, .05), (0, 1.38, -.13), .01)
        m.tubo("inox", CROMO, [(0, 1.4, -.17), (0, 2.0, -.17)], .008, 6)
        m.col((.4, 1.5, .5), (0, 0, .1))
    with o.parede("triagem", "o", -3.4) as m:
        cartaz(m, "risco", .7, 0, 1.7, moldura=VD)
    with o.parede("triagem", "n", 4.3) as m:
        cartaz(m, "vacina", .5, 0, 1.75)


