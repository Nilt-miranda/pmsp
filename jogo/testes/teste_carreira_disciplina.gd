extends "res://testes/carreira_base.gd"


func teste_punir_e_defesa() -> void:
	await _partida()
	var g: int = Carreira.geracao
	Carreira.punir("leve", "Atraso de 20 minutos")
	Carreira.punir("leve", "Atraso de 20 minutos")
	igual(Carreira.disciplina.processos.size(), 1, "mesmo fato não vira dois")
	igual(Carreira.pontos, 90, "leve tira 10 uma vez")
	_responder(["Contar como foi"])
	await Carreira.disciplina.ouvir(Carreira.disciplina.processos[0], g)
	igual(_punicoes.back().sancao, "arquivado", "primeira leve assumida vira orientação")
	Carreira.punir("grave", "Abuso de autoridade")
	_responder(["Não dizer nada"])
	await Carreira.disciplina.ouvir(Carreira.disciplina.processos[0], g)
	igual(_punicoes.back().sancao, "detencao", "grave sem defesa dá detenção")
	conferir(Carreira.detido_ate > Relogio.minutos and Carreira.situacao == "detido", "detido")
	conferir(not Carreira.pode_trabalhar(), "não trabalha")


func teste_jogador_entende_a_punicao() -> void:
	await _partida()
	Mundo.sair_interior()
	Carreira.punir("media", "Atropelou uma pessoa, que ficou ferida")
	var aviso: String = Interface.ultimo_aviso
	for parte: String in ["atropelou uma pessoa", "Menos 25 pontos", "Sgt Moraes", "no batalhão"]:
		conferir(aviso.contains(parte), "aviso na hora diz: " + parte)
	var p: Dictionary = Carreira.disciplina.processos[0]
	conferir(p.bairro != "", "guarda o bairro")
	var visto := [""]
	Interface.responder_teste = func(_t: String, texto: String, _o: Array) -> int:
		visto[0] = texto
		return 0
	await Carreira.disciplina.ouvir(p, Carreira.geracao)
	conferir(visto[0].begins_with("Você está aqui por isto: atropelou uma pessoa, que ficou ferida. Foi em " + Carreira.data_em(int(p.aberto))),
		"ouvida abre com o motivo e a hora")
	conferir(visto[0].contains(Dados.mapa().bairros[p.bairro].nome), "e com o lugar")
	Carreira.punir("gravissima", "Atropelou uma pessoa, que morreu")
	aviso = Interface.ultimo_aviso
	for parte: String in ["que morreu", "Corregedoria", "fora da rua até", "ligação"]:
		conferir(aviso.contains(parte), "aviso gravíssimo diz: " + parte)
	conferir(Carreira.disciplina.resumo({"motivo": "Atraso", "aberto": 0}).contains("atraso. Foi em"), "processo de save antigo, sem bairro, continua legível")


func teste_ouvida_so_dentro_do_batalhao() -> void:
	await _partida()
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis(), Dados.vetor(Dados.lugar("batalhao").porta)))
	conferir(not Carreira.disciplina._no_batalhao(), "na calçada ninguém é ouvido")
	Mundo.entrar_interior("batalhao")
	conferir(Carreira.disciplina._no_batalhao(), "dentro, sim")


func teste_abordagem_na_ficha() -> void:
	await _partida()
	var r := {"decisao": "liberado", "correto": false, "excessos": 1, "bairro": "centro", "tratamento": 20, "avaliacao": "exagerada", "reclamacao": false,
		"excessos_lista": [{"tipo": "forca_demais", "texto": "Força demais", "gravidade": "grave", "ja_punido": true}]}
	Eventos.abordagem_encerrada.emit(null, r)
	igual(Carreira.disciplina.processos.size(), 0, "o que o combate puniu não conta de novo")
	igual(Carreira.pontos, 100, "nem tira ponto")
	conferir(Carreira.reputacao.centro < 0.0, "bairro sente o tratamento")
	r.excessos_lista[0].ja_punido = false
	r.blitz = true
	Eventos.abordagem_encerrada.emit(null, r)
	igual(Carreira.disciplina.processos.size(), 0, "blitz é da operação")
	r.blitz = false
	Eventos.abordagem_encerrada.emit(null, r)
	igual(Carreira.disciplina.processos.size(), 1, "excesso grave vira comunicação")


func teste_testemunho_pela_relacao() -> void:
	await _partida()
	var soma := {-60.0: 0.0, 0.0: 0.0, 70.0: 0.0}
	for rel: float in soma:
		for i in 200:
			Carreira.relacoes["colega_prado"] = rel
			soma[rel] += float(Carreira.disciplina.testemunho("prado").peso)
	conferir(soma[-60.0] > 0.0, "inimigo piora a defesa")
	conferir(soma[70.0] < soma[0.0] and soma[0.0] < soma[-60.0], "quanto melhor a relação, melhor o testemunho")


