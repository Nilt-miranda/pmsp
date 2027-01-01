"""Plantas dos 9 interiores. Coordenadas do Godot: x leste, z sul, metros; porta da rua sempre ao sul (+z).
salas: r=(x0,z0,x1,z1), piso=(material,cor), parede=cor, barra=(altura, cor[, material]) (barra lisa), teto=cor
vaos: (orientação, posição da parede, centro ao longo dela, largura, y0, y1, tipo)   'h' = parede ao longo de x
pontos/extras: (x, z, giro em graus); giro 0 olha para -z (norte), 90 oeste, 180 sul, -90 leste
luzes: (sala, x, y, z, cor, energia, alcance, sombra, tipo) tipo: lampada | janela | noite"""

N, O, S, L = 0, 90, 180, -90
QUENTE, NEUTRA, FRIA, DIA = "#FFD9A3", "#FFF1DC", "#EAF3FF", "#DCE9F5"
T = 0.15  # espessura das paredes internas (vão entre salas)

PLANTAS = {}

PLANTAS["casa"] = dict(
    altura=2.8, porta=(1.0, 4.0), entrada=(1.0, 3.1),
    salas=dict(
        sala=dict(r=(-3.0, -1.0, 3.6, 4.0), piso=("ceramica", "#CDBFA6"), parede="#D9CFB6"),
        quarto=dict(r=(-3.0, -5.15, 0.9, -1.15), piso=("taco", "#A9764A"), parede="#B9C6BD"),
        banheiro=dict(r=(1.05, -4.05, 3.6, -1.15), piso=("ceramica", "#B9BDBB"), parede="#E4E2DA", barra=(1.8, "#DDE6E4", "azulejo")),
    ),
    vaos=[("h", 4.0, 1.0, 0.95, 0, 2.1, "saida", dict(casa=True)), ("h", 4.0, -1.7, 1.6, 1.0, 2.1, "janela"),
          ("h", -1.075, 0.3, 0.9, 0, 2.1, "porta", dict(para=-1, lado=1)), ("h", -1.075, 1.75, 0.8, 0, 2.1, "porta", dict(para=-1, lado=-1)),
          ("v", 3.6, 1.55, 1.2, 1.25, 2.05, "janela"), ("h", -5.15, -1.95, 1.3, 1.0, 2.1, "janela"),
          ("h", -4.05, 1.9, 0.6, 1.6, 2.1, "janela")],
    pontos=dict(cama=(-1.15, -3.6, L), geladeira=(2.35, -0.55, L), fogao=(2.45, 0.3, L), guarda_roupa=(-1.9, -2.3, S),
                tv=(-1.9, 0.6, N), chuveiro=(2.85, -2.6, N), mesa=(1.45, 2.4, N)),
)
PLANTAS["padaria"] = dict(
    altura=3.1, porta=(1.6, 5.0), entrada=(1.6, 4.0),
    salas=dict(salao=dict(r=(-5.0, -4.6, 5.0, 5.0), piso=("ceramica", "#D8CDB8"), parede="#E6D9BC", barra=(1.5, "#E9E6DC", "azulejo"))),
    vaos=[("h", 5.0, 1.6, 2.2, 0, 2.4, "vitrine_porta"), ("h", 5.0, -2.4, 3.6, 0.6, 2.4, "vitrine"),
          ("h", -4.6, 3.9, 0.9, 0, 2.1, "porta_fechada", dict(placa="funcionarios"))],
    pontos=dict(balcao=(-1.0, -0.75, N), mesa_1=(-3.2, 1.15, S), mesa_2=(-0.6, 1.15, S), caixa=(2.75, 1.0, L)),
    extras=dict(atendente_balcao=(-1.0, -3.0, S), atendente_caixa=(4.45, 1.0, O)),
)
PLANTAS["academia"] = dict(
    altura=3.6, porta=(4.6, 6.0), entrada=(4.6, 5.0),
    salas=dict(salao=dict(r=(-7.0, -6.0, 7.0, 6.0), piso=("borracha", "#4A4C4E"), parede="#C9C4B4", barra=(1.3, "#5F6E66"))),
    vaos=[("h", 6.0, 4.6, 1.2, 0, 2.2, "saida"), ("h", 6.0, 0.6, 2.6, 1.5, 2.8, "janela"), ("h", 6.0, -3.6, 2.6, 1.5, 2.8, "janela"),
          ("h", -6.0, 5.9, 0.9, 0, 2.1, "porta_fechada", dict(placa="banheiro"))],
    pontos=dict(supino=(-4.0, -1.35, N), esteira=(-0.1, 3.3, S), agachamento=(-4.6, 1.7, O), saco=(5.4, -0.4, N),
                tatame=(1.5, -0.7, N), recepcao=(4.3, 2.6, L)),
    extras=dict(recepcionista=(6.35, 2.6, O), instrutor=(1.5, -4.2, S)),
)
PLANTAS["batalhao"] = dict(
    altura=3.0, porta=(0.0, 9.0), entrada=(0.0, 8.0),
    salas=dict(
        saguao=dict(r=(-4.0, 3.0, 4.0, 9.0), piso=("granilite", "#B7B2A6"), parede="#DAD7CC", barra=(1.4, "#6B7278")),
        corredor=dict(r=(-11.0, 0.6, 11.0, 2.85), piso=("granilite", "#B7B2A6"), parede="#DAD7CC", barra=(1.4, "#6B7278")),
        vestiario=dict(r=(-11.0, 3.0, -4.15, 9.0), piso=("ceramica", "#A8ABA8"), parede="#D3D6D2", barra=(1.6, "#C9D2CF", "azulejo")),
        rancho=dict(r=(4.15, 3.0, 11.0, 9.0), piso=("ceramica", "#C4BFB2"), parede="#E0DAC6", barra=(1.6, "#E3E3DC", "azulejo")),
        prelecao=dict(r=(-11.0, -6.5, -3.65, 0.45), piso=("granilite", "#B7B2A6"), parede="#D5D3C8", barra=(1.1, "#7C8286")),
        armaria=dict(r=(-3.5, -1.9, 1.5, 0.45), piso=("granilite", "#B7B2A6"), parede="#CFCDC3", barra=(1.4, "#4E555A")),
        reserva=dict(r=(-3.5, -6.5, 1.5, -2.05), piso=("cimento", "#8F8D87"), parede="#C6C5BD", barra=(1.4, "#4E555A")),
        comando=dict(r=(1.65, -6.5, 6.4, 0.45), piso=("taco", "#8A5A38"), parede="#DDD6C4", barra=(1.0, "#7A5236", "madeira")),
        cadeia=dict(r=(6.55, -6.5, 11.0, 0.45), piso=("cimento", "#8F8D87"), parede="#C9C8C0", barra=(1.5, "#6E7A74")),
    ),
    vaos=[("h", 9.0, 0.0, 1.8, 0, 2.3, "saida"), ("h", 9.0, -2.6, 1.6, 1.1, 2.3, "janela"), ("h", 9.0, 2.6, 1.6, 1.1, 2.3, "janela"),
          ("h", 2.925, 0.0, 2.6, 0, 2.4, "livre"), ("h", 2.925, -6.2, 1.1, 0, 2.1, "porta", dict(para=1, lado=1, placa="sala_vestiario", cor="#5E6A6E")), ("h", 2.925, 6.2, 1.1, 0, 2.1, "porta", dict(para=1, lado=1, placa="sala_rancho", cor="#5E6A6E")),
          ("h", 0.525, -5.0, 1.1, 0, 2.1, "porta", dict(para=-1, lado=1, placa="sala_prelecao", cor="#5E6A6E")), ("h", 0.525, -1.0, 1.6, 0, 2.3, "livre", dict(placa="sala_armaria")), ("h", 0.525, 3.2, 1.0, 0, 2.1, "porta", dict(para=-1, lado=-1, placa="sala_comando", cor="#5E6A6E")),
          ("h", 0.525, 8.8, 1.1, 0, 2.1, "porta", dict(para=-1, lado=-1, placa="sala_cadeia", cor="#5E6A6E")), ("h", -1.975, -1.3, 1.7, 1.0, 1.95, "guiche"),
          ("v", 11.0, 1.725, 1.3, 0, 2.2, "patio"),
          ("v", -11.0, 5.0, 1.6, 1.7, 2.3, "janela"), ("v", -11.0, -4.2, 1.8, 1.1, 2.2, "janela"), ("v", -11.0, -1.6, 1.8, 1.1, 2.2, "janela"),
          ("v", 11.0, 7.2, 1.8, 1.1, 2.2, "janela"), ("h", -6.5, 4.0, 1.8, 1.0, 2.2, "janela"), ("h", 9.0, 7.5, 1.8, 1.1, 2.2, "janela")],
    pontos=dict(vestiario=(-7.6, 7.6, S), armaria=(-1.3, -1.25, N), prelecao=(-7.3, -3.9, N), escala=(2.7, 3.75, N),
                comando=(4.0, -2.75, N), rancho=(7.4, 7.3, S), saida_patio=(10.2, 1.725, L), cadeia=(8.5, -2.5, N)),
    extras=dict(armeiro=(-1.3, -2.95, S), instrutor_prelecao=(-7.3, -5.4, S), comandante=(4.0, -5.0, S), sentinela=(-2.7, 5.2, L),
                prelecao_1=(-8.7, -2.6, N), prelecao_2=(-5.9, -2.6, N), prelecao_3=(-8.7, -1.3, N), prelecao_4=(-5.9, -1.3, N),
                rancho_1=(5.35, 5.2, L), cela=(8.5, -4.6, S)),
)
PLANTAS["delegacia"] = dict(
    altura=3.0, porta=(-1.5, 6.5), entrada=(-1.5, 5.5),
    salas=dict(
        espera=dict(r=(-6.0, -0.6, 3.0, 6.5), piso=("granilite", "#A9A69C"), parede="#D8D5C8", barra=(1.4, "#8A8F7E")),
        cartorio=dict(r=(-6.0, -5.5, 0.0, -0.75), piso=("granilite", "#A9A69C"), parede="#D8D5C8", barra=(1.1, "#8A8F7E")),
        custodia=dict(r=(0.15, -5.5, 6.5, -0.75), piso=("cimento", "#8B8984"), parede="#CBC9BF", barra=(1.6, "#66706A")),
    ),
    vaos=[("h", 6.5, -1.5, 1.4, 0, 2.2, "saida"), ("h", 6.5, -4.4, 1.8, 1.1, 2.2, "janela"), ("h", 6.5, 1.4, 1.8, 1.1, 2.2, "janela"),
          ("h", -0.675, -4.2, 1.0, 0, 2.1, "porta", dict(para=-1, lado=-1, placa="sala_cartorio", cor="#5E6A6E")), ("h", -0.675, 1.9, 1.2, 0, 2.1, "porta", dict(para=-1, lado=-1, placa="sala_custodia", cor="#5E6A6E")),
          ("v", -6.0, -3.2, 1.8, 1.0, 2.2, "janela")],
    pontos=dict(balcao=(-2.2, 2.45, N), entrega_preso=(4.0, -1.7, L), cela=(2.4, -2.3, N)),
    extras=dict(plantonista=(-2.2, 0.55, S), escrivao=(-3.4, -4.5, S), carcereiro=(5.95, -1.7, O), dentro_cela=(2.4, -4.5, S)),
)
PLANTAS["bar"] = dict(
    altura=3.1, porta=(1.8, 5.0), entrada=(1.8, 4.0),
    salas=dict(salao=dict(r=(-4.5, -5.0, 4.5, 5.0), piso=("ceramica", "#A5583C"), parede="#C8B48C", barra=(1.5, "#3F6B5C"))),
    vaos=[("h", 5.0, 1.8, 2.4, 0, 2.5, "vitrine_porta"), ("h", 5.0, -2.3, 2.2, 0.9, 2.4, "janela"),
          ("v", 4.5, -3.9, 0.8, 0, 2.1, "porta_fechada", dict(placa="banheiro"))],
    pontos=dict(balcao=(-1.6, -1.35, N), sinuca=(1.9, 1.75, N), mesa_1=(-2.6, 0.75, O), mesa_2=(-2.6, 3.2, O)),
    extras=dict(atendente=(-1.6, -3.55, S), sinuca_2=(1.9, -1.35, S)),
)
PLANTAS["mercado"] = dict(
    altura=3.4, porta=(4.6, 6.0), entrada=(4.6, 5.0),
    salas=dict(salao=dict(r=(-7.0, -6.0, 7.0, 6.0), piso=("ceramica", "#D9D8D2"), parede="#E4E2D8", barra=(0.5, "#B3202A"))),
    vaos=[("h", 6.0, 4.6, 2.4, 0, 2.4, "vitrine_porta"), ("h", 6.0, -0.6, 3.6, 0.7, 2.4, "vitrine"), ("h", 6.0, -5.0, 2.4, 0.7, 2.4, "vitrine"),
          ("h", -6.0, 6.2, 0.9, 0, 2.1, "porta_fechada", dict(placa="funcionarios"))],
    pontos=dict(caixa=(1.6, 3.3, O), prateleiras=(-2.05, -1.2, O)),
    extras=dict(atendente_caixa=(-0.3, 3.3, L)),
)
PLANTAS["hospital"] = dict(
    altura=3.0, porta=(0.0, 6.5), entrada=(0.0, 5.5),
    salas=dict(
        recepcao=dict(r=(-6.0, 0.0, 6.0, 6.5), piso=("vinilico", "#BFC6C4"), parede="#E2E5E0", barra=(1.2, "#8FB0A8")),
        enfermaria=dict(r=(-6.0, -6.5, 2.4, -0.15), piso=("vinilico", "#BFC6C4"), parede="#E2E5E0", barra=(1.2, "#A9C2BC")),
        triagem=dict(r=(2.55, -6.5, 6.0, -0.15), piso=("vinilico", "#BFC6C4"), parede="#E2E5E0", barra=(1.2, "#A9C2BC")),
    ),
    vaos=[("h", 6.5, 0.0, 1.8, 0, 2.3, "saida"), ("h", 6.5, -3.6, 2.0, 1.0, 2.2, "janela"), ("h", 6.5, 3.6, 2.0, 1.0, 2.2, "janela"),
          ("h", -0.075, -2.4, 1.6, 0, 2.3, "livre", dict(placa="sala_enfermaria")), ("h", -0.075, 4.3, 1.0, 0, 2.1, "porta", dict(para=-1, lado=1, placa="sala_triagem", cor="#8FB0A8")),
          ("v", -6.0, -3.4, 2.2, 1.0, 2.2, "janela"), ("v", 6.0, -3.0, 1.6, 1.2, 2.2, "janela")],
    pontos=dict(recepcao=(1.8, 2.7, N), leito=(-1.5, -3.65, N)),
    extras=dict(recepcionista=(1.8, 0.75, S), medico=(-0.1, -4.9, O), paciente_1=(-4.4, -3.65, N)),
)

