extends "res://testes/base_operacoes.gd"
## Uma blitz inteira, das 21h à 01h, com o jogador escolhendo e fiscalizando.


func teste_blitz_noite_inteira() -> void:
	limite_segundos = 170.0
	await _na_rua(SEXTA + 21 * 60)
	var resumos := []
	var ouvir := func(tipo: String, r: Dictionary) -> void: resumos.append([tipo, r])
	Eventos.operacao_encerrada.connect(ouvir)
	Operacoes.iniciar_blitz("av_sul")
	var b: Node = Operacoes.controle()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(-6, 5, 0.3)))
	await quadros(5)
	for item in b._faltam.duplicate():
		item.alvo.interagir(Jogo.jogador)
	var tipos := {}
	var paradas_no_ciclo := 0
	for i in 60 * 900:
		if Operacoes.atual == "":
			break
		if not b.candidato.is_empty() and b.na_baia.is_empty() and not b.ocupado and b.adiante(b.candidato.v.global_position) > -30.0:
			var c: Dictionary = b.candidato
			if not c.caso.sinais.is_empty() or b.contas.amostras * 3 < b.contas.passaram:
				tipos[c.caso.tipo] = true
				paradas_no_ciclo += 1
				conferir(Operacoes.usar_tecla_abordar(), "F manda encostar")
		elif not b.na_baia.is_empty() and b.na_baia.estado == "baia":
			Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, b.local(3, 5, 0.3)))
			conferir(Operacoes.usar_tecla_abordar(), "F fala com o condutor")
		await get_tree().physics_frame
	Eventos.operacao_encerrada.disconnect(ouvir)
	igual(Operacoes.atual, "", "acabou à 1h (relógio %s)" % Relogio.texto_hora())
	igual(resumos.size(), 1, "um resumo")
	if resumos.is_empty():
		return
	var r: Dictionary = resumos[0][1]
	print("       blitz: ", tipos.keys(), " | ", r)
	conferir(r.completa, "completa")
	conferir(r.paradas >= 4, "parou carros: %d" % r.paradas)
	conferir(r.nota >= 60, "policial aplicado tira nota boa: %d" % r.nota)
	igual(r.vista_grossa, 0, "sem vista grossa")
	conferir(tipos.size() >= 3, "casos variados")
	await quadros(3)
	igual(_sobras(), [], "nada sobrou")
