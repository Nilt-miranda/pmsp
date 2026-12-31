extends Node
## Aceno da rua viva visto do banco da frente da viatura, na câmera do jogo.
## foto saida.png partida=1 hora=11 codigo=res://testes/foto_npcs_chamar.gd dist=30 [fase=0.25] [banco=motorista] [dentro=1] [flagrante=1] [carro=x,z]


func preparar(raiz: Node) -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.substr(s.find("=") + 1)
	seed(5)
	Mundo.sair_interior()
	Veiculos.transito.ligado = false
	for v in Veiculos.lista():
		if v.reciclavel:
			Veiculos.remover(v)
	var r: PackedFloat64Array = a.get("carro", "4,60").split_floats(",")
	var onde := Vector3(r[0], 0.05, r[1]) # faixa de uma rua norte-sul, virado para o norte
	Jogo.jogador.teleportar(Transform3D(Basis(), onde + Vector3(3, 0.2, 0)))
	var v: Node3D = Veiculos.criar("viatura_duster", Transform3D(Basis(), onde))
	await get_tree().create_timer(1.5).timeout
	v.entrar(Jogo.jogador, a.get("banco", "passageiro"))
	Jogo.jogador.primeira_pessoa = a.has("dentro")
	var p := Mundo.calcada_perto(onde + Vector3(4, 0, -float(a.get("dist", "30"))))
	if a.has("flagrante"):
		Populacao.alertar(p, 60.0)
		await get_tree().create_timer(6.0).timeout
		return
	var n: Node3D = Populacao.criar({"papel": "civil", "idade": 40, "genero": "f", "id": 21, "temperamento": "calmo"}, p, "foto")
	n.chamar(v, "Policial! Aqui, por favor!", 300.0)
	await get_tree().create_timer(9.0).timeout
	n.corpo.anim.seek(float(a.get("fase", "0.25")) * 1.8, true)
	n.corpo.set_process(false)
	print("ACENO a %.0f m, animação %s" % [n.global_position.distance_to(v.global_position), n.corpo.atual])
	for x in raiz.get_children(): # sem câmera extra: vale a do jogador
		if x is Camera3D:
			x.queue_free()
