extends "res://testes/abordagem_comum.gd"
## Abordagem na partida de verdade, com Populacao e Veiculos.


# --- Com pessoas e carros de verdade ---

func _na_rua() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Mundo.calcada_perto(Vector3(-60, 0, 30)) + Vector3.UP * 0.1))
	Jogo.jogador.vestir(true)
	Abordagem.ritmo = 0.2
	if "automatico" in Copom:
		Copom.automatico = true
	_robo = Robo.new()
	Interface.responder_teste = _robo.responder
	Eventos.abordagem_iniciada.connect(_ini)
	Eventos.abordagem_encerrada.connect(_fim)
	Eventos.npc_detido.connect(_detido)
	await quadros(10)


func teste_real_pessoa() -> void:
	await _na_rua()
	for caso in [["liberado", false], ["detido", true]]:
		var p: Node3D = Populacao.criar(_ficha({"id": 77, "reacao_forcada": "obedeceu", "cooperacao": 100.0, "procurado": caso[1],
			"motivo_procurado": "roubo", "sinais": ["escondeu_objeto", "apertou_passo"]}), Jogo.jogador.global_position + Vector3(0, 0, 6), "teste")
		conferir(p != null, "criou pessoa")
		if p == null:
			return
		await quadros(5)
		_robo.plano = ["calmo", "posicionar", "motivo", "escondeu_objeto"]
		_robo.depois = ["documento", "radio", "decidir", caso[0], "largar"]
		var r: Dictionary = await Abordagem.abordar(p, {"motivo": "furto na loja", "ocorrencia": {"id": 1}})
		conferir(r.decisao in [caso[0], "fugiu", "luta"], "desfecho %s" % r.decisao)
		if r.decisao == "detido":
			conferir(p.algemado, "algemado de verdade")
		await _livre()
		if is_instance_valid(p):
			p.queue_free()
		await quadros(3)


func teste_real_fuga() -> void:
	await _na_rua()
	var p: Node3D = Populacao.criar(_ficha({"id": 78, "reacao_forcada": "fugiu", "procurado": true}), Jogo.jogador.global_position + Vector3(2, 0, 0), "teste")
	await quadros(5)
	_robo.plano = ["firme"]
	_robo.depois = ["decidir", "detido"]
	var r: Dictionary = await Abordagem.abordar(p, {"motivo": "roubo", "ocorrencia": {"id": 1}})
	igual(r.decisao, "fugiu", "ninguém correu atrás")
	await _livre()


func teste_real_veiculo() -> void:
	await _na_rua()
	var j: Vector3 = Jogo.jogador.global_position
	var c: Node3D = Veiculos.criar("sedan", Transform3D(Basis.IDENTITY, j + Vector3(3.5, 0.3, 0)), {"placa": "RIO2A18", "modelo": "sedan", "cor": "prata",
		"ano": 2018, "situacao": "licenciamento_vencido", "resposta": "obedeceu", "condutor": _ficha({"id": 90, "cooperacao": 100.0, "cnh": true})})
	conferir(c != null, "criou o carro")
	if c == null:
		return
	if "tem_condutor" in c:
		c.tem_condutor = true
	await quadros(30)
	# Mesmo quem coopera se recusa a descer uma vez em cinquenta: pede de novo.
	_robo.plano = ["calmo", "motivo", "rotina", "papeis", "doc_carro", "descer", "descer", "descer"]
	_robo.depois = ["decidir", "autuado"]
	var r: Dictionary = await Abordagem.abordar(c)
	conferir(r.decisao in ["autuado", "liberado"], "desfecho %s" % r.decisao)
	conferir(r.desembarcou, "condutor desceu de verdade")
	await _livre()


func teste_real_detido_na_ronda_vai_ao_dp() -> void:
	await _na_rua()
	Ocorrencias.novo_jogo()
	var p: Node3D = Populacao.criar(_ficha({"id": 79, "reacao_forcada": "obedeceu", "cooperacao": 100.0, "itens": ["objeto_furtado"],
		"sinais": ["escondeu_objeto", "rondando_veiculos"]}), Jogo.jogador.global_position + Vector3(2, 0, 0), "")
	await quadros(5)
	_robo.plano = ["calmo", "motivo", "rondando_veiculos"]
	_robo.depois = ["posicionar", "busca", "decidir", "detido", "largar"]
	var r: Dictionary = await Abordagem.abordar(p)
	if r.decisao == "detido":
		conferir(await ate(func() -> bool: return Ocorrencias.ativa.get("tipo", "") == "conducao", 3.0), "a condução ao DP começou")
		igual(Ocorrencias.ativa.get("natureza", ""), "receptação", "natureza")
	else:
		conferir(r.decisao in ["fugiu", "luta"], "desfecho %s" % r.decisao)
