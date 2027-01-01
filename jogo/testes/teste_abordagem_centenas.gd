extends "res://testes/abordagem_comum.gd"
## Trezentas abordagens com menus sorteados, em partes: cada uma cabe com folga no tempo de um teste.


## Luta é rara (3 a 5 em 75): vale ter acontecido em alguma das partes.
static var _lutas := 0


## Centenas de abordagens completas, com menus sorteados: nada pode prender o jogo.
func _sortear(de: int, ate_i: int) -> void:
	_montar().queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99 + de
	Interface.responder_teste = func(_t: String, _x: String, o: Array) -> int:
		if rng.randf() < 0.03:
			return -1
		var livres := range(o.size()).filter(func(i: int) -> bool: return o[i].get("bloqueada", "") == "")
		return livres[rng.randi() % livres.size()]
	var conta := {}
	var inicio := Time.get_ticks_msec()
	for i in range(de, ate_i):
		Vida.estresse = rng.randf_range(0, 100)
		Vida.saude = 100.0
		Jogo.jogador.fardado = rng.randf() < 0.9
		var f := {"id": 5000 + i, "temperamento": TEMPERAMENTOS[i % 5], "cooperacao": rng.randf_range(10, 95),
			"procurado": rng.randf() < 0.3, "armado": ["", "", "", "faca", "revolver"][rng.randi() % 5], "genero": ["m", "f"][rng.randi() % 2],
			"documento": ["", "1"][rng.randi() % 2], "embriaguez": maxf(0.0, rng.randf_range(-1, 1)), "sinais": ["mao_cintura"] if rng.randf() < 0.5 else []}
		var alvo: Node3D
		if i % 3 == 0:
			alvo = _carro({"situacao": ["regular", "roubado", "licenciamento_vencido"][rng.randi() % 3], "adulterado": rng.randf() < 0.3,
				"itens": ["objeto_furtado"] if rng.randf() < 0.3 else []}, f)
		else:
			alvo = _pessoa(f)
			alvo.resposta = ["obedeceu", "obedeceu", "obedeceu", "ignorou", "fugiu", "reagiu", "some"][rng.randi() % 7]
			alvo.luta = ["rendido", "caido", "fugindo"][rng.randi() % 3]
		var r: Dictionary = await Abordagem.abordar(alvo, {"blitz": true} if i % 6 == 0 else {})
		conferir(r.decisao in ["liberado", "detido", "autuado", "fugiu", "luta"], "decisão fora do contrato: " + str(r.decisao))
		conferir(not Abordagem.em_andamento and Jogo.controle_livre(), "preso na abordagem %d" % i)
		var chave: String = "cancelada" if r.get("cancelada", false) else str(r.decisao)
		conta[chave] = conta.get(chave, 0) + 1
		# Detido fora de ocorrência abre uma condução ao DP; aqui só interessa a abordagem.
		await get_tree().process_frame
		Ocorrencias.novo_jogo()
		if is_instance_valid(alvo):
			if alvo is CarroFalso and is_instance_valid(alvo.motorista):
				alvo.motorista.queue_free()
			alvo.queue_free()
	print("  desfechos: %s em %.0f s" % [conta, (Time.get_ticks_msec() - inicio) / 1000.0])
	_lutas += conta.get("luta", 0)
	for d in ["liberado", "detido", "autuado", "fugiu"]:
		conferir(conta.get(d, 0) > 0, "nunca aconteceu: " + d)
	igual(_sinais.ini, _sinais.fim, "sinais em par")


func teste_sorteadas_1_a_75() -> void:
	await _sortear(0, 75)


func teste_sorteadas_76_a_150() -> void:
	await _sortear(75, 150)


func teste_sorteadas_151_a_225() -> void:
	await _sortear(150, 225)


func teste_sorteadas_226_a_300() -> void:
	await _sortear(225, 300)
	conferir(_lutas > 0, "nunca aconteceu: luta")
