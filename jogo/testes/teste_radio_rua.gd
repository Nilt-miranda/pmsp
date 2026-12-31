extends "res://testes/caso.gd"
## Rua viva no rádio: comunicar o que se encontrou e o aviso da câmera, nos dois modos, com limpeza.


func _init() -> void:
	limite_segundos = 60.0


func _servico(completo: bool = false) -> void:
	await iniciar_partida()
	Relogio.reiniciar(10, 0)
	Relogio.correndo = false
	Mundo.sair_interior()
	Quartel.em_servico = true
	Quartel.turno_atual = {"inicio": 0, "fim": 1 << 30, "posto": "patrulha", "viatura": "M-57210"}
	Eventos.servico_iniciado.emit(Quartel.turno_atual)
	Copom.automatico = false
	Copom.experiencia = 0
	Ocorrencias._proxima = 1 << 30
	Interface.prefs.valores.radio_completo = completo
	Interface.respostas_teste.clear()
	await quadros(5)


func _oc(origem: String = "flagrante") -> Dictionary:
	return {"id": 901, "tipo": "roubo_pedestre", "natureza": "roubo a pedestre", "pos": Vector3(60, 0, 60), "endereco": "Rua A, nº 10",
		"bairro": "centro", "prioridade": 3, "estado": "no_local", "dados": {"origem": origem}}


func _ficha() -> Dictionary:
	Veiculos.registro["ABC1D23"] = {"placa": "ABC1D23", "modelo": "sedan", "cor": "prata", "ano": 2019, "situacao": "roubado"}
	return Veiculos.registro["ABC1D23"]


func _q() -> void:
	for apertada in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_Q
		e.pressed = apertada
		Input.parse_input_event(e)
		await quadros(2)


func _chamar(f: Callable) -> Array:
	var saida := []
	(func() -> void: saida.append(await f.call())).call()
	return saida


func teste_comunicar_e_um_toque() -> void:
	await _servico()
	var oc := _oc()
	var saida := _chamar(Copom.comunicar.bind(oc))
	await quadros(3)
	conferir(Copom._tira_comunicar.visible, "convite na tela")
	var chamado := _chamar(Copom._pegar_canal.bind(0.1, true))
	await quadros(12)
	igual(chamado, [false], "COPOM não despacha por cima do convite")
	conferir(not Copom.radio_aberto(), "rádio guardado: 1, 2 e 3 seguem sendo das armas")
	await _q()
	conferir(not Copom._tira_comunicar.visible, "convite some")
	conferir(await ate(func() -> bool: return not saida.is_empty(), 10.0), "terminou")
	igual(saida, [true], "comunicou")
	conferir(oc.dados.get("comunicada", false), "marcada")
	igual(Copom.historico.size(), 2, "uma fala e uma resposta")
	conferir(Copom.historico[0].texto.contains("Rua A, nº 10") and Copom.historico[0].texto.contains("Flagrante"), Copom.historico[0].texto)
	igual(Copom.nota, 100, "sem desconto")
	conferir(not Copom.em_conversa(), "canal livre")
	conferir(await Copom.comunicar(oc), "comunicar de novo não repete")
	igual(Copom.historico.size(), 2, "sem fala repetida")


func teste_ignorar_nao_custa_e_fica_no_menu() -> void:
	await _servico()
	var oc := _oc()
	Ocorrencias.ativa = oc
	Engine.time_scale = 12.0
	var foi: bool = await Copom.comunicar(oc)
	Engine.time_scale = 1.0
	conferir(not foi, "não comunicou")
	conferir(not Copom._tira_comunicar.visible, "convite sumiu")
	igual(Copom.nota, 100, "sem desconto")
	igual(Copom.contatos, 0, "não conta como contato")
	Copom.abrir_radio()
	conferir(await ate(func() -> bool: return Copom._radio._perguntando, 5.0), "menu")
	igual(Copom._radio._opcoes[0], "Comunicar o que encontrei", "primeira linha do menu")
	Copom._radio._escolher(0)
	conferir(await ate(func() -> bool: return oc.dados.get("comunicada", false) and not Copom.em_conversa(), 15.0), "comunicada pelo menu")
	conferir(not Copom.radio_aberto() and not Copom._tira_comunicar.visible, "sem pedir o segundo toque")
	Ocorrencias.ativa = {}


