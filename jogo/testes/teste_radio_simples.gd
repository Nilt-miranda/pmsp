extends "res://testes/caso.gd"
## Rádio como o jogador vê: no modo simples ele só decide, sem prova de código Q; no completo volta a escolha.


func _servico() -> void:
	await iniciar_partida()
	Quartel.em_servico = true
	Quartel.turno_atual = {"inicio": 0, "fim": 1 << 30, "posto": "patrulha", "viatura": "M-57210"}
	Mundo.sair_interior()
	Copom.automatico = false
	Interface.prefs.valores.radio_completo = false
	Interface.respostas_teste.clear()
	await quadros(5)


func _ate(cond: Callable, segundos: float) -> bool:
	var fim := Time.get_ticks_msec() + segundos * 1000.0
	while Time.get_ticks_msec() < fim:
		if cond.call():
			return true
		await quadros(1)
	return false


func _oc() -> Dictionary:
	return {"id": 1, "tipo": "roubo", "natureza": "roubo a pedestre", "pos": Vector3(60, 0, 60), "prioridade": 2, "endereco": "Rua A", "bairro": "centro",
		"dados": {"despacho": "Levaram o celular"}}


func teste_despacho_e_so_aceitar_ou_recusar() -> void:
	await _servico()
	var saida := []
	(func() -> void: saida.append(await Copom.despachar(_oc()))).call()
	conferir(await _ate(func(): return Copom._radio._perguntando, 25.0), "chegou a pergunta")
	igual(Copom._radio._opcoes.size(), 2, "só aceitar ou recusar")
	conferir(str(Copom._radio._opcoes[0]).begins_with("QSL"), "a fala certa vem pronta")
	Copom._radio._escolher(0)
	conferir(await _ate(func(): return not saida.is_empty(), 20.0), "terminou")
	igual(saida, [true], "aceitou")
	igual(Copom.nota, 100, "sem desconto")


func teste_menu_sem_prova() -> void:
	await _servico()
	Copom.abrir_radio()
	conferir(await _ate(func(): return Copom._radio._perguntando, 5.0), "menu")
	igual(Copom._radio._opcoes.size(), 4, "situação, apoio, placa e QTH")
	Copom._radio._escolher(0)
	await quadros(20)
	conferir(await _ate(func(): return Copom._radio._perguntando, 25.0), "voltou ao menu sozinho")
	igual(Copom.nota, 100, "sem desconto por esquecer o QAP")
	Copom._radio.cancelar()
	conferir(await _ate(func(): return not Copom.radio_aberto(), 8.0), "guardou")
	igual(Copom.nota, 100, "sem desconto por guardar")


func teste_modo_completo_continua() -> void:
	await _servico()
	Interface.prefs.valores.radio_completo = true
	Copom.abrir_radio()
	conferir(await _ate(func(): return Copom._radio._perguntando, 5.0), "menu")
	igual(Copom._radio._opcoes.size(), 5, "com chamar o COPOM")
	Copom._interromper()
	Interface.prefs.valores.radio_completo = false
