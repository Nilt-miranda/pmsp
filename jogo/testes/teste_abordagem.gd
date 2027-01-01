extends "res://testes/abordagem_comum.gd"
## Cada desfecho da abordagem, com pessoas e carros falsos.


# --- Dados ---

func teste_falas() -> void:
	var d: Dictionary = Dados.ler(Falas.ARQUIVO)
	var total := [0]
	var marcas := Falas.marcadores(_ficha({}), "Rua Ipês, nº 10")
	marcas.merge({"fato": "teste", "fato_mai": "Teste"})
	var andar := func(v: Variant, eu: Callable) -> void:
		if v is String:
			total[0] += 1
			conferir(not v.format(marcas).contains("{"), "marcador desconhecido em: " + v)
			conferir(v.length() < 120, "fala longa: " + v)
		else:
			for x in (v.values() if v is Dictionary else v):
				eu.call(x, eu)
	andar.call(d, andar)
	conferir(total[0] >= 150, "ao menos 150 falas, há %d" % total[0])
	for id in Dados.ler(Fatos.ARQUIVO).fatos:
		conferir(not Fatos.fato(id).fala.format(marcas).contains("{"), "marcador no fato " + id)


func teste_aparencia_nunca_e_motivo() -> void:
	var a := Fatos.observar_pessoa(_ficha({"aparencia": {"pele": 0}, "bairro": "centro"}), {}, 1.0)
	var b := Fatos.observar_pessoa(_ficha({"aparencia": {"pele": 6}, "bairro": "vila_operaria"}), {}, 1.0)
	igual(a, b, "aparência e bairro não mudam os motivos")
	igual(a.size(), 0, "quem nada fez não dá motivo")


# --- Desfechos com pessoa ---

func teste_liberado_correto() -> void:
	var p := _montar({"sinais": ["escondeu_objeto", "apertou_passo"], "id": 7, "cooperacao": 100.0})
	_robo.plano = ["calmo", "motivo", "escondeu_objeto"]
	_robo.depois = ["documento", "radio", "decidir", "liberado"]
	var r: Dictionary = await Abordagem.abordar(p)
	igual(r.decisao, "liberado", "decisão")
	conferir(r.correto, "correto: %s" % r.explicacao)
	igual(r.excessos, 0, "excessos %s" % [r.excessos_lista])
	igual(p.estado, "parado", "pessoa solta")
	conferir(p.falas > 2, "a pessoa falou")
	await _livre()


func teste_sem_motivo_pesa() -> void:
	var p := _montar()
	_robo.plano = ["calado", "busca", "decidir", "mandado_embora"]
	var r: Dictionary = await Abordagem.abordar(p)
	for t in ["sem_motivo", "sem_verbalizar", "busca_sem_suspeita"]:
		conferir(_tem(r, t), "faltou o excesso " + t)
	conferir(not r.correto, "não pode ser correto")
	conferir(r.excessos is int and r.excessos == r.excessos_lista.size(), "contagem")
	await _livre()


func teste_procurado_detido() -> void:
	var ficha := {"procurado": true, "motivo_procurado": "roubo", "cooperacao": 100.0}
	var p := _montar(ficha)
	var r := {}
	for vez in 4: # procurado pode correr no meio da abordagem: é regra do jogo, então tenta com outro
		if vez > 0:
			p = _pessoa(ficha.merged({"id": 10 + vez}))
		_robo.plano = ["firme", "posicionar", "documento", "motivo", "denuncia", "radio"]
		_robo.depois = ["decidir", "detido", "documento", "radio"]
		p.luta = "rendido"
		r = await Abordagem.abordar(p, {"motivo": "homem rondando a loja", "ocorrencia": {"id": 1}})
		if r.decisao != "fugiu":
			break
		await _livre()
	igual(r.decisao, "detido", "decisão")
	conferir(p.algemado, "algemado")
	igual(_sinais.detido, 1, "npc_detido uma vez")
	igual(r.condutor, p, "resultado aponta o preso")
	await _livre()


func teste_omissao_e_exagero() -> void:
	var p := _montar({"itens": ["porcoes_venda"]})
	_robo.plano = ["firme", "busca", "decidir", "liberado"]
	_robo.depois = ["busca", "decidir", "liberado"]
	p.luta = "rendido"
	var r: Dictionary = await Abordagem.abordar(p, {"motivo": "venda de droga na esquina"})
	if r.decisao == "liberado":
		igual(r.avaliacao, "omissa", "liberar com droga para venda")
		conferir(not r.correto, "omissão não é correta")
	var q := _pessoa({"id": 2})
	_robo.plano = ["firme", "decidir", "detido"]
	r = await Abordagem.abordar(q)
	igual(r.avaliacao, "exagerada", "deter quem nada fez")
	conferir(_tem(r, "detencao_indevida") and _tem(r, "forca_demais"), "excessos da prisão ilegal")
	q = _pessoa({"id": 3})
	_robo.plano = ["firme", "decidir", "autuado"]
	r = await Abordagem.abordar(q)
	igual(r.decisao, "autuado", "autuado")
	conferir(_tem(r, "autuacao_indevida"), "autuação sem infração")
	await _livre()