func teste_copom_nao_adivinha() -> void:
	await _servico()
	var oc := _oc()
	Ocorrencias.ativa = oc
	Eventos.ocorrencia_aceita.emit(oc)
	Copom._ao_chegar_ocorrencia(oc)
	igual(Copom.historico.size(), 0, "sem chegada anunciada")
	Copom._ao_encerrar_ocorrencia(oc, {})
	conferir(not Copom._encerrada_pendente, "nada a encerrar com quem não sabia")
	igual(Copom.nota, 100, "sem desconto")
	Ocorrencias.ativa = {}


func teste_comunicar_repassa_quando_nao_e_dele() -> void:
	await _servico()
	var oc := _oc("denuncia")
	oc.dados.repassar = true
	conferir(await Copom.comunicar(oc, true), "direto, sem convite")
	var fim: String = Copom.historico[-1].texto
	conferir(fim.contains("assume") or fim.contains("Mando"), "outra viatura: " + fim)


func teste_comunicar_no_completo() -> void:
	await _servico(true)
	Interface.respostas_teste.assign([0, 0])
	conferir(await Copom.comunicar(_oc()), "chamada e fala certas")
	igual(Copom.nota, 100, "sem desconto")
	Interface.respostas_teste.assign([1])
	var oc := _oc()
	conferir(await Copom.comunicar(oc), "fala errada ainda comunica")
	igual(Copom.nota, 95, "código errado desconta")
	igual(oc.dados.nota_radio, 85, "pesa na ocorrência")


func teste_camera_aceita_e_consulta() -> void:
	await _servico()
	var saida := _chamar(Copom.avisar_camera.bind(_ficha(), "Rua Taquari", "norte"))
	conferir(await ate(func() -> bool: return Copom._radio._perguntando, 10.0), "pergunta")
	igual(Copom.historico.size(), 1, "um aviso só")
	igual(Copom._radio._opcoes, ["Vou procurar", "Agora não dá"], "duas opções claras")
	Copom._radio._escolher(0)
	conferir(await ate(func() -> bool: return not saida.is_empty(), 15.0), "terminou")
	igual(saida, [true], "vai procurar")
	conferir(Copom._tira_camera.visible, "placa na tela")
	igual(Copom._tira_camera._titulo.text, "ABC 1D23", "placa legível")
	var r: Dictionary = await Copom.consultar_placa("ABC1D23")
	conferir(r.camera, "consulta reconhece")
	conferir(Copom.historico[-1].texto.contains("câmera"), Copom.historico[-1].texto)
	conferir(not Veiculos.registro["ABC1D23"].has("camera"), "não suja o registro")
	Veiculos.registro["ABC1D23"].situacao = "regular"
	Relogio.avancar(1)
	conferir(not Copom._tira_camera.visible, "recuperado: some")
	conferir(not Copom._resultado_placa("ABC1D23").camera, "e a consulta volta ao normal")


func teste_camera_recusar_ou_ignorar_nao_custa() -> void:
	await _servico()
	var saida := _chamar(Copom.avisar_camera.bind(_ficha(), "Rua Taquari", "norte"))
	conferir(await ate(func() -> bool: return Copom._radio._perguntando, 10.0), "pergunta")
	Copom._radio._escolher(1)
	conferir(await ate(func() -> bool: return not saida.is_empty(), 15.0), "terminou")
	igual(saida, [false], "recusou")
	Engine.time_scale = 12.0
	var foi: bool = await Copom.avisar_camera(_ficha(), "Rua Taquari", "norte")
	Engine.time_scale = 1.0
	conferir(not foi, "sem resposta")
	igual(Copom.nota, 100, "sem desconto")
	igual(Copom.recusadas + Copom.perdidas, 0, "não conta como chamado perdido")
	conferir(not Copom._tira_camera.visible, "sem placa na tela")