func teste_detencao_no_batalhao() -> void:
	await _partida()
	Mundo.sair_interior()
	Carreira.impedir("detido", Relogio.minutos + 2 * DIA)
	var ate_quando: int = Carreira.detido_ate
	var vezes := [0]
	Interface.responder_teste = func(_t: String, _x: String, o: Array) -> int:
		vezes[0] += 1
		return (vezes[0] - 1) % (o.size() - 1)
	await Carreira.disciplina.cumprir(Carreira.geracao)
	conferir(Relogio.minutos >= ate_quando, "cumpriu o tempo")
	conferir(vezes[0] >= 8, "teve o que fazer")
	igual(Carreira.situacao, "", "livre")
	igual(Mundo.interior_atual, "batalhao", "sai no batalhão")
	conferir(Jogo.controle_livre(), "controle devolvido")
	conferir(Vida.fome > 10.0 and Vida.saude > 60.0, "comeu na detenção")


func teste_revelia_e_corregedoria() -> void:
	await _partida()
	Carreira.punir("media", "Faltou com o respeito")
	_pular(3.1)
	conferir(Carreira.disciplina.processos.is_empty(), "decidido à revelia")
	Carreira.liberar()
	Carreira.punir("gravissima", "Disparo indevido")
	igual(Carreira.situacao, "afastado", "afastado na hora")
	var a: Dictionary = Carreira.disciplina.apuracoes[0]
	conferir(int(a.fim) - Relogio.minutos >= 3 * DIA, "leva dias")
	a.prova = 0.95
	a.confessou = true
	_pular(6.1)
	igual(Carreira.disciplina.apuracoes.size(), 0, "apuração decidida")
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "quem confessa não é expulso")
	igual(Carreira.situacao, "detido", "cumpre detenção")
	Carreira.liberar()
	var expulsou := false
	for i in 40:
		Carreira.disciplina.abrir_apuracao("Fato %d" % i, 0.95, false)
		Carreira.disciplina._decidir_apuracao(Carreira.disciplina.apuracoes[0])
		if Jogo.estado == Jogo.Estado.FIM:
			expulsou = true
			break
	conferir(expulsou, "prova forte acaba em expulsão")


func teste_ouvida_automatica() -> void:
	await _partida()
	Carreira.punir("leve", "Cobertura fora do padrão")
	_responder(["Contar como foi"])
	Carreira.automatico = true
	Relogio.avancar(2)
	await quadros(5)
	igual(Carreira.disciplina.processos.size(), 1, "em casa ninguém ouve")
	Mundo.entrar_interior("batalhao")
	Relogio.avancar(1)
	conferir(await ate(func() -> bool: return Carreira.disciplina.processos.is_empty(), 6.0), "ouvido no batalhão")
	conferir(await ate(func() -> bool: return not _punicoes.is_empty(), 6.0), "sanção saiu")


## Com os sistemas de verdade: o combate registra, o sargento ouve, o colega da equipe fala, a ficha guarda.
func teste_do_combate_a_ficha() -> void:
	await _partida()
	Quartel.equipe = [{"id": "prado", "nome": "Cb Prado", "posto_grad": "Cb", "funcao": "motorista", "temperamento": "calmo"}]
	Carreira.mudar_relacao("colega_prado", 60.0)
	Mundo.sair_interior()
	Mundo.entrar_interior("batalhao")
	var n: Node3D = Populacao.criar(Populacao.nova_ficha("civil"), Jogo.jogador.global_position + Vector3(1.2, 0, 0), "teste")
	await quadros(3)
	Eventos.npc_ferido.emit(n, Jogo.jogador, {"tipo": "atropelamento"})
	igual(Carreira.disciplina.processos.size(), 1, "atropelamento vira comunicação")
	_responder(["Pedir que ouçam"])
	while not Carreira.disciplina.processos.is_empty():
		await Carreira.disciplina.ouvir(Carreira.disciplina.processos[0], Carreira.geracao)
	conferir(not _punicoes.is_empty(), "sanção publicada")
	conferir(Carreira.historico.any(func(h: Dictionary) -> bool: return h.tipo == "disciplina"), "fica na ficha")
	var outro: Node3D = Populacao.criar(Populacao.nova_ficha("civil"), Jogo.jogador.global_position + Vector3(-1.2, 0, 0), "teste")
	Eventos.npc_ferido.emit(outro, Jogo.jogador, {"tipo": "tiro", "motivo": "Ninguém corria perigo."})
	igual(Carreira.disciplina.apuracoes.size(), 1, "disparo indevido vai à Corregedoria")
	conferir(not Carreira.disciplina.apuracoes[0].motivo.ends_with("."), "motivo cabe no meio da frase")
	conferir(Quartel.proximo_turno().inicio >= Carreira.detido_ate, "a escala respeita o afastamento")
	Populacao.liberar(n)
	Populacao.liberar(outro)
	Quartel.equipe = []
