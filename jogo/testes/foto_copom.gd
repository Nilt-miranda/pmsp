extends Node
## Fotos do rádio. Parâmetros: tela=menu|chamada|placa|despacho|longo|fala|apoio|190|comunicar|camera|procurando [falou=1] [dirigindo=1] [completo=1] [grande=1]


func preparar(_raiz: Node) -> void:
	var tela := "chamada"
	var pede := OS.get_cmdline_user_args()
	for a in pede:
		if a.begins_with("tela="):
			tela = a.substr(5)
	Quartel.em_servico = true
	Quartel.turno_atual = {"inicio": 0, "fim": 100000, "posto": "patrulha", "viatura": "M-57210"}
	Mundo.sair_interior()
	Ocorrencias._proxima = 1 << 30
	await get_tree().create_timer(0.3).timeout
	Interface.prefs.valores.radio_completo = "completo=1" in pede
	if "grande=1" in pede:
		get_window().content_scale_factor = 1.3
	if "dirigindo=1" in pede:
		var v: Node3D = Veiculos.criar("viatura_duster", Veiculos.ponto_de_partida(Jogo.jogador.global_position, 30.0))
		v.entrar(Jogo.jogador, "motorista")
		await get_tree().create_timer(0.8).timeout
	match tela:
		"menu":
			Copom.abrir_radio()
		"chamada":
			Copom.pedir_apoio("reforço no local", 2)
		"placa":
			Copom._contato = 60.0
			Copom.consultar_placa("BRA2E19")
			await get_tree().create_timer(1.2).timeout
		"despacho", "longo":
			Copom.despachar({"id": 1, "tipo": "roubo", "natureza": "roubo a pedestre em andamento", "pos": Vector3.ZERO, "prioridade": 3,
				"endereco": "Avenida Bandeirantes do Sul com Rua Coronel Lisboa", "bairro": "centro",
				"dados": {"despacho": "Solicitante vê dois homens levando o celular de uma senhora", "caracteristicas": "um de boné vermelho, outro de moletom cinza"}})
			while not Copom._radio._perguntando:
				await get_tree().process_frame
			await get_tree().create_timer(0.4).timeout
			if tela == "longo":
				Copom._radio._responder(0)
				await get_tree().create_timer(8.0).timeout
		"fala":
			# Pedido feito: resposta do COPOM no visor, sem talão.
			Copom.abrir_radio()
			await get_tree().create_timer(0.4).timeout
			Copom._radio._escolher(1)
			await get_tree().create_timer(0.8).timeout
			Copom._radio._escolher(0)
			await get_tree().create_timer(1.2).timeout
		"comunicar", "camera", "procurando":
			# comunicar: só o convite. camera: a pergunta. procurando: placa e convite com o rádio guardado.
			var ficha: Dictionary = Veiculos.nova_ficha("sedan")
			ficha.situacao = "roubado"
			if tela != "camera":
				if tela == "procurando":
					Copom._ligar_camera(ficha, "Rua Coronel Lisboa", "norte")
				Copom.comunicar({"id": 9, "natureza": "roubo a pedestre", "endereco": "Rua Coronel Lisboa", "dados": {"origem": "flagrante"}})
				await get_tree().create_timer(0.4).timeout
				if "falou=1" in pede:
					Copom._apertou_comunicar = true
					await get_tree().create_timer(1.8).timeout
			else:
				Copom.avisar_camera(ficha, "Rua Coronel Lisboa", "norte")
				while not Copom._radio._perguntando:
					await get_tree().process_frame
				await get_tree().create_timer(0.4).timeout
		"apoio":
			# Viatura chegando com a equipe: relógio normal, câmera no jogador.
			Copom.automatico = true
			Copom.pedir_apoio("reforço no local", 3)
			var limite := Time.get_ticks_msec() + 60000
			while Copom.apoio.pedidos[0].estado == "a_caminho" and Time.get_ticks_msec() < limite:
				await get_tree().process_frame
			await get_tree().create_timer(2.5).timeout
			var p: Dictionary = Copom.apoio.pedidos[0]
			print("apoio: %s, carros %s, PMs %d" % [p.estado, p.carros.map(func(c: Node3D) -> Vector3: return c.global_position), p.pms.size()])
			var cam := Camera3D.new()
			add_child(cam)
			var j: Vector3 = Jogo.jogador.global_position
			var alvo: Vector3 = p.carros[0].global_position if not p.carros.is_empty() else j + Vector3.FORWARD
			cam.global_position = j + (j - alvo).normalized().rotated(Vector3.UP, 0.6) * 5.0 + Vector3.UP * 3.0
			cam.look_at(alvo + Vector3.UP * 0.6)
			cam.make_current()
		"190":
			Quartel.em_servico = false
			var fundo := PanelContainer.new()
			fundo.theme = preload("res://interface/estilo.gd").tema()
			fundo.custom_minimum_size = Vector2(440, 700)
			fundo.position = Vector2(300, 150)
			var camada := CanvasLayer.new()
			camada.layer = 20
			add_child(camada)
			camada.add_child(fundo)
			fundo.add_child(load("res://copom/app_190.gd").new())
	await get_tree().create_timer(0.5).timeout