func teste_fim_da_busca_tira_a_placa() -> void:
	await _servico()
	Copom._ligar_camera(_ficha(), "Rua Taquari", "norte")
	Copom._ao_terminar_rua({"tipo": "denuncia"}, "cancelado")
	conferir(Copom._tira_camera.visible, "outro acontecimento não mexe")
	Copom._ao_terminar_rua({"tipo": "camera"}, "perdido")
	conferir(not Copom._tira_camera.visible, "câmera terminou: some")


func teste_flagrante_que_acabou_tira_o_convite() -> void:
	await _servico()
	var saida := _chamar(Copom.comunicar.bind(_oc()))
	await quadros(3)
	Ocorrencias.rua.terminou.emit({"tipo": "flagrante"}, "resolvido")
	await quadros(3)
	igual(saida, [false], "soltou")
	conferir(not Copom._tira_comunicar.visible, "convite sumiu")


## De ponta a ponta com o gerador de verdade: flagrante à vista, um toque em Q, vira ocorrência do jogador.
func teste_flagrante_real_com_um_toque() -> void:
	await _servico()
	conferir(Ocorrencias.rua.forcar("flagrante", {"ja": true}), "começou um flagrante")
	conferir(await ate(func() -> bool: return Copom._tira_comunicar.visible, 25.0), "convite na tela")
	await _q()
	conferir(await ate(func() -> bool: return not Ocorrencias.ativa.is_empty(), 10.0), "virou ocorrência dele")
	conferir(Ocorrencias.ativa.get("dados", {}).get("comunicada", false), "o COPOM sabe")
	conferir(Copom.historico.any(func(h: Dictionary) -> bool: return h.texto.contains("Ocorrência aberta") or h.texto.contains("Aberta às")), "COPOM abriu")
	Ocorrencias.abandonar()


func teste_camera_no_completo() -> void:
	await _servico(true)
	Interface.respostas_teste.assign([0])
	conferir(await Copom.avisar_camera(_ficha(), "Rua Taquari", "norte"), "aceitou")
	igual(Copom.nota, 100, "sem desconto")
	Copom.encerrar_camera()
	Interface.respostas_teste.assign([3])
	conferir(not await Copom.avisar_camera(_ficha(), "Rua Taquari", "norte"), "recusou")
	igual(Copom.nota, 100, "recusar não custa")


func teste_automatico_e_limpeza() -> void:
	await _servico()
	Copom.automatico = true
	var oc := _oc()
	conferir(await Copom.comunicar(oc) and oc.dados.comunicada, "comunicar automático")
	conferir(await Copom.avisar_camera(_ficha(), "Rua Taquari", "norte"), "câmera automática")
	Copom.automatico = false
	conferir(Copom._tira_camera.visible, "placa na tela")
	Relogio.minutos += 61
	Copom._conferir_camera(0)
	conferir(not Copom._tira_camera.visible, "vence sozinha")
	Copom._ligar_camera(_ficha(), "Rua Taquari", "norte")
	var saida := _chamar(Copom.comunicar.bind(_oc()))
	await quadros(3)
	Eventos.servico_encerrado.emit({})
	await quadros(3)
	igual(saida, [false], "fim de turno solta quem espera")
	conferir(not Copom._tira_camera.visible and not Copom._tira_comunicar.visible, "nada na tela")
	Quartel.em_servico = false
	conferir(not await Copom.comunicar(_oc()), "de folga não comunica")
	conferir(not await Copom.avisar_camera(_ficha(), "Rua Taquari", "norte"), "de folga não recebe câmera")
