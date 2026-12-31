extends Node
## Situações para foto. Uso: codigo=res://testes/foto_operacoes.gd caso=montada|fila [ponto=av_sul]


func preparar(_raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	Relogio.reiniciar(int(a.get("hora", "21")), 0)
	Mundo.sair_interior()
	Quartel.em_servico = true
	Jogo.jogador.vestir(true)
	var ponto: String = a.get("ponto", "av_sul")
	Operacoes.iniciar_blitz(ponto)
	var b: Node = Operacoes.controle()
	Jogo.jogador.teleportar(Transform3D(Basis.looking_at(-b._d), b.local(-9.0, 4.8, 0.2)))
	await get_tree().create_timer(0.5).timeout
	b._montar_tudo()
	b._faltam.clear()
	b._comecar_fluxo()
	b._proximo = Relogio.minutos + 9999
	await get_tree().create_timer(4.0).timeout
	if a.get("caso", "") == "fila":
		var c: Dictionary = b.criar_carro(preload("res://operacoes/casos.gd").criar("crime"))
		await get_tree().create_timer(float(a.get("espera", "9"))).timeout
		if a.has("parar") and not c.is_empty():
			for i in 200:
				if b.candidato == c:
					break
				await get_tree().create_timer(0.1).timeout
			b.mandar_encostar(c)
			await get_tree().create_timer(9.0).timeout