PLANTAS["farmacia"] = dict(
    altura=3.1, porta=(0.0, 4.0), entrada=(0.0, 3.0),
    salas=dict(salao=dict(r=(-4.5, -4.0, 4.5, 4.0), piso=("ceramica", "#DCDCD6"), parede="#E9EBE4", barra=(1.2, "#BCD8CB"))),
    vaos=[("h", 4.0, 0.0, 2.2, 0, 2.4, "vitrine_porta"), ("h", 4.0, -2.95, 2.3, 0.6, 2.4, "vitrine"), ("h", 4.0, 2.95, 2.3, 0.6, 2.4, "vitrine"),
          ("h", -4.0, 1.95, 0.9, 0, 2.1, "porta_fechada", dict(placa="funcionarios"))],
    pontos=dict(balcao=(-2.2, -0.8, N), caixa=(0.6, -0.8, N), gondolas=(-0.65, 1.4, O), gerente=(3.35, -1.45, N)),
    extras=dict(atendente_balcao=(-2.2, -2.65, S), atendente_caixa=(0.6, -2.65, S), gerente_mesa=(3.35, -3.2, S),
                cliente_1=(-2.95, 0.8, L), cliente_2=(2.95, 1.9, O)),
)

# "<ponto>_uso": lugar exato do corpo (x, y, z, giro). Deitado, -Z aponta para os pés.
PLANTAS["casa"]["usos"] = dict(cama_uso=(-0.3, 0.56, -4.1, S), tv_uso=(-2.25, 0, 3.42, N), chuveiro_uso=(3.05, 0, -3.65, S), mesa_uso=(0.85, 0, 1.55, L))
PLANTAS["academia"]["usos"] = dict(supino_uso=(-4.0, 0.46, -2.5, S), esteira_uso=(-0.1, 0.17, 4.25, S), agachamento_uso=(-5.35, 0, 1.7, O),
                                   tatame_uso=(1.5, 0.03, -3.0, N), saco_uso=(5.4, 0, -0.65, N))
