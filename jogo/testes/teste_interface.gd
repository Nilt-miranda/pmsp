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


func teste_esc_pausa_e_volta() -> void:
	await iniciar_partida()
	await _tecla(KEY_ESCAPE)
	igual(Jogo.estado, Jogo.Estado.PAUSADO, "Esc pausa")
	conferir(get_tree().paused, "árvore parada")
	conferir(Interface.painel_aberto(), "pausa conta como tela aberta")
	Interface._tela._opcoes()
	await _tecla(KEY_ESCAPE)
	igual(Jogo.estado, Jogo.Estado.PAUSADO, "Esc volta uma página antes de despausar")
	await _tecla(KEY_ESCAPE)
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "Esc despausa")
	conferir(not get_tree().paused and Jogo.controle_livre(), "jogo solto")


func teste_atalhos_um_painel_por_vez() -> void:
	await iniciar_partida()
	await _tecla(KEY_M)
	igual(Interface._painel_id, "mapa", "M abre o mapa")
	conferir(not Jogo.controle_livre(), "mapa trava")
	await _tecla(KEY_TAB)
	igual(Interface._painel_id, "ficha", "Tab troca para a ficha")
	await _tecla(KEY_T)
	igual(Interface._painel_id, "celular", "T troca para o celular")
	await _tecla(KEY_T)
	conferir(not Interface.painel_aberto() and Jogo.controle_livre(), "T de novo guarda")
	var alheio := Control.new()
	Interface.abrir_painel(alheio)
	await _tecla(KEY_M)
	conferir(is_instance_valid(alheio) and Interface._painel == alheio, "atalho não derruba painel de outro sistema")
	await _tecla(KEY_ESCAPE)
	conferir(not Interface.painel_aberto(), "Esc fecha painel")


func teste_celular_e_ficha_abrem_tudo_que_foi_registrado() -> void:
	await iniciar_partida()
	Interface.abrir_proprio("celular")
	for id: String in Interface.apps():
		Interface._painel._abrir(id)
		await quadros(2)
	Interface.abrir_proprio("ficha")
	for id: String in Interface.abas_ficha():
		Interface._painel._mostrar(id)
		await quadros(2)
	Interface.fechar_painel()


func teste_salvar_bloqueado_e_vagas() -> void:
	await iniciar_partida()
	igual(Interface.motivo_sem_salvar(), "", "livre")
	Interface.registrar_bloqueio_salvar("teste", func() -> String: return "Motivo de teste.")
	Interface.pausar()
	conferir(Interface._tela.find_child("salvar", true, false).disabled, "botão salvar desligado")
	Interface.despausar()
	Interface.registrar_bloqueio_salvar("teste", func() -> String: return "")
	Jogo.travar("luta")
	Interface.pausar()
	conferir(Interface._tela.find_child("salvar", true, false).disabled, "não salva com o jogador preso por outro sistema")
	Interface.despausar()
	Jogo.destravar("luta")
	Relogio.avancar(60)
	var minutos: int = Relogio.minutos
	Interface.pausar()
	Interface._tela._gravar(2)
	Interface.despausar()
	igual(Interface.vaga_mais_nova(), 2, "vaga mais nova")
	Relogio.avancar(300)
	await Interface.carregar_vaga(2)
	conferir(absi(Relogio.minutos - minutos) <= 2, "voltou no relógio salvo")
	igual(Jogo.estado, Jogo.Estado.JOGANDO, "jogando")
	DirAccess.remove_absolute(Salvamento.caminho(2))


func teste_opcoes_gravam() -> void:
	Interface.definir_opcao("sensibilidade", 1.7)
	Interface.definir_opcao("vol_radio", 0.3)
	conferir(absf(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Radio")) - 0.3) < 0.01, "volume do rádio aplicado")
	var outra := Interface.Preferencias.new()
	outra.ler()
	igual(outra.valores.sensibilidade, 1.7, "gravou")
	Interface.definir_opcao("tempo", 0)
	igual(Relogio.escala, 15.0, "duração do dia")
	Interface.definir_opcao("tempo", 1)
	for q in [0, 2, 1]:
		Interface.definir_opcao("qualidade", q)


func teste_avisos_em_fila_sem_repetir() -> void:
	await iniciar_partida()
	Interface._hud.limpar()
	for i in 6:
		Interface.notificar("Aviso %d" % i)
		Interface.notificar("Aviso %d" % i)
	await quadros(3)
	igual(Interface._hud.avisos_visiveis(), 4, "no máximo 4 na tela")
	igual(Interface._hud._fila.size(), 2, "dois esperando")


func teste_fim_de_jogo_e_menu() -> void:
	await iniciar_partida()
	var r := [-9]
	var f := func(): r[0] = await Interface.escolher("a", "", _opcoes(2))
	f.call()
	Jogo.terminar("Motivo.")
	await quadros(3)
	igual(r[0], -1, "pergunta aberta devolve -1 no fim de jogo")
	conferir(Interface._tela != null, "tela de fim")
	igual(await Interface.escolher("a", "", _opcoes(2)), -1, "não pergunta depois do fim")
	await Interface.sair_para_menu()
	igual(Jogo.estado, Jogo.Estado.MENU, "menu")
	Interface._tela._novo()
	Interface._tela._digitou("jô 9 silva")
	igual(Interface._tela._nome.text, "JÔ  SILVA", "só letras, em maiúsculas")
	Interface._tela._nome.text = "LIMA"
	await Interface.comecar_jogo("LIMA")
	igual(Jogo.nome_guerra, "LIMA", "nome")
	conferir(Interface._tela == null and Jogo.estado == Jogo.Estado.JOGANDO, "partida")
