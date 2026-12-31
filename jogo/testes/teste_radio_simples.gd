extends "res://testes/caso.gd"
## Rádio como o jogador vê: no modo simples ele só decide, sem prova de código Q; no completo volta a escolha.


func _servico() -> void:
	await iniciar_partida()
	Quartel.em_servico = true
	Quartel.turno_atual = {"inicio": 0, "fim": 1 << 30, "posto": "patrulha", "viatura": "M-57210"}
	Mundo.sair_interior()
	Copom.automatico = false
	Ocorrencias._proxima = 1 << 30 # nenhuma ocorrência sorteada no meio do teste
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
	igual(Copom._radio._opcoes[0], "Aceitar a ocorrência", "em português simples")
	igual(Copom.historico.size(), 2, "só o despacho e o detalhe antes da pergunta")
	conferir(Copom._radio._cola.is_empty(), "sem cola de códigos")
	_cabe("despacho")
	Copom._radio._escolher(0)
	conferir(await _ate(func(): return not saida.is_empty(), 20.0), "terminou")
	igual(saida, [true], "aceitou")
	conferir(Copom.historico.any(func(h: Dictionary) -> bool: return h.quem == Copom.vtr() and h.texto.begins_with("QSL")), "o policial falou certo")
	igual(Copom.nota, 100, "sem desconto")


func teste_menu_sem_prova() -> void:
	await _servico()
	Copom.abrir_radio()
	conferir(await _ate(func(): return Copom._radio._perguntando, 5.0), "menu")
	igual(Copom._radio._opcoes.size(), 4, "situação, apoio, placa e QTH")
	_cabe("menu")
	Copom._radio._escolher(0)
	conferir(await _ate(func(): return not Copom.radio_aberto(), 20.0), "guardou sozinho depois do assunto")
	igual(Copom.historico.size(), 2, "uma fala e uma resposta")
	igual(Copom.nota, 100, "sem desconto por esquecer o QAP")


func teste_guardar_sem_falar() -> void:
	await _servico()
	Copom.abrir_radio()
	conferir(await _ate(func(): return Copom._radio._perguntando, 5.0), "menu")
	Copom.historico.append({"hora": "10:00", "quem": "COPOM", "texto": "Fala antiga, já lida, que não pode segurar a tela aberta de novo."})
	Copom._radio._tempo_fala = 60.0
	Copom._radio.cancelar()
	conferir(await _ate(func(): return not Copom.radio_aberto(), 0.5), "guardou na hora")
	igual(Copom.nota, 100, "sem desconto por guardar")
	igual(Copom.contatos, 0, "não conta como contato")


func teste_apoio_em_uma_fala() -> void:
	await _servico()
	Copom.abrir_radio()
	conferir(await _ate(func(): return Copom._radio._perguntando, 5.0), "menu")
	Copom._radio._escolher(1)
	conferir(await _ate(func(): return Copom._radio._perguntando and Copom._radio._cabecalho == "Motivo do apoio", 5.0), "motivo")
	_cabe("motivo do apoio")
	Copom._radio._escolher(0)
	conferir(await _ate(func(): return not Copom.radio_aberto(), 20.0), "guardou")
	igual(Copom.historico.size(), 2, "pedido e resposta")
	conferir(Copom.historico[0].texto.contains(Copom.qth_atual().endereco.get_slice(",", 0)), "o pedido já leva o endereço %s: %s (jogador em %s)" % [Copom.qth_atual().endereco, Copom.historico[0].texto, Copom.posicao_jogador()])
	igual(Copom.apoio.pedidos.size(), 1, "apoio pedido")
	igual(Copom.nota, 100, "sem desconto")


func teste_placa_em_uma_fala() -> void:
	await _servico()
	Veiculos.registro["ABC1D23"] = {"placa": "ABC1D23", "modelo": "hatch", "cor": "prata", "ano": 2019, "situacao": "roubado"}
	var r: Dictionary = await Copom.consultar_placa("ABC1D23")
	igual(r.get("situacao"), "roubado", "resultado certo")
	igual(Copom.historico.size(), 2, "consulta e resultado")
	conferir(Copom.historico[0].texto.contains(Copom.fonetico("ABC1D23")), "placa no fonético")
	igual(Copom.nota, 100, "sem desconto")


func teste_dirigindo_so_o_visor() -> void:
	await _servico()
	var v: Node3D = Veiculos.criar("viatura_duster", Jogo.jogador.global_transform.translated(Vector3(6, 0, 0)))
	conferir(v.entrar(Jogo.jogador, "motorista"), "ao volante")
	Copom.abrir_radio()
	conferir(await _ate(func(): return Copom._radio._perguntando, 5.0), "menu")
	conferir(not Copom._radio._mostra_ht(), "sem HT na frente da rua")
	_cabe("dirigindo")
	Copom._interromper()
	v.sair(Jogo.jogador)


## Só a faixa direita, abaixo dos avisos e longe do minimapa e das falas.
func _cabe(onde: String) -> void:
	var radio: CanvasLayer = Copom._radio
	radio._talao = radio._altura_talao() + radio.VAO
	radio._subida = 1.0
	var a: Rect2 = radio.area()
	var tela: Vector2 = radio._quadro.size
	conferir(a.position.x >= tela.x - 480.0 and a.end.x <= tela.x, "%s: na faixa direita (%s)" % [onde, a])
	conferir(a.position.y >= radio.TETO and a.end.y <= tela.y, "%s: abaixo dos avisos (%s em %s)" % [onde, a, tela])


func teste_modo_completo_continua() -> void:
	await _servico()
	Interface.prefs.valores.radio_completo = true
	Copom.abrir_radio()
	conferir(await _ate(func(): return Copom._radio._perguntando, 5.0), "menu")
	igual(Copom._radio._opcoes.size(), 5, "com chamar o COPOM")
	Copom._interromper()
	Interface.prefs.valores.radio_completo = false
