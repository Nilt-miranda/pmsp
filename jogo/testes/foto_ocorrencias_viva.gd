extends Node
## Rua viva: foto ... partida=1 hora=11 codigo=res://testes/foto_ocorrencias_viva.gd caso=denuncia|conversa|flagrante|talao|nota motivo=roubo ocorrencia=furto_comercio espera=4


func preparar(raiz: Node) -> void:
	var a := {"caso": "denuncia", "motivo": "roubo", "ocorrencia": "roubo_pedestre", "espera": "4", "perto": "24"}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	seed(5)
	Mundo.sair_interior()
	if not Quartel.em_servico:
		Quartel.iniciar_servico()
	Jogo.jogador.vestir(true)
	Relogio.correndo = false
	Ocorrencias._proxima = 1 << 40
	Ocorrencias.rua._proximo = 1 << 40
	Quartel.turno_atual.fim = Relogio.minutos + 600
	# Calçada da rua norte-sul, virado para o norte.
	var onde: Vector3 = Mundo.calcada_perto(Vector3(-60, 0, -60))
	Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, onde + Vector3.UP * 0.1))
	for x in raiz.get_children(): # vale a câmera do jogador
		if x is Camera3D:
			x.queue_free()
	await _quadros(60)
	var r: Node = Ocorrencias.rua
	if a.caso in ["denuncia", "conversa"]:
		print("COMECOU ", r.forcar("denuncia", {"motivo": a.motivo}))
		var n: Node3D = r.atual().npc
		if a.caso == "conversa":
			Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, n.global_position + Vector3(0, 0.1, 2.2)))
			await _quadros(20)
			r.conversar()
			await _quadros(40)
			return
		Jogo.jogador.teleportar(Transform3D(Basis.IDENTITY, Mundo.calcada_perto(n.global_position + Vector3(0, 0, 14)) + Vector3.UP * 0.1))
		await get_tree().create_timer(float(a.espera)).timeout
		return
	var perto := float(a.perto)
	print("COMECOU ", r.forcar("flagrante", {"ocorrencia": a.ocorrencia, "pos": Mundo.calcada_perto(onde + Vector3(0, 0, -perto)), "ja": true}))
	if a.caso == "flagrante":
		await get_tree().create_timer(float(a.espera)).timeout
		return
	r.assumir_flagrante()
	await _quadros(10)
	if a.caso == "talao":
		Interface.abrir_celular("ocorrencia")
		await _quadros(150)
		return
	Ocorrencias.roteiro.concluir(90, "Autor detido na saída da loja e mercadoria devolvida.", "orientado", Ocorrencias.roteiro._extra_furto("andamento"))
	Ocorrencias.assinar_bo()
	await _quadros(40)


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().process_frame