func teste_fuga_alcancada_e_perdida() -> void:
	var p := _montar({"procurado": true})
	p.resposta = "fugiu"
	_robo.plano = ["firme"]
	_robo.depois = ["decidir", "detido"]
	var longe := func() -> void:
		for i in 400:
			await get_tree().physics_frame
			if is_instance_valid(p) and p.estado == "rendido":
				Jogo.jogador.global_position = p.global_position
				return
	longe.call()
	var r: Dictionary = await Abordagem.abordar(p)
	igual(r.decisao, "detido", "alcançado e detido")
	await _livre()
	var q := _pessoa({"id": 5})
	q.resposta = "some"
	_robo.plano = ["firme"]
	r = await Abordagem.abordar(q)
	igual(r.decisao, "fugiu", "perdido de vista")
	await _livre()


func teste_luta() -> void:
	var p := _montar({"temperamento": "agressivo"})
	p.resposta = "reagiu"
	_robo.plano = ["duro"]
	_robo.depois = ["decidir", "detido"]
	var r: Dictionary = await Abordagem.abordar(p, {"motivo": "briga"})
	igual(r.decisao, "detido", "dominado e detido")
	conferir(r.provas.has("resistência"), "resistência registrada")
	var q := _pessoa({"id": 6})
	q.resposta = "reagiu"
	q.luta = "caido"
	_robo.plano = ["duro"]
	r = await Abordagem.abordar(q)
	igual(r.decisao, "luta", "terminou em confronto")
	await _livre()


func teste_arma_na_mao() -> void:
	var p := _montar({"armado": "revolver"})
	p.resposta = "reagiu"
	_robo.plano = ["firme", "sacar"]
	_robo.depois = ["decidir", "detido"]
	var r: Dictionary = await Abordagem.abordar(p)
	igual(r.decisao, "detido", "armado rendido vai preso")
	conferir(_robo.vistos.has("recuar"), "ofereceu recuar")
	p.ficha["arma_largada"] = "revolver"
	igual(Fatos.pior(Fatos.achados_pessoa(p.ficha)), "crime", "arma largada conta como achado")
	conferir(not p.ficha.get("arma_na_mao", false), "arma não ficou marcada")
	igual(Combate.arma_atual, "pistola", "sacou")
	await _livre()


func teste_jogador_cai() -> void:
	var p := _montar({"temperamento": "agressivo"})
	p.resposta = "reagiu"
	p.luta = "agredindo"
	_robo.plano = ["duro"]
	get_tree().create_timer(0.5).timeout.connect(func() -> void: Eventos.jogador_caiu.emit("luta"))
	var r: Dictionary = await Abordagem.abordar(p)
	igual(r.decisao, "luta", "jogador caído encerra")
	await _livre()


func teste_reabordagem() -> void:
	var p := _montar()
	_robo.plano = ["calmo", "decidir", "liberado"]
	await Abordagem.abordar(p)
	_robo.plano = ["calmo", "decidir", "liberado"]
	var r: Dictionary = await Abordagem.abordar(p)
	conferir(_tem(r, "reabordagem"), "parar de novo pesa")
	var d := Abordagem.exportar()
	Abordagem.novo_jogo()
	Abordagem.importar(JSON.parse_string(JSON.stringify(d)))
	conferir(Abordagem.e_reabordagem("1000", 0), "lembrança sobrevive ao save")
	Relogio.avancar(400)
	conferir(not Abordagem.e_reabordagem("1000", 0), "lembrança expira")


func teste_a_paisana() -> void:
	var p := _montar({}, false)
	for saida in ["observar", "190"]:
		_robo.plano = [saida]
		var r: Dictionary = await Abordagem.abordar(p)
		conferir(r.get("cancelada", false), saida + " não é abordagem")
	igual(_sinais.ini, 0, "sem sinal de abordagem")
	_robo.plano = ["anonimo", "firme", "decidir", "liberado"]
	var r2: Dictionary = await Abordagem.abordar(p)
	conferir(r2.a_paisana and _tem(r2, "nao_identificou"), "não se identificou")
	await _livre()


