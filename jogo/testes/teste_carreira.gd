extends "res://testes/carreira_base.gd"


func _simular(media: float, desvio: float, chance_erro: float) -> Dictionary:
	Carreira.novo_jogo()
	_punicoes.clear()
	var chegou := {}
	var fora := 0
	for turno in 30:
		if Carreira.pode_trabalhar():
			for i in randi_range(2, 4):
				_ocorrencia(clampf(randfn(media, desvio), 0, 100), int(randf() < 0.4), Carreira.BAIRROS.pick_random())
			if randf() < chance_erro:
				Carreira.punir(["leve", "leve", "media", "grave"].pick_random(), "Fato do turno %d" % turno)
			Carreira._ao_encerrar_servico({})
			while not Carreira.disciplina.processos.is_empty():
				await Carreira.disciplina.ouvir(Carreira.disciplina.processos[0], Carreira.geracao)
			if not chegou.has(Carreira.funcao):
				chegou[Carreira.funcao] = turno + 1
		else:
			fora += 1
		_pular(2.0)
		if Carreira.situacao == "detido" and Relogio.minutos >= Carreira.detido_ate:
			Carreira.liberar()
		elif Carreira.situacao == "afastado" and Relogio.minutos >= Carreira.detido_ate:
			Carreira.liberar()
		if Jogo.estado == Jogo.Estado.FIM:
			break
	return {"funcao": Carreira.funcao, "pontos": Carreira.pontos, "chegou": chegou, "fora": fora,
		"sancoes": Carreira.disciplina.sancoes.size(), "fim": Jogo.estado == Jogo.Estado.FIM,
		"exposicao": Carreira.nivel_exposicao(), "comportamento": Carreira.disciplina.comportamento()}


func teste_trinta_turnos() -> void:
	await _partida()
	_responder(["Contar como foi"])
	var bom := await _simular(84.0, 8.0, 0.0)
	print("       bom   ", bom)
	igual(bom.funcao, "encarregado", "turnos bons levam a encarregado")
	conferir(bom.chegou.get("motorista", 99) <= 4, "motorista cedo para quem trabalha bem")
	conferir(bom.pontos >= 600, "pontos para ROCAM")
	var medio := await _simular(64.0, 10.0, 0.12)
	print("       médio ", medio)
	conferir(medio.funcao in ["motorista", "encarregado"], "turnos médios chegam a motorista")
	conferir(medio.pontos < bom.pontos, "médio rende menos que bom")
	var ruim := await _simular(36.0, 12.0, 0.45)
	print("       ruim  ", ruim)
	conferir(ruim.funcao in ["P3", "P2"], "turnos ruins não sobem")
	conferir(ruim.sancoes >= 5, "turnos ruins somam sanções")
	conferir(ruim.pontos < 100, "turnos ruins perdem pontos")


func teste_motorista_cinco_a_dez() -> void:
	await _partida()
	Carreira.funcao = "P2"
	Carreira.pontos = 500
	for i in 4:
		_ocorrencia(90.0)
	conferir(not Carreira.verificar_promocao(), "4 ocorrências não bastam")
	_ocorrencia(90.0)
	conferir(Carreira.verificar_promocao(), "5 boas bastam")
	igual(Carreira.funcao, "motorista", "virou motorista")
	conferir(Carreira.pode_dirigir_viatura(), "dirige viatura")
	Carreira.novo_jogo()
	Carreira.funcao = "P2"
	Carreira.pontos = 500
	for i in 9:
		_ocorrencia(45.0)
	Carreira.pontos = 500
	conferir(not Carreira.verificar_promocao(), "9 ruins não bastam")
	_ocorrencia(45.0)
	Carreira.pontos = 500
	conferir(Carreira.verificar_promocao(), "10 bastam")


func teste_cursos_e_rocam() -> void:
	await _partida()
	igual(Carreira.pode_fuzil(), false, "fuzil exige curso")
	conferir(Carreira.falta_curso("fuzil") != "", "sem função não faz curso")
	Carreira.funcao = "encarregado"
	Carreira.pontos = 650
	var certas := {}
	for c: Dictionary in Carreira.dados().cursos.values():
		for q: Dictionary in c.perguntas:
			certas[q.p] = int(q.c)
	Interface.responder_teste = func(_t: String, x: String, _o: Array) -> int: return certas[x]
	conferir(await Carreira.fazer_curso("fuzil"), "passou no fuzil")
	conferir(Carreira.pode_fuzil(), "pode fuzil")
	Interface.responder_teste = func(_t: String, x: String, _o: Array) -> int: return (int(certas[x]) + 1) % 3
	conferir(not await Carreira.fazer_curso("rocam"), "errou tudo, reprovou")
	conferir(Carreira.falta_curso("rocam").begins_with("Nova turma"), "espera nova turma")
	_pular(6.0)
	Interface.responder_teste = func(_t: String, x: String, _o: Array) -> int: return certas[x]
	conferir(await Carreira.fazer_curso("rocam"), "passou na ROCAM")
	Carreira.pontos = 650 # o pulo de dias rendeu faltas do quartel
	Carreira.entrar_na_rocam()
	igual(Carreira.funcao, "rocam", "entrou na ROCAM")
	Carreira.sair_da_rocam()
	igual(Carreira.funcao, "encarregado", "voltou")


func teste_salvar() -> void:
	await _partida()
	for i in 4:
		_ocorrencia(77.0, 1)
	Carreira.punir("media", "Teste")
	Carreira.mudar_relacao("joaquim", 22.0)
	Carreira.rua.aceites = 1
	Carreira.padaria.divida = 9.5
	Carreira.bar.beber(2.0)
	Carreira.cursos.fuzil = true
	var antes: String = JSON.stringify(Carreira.exportar())
	var copia: Dictionary = JSON.parse_string(antes)
	Carreira.novo_jogo()
	igual(Carreira.pontos, 100, "zerou")
	Carreira.importar(copia)
	igual(JSON.stringify(Carreira.exportar()), antes, "volta igual")
	igual(typeof(Carreira.detido_ate), TYPE_INT, "inteiro continua inteiro")


func teste_ficha_e_texto() -> void:
	await _partida()
	igual(Carreira.reais(1234.5), "R$ 1.234,50", "dinheiro")
	igual(Carreira.reais(12.0), "R$ 12", "redondo")
	igual(Carreira.reais(1250000.0), "R$ 1.250.000", "milhar")
	_ocorrencia(80.0, 1)
	Carreira.punir("leve", "Teste")
	var aba: Control = load("res://carreira/aba_carreira.gd").new()
	add_child(aba)
	await quadros(2)
	conferir(aba.get_child_count() > 8, "ficha montada")
	aba.queue_free()


func teste_comando() -> void:
	await _partida()
	Carreira.mudar_exposicao("centro", 60.0)
	_responder(["Pedir proteção"])
	await Carreira.abrir_comando()
	conferir(Carreira.rua.protecao_ate > Relogio.minutos, "proteção pelo comando")
