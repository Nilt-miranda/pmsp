extends "res://testes/caso.gd"


func _opcoes(n: int) -> Array:
	var l := []
	for i in n:
		l.append({"texto": "Opção %d" % (i + 1)})
	return l


func _tecla(codigo: Key) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = codigo
		e.keycode = codigo
		e.pressed = p
		Input.parse_input_event(e)
		await get_tree().process_frame


func teste_respostas_automaticas() -> void:
	Interface.respostas_teste = [2, 0]
	igual(await Interface.escolher("t", "", _opcoes(3)), 2, "fila")
	igual(await Interface.escolher("t", "", _opcoes(3)), 0, "fila 2")
	Interface.responder_teste = func(_t: String, _x: String, o: Array) -> int: return o.size() - 1
	igual(await Interface.escolher("t", "", _opcoes(4)), 3, "por função")
	Interface.responder_teste = Callable()


func teste_escolha_por_tecla_e_cancelar() -> void:
	await iniciar_partida()
	var r := [-9]
	var perguntar := func(op: Array, seg: float, canc: bool): r[0] = await Interface.escolher("Pergunta", "Texto", op, seg, canc)
	var op := _opcoes(3)
	op[0].bloqueada = "Motivo"
	perguntar.call(op, 0.0, false)
	conferir(not Jogo.controle_livre(), "trava o jogador")
	await get_tree().create_timer(0.3).timeout
	await _tecla(KEY_1)
	igual(r[0], -9, "bloqueada não responde")
	await _tecla(KEY_3)
	igual(r[0], 2, "tecla 3")
	conferir(Jogo.controle_livre(), "destrava")
	perguntar.call(op, 0.4, false)
	await get_tree().create_timer(0.7).timeout
	igual(r[0], -1, "tempo esgotado")
	r[0] = -9
	perguntar.call(op, 0.0, false)
	Interface.cancelar_escolha()
	igual(r[0], -1, "cancelar_escolha")
	# duas perguntas ao mesmo tempo: a segunda espera a primeira
	var ordem := []
	var f := func(nome: String): ordem.append([nome, await Interface.escolher(nome, "", _opcoes(2))])
	f.call("a")
	f.call("b")
	await get_tree().create_timer(0.3).timeout
	await _tecla(KEY_1)
	await get_tree().create_timer(0.3).timeout
	await _tecla(KEY_2)
	igual(ordem, [["a", 0], ["b", 1]], "fila de perguntas")
