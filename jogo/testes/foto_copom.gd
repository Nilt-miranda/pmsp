extends Node
## Fotos do rádio. Parâmetros: tela=menu|chamada|placa|despacho|longo|apoio|190


func preparar(_raiz: Node) -> void:
	var tela := "chamada"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("tela="):
			tela = a.substr(5)
	Quartel.em_servico = true
	Quartel.turno_atual = {"inicio": 0, "fim": 100000, "posto": "patrulha", "viatura": "M-57210"}
	Mundo.sair_interior()
	await get_tree().create_timer(0.3).timeout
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
			await get_tree().create_timer(1.4).timeout
			if tela == "longo":
				Copom._radio._responder(0)
				await get_tree().create_timer(8.0).timeout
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
