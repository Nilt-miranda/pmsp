extends "res://testes/caso.gd"


func teste_relogio() -> void:
	Relogio.reiniciar(23, 0)
	var horas := []
	var f := func(h): horas.append(h)
	Relogio.hora_passou.connect(f)
	Relogio.avancar(120)
	Relogio.hora_passou.disconnect(f)
	igual(horas, [0, 1], "horas emitidas na virada")
	igual(Relogio.dia(), 1, "dia")
	igual(Relogio.texto_hora(), "01:00", "texto")


func teste_partida_e_interior() -> void:
	await iniciar_partida()
	igual(Mundo.interior_atual, "casa", "começa em casa")
	Mundo.sair_interior()
	await quadros(30)
	conferir(Jogo.jogador.global_position.distance_to(Dados.vetor(Dados.lugar("casa").porta)) < 3.0, "saiu na porta")
	conferir(Jogo.jogador.global_position.y > -0.5, "não caiu do mundo")


func teste_salvar_carregar() -> void:
	await iniciar_partida()
	Mundo.sair_interior()
	Vida.dinheiro = 123.0
	Relogio.avancar(75)
	var minutos: int = Relogio.minutos
	conferir(Salvamento.salvar(9), "salvou")
	Vida.dinheiro = 1.0
	Relogio.avancar(500)
	conferir(await Jogo.carregar_jogo(9), "carregou")
	igual(Vida.dinheiro, 123.0, "dinheiro")
	conferir(absi(Relogio.minutos - minutos) <= 1, "relógio")
	igual(Mundo.interior_atual, "", "na rua")
	DirAccess.remove_absolute(Salvamento.caminho(9))


func teste_capturar_e_restaurar() -> void:
	await iniciar_partida()
	Vida.dinheiro = 200.0
	var foto: Dictionary = Salvamento.capturar()
	for estado in ["jogando", "pausado", "fim"]:
		Vida.dinheiro = 5.0
		Relogio.avancar(90)
		if estado == "pausado":
			Jogo.pausar(true)
		elif estado == "fim":
			Jogo.terminar("teste")
		conferir(await Jogo.restaurar(foto), "restaurou de " + estado)
		igual(Vida.dinheiro, 200.0, "dinheiro voltou de " + estado)
		igual(Jogo.estado, Jogo.Estado.JOGANDO, "jogando depois de " + estado)
		conferir(not get_tree().paused, "sem pausa depois de " + estado)
		igual(Mundo.interior_atual, "casa", "em casa depois de " + estado)
	conferir(not Salvamento.aplicar({}), "recusa fotografia vazia")


func teste_pasta_de_saves() -> void:
	igual(Salvamento.pasta(), OS.get_environment("OPERACAO_SAVES") + "/", "testes gravam na pasta isolada")
	conferir(OS.get_environment("OPERACAO_SAVES") != "", "jogo.py define a pasta isolada")
	# Uma segunda instância, sem a variável, mostra a pasta do jogo de verdade.
	var isolada := OS.get_environment("OPERACAO_SAVES")
	OS.set_environment("OPERACAO_SAVES", "")
	var s: Node = load("res://nucleo/salvamento.gd").new()
	var esperada := ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir() + "/saves/"
	igual(s.pasta(), esperada, "no projeto, ao lado da pasta jogo")
	espera_erro("Could not create directory")
	conferir(not s._aceita_gravar("Z:/nao/existe"), "recusa pasta onde não dá para gravar")
	igual(DirAccess.get_files_at(esperada).has("prova_%d.tmp" % OS.get_process_id()), false, "não deixa arquivo de prova")
	s.free()
	OS.set_environment("OPERACAO_SAVES", isolada)
