extends Node
## Fotos do rádio. Parâmetros: tela=menu|chamada|placa|despacho|longo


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
				await get_tree().create_timer(2.5).timeout
	await get_tree().create_timer(0.5).timeout