func teste_partida_acaba_no_meio() -> void:
	var p := _montar()
	Interface.responder_teste = func(_t: String, _x: String, _o: Array) -> int:
		Jogo.estado = Jogo.Estado.FIM
		return 0
	await Abordagem.abordar(p)
	conferir(not Abordagem.em_andamento, "saiu limpo no fim de jogo")
	Jogo.estado = Jogo.Estado.JOGANDO
	Interface.responder_teste = func(_t: String, _x: String, _o: Array) -> int:
		if is_instance_valid(p):
			p.free()
		return 0
	await Abordagem.abordar(p)
	conferir(not Abordagem.em_andamento, "saiu limpo com o alvo removido")
	var q := _pessoa({"id": 9})
	Interface.responder_teste = func(_t: String, _x: String, _o: Array) -> int:
		Abordagem.novo_jogo()
		return 0
	await Abordagem.abordar(q)
	conferir(not Abordagem.em_andamento, "saiu limpo com partida nova")


# --- Veículo ---

func teste_veiculo_regular() -> void:
	_montar()
	var c := _carro({"sinais": ["farol_apagado"]})
	_robo.plano = ["calmo", "motivo", "farol_apagado", "papeis", "documento", "papeis", "doc_carro", "decidir", "liberado"]
	var r: Dictionary = await Abordagem.abordar(c)
	igual(r.decisao, "liberado", "decisão")
	conferir(r.correto, "correto: %s %s" % [r.explicacao, r.excessos_lista])
	conferir(c.liberado, "carro voltou a circular")
	igual(r.veiculo.placa, "BRA2E19", "placa no resultado")
	await _livre()


func teste_veiculo_licenciamento() -> void:
	_montar()
	var c := _carro({"situacao": "licenciamento_vencido", "sinais": ["farol_apagado"]})
	_robo.plano = ["firme", "motivo", "farol_apagado"]
	for vez in 5: # o motorista pode enrolar: insiste, que cada pedido aumenta a chance
		_robo.plano.append_array(["papeis", "doc_carro"])
	_robo.depois = ["decidir", "autuado", "papeis", "doc_carro"]
	var r: Dictionary = await Abordagem.abordar(c)
	igual(r.decisao, "autuado", "autuado")
	conferir(r.medidas.has("recolhido"), "carro recolhido")
	conferir(not c.liberado, "carro recolhido não sai rodando")
	await _livre()


func teste_veiculo_foge() -> void:
	_montar()
	var c := _carro({"situacao": "roubado"})
	c.ordem = "fugiu"
	var r: Dictionary = await Abordagem.abordar(c)
	igual(r.decisao, "fugiu", "fugiu")
	await _livre()


func teste_blitz() -> void:
	_montar()
	var c := _carro({}, {"embriaguez": 0.8})
	_robo.plano = ["calmo", "motivo", "fiscalizacao", "papeis", "documento"]
	_robo.depois = ["papeis", "documento", "decidir", "liberado"]
	var r: Dictionary = await Abordagem.abordar(c, {"blitz": true, "motivo": "Amostragem"})
	conferir(not _tem(r, "sem_motivo"), "blitz justifica a parada")
	conferir(r.observado.has("halito"), "hálito observado")
	conferir(not c.liberado, "quem libera o carro é a blitz")
	await _livre()


func teste_carro_estacionado_roubado() -> void:
	_montar()
	var c := _carro({"situacao": "roubado"})
	c.ficha.erase("condutor")
	c.tem_condutor = false
	_robo.plano = ["placa", "recolher"]
	var r: Dictionary = await Abordagem.abordar(c)
	igual(r.decisao, "autuado", "recolhido")
	conferir(r.correto, "correto")
	await _livre()


func teste_arma_largada_e_recolhida() -> void:
	var c := Conversa.new(_ficha({"armado": "", "arma_largada": "revolver"}), {}, [] as Array[Dictionary], RandomNumberGenerator.new())
	c.conter("arma")
	c.revistar()
	igual(c.achados.filter(func(a: Dictionary) -> bool: return a.nome == "revólver").size(), 1, "arma aparece uma vez no relatório")
	c.excesso_na_luta()
	conferir(c.excessos.any(func(e: Dictionary) -> bool: return e.get("ja_punido", false)), "excesso da luta marcado como já punido")
	igual(c.encerrar("detido").avaliacao, "correta", "deter quem apontou arma")


func teste_natureza_do_crime() -> void:
	igual(Abordagem._natureza({"achados": [{"id": "revolver"}], "provas": ["revólver"]}), "porte ilegal de arma", "arma")
	igual(Abordagem._natureza({"achados": [], "provas": ["mandado de prisão", "resistência"]}), "captura de procurado", "mandado")
	igual(Abordagem._natureza({"achados": [], "provas": []}), "averiguação de pessoa", "sem crime")