PLANTAS["hospital"]["usos"] = dict(leito_uso=(-1.5, 0.66, -5.35, S))
PLANTAS["batalhao"]["usos"] = dict(cela_uso=(7.02, 0.52, -5.3, S))

NOMES = {"casa": "Sair de casa", "padaria": "Sair da padaria", "academia": "Sair da academia", "batalhao": "Sair do batalhão",
         "delegacia": "Sair da delegacia", "bar": "Sair do bar", "mercado": "Sair do mercado", "hospital": "Sair do pronto-socorro",
         "farmacia": "Sair da farmácia"}

# Lâmpadas: (sala, modelo, x, z, cor, energia, alcance, sombra, giro). Modelos: bulbo, plafon, calha, painel, pendente, refletor
LUZES = {
    "casa": [("sala", "plafon", 0.3, 1.5, QUENTE, 1.5, 6.5, True, 0), ("quarto", "bulbo", -1.0, -3.1, QUENTE, 1.2, 5.0, True, 0),
             ("banheiro", "plafon", 2.3, -2.5, NEUTRA, 1.1, 3.8, False, 0)],
    "padaria": [("salao", "calha", -2.2, 2.4, QUENTE, 1.5, 7.0, True, 90), ("salao", "calha", 2.6, 2.4, QUENTE, 1.4, 6.5, False, 90),
                ("salao", "pendente", -3.2, -1.9, QUENTE, .8, 3.6, False, 0), ("salao", "pendente", -1.0, -1.9, QUENTE, .8, 3.6, False, 0),
                ("salao", "pendente", 1.2, -1.9, QUENTE, .8, 3.6, False, 0), ("salao", "calha", -1.0, -3.8, NEUTRA, 1.0, 5.0, False, 90)],
    "academia": [("salao", "calha", -4.0, -2.0, FRIA, 1.9, 8.0, True, 0), ("salao", "calha", -4.0, 2.8, FRIA, 1.6, 7.5, False, 0),
                 ("salao", "calha", 1.5, -2.6, FRIA, 1.8, 8.0, True, 0), ("salao", "calha", 1.8, 3.0, FRIA, 1.6, 7.5, False, 0),
                 ("salao", "calha", 5.4, 1.0, FRIA, 1.3, 7.0, False, 0)],
    "batalhao": [("saguao", "painel", -1.9, 6.0, NEUTRA, 1.5, 6.5, True, 0), ("saguao", "painel", 1.9, 6.0, NEUTRA, 1.3, 6.5, False, 0),
                 ("corredor", "calha", -8.0, 1.7, FRIA, 1.1, 5.0, False, 90), ("corredor", "calha", -2.8, 1.7, FRIA, 1.1, 5.0, False, 90),
                 ("corredor", "calha", 2.8, 1.7, FRIA, 1.1, 5.0, False, 90), ("corredor", "calha", 8.0, 1.7, FRIA, 1.1, 5.0, False, 90),
                 ("vestiario", "calha", -7.6, 4.6, FRIA, 1.3, 6.0, False, 90), ("vestiario", "calha", -7.6, 7.5, FRIA, 1.3, 6.0, True, 90),
                 ("rancho", "calha", 7.5, 4.8, NEUTRA, 1.4, 6.0, True, 90), ("rancho", "calha", 7.5, 7.5, NEUTRA, 1.2, 6.0, False, 90),
                 ("prelecao", "painel", -7.3, -4.6, NEUTRA, 1.4, 6.5, True, 0), ("prelecao", "painel", -7.3, -1.4, NEUTRA, 1.2, 6.0, False, 0),
                 ("armaria", "calha", -1.0, -0.7, FRIA, 1.1, 4.5, False, 90), ("reserva", "calha", -1.0, -4.2, FRIA, 1.4, 5.5, True, 90),
                 ("comando", "painel", 4.0, -3.4, QUENTE, 1.6, 6.5, True, 0),
                 ("cadeia", "bulbo", 8.8, -1.2, NEUTRA, 1.2, 5.0, False, 0), ("cadeia", "bulbo", 8.8, -4.9, NEUTRA, .8, 4.0, True, 0)],
    "delegacia": [("espera", "calha", -1.6, 4.6, FRIA, 1.6, 7.0, True, 90), ("espera", "calha", -1.6, 1.2, FRIA, 1.3, 6.0, False, 90),
                  ("cartorio", "calha", -3.0, -3.0, FRIA, 1.4, 6.0, True, 90), ("custodia", "calha", 3.6, -1.9, FRIA, 1.2, 5.5, False, 90),
                  ("custodia", "bulbo", 2.4, -4.4, QUENTE, .7, 3.6, True, 0)],
    "bar": [("salao", "pendente", 1.9, .3, QUENTE, 1.8, 5.5, True, 0), ("salao", "bulbo", -2.6, 2.4, QUENTE, 1.4, 6.0, True, 0),
            ("salao", "bulbo", -2.6, -1.2, QUENTE, 1.0, 5.0, False, 0), ("salao", "calha", -1.6, -4.0, NEUTRA, 1.0, 4.8, False, 90)],
    "mercado": [("salao", "calha", x, z, FRIA, 1.5, 7.5, s, 0) for x, z, s in
                ((-4.6, -2.6, True), (0.0, -2.6, False), (4.6, -2.6, True), (-4.0, 3.2, False), (.6, 3.2, True), (4.6, 3.2, False))],
    "hospital": [("recepcao", "painel", -3.2, 3.2, FRIA, 1.6, 6.5, False, 0), ("recepcao", "painel", 1.8, 3.2, FRIA, 1.7, 6.8, True, 0),
                 ("enfermaria", "painel", -4.0, -3.2, FRIA, 1.4, 6.0, True, 0), ("enfermaria", "painel", 0.2, -3.2, FRIA, 1.4, 6.0, False, 0),
                 ("triagem", "painel", 4.3, -3.2, FRIA, 1.4, 6.0, False, 0)],
    "farmacia": [("salao", "painel", -2.4, 1.4, FRIA, 1.5, 6.5, False, 0), ("salao", "painel", 2.4, 1.4, FRIA, 1.5, 6.5, True, 0),
                 ("salao", "painel", -2.0, -2.2, FRIA, 1.3, 5.5, True, 0), ("salao", "painel", 2.6, -2.2, FRIA, 1.2, 5.0, False, 0)],
}
QUEDA = {"bulbo": .34, "plafon": .1, "calha": .12, "painel": .04, "pendente": .95, "refletor": .2}  # quanto a luz desce do teto
