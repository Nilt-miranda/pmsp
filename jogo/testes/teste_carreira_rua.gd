extends "res://testes/carreira_base.gd"


func teste_exposicao_e_queda() -> void:
	await _partida()
	for i in 6:
		_ocorrencia(80.0, 2, "vila_operaria")
	var antes: float = Carreira.exposicao.vila_operaria
	conferir(antes > 40.0, "prisões expõem")
	conferir(Carreira.reputacao.vila_operaria > 5.0, "trabalho bom vira respeito")
	igual(Carreira.exposicao.centro, 0.0, "outro bairro não muda")
	Carreira._ao_dia(1)
	conferir(Carreira.exposicao.vila_operaria < antes and Carreira.exposicao.vila_operaria > antes - 3.0, "cai devagar")


func teste_ameacas() -> void:
	await _partida()
	var g: int = Carreira.geracao
	Carreira.mudar_exposicao("centro", 80.0)
	_responder(["Guardar", "Decorar", "Anotar", "Procurar"])
	for tipo: String in ["bilhete", "carro", "ligacao", "aviso"]:
		Carreira.rua.tensao = 3
		Carreira.rua.pendente = tipo
		var e: float = Carreira.nivel_exposicao()
		await Carreira.rua.disparar(g)
		conferir(Carreira.nivel_exposicao() < e, tipo + ": denunciar reduz a exposição")
		conferir(Carreira.rua.tensao < 3, tipo + ": denunciar reduz a tensão")
	conferir(Carreira.rua.protecao_ate > Relogio.minutos, "proteção pedida")
	var tipos := {}
	for i in 400:
		Carreira.rua.tensao = i % 7
		tipos[Carreira.rua.sortear(40.0 + i % 60)] = true
	igual(tipos.size(), 6, "todos os eventos aparecem")
	Mundo.sair_interior()
	Mundo.entrar_interior("casa")
	Carreira.rua.pendente = "carro"
	Carreira.automatico = true
	Relogio.minutos = 10 * 60 + DIA
	Mundo.sair_interior()
	conferir(await ate(func() -> bool: return Carreira.rua.pendente == "", 5.0), "carro aparece ao sair de casa")
	conferir(await ate(func() -> bool: return not Carreira._ocupado, 5.0), "a conversa termina")


func teste_suborno() -> void:
	await _partida()
	var g: int = Carreira.geracao
	Carreira.mudar_exposicao("centro", 50.0)
	conferir(Carreira.rua.valor_oferta() >= 1000.0, "valor tentador")
	var saldo: float = Vida.dinheiro
	_responder(["Recusar e ir"])
	Carreira.rua.pendente = "suborno"
	await Carreira.rua.disparar(g)
	igual(Vida.dinheiro, saldo, "recusar não rende")
	_responder(["Recusar e contar"])
	var p: int = Carreira.pontos
	Carreira.rua.pendente = "suborno"
	await Carreira.rua.disparar(g)
	conferir(Carreira.pontos > p, "denunciar conta na ficha")
	_responder(["Pegar o envelope"])
	Carreira.rua.pendente = "suborno"
	await Carreira.rua.disparar(g)
	conferir(Vida.dinheiro > saldo + 900.0, "aceitar rende")
	conferir(Carreira.rua.cobranca_em > Relogio.minutos + DIA, "cobrança marcada")
	Relogio.minutos = (Carreira.rua.cobranca_em / DIA + 1) * DIA + 12 * 60
	_responder(["Ficar quieto"])
	var rep: float = Carreira.reputacao.centro
	conferir(await Carreira.rua.tratar(g), "cobraram")
	conferir(Carreira.reputacao.centro < rep and Carreira.rua.aceites == 2, "ceder afunda mais")
	_responder(["Procurar a Corregedoria"])
	Relogio.minutos = (Carreira.rua.cobranca_em / DIA + 1) * DIA + 12 * 60
	await Carreira.rua.tratar(g)
	igual(Carreira.rua.aceites, 0, "confessou")
	igual(Carreira.disciplina.apuracoes.size(), 1, "vai à Corregedoria")
	conferir(Carreira.disciplina.apuracoes[0].confessou, "como confissão")
	# Quem aceita e cala acaba apurado.
	Carreira.novo_jogo()
	Carreira.rua.aceites = 2
	var dias := 0
	while Carreira.disciplina.apuracoes.is_empty() and dias < 200:
		Carreira.rua.dia()
		dias += 1
	conferir(dias < 200, "a conta chega (dia %d)" % dias)
